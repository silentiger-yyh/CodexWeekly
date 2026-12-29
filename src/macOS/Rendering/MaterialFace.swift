import AppKit
import Metal
import QuartzCore

@available(macOS 14.0, *)
@MainActor private final class MaterialClock: NSObject {
    weak var owner: MaterialFace?
    @objc func step(_ clock: CADisplayLink) { owner?.step(clock.targetTimestamp) }
}

// Drawable acquisition can block behind the compositor, especially during a
// monitor change. Never wait for it in the mouse, menu or display-link callback.
private final class MaterialPresenter {
    let layer = CAMetalLayer()
    private let queue = DispatchQueue(label: "weekly.materials.present", qos: .userInteractive)
    private let slots = DispatchSemaphore(value: 2)

    init() {
        layer.device = MaterialRenderer.device
        layer.pixelFormat = .bgra8Unorm
        layer.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        layer.isOpaque = false
        layer.framebufferOnly = false
        layer.frame = CGRect(origin: .zero, size: Layout.ball.size)
    }

    func present(_ frame: MaterialFrame, with renderer: MaterialRenderer, still: Bool) {
        // Drop a late tick instead of collecting old frames. A final still must
        // survive a pause, resize or change to the reading.
        if !still && slots.wait(timeout: .now()) != .success { return }
        queue.async { [layer, slots] in
            autoreleasepool {
                guard let drawable = layer.nextDrawable(),
                    let command = renderer.encode(frame, into: drawable.texture)
                else {
                    if !still { slots.signal() }
                    return
                }
                if !still { command.addCompletedHandler { _ in slots.signal() } }
                command.present(drawable)
                command.commit()
            }
        }
    }
}

@MainActor
final class MaterialFace: OrbFace {
    let root = CALayer()
    private let theme: OrbTheme
    private var presenter: MaterialPresenter?
    private var renderer: MaterialRenderer?
    private var work: DispatchWorkItem?
    private var idleRelease: DispatchWorkItem?
    private var screen: NSScreen?
    private var fallback: (any OrbFace)?
    private let hint = CATextLayer()
    private var quota: WeeklyQuota?
    private var date = Date()
    private var hintText: String?
    private var frame = MaterialFrame()
    private var painted = MaterialFrame()
    private var side = 0
    private var pointer = SIMD3<Float>.zero
    private var timer: Timer?
    private var link: AnyObject?
    private var elapsed: TimeInterval = 0
    private var previous: TimeInterval = 0
    private(set) var running = false
    var showingPace: Bool { fallback?.showingPace ?? !hint.isHidden }

    init(theme: OrbTheme, snapshot: MaterialRenderer? = nil, replacing previous: MaterialFace? = nil) {
        self.theme = theme
        renderer = snapshot
        if snapshot == nil { presenter = previous?.handoff() ?? MaterialPresenter() }
        root.frame = CGRect(origin: .zero, size: Layout.ball.size)
        if let presenter { root.addSublayer(presenter.layer) }
        hint.frame = CGRect(x: 28, y: 38, width: 56, height: 12)
        hint.backgroundColor = rgb(0x080c1b, 0.74).cgColor
        hint.cornerRadius = 5
        hint.alignmentMode = .center
        hint.isHidden = true
        root.addSublayer(hint)
        if snapshot == nil { prepare() }
    }

    deinit {
        work?.cancel()
        idleRelease?.cancel()
        if #available(macOS 14.0, *) { (link as? CADisplayLink)?.invalidate() }
        timer?.invalidate()
    }

    // Keep the last drawable on screen until the next theme is ready. The same
    // serial presenter also guarantees that earlier submissions finish first.
    private func handoff() -> MaterialPresenter? {
        setRunning(false)
        work?.cancel()
        idleRelease?.cancel()
        renderer = nil
        defer { presenter = nil }
        return presenter
    }

    private func prepare() {
        guard work == nil, presenter != nil, fallback == nil else { return }
        work = MaterialRenderer.prepare(theme.rawValue) { [weak self] renderer in
            self?.ready(renderer)
        }
    }

    // The layer retains its displayed frame. Give a short edge slide time to
    // reverse before returning the atlas, noise and queue to the GPU driver.
    private func releaseWhenIdle() {
        guard !running, presenter != nil, renderer != nil else { return }
        idleRelease?.cancel()
        let release = DispatchWorkItem { [weak self] in
            guard let self, !self.running else { return }
            self.renderer = nil
            self.idleRelease = nil
        }
        idleRelease = release
        DispatchQueue.main.asyncAfter(deadline: .now() + 2, execute: release)
    }

    private func ready(_ loaded: MaterialRenderer?) {
        work = nil
        guard presenter != nil else { return }
        guard let loaded else {
            // A missing driver or rejected shader must never hide the quota.
            let software = theme.make()
            fallback = software
            presenter?.layer.removeFromSuperlayer()
            hint.removeFromSuperlayer()
            root.addSublayer(software.root)
            software.show(quota, now: date, scale: root.contentsScale)
            software.setRunning(running)
            return
        }
        renderer = loaded
        draw(still: true)
        if running { startClock() } else { releaseWhenIdle() }
    }

    func show(_ quota: WeeklyQuota?, now: Date, scale: CGFloat) {
        if let fallback {
            fallback.show(quota, now: now, scale: scale)
            return
        }
        self.quota = quota
        date = now
        frame.setQuota(quota, now: now)
        let pixels = Int((112 * min(4, max(1, scale))).rounded())
        let resized = pixels != side
        if resized {
            side = pixels
            root.contentsScale = scale
            let dimensions = CGSize(width: pixels, height: pixels)
            if let surface = presenter?.layer, surface.drawableSize != dimensions || surface.contentsScale != scale {
                surface.contentsScale = scale
                surface.drawableSize = dimensions
            }
            hint.contentsScale = scale
            // Supersample the fine rim and trails. At larger pixel densities
            // the panel itself already provides the same number of samples.
            frame.timing.w = MaterialFrame.samples(side: pixels)
        }
        if let target = quota?.target(now) {
            let text = "应剩 " + WeeklyQuota.percent(target)
            if text != hintText {
                hintText = text
                hint.string = NSAttributedString(
                    string: text,
                    attributes: [
                        .foregroundColor: NSColor.white,
                        .font: NSFont.monospacedDigitSystemFont(ofSize: 8.5, weight: .semibold),
                    ])
            }
        } else {
            hover(nil)
        }
        // A 0.01 percentage point change is less than a tenth of a physical
        // pixel even at 2x. Accumulate it against the last actually drawn value.
        let changed = frame.timing.y != painted.timing.y || abs(frame.timing.z - painted.timing.z) >= 0.0001
        if resized || ((!running || quota == nil) && changed) { draw(still: true) }
    }

    private func draw(still: Bool) {
        guard side > 0 else { return }
        guard let renderer else {
            prepare()
            return
        }
        painted = frame
        if let presenter {
            presenter.present(frame, with: renderer, still: still)
        } else {
            root.contents = renderer.snapshot(frame, side: side)
        }
    }

    func hover(_ point: CGPoint?) {
        if let fallback {
            fallback.hover(point)
            return
        }
        let marker = MacOrb.point(Double(frame.timing.z) * 100)
        let near =
            frame.timing.z >= 0
            && (point.map {
                abs($0.x - marker.x) <= 9.5 && abs($0.y - marker.y) <= 9.5
            } ?? false)
        if let point, running, hypot(point.x - 56, point.y - 56) <= 41 {
            pointer = SIMD3(Float((point.x - 56) / 41), Float((point.y - 56) / 41), 1)
        } else {
            pointer = .zero
        }
        guard near != showingPace else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        hint.isHidden = !near
        frame.pointer.w = near ? 1 : 0
        CATransaction.commit()
        if !running { draw(still: true) }
    }

    func follow(_ display: NSScreen?) {
        guard let display, display != screen else { return }
        screen = display
        if link != nil {
            stopClock()
            startClock()
        }
    }

    func setRunning(_ value: Bool) {
        guard running != value else { return }
        running = value
        if let fallback {
            fallback.setRunning(value)
            return
        }
        guard presenter != nil else { return }
        if value {
            idleRelease?.cancel()
            idleRelease = nil
            if renderer != nil { startClock() } else { prepare() }
        } else {
            stopClock()
            pointer = .zero
            frame.pointer = .zero
            releaseWhenIdle()
        }
    }

    private func stopClock() {
        if #available(macOS 14.0, *) { (link as? CADisplayLink)?.invalidate() }
        link = nil
        timer?.invalidate()
        timer = nil
    }

    private func startClock() {
        previous = CACurrentMediaTime()
        if #available(macOS 14.0, *), let screen = screen ?? NSScreen.main {
            let target = MaterialClock()
            target.owner = self
            let clock = screen.displayLink(target: target, selector: #selector(MaterialClock.step(_:)))
            clock.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
            link = clock
            clock.add(to: .main, forMode: .common)
        } else {
            let clock = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.step(CACurrentMediaTime()) }
            }
            timer = clock
            RunLoop.main.add(clock, forMode: .common)
        }
    }

    fileprivate func step(_ time: TimeInterval) {
        guard running else { return }
        let delta = max(0, min(time - previous, 0.1))
        previous = time
        elapsed += delta
        frame.setTime(elapsed)
        // Ease interaction independently of the display's refresh rate.
        let blend = Float(1 - exp(-delta * 13))
        for axis in 0..<3 { frame.pointer[axis] += (pointer[axis] - frame.pointer[axis]) * blend }
        draw(still: false)
    }
}
