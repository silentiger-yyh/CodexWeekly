import AppKit

enum Layout: String, CaseIterable {
    case ball, card

    init(saved: String?) {
        // Migrate the old one-line window to the full quota card.
        self = saved == "compact" ? .card : saved.flatMap(Self.init(rawValue:)) ?? .ball
    }
    var size: CGSize {
        switch self {
        case .ball: return CGSize(width: 112, height: 112)
        case .card: return CGSize(width: QuotaPanel.width, height: 109)
        }
    }
    var next: Layout { self == .ball ? .card : .ball }
}
