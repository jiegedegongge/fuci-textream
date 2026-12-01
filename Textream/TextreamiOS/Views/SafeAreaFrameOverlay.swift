import SwiftUI

/// 录制界面的成片安全区参考框：按当前设备方向自动切换比例——
/// 竖屏 9:16、横屏 16:9。双线回字：外框贴近成片边缘，内框为核心安全区。
struct SafeAreaFrameOverlay: View {
    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let isLandscape = size.width > size.height
            let ratio = isLandscape
                ? CGSize(width: 16, height: 9)
                : CGSize(width: 9, height: 16)
            let outer = Self.fittingRect(canvas: size, ratio: ratio)
            let inset: CGFloat = 22
            let inner = CGRect(
                x: outer.minX + inset,
                y: outer.minY + inset,
                width: max(0, outer.width - inset * 2),
                height: max(0, outer.height - inset * 2)
            )

            ZStack {
                Rectangle()
                    .strokeBorder(.white.opacity(0.75), lineWidth: 1.5)
                    .frame(width: outer.width, height: outer.height)
                    .position(x: outer.midX, y: outer.midY)

                Rectangle()
                    .strokeBorder(.white.opacity(0.35), lineWidth: 1)
                    .frame(width: inner.width, height: inner.height)
                    .position(x: inner.midX, y: inner.midY)
            }
            .ignoresSafeArea()
        }
    }

    /// 按目标比例在画布内居中、最大化适配的矩形。
    private static func fittingRect(canvas: CGSize, ratio: CGSize) -> CGRect {
        let canvasRatio = canvas.width / canvas.height
        let targetRatio = ratio.width / ratio.height
        var width: CGFloat
        var height: CGFloat
        if targetRatio > canvasRatio {
            width = canvas.width
            height = width / targetRatio
        } else {
            height = canvas.height
            width = height * targetRatio
        }
        return CGRect(
            x: (canvas.width - width) / 2,
            y: (canvas.height - height) / 2,
            width: width,
            height: height
        )
    }
}
