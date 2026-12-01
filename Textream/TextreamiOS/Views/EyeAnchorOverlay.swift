import SwiftUI

/// 会话画面上的视线参考锚点：一条水平参考线 + 可拖动圆心 + 中文标签。
/// 拖动改位置；点按圆心弹出小工具条，切换对照目标（看镜头/看眉心）、
/// 调节透明度或隐藏锚点。
struct EyeAnchorOverlay: View {
    /// 单位化位置（0...1），相对会话画面。
    @Binding var position: CGPoint
    @Binding var opacity: Double
    @Binding var label: EyeAnchorLabel
    /// 关闭锚点（回写持久化开关）。
    var onDisable: () -> Void

    @State private var showingPanel = false

    /// 锚点主色：浅绿色，避免与白色文稿文字混在一起。
    private var anchorGreen: Color { Color(red: 0.45, green: 0.92, blue: 0.6) }

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let center = CGPoint(x: position.x * size.width, y: position.y * size.height)

            ZStack {
                // 贯穿屏幕的水平参考线
                Rectangle()
                    .fill(anchorGreen.opacity(opacity * 0.5))
                    .frame(height: 1)
                    .frame(maxWidth: .infinity)
                    .position(x: size.width / 2, y: center.y)

                // 圆心锚点
                anchorNode
                    .position(center)
                    .gesture(dragGesture(in: size))
                    .onTapGesture { withAnimation(.snappy) { showingPanel.toggle() } }

                // 中文标签（颜色再淡一档，避免抢视线）
                Text(label.title)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.white.opacity(max(opacity * 0.65, 0.3)))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3)
                    .background(.black.opacity(0.35), in: Capsule())
                    .position(x: center.x, y: center.y + 36)

                if showingPanel {
                    panel(in: size, center: center)
                }
            }
            .ignoresSafeArea()
        }
    }

    private var anchorNode: some View {
        ZStack {
            Circle()
                .stroke(anchorGreen.opacity(opacity), lineWidth: 2)
                .frame(width: 46, height: 46)
            Circle()
                .stroke(anchorGreen.opacity(opacity * 0.6), lineWidth: 1)
                .frame(width: 26, height: 26)
            Circle()
                .fill(.red.opacity(max(opacity, 0.6)))
                .frame(width: 6, height: 6)
        }
        .frame(width: 46, height: 46)
        .contentShape(Rectangle())
    }

    private func dragGesture(in size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                position.x = min(0.94, max(0.06, value.location.x / size.width))
                position.y = min(0.92, max(0.08, value.location.y / size.height))
            }
    }

    private func panel(in size: CGSize, center: CGPoint) -> some View {
        let above = center.y > size.height * 0.55
        return VStack(spacing: 10) {
            Picker("对照目标", selection: $label) {
                ForEach(EyeAnchorLabel.allCases) { item in
                    Text(item.title).tag(item)
                }
            }
            .pickerStyle(.segmented)

            HStack(spacing: 10) {
                Image(systemName: "circle.lefthalf.filled")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Slider(value: $opacity, in: 0.25...1)
                    .tint(.white)
            }

            HStack(spacing: 8) {
                Text(label.hint)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    onDisable()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                .accessibilityLabel("隐藏锚点")
            }
        }
        .padding(12)
        .frame(width: min(300, size.width - 32))
        .background(.black.opacity(0.72), in: RoundedRectangle(cornerRadius: 16))
        .position(
            x: min(max(center.x, 160), size.width - 160),
            y: above ? center.y - 100 : center.y + 118
        )
    }
}
