import AppKit
import QuartzCore

// CADisplayLink retains its target. Let the orb own the clock, never the reverse.
@available(macOS 14.0, *)
@MainActor private final class OrbClock: NSObject {
    weak var owner: NeonFace?
    @objc func step(_ clock: CADisplayLink) { owner?.tick(clock.targetTimestamp) }
}

@MainActor
final class NeonFace: OrbFace {
    let root = CALayer()
    let showingPace = false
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

    init() { root.frame = CGRect(origin: .zero, size: Layout.ball.size) }

    deinit {
        if #available(macOS 14.0, *) { (displayLink as? CADisplayLink)?.invalidate() }
        timer?.invalidate()
        orbDestroy(renderer)
    }

    func show(_ q: WeeklyQuota?, now: Date, scale: CGFloat) {
        root.contentsScale = scale
        let pixels = Int((112 * min(6, max(1, scale))).rounded())
        let resized = pixels != side
        if resized {
            guard let next = orbCreate(Int32(pixels)) else { return }
            orbDestroy(renderer)
            renderer = next
            side = pixels
            pointer = nil
        }
        orbQuota(renderer, q?.left ?? 0, q?.target(now) ?? 0, q == nil ? 0 : 1)
        // The active display link will present the new reading on its very
        // next frame. A still or empty face needs a synchronous snapshot.
        if resized || !running || q == nil { frame(elapsed: 0) }
    }

    // Core Animation can keep frames in flight. Copy before the native buffer is reused.
    private func frame(elapsed: Double) {
        guard let renderer, let data = orbDraw(renderer, elapsed) else { return }
        let info = CGBitmapInfo.byteOrder32Little.union(CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue))
        // Make the single immutable snapshot directly, avoiding a Swift Data
        // bridge and its extra copy on the frame path.
        let pixels = UnsafeRawPointer(data).assumingMemoryBound(to: UInt8.self)
        guard let bytes = CFDataCreate(nil, pixels, side * side * 4),
              let provider = CGDataProvider(data: bytes),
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
        guard running, let renderer else { return }
        let p = point ?? MacOrb.center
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
