import SwiftUI

@MainActor
struct ThemeIcon: View {
    let theme: OrbTheme
    let side: CGFloat

    var body: some View {
        if let image = ThemePreview.icon(for: theme) {
            Image(nsImage: image).resizable().interpolation(.high)
                .frame(width: side, height: side).accessibilityHidden(true)
        }
    }
}

@MainActor
private struct LiveThemeIcon: NSViewRepresentable {
    let owner: MacWidget
    let theme: OrbTheme

    func makeNSView(context: Context) -> MenuOrbPreview { MenuOrbPreview(size: OrbSize(50)) }

    func updateNSView(_ view: MenuOrbPreview, context: Context) {
        view.show(theme, owner: owner, animated: true)
    }

    static func dismantleNSView(_ view: MenuOrbPreview, coordinator: ()) { view.clear() }
}

@MainActor
struct ThemeGallery: View {
    static let columns = 5
    @ObservedObject var model: PanelMenuModel

    var body: some View {
        VStack(spacing: 0) {
            header
            Rectangle().fill(PanelInk.line).frame(height: 1).padding(.horizontal, 20)
            ScrollViewReader { scroll in
                ScrollView(.vertical) {
                    VStack(spacing: 5) {
                        ForEach(OrbTheme.sections, id: \.title) { section in
                            VStack(alignment: .leading, spacing: 3) {
                                Text(section.title)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(PanelInk.secondary)
                                    .padding(.leading, 8)
                                    .frame(height: 17)
                                    .accessibilityAddTraits(.isHeader)
                                LazyVGrid(
                                    columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: Self.columns),
                                    spacing: 4
                                ) {
                                    ForEach(section.themes, id: \.rawValue) { theme in
                                        tile(theme).id(theme.rawValue)
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                }
                .onChange(of: model.previewTheme) { theme in
                    if let theme { scroll.scrollTo(theme.rawValue) }
                }
            }
        }
    }

    private var header: some View {
        let theme = model.previewTheme ?? model.owner.theme
        return HStack(spacing: 9) {
            Button {
                model.back()
            } label: {
                Image(systemName: "chevron.left").font(.system(size: 15, weight: .semibold))
                    .frame(width: 32, height: 32)
            }
            .buttonStyle(PanelButtonStyle(resting: .white.opacity(0.05)))
            .accessibilityLabel("返回")
            .help("返回")
            Text("悬浮球主题").font(.system(size: 15, weight: .semibold))
            Spacer()
            Text(theme.title).font(.system(size: 12, weight: .medium)).foregroundStyle(PanelInk.accent)
            Group {
                if !model.desktopPreview, model.previewTheme != nil {
                    LiveThemeIcon(owner: model.owner, theme: theme)
                } else {
                    ThemeIcon(theme: theme, side: 52)
                }
            }.frame(width: 56, height: 56)
        }
        .padding(.leading, 16).padding(.trailing, 11)
        .frame(height: 57)
    }

    private func tile(_ theme: OrbTheme) -> some View {
        let selected = theme == model.owner.theme
        let highlighted = theme == model.previewTheme
        let accent = PanelInk.accent
        return Button {
            model.select(theme)
        } label: {
            VStack(spacing: 0) {
                ThemeIcon(theme: theme, side: 46).frame(height: 42)
                Text(theme.title).font(.system(size: 11, weight: selected ? .medium : .regular))
                    .foregroundStyle(selected ? accent : PanelInk.text)
                    .lineLimit(1).minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity).frame(height: 64)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(selected ? accent.opacity(0.15) : (highlighted ? PanelInk.hover : .clear))
            )
            .overlay {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(selected ? accent.opacity(0.70) : (highlighted ? PanelInk.line : .clear))
            }
            .overlay(alignment: .topTrailing) {
                if selected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 8, weight: .heavy)).foregroundStyle(Color.black.opacity(0.8))
                        .frame(width: 13, height: 13).background(accent, in: Circle()).padding(4)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .onHover { model.hover(theme, entered: $0) }
    }
}
