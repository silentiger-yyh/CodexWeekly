import AppKit
import QuartzCore
import SwiftUI

// Core Animation uses bottom-left layer coordinates on AppKit. Draw into
// the global top-left canvas even for cropped textures, as in the shell.
@MainActor
final class OrbStage {
    let motion = CALayer()

    init() {
        motion.frame = CGRect(origin: .zero, size: Layout.ball.size)
        motion.speed = 0
    }

    static func image(in frame: CGRect = CGRect(origin: .zero, size: Layout.ball.size),
                      _ draw: @escaping (inout GraphicsContext) -> Void) -> CGImage? {
        let renderer = ImageRenderer(content: Canvas { context, _ in
            context.translateBy(x: -frame.minX, y: -frame.minY)
            draw(&context)
        }.frame(width: frame.width, height: frame.height))
        // Keep the original 3x sampling for the small moving details. Supplying
        // our own bitmap avoids the large temporary display surfaces created
        // by ImageRenderer.cgImage, even for a texture only a few points wide.
        let scale: CGFloat = 3
        let width = Int(ceil(frame.width * scale))
        let height = Int(ceil(frame.height * scale))
        guard let bitmap = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                     bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                     bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue) else { return nil }
        renderer.scale = scale
        bitmap.scaleBy(x: scale, y: scale)
        renderer.render(rasterizationScale: scale) { _, render in render(bitmap) }
        return bitmap.makeImage()
    }

    @discardableResult
    func texture(in frame: CGRect = CGRect(origin: .zero, size: Layout.ball.size),
                 draw: @escaping (inout GraphicsContext) -> Void) -> CALayer {
        let layer = CALayer()
        layer.frame = CGRect(x: frame.minX, y: motion.bounds.height - frame.maxY,
                             width: frame.width, height: frame.height)
        layer.contents = Self.image(in: frame, draw)
        layer.minificationFilter = .trilinear
        motion.addSublayer(layer)
        return layer
    }

    @discardableResult
    func spin(in frame: CGRect, seconds: Double, clockwise: Bool = true,
              draw: @escaping (inout GraphicsContext) -> Void) -> CALayer {
        let layer = texture(in: frame, draw: draw)
        rotate(layer, seconds: seconds, clockwise: clockwise)
        return layer
    }

    // Phase is a fraction of the cycle. Key times are normalized to 0...1.
    func loop(_ layer: CALayer, _ keyPath: String, values: [Double], seconds: Double,
              phase: Double = 0, times: [Double]? = nil) {
        let animation = CAKeyframeAnimation(keyPath: keyPath)
        animation.values = values
        animation.keyTimes = times?.map { NSNumber(value: $0) }
        animation.duration = seconds
        animation.timeOffset = phase * seconds
        animation.repeatCount = .infinity
        layer.add(animation, forKey: keyPath)
    }

    func pulse(_ layer: CALayer, from: Float, to: Float, seconds: Double, phase: Double = 0) {
        let pulse = CABasicAnimation(keyPath: "opacity")
        pulse.fromValue = from
        pulse.toValue = to
        pulse.duration = seconds
        pulse.timeOffset = phase
        pulse.autoreverses = true
        pulse.repeatCount = .infinity
        pulse.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        layer.add(pulse, forKey: "pulse")
    }

    func rotate(_ layer: CALayer, seconds: Double, clockwise: Bool = true) {
        let turn = CABasicAnimation(keyPath: "transform.rotation.z")
        turn.fromValue = 0.0
        // The AppKit view uses an upward-positive Y axis.
        turn.toValue = clockwise ? -2 * Double.pi : 2 * Double.pi
        turn.duration = seconds
        turn.timingFunction = CAMediaTimingFunction(name: .linear)
        turn.repeatCount = .infinity
        layer.add(turn, forKey: "turn")
    }
}
