import AppKit

// The only catalog used by the menu, preferences, previews and tests.
// Keep IDs stable when renaming or reordering entries. Factories are lazy.
struct OrbTheme: Equatable {
    static let neon = OrbTheme("neon", "霓虹水球", make: { NeonFace() })
    struct Section {
        let title: String
        let themes: [OrbTheme]
    }

    static let sections = [
        Section(title: "星海流光", themes: [
            neon,
            OrbTheme("aurora", "极光星轨", Aurora(), rounded: true),
            OrbTheme("solar", "日冕流金", Solar()),
            OrbTheme("saturn", "星环漫游", Saturn()),
            OrbTheme("warp", "星际跃迁", Warp())
        ]),
        Section(title: "山川暮色", themes: [
            OrbTheme("sakura", "绯樱月影", Sakura(), rounded: true),
            OrbTheme("alpine", "极夜雪峰", Alpine()),
            OrbTheme("dunes", "漫游沙海", Dunes()),
            OrbTheme("lantern", "长夜灯火", Lantern()),
            OrbTheme("sunset", "像素暮光", Sunset())
        ]),
        Section(title: "自然律动", themes: [
            OrbTheme("rain", "雨落青池", Rain()),
            OrbTheme("koi", "锦鲤游光", Koi()),
            OrbTheme("butterfly", "幽蓝蝶梦", Butterfly()),
            OrbTheme("frost", "霜晶呼吸", Frost()),
            OrbTheme("ember", "炉火余烬", Ember())
        ]),
        Section(title: "频率脉冲", themes: [
            OrbTheme("sonar", "深海声呐", Sonar()),
            OrbTheme("vinyl", "黑胶唱片", Vinyl()),
            OrbTheme("pulse", "脉冲音浪", Pulse()),
            OrbTheme("matrix", "数字雨幕", Matrix()),
            OrbTheme("storm", "紫电风暴", Storm())
        ])
    ]
    static let allCases = sections.flatMap(\.themes)

    let rawValue: String
    let title: String
    let rounded: Bool
    let make: @MainActor () -> any OrbFace

    private init(_ id: String, _ title: String, rounded: Bool = false,
                 make: @escaping @MainActor () -> any OrbFace) {
        rawValue = id
        self.title = title
        self.rounded = rounded
        self.make = make
    }

    private init(_ id: String, _ title: String, _ artwork: any OrbArtwork, rounded: Bool = false) {
        self.init(id, title, rounded: rounded, make: { OrbScene(artwork) })
    }

    init?(rawValue: String) {
        guard let theme = Self.allCases.first(where: { $0.rawValue == rawValue.lowercased() }) else { return nil }
        self = theme
    }

    init(saved: String?) { self = saved.flatMap(Self.init(rawValue:)) ?? .neon }
    static func == (lhs: Self, rhs: Self) -> Bool { lhs.rawValue == rhs.rawValue }
}
