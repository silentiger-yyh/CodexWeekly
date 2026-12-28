import AppKit
import QuartzCore
import SwiftUI

// Draw in 112 x 112 SwiftUI points, origin at the top left. Artwork is
// rasterized once per selection. The framework owns the meter and labels.
protocol OrbArtwork {
    var palette: [Color] { get }
    func drawShell(in context: inout GraphicsContext)
    @MainActor func install(in stage: OrbStage)
}

extension OrbArtwork {
    var center: CGPoint { CGPoint(x: 56, y: 56) }
    func color(_ hex: Int) -> Color { Color(nsColor: rgb(hex)) }

    func point(radius: Double, angle: Double) -> CGPoint {
        CGPoint(x: center.x + radius * cos(angle), y: center.y + radius * sin(angle))
    }

    private func meterAngle(_ fraction: Double) -> Double {
        -.pi / 2 + 2 * .pi * fraction
    }

    func disk(at point: CGPoint, radius: Double) -> Path {
        Path(ellipseIn: CGRect(x: point.x - radius, y: point.y - radius,
                               width: radius * 2, height: radius * 2))
    }

    func path(_ points: [(Double, Double)], closed: Bool = false) -> Path {
        var result = Path()
        guard let first = points.first else { return result }
        result.move(to: CGPoint(x: first.0, y: first.1))
        for (x, y) in points.dropFirst() { result.addLine(to: CGPoint(x: x, y: y)) }
        if closed { result.closeSubpath() }
        return result
    }

    func glow(in context: inout GraphicsContext, at point: CGPoint, radius: Double, color: Color) {
        context.fill(disk(at: point, radius: radius),
                     with: .radialGradient(Gradient(colors: [color, color.opacity(0)]),
                                           center: point, startRadius: 0, endRadius: radius))
    }

    func shell(in context: inout GraphicsContext, colors: [Int], rim: Int, radius: Double = 40) {
        let disc = disk(at: center, radius: radius)
        glow(in: &context, at: center, radius: radius + 12, color: color(rim).opacity(0.42))
        context.fill(disc, with: .radialGradient(Gradient(colors: colors.map(color)),
                                               center: center, startRadius: 13, endRadius: radius))
        context.stroke(disc, with: .color(color(rim).opacity(0.68)), lineWidth: 0.7)
    }

    func drawMeter(in context: inout GraphicsContext, remaining: Double?) {
        let meterRadius = 33.5
        context.stroke(disk(at: center, radius: meterRadius), with: .color(.white.opacity(0.14)), lineWidth: WEEKLY_TRACK_WIDTH)
        guard let remaining, remaining > 0 else { return }
        let end = meterAngle(remaining / 100)
        let colors: [Color] = remaining <= 25 ? [.orange, .pink, .red, .orange] : palette
        var arc = Path()
        arc.addArc(center: center, radius: meterRadius, startAngle: .degrees(-90), endAngle: .radians(end), clockwise: false)
        context.stroke(arc, with: .conicGradient(Gradient(colors: colors), center: center, angle: .degrees(-90)),
                       style: StrokeStyle(lineWidth: WEEKLY_RING_WIDTH, lineCap: .round))
        let tip = point(radius: meterRadius, angle: end)
        glow(in: &context, at: tip, radius: 6, color: .white.opacity(0.7))
    }
}
