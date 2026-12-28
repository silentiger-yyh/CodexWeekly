import AppKit
import QuartzCore

func rgb(_ hex: Int, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: alpha)
}

// CADisplayLink retains its target. Let the orb own the clock, never the reverse.
@available(macOS 14.0, *)
@MainActor private final class OrbClock: NSObject {
    weak var owner: MacOrb?
    @objc func step(_ clock: CADisplayLink) { owner?.tick(clock.targetTimestamp) }
}

@MainActor
final class MacOrb {
    let root = CALayer()
    let theme: OrbTheme
    private let scene: OrbScene?
    static let center = CGPoint(x: 56, y: 56)
    static let radius: CGFloat = 33.5
    static let stroke: CGFloat = 4.5
    static func point(_ percent: Double) -> CGPoint {
        let angle = CGFloat(percent) * .pi / 50
        return CGPoint(x: 56 + radius * sin(angle), y: 56 + radius * cos(angle))
    }
    private let label = CATextLayer()
    private let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
    private var renderer: OpaquePointer?
    private var side = 0
    private var timer: Timer?
    private var displayLink: AnyObject?
    private var lastTime: Double = 0
    private var fastUntil: Double = 0
    private var interactive = false
    private var pointer: CGPoint?
    private(set) var running = false

    init(theme: OrbTheme = .neon) {
        self.theme = theme
        scene = theme == .neon ? nil : OrbScene(theme: theme)
        root.frame = CGRect(x: 0, y: 0, width: 112, height: 112)
        if let scene { root.addSublayer(scene.root) }
        label.alignmentMode = .center
        label.shadowColor = rgb(0x030327).cgColor
        label.shadowOffset = .zero
        label.shadowOpacity = 0.95
        label.shadowRadius = 1.6
        root.addSublayer(label)
    }
    deinit {
        if #available(macOS 14.0, *) { (displayLink as? CADisplayLink)?.invalidate() }
        timer?.invalidate()
        orbDestroy(renderer)
    }

    func show(_ q: WeeklyQuota?, now: Date, scale: CGFloat) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        root.contentsScale = scale
        label.contentsScale = scale
        if let scene {
            scene.show(q, now: now, scale: scale)
        } else {
            let pixels = Int((112 * min(6, max(1, scale))).rounded())
            if pixels != side {
                guard let next = orbCreate(Int32(pixels)) else { return }
                orbDestroy(renderer)
                renderer = next
                side = pixels
                pointer = nil
            }
            orbQuota(renderer, q?.left ?? 0, q?.target(now) ?? 0, q == nil ? 0 : 1)
            frame(elapsed: 0)
        }
        let value = q.map { WeeklyQuota.percent($0.left) } ?? "–"
        let baseSize: CGFloat = value.count >= 5 ? 16 : (value.count == 4 ? 19 : 23)
        var font = NSFont.monospacedDigitSystemFont(ofSize: baseSize * 1.09, weight: .semibold)
        if theme == .aurora, let rounded = font.fontDescriptor.withDesign(.rounded) {
            font = NSFont(descriptor: rounded, size: min(21, baseSize)) ?? font
        }
        let text = NSMutableAttributedString(string: value, attributes: [.font: font, .foregroundColor: NSColor.white])
        if value.hasSuffix("%") {
            text.addAttribute(.font, value: NSFont.systemFont(ofSize: 13, weight: .semibold),
                              range: NSRange(location: text.length-1, length: 1))
            text.addAttribute(.baselineOffset, value: 1.0, range: NSRange(location: text.length-1, length: 1))
            // Keep long readings within the clear part of the lens at full digit size.
            let excess = text.size().width - 48
            if excess > 0 {
                let digits = NSRange(location: 0, length: text.length - 1)
                text.addAttribute(.kern, value: -excess / CGFloat(digits.length), range: digits)
            }
        }
        let height = ceil(text.size().height)
        label.frame = CGRect(x: 21, y: 56-height/2 + (scene?.showingPace == true ? 5 : 0), width: 70, height: height+1)
        label.string = text
    }

    // Pixel storage belongs to the renderer. Core Animation can keep several frames
    // in flight, so give it an immutable copy and reuse the native buffer.
    func frame(elapsed: Double) {
        guard let renderer, let data = orbDraw(renderer, elapsed) else { return }
        let bytes = Data(bytes: data, count: side*side*4)
        let info = CGBitmapInfo.byteOrder32Little.union(CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue))
        guard let provider = CGDataProvider(data: bytes as CFData),
              let image = CGImage(width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 32,
                bytesPerRow: side*4, space: colorSpace, bitmapInfo: info, provider: provider,
                decode: nil, shouldInterpolate: false, intent: .defaultIntent) else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        root.contents = image
        CATransaction.commit()
    }

    fileprivate func tick(_ time: Double) {
        guard running, time > lastTime else { return }
        if interactive && time >= fastUntil { setRate(false) }
        // Some refresh drivers deliver every screen tick despite the requested range.
        // Keep elapsed time continuous even when skipping redundant idle frames.
        if !interactive && time - lastTime < 1.0/32 { return }
        frame(elapsed: time - lastTime)
        lastTime = time
    }

    private func setRate(_ boosted: Bool) {
        interactive = boosted
        if #available(macOS 14.0, *), let clock = displayLink as? CADisplayLink {
            let peak = min(180, max(30, NSScreen.main?.maximumFramesPerSecond ?? 60))
            let divisor = boosted ? 1 : max(1, Int((Double(peak)/30).rounded()))
            let fps = Float(peak)/Float(divisor)
            clock.preferredFrameRateRange = CAFrameRateRange(minimum: min(30, fps), maximum: fps, preferred: fps)
        }
    }

    func setRunning(_ value: Bool) {
        guard running != value else { return }
        running = value
        if let scene {
            scene.setRunning(value)
            if !value { hover(nil) }
            return
        }
        if !running {
            if #available(macOS 14.0, *) { (displayLink as? CADisplayLink)?.invalidate() }
            displayLink = nil
            timer?.invalidate()
            timer = nil
            pointer = nil
            interactive = false
            if let renderer { orbPause(renderer) }
            return
        }
        lastTime = CACurrentMediaTime()
        if #available(macOS 14.0, *), let screen = NSScreen.main {
            let target = OrbClock()
            target.owner = self
            let clock = screen.displayLink(target: target, selector: #selector(OrbClock.step(_:)))
            displayLink = clock
            setRate(false)
            clock.add(to: .main, forMode: .common)
        } else {
            let clock = Timer(timeInterval: 1.0/60, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.tick(CACurrentMediaTime()) }
            }
            timer = clock
            RunLoop.main.add(clock, forMode: .common)
        }
    }

    func hover(_ point: CGPoint?) {
        if let scene {
            let wasShowing = scene.showingPace
            scene.hover(point)
            if wasShowing != scene.showingPace {
                CATransaction.begin()
                CATransaction.setDisableActions(true)
                label.position.y += scene.showingPace ? 5 : -5
                CATransaction.commit()
            }
            return
        }
        guard running, let renderer else { return }
        let p = point ?? Self.center
        let x = (p.x-56)/41, y = (56-p.y)/41
        let inside = point != nil && x*x + y*y <= 1
        let current = inside ? point : nil
        guard current != pointer else { return }
        pointer = current
        orbPointer(renderer, inside ? 1 : 0, x, y)
        fastUntil = CACurrentMediaTime() + (inside ? 1.2 : 0.45)
        if !interactive { setRate(true) }
    }
}
