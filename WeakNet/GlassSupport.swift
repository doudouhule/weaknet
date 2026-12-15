import SwiftUI

/// 液态玻璃（Liquid Glass）适配层。
///
/// iOS 26 起系统提供了 SwiftUI 的 `glassEffect` / `Glass`；在更早的系统上这些 API 不存在，
/// 这里用 `#if compiler(>=6.2)` + `#available(iOS 26.0, *)` 双重判断，老系统自动退回普通卡片样式。
extension View {

    /// 卡片：iOS 26 用液态玻璃，老系统用分组底色。
    @ViewBuilder
    func wnCard(cornerRadius: CGFloat = 24) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular,
                             in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        } else {
            self.background(Color(.secondarySystemGroupedBackground),
                            in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        }
        #else
        self.background(Color(.secondarySystemGroupedBackground),
                        in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        #endif
    }

    /// 主按钮：iOS 26 用带色调的可交互玻璃，老系统用实心色块。
    @ViewBuilder
    func wnPrimary(tint: Color, cornerRadius: CGFloat = 22) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular.tint(tint).interactive(),
                             in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        } else {
            self
                .background(tint, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .foregroundStyle(.white)
        }
        #else
        self
            .background(tint, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .foregroundStyle(.white)
        #endif
    }

    /// 圆形玻璃（状态大图标）。
    @ViewBuilder
    func wnCircle(tint: Color) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular.tint(tint.opacity(0.22)), in: Circle())
        } else {
            self.background(tint.opacity(0.15), in: Circle())
        }
        #else
        self.background(tint.opacity(0.15), in: Circle())
        #endif
    }
}
