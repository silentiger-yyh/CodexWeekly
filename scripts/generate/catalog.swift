// Run with the system Swift toolchain at build time. No runtime file lookup.
import Foundation

struct Catalog: Decodable {
    struct Section: Decodable {
        let title: String
        let themes: [Theme]
    }
    struct Theme: Decodable {
        let id: String
        let title: String
        let rounded: Bool?
        let customFace: Bool?
    }
    let defaultID: String
    let sections: [Section]
}

func fail(_ message: String) -> Never {
    fputs("Theme catalog: \(message)\n", stderr)
    exit(1)
}

func generate(_ input: URL) throws -> String {
    let catalog = try JSONDecoder().decode(Catalog.self, from: Data(contentsOf: input))
    var ids = Set<String>(), names = Set<String>()
    var fallback: String?
    var lines = [
        "// Generated from themes/catalog.json. Do not edit.", "enum ThemeCatalog {",
        "    static let sections: [OrbTheme.Section] = [",
    ]
    for (s, section) in catalog.sections.enumerated() {
        guard !section.title.isEmpty, !section.themes.isEmpty else { fail("empty section \(s)") }
        lines.append("        .init(title: \(String(reflecting: section.title)), themes: [")
        for (i, theme) in section.themes.enumerated() {
            let id = theme.id
            guard id.range(of: #"^[A-Z][A-Za-z0-9]*\z"#, options: .regularExpression) != nil,
                ids.insert(id.lowercased()).inserted,
                !theme.title.isEmpty, names.insert(theme.title).inserted
            else {
                fail("invalid or duplicate ID/title for \(id)")
            }
            for ext in ["swift", "cs", "inc"] {
                let path = input.deletingLastPathComponent().appendingPathComponent("\(id)/\(id).\(ext)")
                guard FileManager.default.fileExists(atPath: path.path) else { fail("missing \(path.path)") }
            }
            if id == catalog.defaultID { fallback = "sections[\(s)].themes[\(i)]" }
            let rounded = theme.rounded == true ? ", rounded: true" : ""
            let factory = theme.customFace == true ? "\(rounded), make: { \(id)Face() }" : ", \(id)()\(rounded)"
            lines.append("            OrbTheme(\"\(id.lowercased())\", \(String(reflecting: theme.title))\(factory)),")
        }
        lines.append("        ]),")
    }
    guard let fallback else { fail("unknown defaultID \(catalog.defaultID)") }
    lines += ["    ]", "    static let fallback = \(fallback)", "}", ""]
    return lines.joined(separator: "\n")
}

guard CommandLine.arguments.count == 3 else { fail("expected catalog.json and output path") }
do {
    let text = try generate(URL(fileURLWithPath: CommandLine.arguments[1]))
    try text.write(toFile: CommandLine.arguments[2], atomically: true, encoding: .utf8)
} catch {
    fail(String(describing: error))
}
