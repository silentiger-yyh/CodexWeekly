import AppKit

enum WidgetMenuStyle: String {
    case panel, system
}

// Keep the existing UserDefaults keys and saved IDs across application upgrades.
struct WidgetSettings {
    private let defaults: UserDefaults
    var pinned: Bool
    var autoHide: Bool
    var animate: Bool
    var theme: OrbTheme
    var orbSize: OrbSize
    var mode: Layout
    var edge: Edge

    var origin: CGPoint? { defaults.string(forKey: "origin").map(NSPointFromString) }
    var placement: WidgetPlacement? {
        guard let saved = defaults.dictionary(forKey: "widgetDisplay"),
            let id = saved["id"] as? String,
            let x = saved["x"] as? Double, let y = saved["y"] as? Double
        else { return nil }
        return WidgetPlacement(id: id, center: CGPoint(x: x, y: y))
    }
    var menuStyle: WidgetMenuStyle {
        get { defaults.string(forKey: "menuStyle").flatMap(WidgetMenuStyle.init(rawValue:)) ?? .panel }
        nonmutating set { defaults.set(newValue.rawValue, forKey: "menuStyle") }
    }

    var menuOnly: Bool {
        get { defaults.bool(forKey: "menuOnly") }
        nonmutating set { defaults.set(newValue, forKey: "menuOnly") }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults: ["pin": true, "autoHide": true, "motion": true])
        pinned = defaults.bool(forKey: "pin")
        autoHide = defaults.bool(forKey: "autoHide")
        animate = defaults.bool(forKey: "motion")
        theme = OrbTheme(saved: defaults.string(forKey: "orbTheme"))
        orbSize = (defaults.object(forKey: "orbSizePercent") as? Int).map(OrbSize.init) ?? .standard
        let savedMode = defaults.string(forKey: "mode")
        mode = Layout(saved: savedMode)
        if let savedMode, savedMode != mode.rawValue { defaults.set(mode.rawValue, forKey: "mode") }
        let savedEdge = defaults.string(forKey: "edge") ?? ""
        edge = autoHide ? (Edge(rawValue: savedEdge) ?? .free) : .free
    }

    mutating func restoreDock(_ restored: Edge) {
        if edge != restored { defaults.set(restored.rawValue, forKey: "edge") }
        edge = restored
    }

    // A menu action while the preferred screen is missing must not save a fallback position.
    func savePlacement(_ frame: CGRect, on display: WidgetDisplay) {
        let position = WidgetPlacement(frame: frame, on: display, mode: mode)
        defaults.set(NSStringFromPoint(frame.origin), forKey: "origin")
        defaults.set(
            ["id": position.id, "x": Double(position.center.x), "y": Double(position.center.y)],
            forKey: "widgetDisplay")
    }

    func save(hidden: Bool) {
        defaults.set(mode.rawValue, forKey: "mode")
        menuOnly = hidden
        defaults.set(edge.rawValue, forKey: "edge")
        defaults.set(animate, forKey: "motion")
        defaults.set(theme.rawValue, forKey: "orbTheme")
        defaults.set(orbSize.percent, forKey: "orbSizePercent")
        defaults.set(pinned, forKey: "pin")
        defaults.set(autoHide, forKey: "autoHide")
    }
}
