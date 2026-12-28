import Foundation

// Artwork stays in the original coordinate system. The panel and compositor
// share the same rounded point size so the transparent margins stay symmetric.
struct OrbSize: Equatable {
    static let range = 50...200
    static let standard = OrbSize(100)
    let percent: Int

    init(_ percent: Int) {
        self.percent = min(Self.range.upperBound, max(Self.range.lowerBound, percent))
    }

    var canvas: CGSize {
        let side = (Layout.ball.size.width * CGFloat(percent) / 100).rounded()
        return CGSize(width: side, height: side)
    }

    var factor: CGFloat { canvas.width / Layout.ball.size.width }

    func frame(around center: CGPoint, in area: CGRect, edge: Edge) -> CGRect {
        let size = canvas
        let proposed = CGRect(
            x: center.x - size.width / 2, y: center.y - size.height / 2, width: size.width, height: size.height)
        return edge.place(proposed, in: area)
    }
}
