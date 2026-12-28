import SwiftUI
import QuartzCore

struct Matrix: OrbArtwork {
    var palette: [Color] { [0xf4ff83, 0x98fc38, 0x10cb5a, 0xf4ff83].map(color) }

    func drawShell(in context: inout GraphicsContext) {
        shell(in: &context, colors: [0x040d09, 0x0b2212, 0x061508], rim: 0x47c553, radius: 38)
        for i in 0..<4 {
            var c = context
            c.translateBy(x: 56, y: 56)
            c.rotate(by: .degrees(Double(i) * 90))
            c.stroke(path([(-30, -23), (-30, -30), (-23, -30)]), with: .color(color(0xdbff73)), lineWidth: 1.25)
            for j in 0..<3 {
                let x = Double(j * 4) - 5
                c.stroke(path([(x, -40), (x + 2, -40)]), with: .color(color(0x5bc851)), lineWidth: 1.8)
            }
        }
    }

    @MainActor
    func install(in stage: OrbStage) {
        let area = stage.motion.bounds.insetBy(dx: 19, dy: 19)
        let aperture = CALayer()
        aperture.frame = area
        aperture.cornerRadius = area.width / 2
        aperture.masksToBounds = true
        stage.motion.addSublayer(aperture)
        let glyphs = [0b111101101101111, 0b010110010010111, 0b111001111100111,
                      0b010101000101010, 0b100011110001110, 0b101010111010101]
        for column in 0..<15 {
            let x = 2 + column * 5
            let stream = stage.texture(in: CGRect(x: 0, y: 0, width: 4, height: 180)) { c in
                for j in 0..<30 {
                    let index = j % 10
                    let pattern = glyphs[(column * 7 + index * 13 + column * index) % glyphs.count]
                    let tint = index == 9 ? color(0xedffac) : color(0x6eff3a).opacity(0.1 + 0.08 * Double(index))
                    for bit in 0..<15 where (pattern >> bit) & 1 != 0 {
                        let cell = CGRect(x: bit % 3, y: 6 * j + bit / 3, width: 1, height: 1)
                        c.fill(Path(cell), with: .color(tint))
                    }
                }
            }
            // Three copies of one stream share a texture and tile seamlessly.
            let lane = CALayer()
            lane.frame = CGRect(x: x, y: 0, width: 4, height: 78)
            lane.masksToBounds = true
            aperture.addSublayer(lane)
            lane.addSublayer(stream)
            stream.position = CGPoint(x: 2, y: 54 - (column * 19) % 32)
            if abs(column - 7) <= 4 {
                let mask = CAGradientLayer()
                mask.frame = lane.bounds
                mask.colors = [NSColor.black, .black, .clear, .clear, .black, .black].map { $0.cgColor }
                mask.locations = [0, 0.22, 0.38, 0.62, 0.78, 1]
                lane.mask = mask
            }
            stage.loop(stream, "position.y", values: [60, 0], seconds: 3 + Double(column % 4) * 0.8,
                       phase: Double(column * 19 % 32) / 32)
        }
    }
}
