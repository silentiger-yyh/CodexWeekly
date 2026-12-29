import SwiftUI

@MainActor
struct PanelSizeControl: View {
    let owner: MacWidget
    @ViewState var percent: Int
    @ViewState private var hot = false
    @ViewState private var dragging = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 11) {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 14)).frame(width: 22).foregroundStyle(PanelInk.secondary)
                Text("悬浮球大小")
                Spacer()
                Button {
                    resize(OrbSize.standard.percent)
                } label: {
                    Text(hot && percent != 100 ? "重置" : "\(percent)%")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(PanelInk.accent)
                        .frame(width: 56, height: 25)
                }
                .buttonStyle(PanelButtonStyle(resting: .white.opacity(0.055)))
                .onHover { hot = $0 }
                .accessibilityLabel("恢复到 100%")
                .help("点击恢复到 100%")
            }.frame(height: 32)
            Slider(
                value: Binding(get: { Double(percent) }, set: { resize(Int($0.rounded())) }),
                in: Double(OrbSize.range.lowerBound)...Double(OrbSize.range.upperBound),
                onEditingChanged: { editing in
                    dragging = editing
                    if !editing { owner.finishOrbResize() }
                }
            )
            .tint(PanelInk.accent)
            .accessibilityLabel("悬浮球大小")
            .accessibilityValue("\(percent)%")
            .frame(height: 28)
        }.padding(.horizontal, 11)
    }

    private func resize(_ value: Int) {
        let size = OrbSize(value)
        percent = size.percent
        owner.previewOrbSize(size)
        if !dragging { owner.finishOrbResize() }
    }
}
