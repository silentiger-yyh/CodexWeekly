import AppKit

// The only catalog used by the menu, preferences, previews and tests.
// Keep IDs stable when renaming or reordering entries. Factories are lazy.
struct OrbTheme: Equatable {
    struct Section {
        let title: String
        let themes: [OrbTheme]
    }

    static let sections = ThemeCatalog.sections
    static let fallback = ThemeCatalog.fallback
    static let allCases = sections.flatMap(\.themes)

    let rawValue: String
    let title: String
    let rounded: Bool
    let make: @MainActor () -> any OrbFace

    init(
        _ id: String, _ title: String, rounded: Bool = false,
        make: @escaping @MainActor () -> any OrbFace
    ) {
        rawValue = id
        self.title = title
        self.rounded = rounded
        self.make = make
    }

    init(_ id: String, _ title: String, _ artwork: any OrbArtwork, rounded: Bool = false) {
        self.init(id, title, rounded: rounded, make: { OrbScene(artwork) })
    }

    init?(rawValue: String) {
        guard let theme = Self.allCases.first(where: { $0.rawValue == rawValue.lowercased() }) else { return nil }
        self = theme
    }

    init(saved: String?) { self = saved.flatMap(Self.init(rawValue:)) ?? .fallback }
    static func == (lhs: Self, rhs: Self) -> Bool { lhs.rawValue == rhs.rawValue }
}
