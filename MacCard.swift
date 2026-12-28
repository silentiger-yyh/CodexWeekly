import AppKit
import SwiftUI

// The popover and desktop card share the same layout, measurements and actions.
// They receive the widget's weekly reading, never a second polling task.
struct QuotaPanel: View {
    static let width: CGFloat = 280
    let quota: WeeklyQuota?
    let loading: Bool
    let error: String?
    let showsOrb: Bool
    let refresh: () -> Void
    let switchOrb: (Bool) -> Void

    var body: some View {
        VStack(spacing: 0) {
            if let quota {
                VStack(spacing: 10) {
                    if let error {
                        Label("显示上次结果。\(error)", systemImage: "exclamationmark.circle")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    QuotaCard(window: quota)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            } else {
                emptyState
            }

            Divider()

            HStack {
                Button(action: refresh) {
                    Label("刷新", systemImage: "arrow.clockwise")
                }
                .help(refreshHelp)
                .keyboardShortcut("r", modifiers: .command)
                .disabled(loading)
                Spacer()
                Button("退出") { NSApp.terminate(nil) }
                    .keyboardShortcut("q", modifiers: .command)
            }
            .buttonStyle(.borderless)
            .overlay {
                Toggle("悬浮球", isOn: Binding(get: { showsOrb }, set: switchOrb))
                    .toggleStyle(.switch)
                    .fixedSize()
            }
            .controlSize(.small)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
        }
        .frame(width: Self.width)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var refreshHelp: String {
        if let updated = quota?.observed { return "上次更新于 \(updateFormat.string(from: updated))" }
        return "每 30 秒自动刷新"
    }

    private var emptyState: some View {
        HStack(alignment: .top, spacing: 9) {
            if loading && error == nil {
                ProgressView().controlSize(.small)
                Text("正在读取额度…")
            } else {
                Image(systemName: "info.circle").accessibilityHidden(true)
                Text(error ?? "等待新周期额度")
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .font(.system(size: 13))
        .foregroundStyle(.secondary)
        .padding(14)
    }
}

// Use the property wrapper when building with Command Line Tools, which omit SwiftUIMacros.
typealias ViewState<Value> = SwiftUI.State<Value>

struct WeeklyPaceMarker: View {
    let diameter: CGFloat
    let hitSize: CGSize
    @Binding var hovering: Bool

    var body: some View {
        let edgeScale = min(1, diameter / 9)
        Circle()
            .fill(Color(red: 1, green: 0.67, blue: 0.08))
            .overlay { Circle().strokeBorder(.white, lineWidth: 1.5 * edgeScale) }
            .overlay { Circle().stroke(.black.opacity(0.55), lineWidth: edgeScale) }
            .frame(width: diameter, height: diameter)
            .shadow(color: .black.opacity(0.28), radius: 1.5 * edgeScale, y: edgeScale)
            .scaleEffect(hovering ? 1.15 : 1)
            .frame(width: hitSize.width, height: hitSize.height)
            .contentShape(Rectangle())
            .onHover { hovering = $0 }
            .onDisappear { hovering = false }
    }
}

struct QuotaCard: View {
    let window: WeeklyQuota
    @ViewState private var hoveringPace = false

    var body: some View {
        // The marker moves <0.013 pt per 30-second reading. Hover also
        // recomputes it immediately. Only the countdown needs a 1 Hz clock.
        let now = Date()
        let pace = window.reset > now ? window.target(now) / 100 : nil
        let paceText = pace.map { $0.formatted(.percent.precision(.fractionLength(1))) }
        let showPace = hoveringPace && pace != nil

        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                VStack(alignment: .leading, spacing: 2) {
                    if showPace, let paceText {
                        Text("按 7 天均匀消耗，应剩 \(Text(paceText).bold())")
                            .font(.system(size: 11))
                            .lineLimit(1)
                            .minimumScaleFactor(0.9)
                    } else {
                        Text(verbatim: "codex 7天额度").font(.system(size: 13, weight: .semibold))
                            .accessibilityAddTraits(.isHeader)
                    }
                }
                Spacer(minLength: 0)
                Text(showPace ? "实际" : "剩余")
                    .font(.system(size: 11)).foregroundStyle(.secondary).accessibilityHidden(true)
                Text(WeeklyQuota.percent(window.left))
                    .font(.system(size: 21, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .fixedSize()
                    .accessibilityLabel("剩余 \(WeeklyQuota.percent(window.left))")
            }

            GeometryReader { track in
                Capsule().fill(.primary.opacity(0.09))
                    .overlay(alignment: .leading) {
                        Capsule().fill(barColor)
                            .frame(width: track.size.width * CGFloat(window.left) / 100)
                    }
                    .frame(height: 5)
                    .position(x: track.size.width / 2, y: track.size.height / 2)
                    .accessibilityHidden(true)

                if let pace, let paceText {
                    WeeklyPaceMarker(diameter: 11, hitSize: CGSize(width: 28, height: 20), hovering: $hoveringPace)
                        .accessibilityElement()
                        .accessibilityLabel("按 7 天均匀消耗，此刻应剩 \(paceText)")
                        .position(x: track.size.width * pace, y: track.size.height / 2)
                }
            }
            .frame(height: 20)
            .padding(.vertical, -7)

            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text("下次重置")
                Text(resetFormat.string(from: window.reset))
                Spacer(minLength: 4)
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let countdown = Self.countdown(window.reset.timeIntervalSince(context.date))
                    Text(countdown).fontWeight(.medium).foregroundStyle(.primary)
                        .accessibilityLabel("倒计时 \(countdown)")
                }
            }
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
            .monospacedDigit()
        }
    }

    private var barColor: Color {
        if window.left <= 10 { return .red }
        if window.left <= 25 { return .orange }
        return .teal
    }

    static func countdown(_ duration: TimeInterval) -> String {
        guard duration > 0 else { return "等待更新" }
        let seconds = Int(duration.rounded(.up))
        let days = seconds / 86_400
        let clock = String(format: "%02d:%02d:%02d", seconds / 3_600 % 24, seconds / 60 % 60, seconds % 60)
        return days == 0 ? clock : "\(days)天 \(clock)"
    }
}

let resetFormat = dateFormatter("M月d日 HH:mm:ss")
private let updateFormat = dateFormatter("HH:mm:ss")

private func dateFormatter(_ format: String) -> DateFormatter {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "zh_CN")
    formatter.timeZone = .autoupdatingCurrent
    formatter.dateFormat = format
    return formatter
}

@MainActor
final class CardHost: NSHostingController<QuotaPanel> {
    // While the normal card is shown, changing digits or disabling a
    // button cannot affect its fixed width or the number of lines.
    func update(_ panel: QuotaPanel) -> NSSize {
        let sameLayout = rootView.quota != nil && panel.quota != nil && rootView.error == panel.error
        rootView = panel
        return sameLayout ? view.frame.size : fit()
    }

    // Measure before AppKit chooses the popover anchor or the desktop frame.
    func fit() -> NSSize {
        let proposal = NSSize(width: QuotaPanel.width, height: .greatestFiniteMagnitude)
        let size = sizeThatFits(in: proposal)
        view.setFrameSize(size)
        return size
    }
}

@MainActor
final class DesktopCard: NSVisualEffectView {
    let host: CardHost

    init(content: QuotaPanel) {
        host = CardHost(rootView: content)
        super.init(frame: .zero)
        material = .popover
        blendingMode = .behindWindow
        state = .active
        wantsLayer = true
        layer?.cornerRadius = 16
        layer?.cornerCurve = .continuous
        layer?.masksToBounds = true
        layer?.borderWidth = 0.5
        layer?.borderColor = NSColor.white.withAlphaComponent(0.2).cgColor
        host.sizingOptions = []
        addSubview(host.view)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    // Leave the footer to SwiftUI. The content above it remains draggable,
    // with hover tracking still handled by the marker itself.
    override func hitTest(_ point: NSPoint) -> NSView? {
        if let type = NSApp.currentEvent?.type {
            if type == .rightMouseDown || (type == .leftMouseDown && point.y > 34) { return nil }
        }
        return super.hitTest(point)
    }
}
