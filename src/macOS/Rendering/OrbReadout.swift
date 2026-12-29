import AppKit
import CoreText
import QuartzCore

// One cached text layer, independent of the animation. Center actual ink, so
// e.g. 1%, 41% and 100% balance around the same point despite their bearings.
final class OrbReadout: CATextLayer {
    override func draw(in context: CGContext) {
        guard let value = string as? String else { return }
        let diameter: CGFloat = 82
        let hasUnit = value.hasSuffix("%")
        let digits = hasUnit ? String(value.dropLast()) : value
        func line(_ text: String, size: CGFloat, kern: CGFloat) -> CTLine {
            CTLineCreateWithAttributedString(
                NSAttributedString(
                    string: text,
                    attributes: [
                        .font: NSFont.systemFont(ofSize: size * diameter, weight: .semibold),
                        .foregroundColor: NSColor.white, .kern: kern * diameter,
                    ]))
        }
        let number = line(digits, size: 0.292, kern: -0.010)
        let unit = line(hasUnit ? "%" : "", size: 0.142, kern: -0.002)
        let ink = CTLineGetBoundsWithOptions(number, .useGlyphPathBounds)
        let suffix = hasUnit ? CTLineGetBoundsWithOptions(unit, .useGlyphPathBounds) : .zero
        let width = ink.width + suffix.width + (hasUnit ? diameter * 0.035 : 0)
        let scale = min(1, 50 / max(1, width))
        context.saveGState()
        defer { context.restoreGState() }
        context.translateBy(x: bounds.midX, y: bounds.midY)
        context.scaleBy(x: scale, y: scale)
        context.textMatrix = .identity
        context.setShouldSmoothFonts(false)
        let base = -ink.height / 2
        for pass in 0..<2 {
            context.setShadow(
                offset: CGSize(width: 0, height: -diameter * (pass == 0 ? 0.008 : 0.005)),
                blur: diameter * (pass == 0 ? 0.032 : 0.009),
                color: pass == 0 ? rgb(0x020510, 0.92).cgColor : rgb(0x040508, 0.55).cgColor)
            context.textPosition = CGPoint(x: -width / 2 - ink.minX, y: base - ink.minY)
            CTLineDraw(number, context)
            if hasUnit {
                context.textPosition = CGPoint(x: width / 2 - suffix.maxX, y: base + diameter * 0.003 - suffix.minY)
                CTLineDraw(unit, context)
            }
        }
    }
}
