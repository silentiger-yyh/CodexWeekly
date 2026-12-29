import AppKit
import Metal

@MainActor
enum MaterialChecks {
    static func run(_ check: (Bool, String) -> Void) {
        let trails: Set<String> = ["neon", "aurora", "solar", "saturn", "warp", "ember", "pulse", "storm"]
        let sample = ThemePreview.sample
        var frame = MaterialFrame()
        frame.setQuota(sample, now: sample.observed)
        check(
            MemoryLayout<MaterialFrame>.stride == 32 && frame.timing == SIMD4(0, 0.41, 0.68, 2),
            "GPU parameters follow real quota and reset")
        frame.setTime(12 * 900_000 + 3)
        check(frame.timing.x == 0.25, "long-running animation phase")
        frame.setQuota(nil, now: sample.observed)
        check(frame.timing.y == -1 && frame.timing.z == -1, "unknown readings clear both markers")
        for theme in OrbTheme.allCases {
            let id = theme.rawValue
            let source = Bundle.main.url(forResource: id, withExtension: "inc", subdirectory: "Materials")
            let text = source.flatMap { try? String(contentsOf: $0, encoding: .utf8) }
            check(text != nil && text!.contains("#define HAS_TRAIL") == trails.contains(id), "trail choice for " + id)
        }
        guard MaterialRenderer.device != nil else {
            print("No Metal device, checked material resources and software fallback.")
            return
        }
        if let last = OrbTheme.allCases.last {
            let first = MaterialFace(theme: .fallback)
            let layer = first.root.sublayers?.first
            let second = MaterialFace(theme: last, replacing: first)
            check(
                layer is CAMetalLayer && second.root.sublayers?.first === layer && layer?.superlayer === second.root,
                "switching themes keeps the last drawable until the new material is ready")
        }
        for theme in OrbTheme.allCases {
            autoreleasepool {
                let id = theme.rawValue
                guard let renderer = MaterialRenderer.offline(id) else { fatalError("Cannot compile " + id) }
                let side = 224
                func render(_ amount: Float, _ pace: Float, time: TimeInterval = 0) -> Data {
                    var frame = MaterialFrame()
                    frame.timing.y = amount
                    frame.timing.z = pace
                    frame.setTime(time)
                    guard let bytes = renderer.snapshot(frame, side: side)?.dataProvider?.data else {
                        fatalError("Cannot render " + id)
                    }
                    return bytes as Data
                }
                let still = render(0.41, 0.68)
                check(
                    still.count == side * side * 4 && still[3] == 0
                        && still[(side * side / 2 + side / 2) * 4 + 3] == 255,
                    "transparent corners and solid lens for " + id)
                check(
                    still == render(0.41, 0.68, time: 12) && still != render(0.41, 0.68, time: 1),
                    "12 second animated loop for " + id)
                let empty = render(0, 0.5)
                let full = render(1, 0.5)
                let unknown = render(-1, -1)
                let coincident = render(0.5, 0.5)
                check(empty != unknown && full != empty && coincident != empty, "live dial ranges for " + id)
                let marker = (180 * side + 112) * 4
                check(
                    empty[marker + 2] > empty[marker] && coincident[marker] > empty[marker],
                    "gold pace and white center for coincident markers on " + id)
                let face = MaterialFace(theme: theme, snapshot: renderer)
                let orb = MacOrb(theme: theme, face: face)
                orb.resize(to: OrbSize(147))
                orb.show(sample, now: sample.observed, scale: 2)
                let position = MacOrb.point(68)
                orb.hover(CGPoint(x: position.x * 1.47, y: position.y * 1.47))
                check(face.showingPace && face.root.contents != nil, "scaled hint on " + id)
                orb.show(nil, now: sample.observed, scale: 2)
                check(!face.showingPace, "stale hint cleared on " + id)
            }
        }
    }
}
