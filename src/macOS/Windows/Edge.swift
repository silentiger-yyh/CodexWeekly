import AppKit

enum Edge: String {
    case free, left, right, top, bottom
    var vertical: Bool { self == .left || self == .right }
    static func nearest(_ box: CGRect, _ area: CGRect) -> Edge {
        guard box.intersects(area) else { return .free }
        // Dragging by the center can leave half the window beyond the edge.
        // Negative gaps mean the window has already reached that edge.
        let gaps: [(Edge, CGFloat)] = [
            (.left, box.minX - area.minX), (.right, area.maxX - box.maxX),
            (.bottom, box.minY - area.minY), (.top, area.maxY - box.maxY),
        ]
        guard let (edge, gap) = gaps.min(by: { $0.1 < $1.1 }), gap <= 16 else { return .free }
        return edge
    }
    static func dock(_ box: CGRect, in area: CGRect, enabled: Bool, keeping saved: Edge = .free) -> (
        edge: Edge, frame: CGRect
    ) {
        // Earlier builds sometimes saved a flush position as free. Recheck it
        // on launch, but preserve an explicit side when restoring a corner.
        let edge: Edge
        if !enabled { edge = .free } else if saved != .free { edge = saved } else { edge = nearest(box, area) }
        return (edge, edge.place(box, in: area))
    }
    func place(_ frame: CGRect, in a: CGRect) -> CGRect {
        var r = frame
        r.origin.x = max(a.minX, min(r.minX, a.maxX - r.width))
        r.origin.y = max(a.minY, min(r.minY, a.maxY - r.height))
        switch self {
        case .left: r.origin.x = a.minX
        case .right: r.origin.x = a.maxX - r.width
        case .top: r.origin.y = a.maxY - r.height
        case .bottom: r.origin.y = a.minY
        case .free: break
        }
        return r
    }
    func handle(_ full: CGRect, in area: CGRect) -> CGRect {
        let size = vertical ? CGSize(width: 10, height: 58) : CGSize(width: 58, height: 10)
        return place(
            CGRect(
                x: floor(full.midX - size.width / 2), y: floor(full.midY - size.height / 2),
                width: size.width, height: size.height), in: area)
    }
    func slideOffset(for size: CGSize) -> CGPoint {
        switch self {
        case .left: return CGPoint(x: -size.width, y: 0)
        case .right: return CGPoint(x: size.width, y: 0)
        case .top: return CGPoint(x: 0, y: size.height)
        case .bottom: return CGPoint(x: 0, y: -size.height)
        case .free: return .zero
        }
    }
}
