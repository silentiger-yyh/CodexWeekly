import SwiftUI

// Keep the menu palette independent of the selected orb and the desktop card.
enum PanelInk {
    static let text = Color(nsColor: rgb(0xF3F3FA))
    static let secondary = Color(nsColor: rgb(0xB1B2C4))
    static let accent = Color(nsColor: rgb(0xB6B8FF))
    static let line = Color.white.opacity(0.10)
    static let hover = Color.white.opacity(0.075)
    static let track = Color(nsColor: rgb(0x484957))
    static let base = LinearGradient(
        colors: [Color(nsColor: rgb(0x313140)), Color(nsColor: rgb(0x23232E)), Color(nsColor: rgb(0x191A22))],
        startPoint: .topLeading, endPoint: .bottomTrailing)
}

struct PanelButtonStyle: ButtonStyle {
    var resting: Color = .clear
    var hover: Color = PanelInk.hover
    @ViewState private var hot = false
    @Environment(\.isFocused) private var focused

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(configuration.isPressed ? .white.opacity(0.14) : (hot || focused ? hover : resting))
            )
            .opacity(configuration.isPressed ? 0.78 : 1)
            .onHover { hot = $0 }
    }
}

@MainActor
struct PanelMenuView: View {
    @ObservedObject var model: PanelMenuModel
    private var owner: MacWidget { model.owner }
    private var separator: some View {
        Rectangle().fill(PanelInk.line).frame(height: 1).padding(.horizontal, 11)
    }

    var body: some View {
        if #available(macOS 14.0, *) {
            content.focusEffectDisabled()
        } else {
            content
        }
    }

    private var content: some View {
        let border = RoundedRectangle(cornerRadius: 19, style: .continuous)
        return Group {
            if model.inGallery {
                ThemeGallery(model: model)
            } else {
                controls
            }
        }
        .font(.system(size: 13))
        .foregroundStyle(PanelInk.text)
        .frame(width: MenuPanel.size.width, height: MenuPanel.size.height)
        .background(PanelInk.base)
        .clipShape(border)
        .overlay {
            border.strokeBorder(
                LinearGradient(
                    colors: [.white.opacity(0.24), .white.opacity(0.10)],
                    startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1
            )
            .allowsHitTesting(false)
        }
        .environment(\.colorScheme, .dark)
    }

    private var controls: some View {
        VStack(spacing: 0) {
            header.frame(height: 58)
            styles.frame(height: 38).padding(.horizontal, 6)
            themeButton.padding(.top, 8)
            PanelSizeControl(owner: owner, percent: owner.orbSize.percent)
            separator.padding(.vertical, 6)
            setting(.motion, "动态效果", "waveform.path", owner.animate)
            setting(.docking, "贴边自动隐藏", "rectangle.lefthalf.inset.filled", owner.autoHide)
            setting(.pin, "保持置顶", "pin", owner.pinned)
            setting(.login, "开机自启", "power", model.login == .enabled)
                .help("登录 Mac 后自动启动 CodexWeekly")
            separator.padding(.top, 6)
            footer.frame(height: 50)
        }
        .padding(.horizontal, 10)
    }

    private var header: some View {
        let left = owner.quota?.left
        let tint = (left ?? 100) <= 25 ? Color(nsColor: rgb(0xFFCA87)) : PanelInk.accent
        return HStack(spacing: 9) {
            Text(verbatim: "Codex").font(.system(size: 21, weight: .semibold))
            Text("周额度").foregroundStyle(PanelInk.secondary)
            Spacer(minLength: 4)
            HStack(spacing: 6) {
                Text("剩余").font(.system(size: 11, weight: .medium))
                Text(left.map(WeeklyQuota.percent) ?? "—")
                    .font(.system(size: 15, weight: .semibold, design: .rounded)).monospacedDigit()
            }
            .fixedSize()
            .foregroundStyle(tint)
            .padding(.horizontal, 11).frame(height: 28)
            .background(tint.opacity(0.12), in: Capsule())
            .help(owner.tip)
            Button {
                model.perform(.refresh)
            } label: {
                Group {
                    if owner.syncing {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName: "arrow.clockwise").font(.system(size: 14, weight: .medium))
                    }
                }.frame(width: 32, height: 32)
            }
            .buttonStyle(PanelButtonStyle(resting: .white.opacity(0.05)))
            .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(PanelInk.line).allowsHitTesting(false) }
            .disabled(owner.syncing)
            .accessibilityLabel("立即同步")
            .help("立即同步")
        }
        .padding(.leading, 11).padding(.trailing, 7)
    }

    private var styles: some View {
        HStack(spacing: 3) {
            Label("面板菜单", systemImage: "square.grid.2x2.fill")
                .foregroundStyle(PanelInk.accent)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(PanelInk.accent.opacity(0.18), in: RoundedRectangle(cornerRadius: 9))
                .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(PanelInk.accent.opacity(0.25)) }
                .accessibilityAddTraits(.isSelected)
            Button {
                model.controller.useSystemMenu()
            } label: {
                Label("系统菜单", systemImage: "list.bullet")
                    .foregroundStyle(PanelInk.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .buttonStyle(PanelButtonStyle())
            .help("切换到 macOS 原生右键菜单")
        }
        .font(.system(size: 12, weight: .medium))
        .padding(3)
        .background(.black.opacity(0.30), in: RoundedRectangle(cornerRadius: 12))
        .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(PanelInk.line).allowsHitTesting(false) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("右键菜单样式")
    }

    private var themeButton: some View {
        Button {
            model.openGallery()
        } label: {
            HStack(spacing: 11) {
                ThemeIcon(theme: owner.theme, side: 36).frame(width: 22)
                Text("悬浮球主题")
                Spacer()
                Text(owner.theme.title).font(.system(size: 12)).foregroundStyle(PanelInk.secondary)
                Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(PanelInk.secondary)
            }
            .padding(.horizontal, 11).frame(height: 42)
        }
        .buttonStyle(PanelButtonStyle())
    }

    private func setting(_ command: WidgetCommand, _ label: String, _ icon: String, _ enabled: Bool) -> some View {
        Button {
            model.perform(command)
        } label: {
            HStack(spacing: 11) {
                Image(systemName: icon).font(.system(size: 15)).frame(width: 22)
                    .foregroundStyle(PanelInk.secondary)
                Text(label)
                Spacer()
                if command == .login && model.login == .approval {
                    Text("等待系统批准").font(.system(size: 11)).foregroundStyle(PanelInk.secondary)
                }
                PanelSwitch(enabled: enabled)
            }
            .padding(.horizontal, 11).frame(height: 39)
        }
        .buttonStyle(PanelButtonStyle())
        .accessibilityValue(enabled ? "已打开" : "已关闭")
    }

    private var footer: some View {
        let hidden = owner.hidden || owner.tucked
        return HStack {
            Button {
                model.perform(.visibility)
            } label: {
                HStack(spacing: 11) {
                    Image(systemName: hidden ? "macwindow" : "menubar.rectangle")
                        .font(.system(size: 15)).frame(width: 22)
                    Text(hidden ? "显示到桌面" : "隐藏到菜单栏")
                }.padding(.horizontal, 11).frame(height: 34)
            }.buttonStyle(PanelButtonStyle())
            Spacer()
            Button {
                model.perform(.quit)
            } label: {
                Label("退出", systemImage: "rectangle.portrait.and.arrow.right")
                    .padding(.horizontal, 11).frame(height: 34)
            }.buttonStyle(PanelButtonStyle(hover: .red.opacity(0.16)))
        }.foregroundStyle(PanelInk.secondary)
    }
}

private struct PanelSwitch: View {
    let enabled: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Capsule().fill(enabled ? PanelInk.accent : PanelInk.track)
            .frame(width: 34, height: 19)
            .overlay(alignment: enabled ? .trailing : .leading) {
                Circle().fill(enabled ? Color(nsColor: rgb(0x282744)) : PanelInk.text)
                    .frame(width: 13, height: 13).padding(.horizontal, 3)
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: enabled)
    }
}
