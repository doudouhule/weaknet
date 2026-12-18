import SwiftUI

/// 使用教程。
struct TutorialView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    stepsCard
                    hideKeyboardCard
                    shortcutCard
                    faqCard
                    privacyCard
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
            }
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("使用教程")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }

    // MARK: - 基本步骤

    private var stepsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("三步上手")
                .font(.headline)

            step("1", "wifi.slash",
                 "点「立即断网」",
                 "第一次会弹出「是否允许添加 VPN 配置」，点「允许」。之后按钮一直有效。")
            step("2", "hourglass",
                 "就这样断着",
                 "设备的所有网络请求都会被丢掉：App 的加载会一直转圈，最后超时。\n状态栏的 Wi‑Fi / 信号图标不会变，这是正常的 —— 隧道是在系统底层把包丢了。")
            step("3", "wifi",
                 "点「恢复网络」",
                 "网络立刻恢复。也可以在「设置 → VPN」里把「留影工具」关掉，但在 App 里点更快。")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .wnCard()
    }

    private func step(_ index: String, _ icon: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                Circle()
                    .fill(Color.accentColor.opacity(0.16))
                    .frame(width: 34, height: 34)
                Text(index)
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(Color.accentColor)
            }
            VStack(alignment: .leading, spacing: 4) {
                Label(title, systemImage: icon)
                    .font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - 隐藏键盘

    private var hideKeyboardCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("隐藏键盘（公测）", systemImage: "keyboard.badge.ellipsis")
                .font(.headline)

            Text("开启后，点任何输入框都不会再弹出系统键盘 —— 和连了外置键盘一样。")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            numbered("1", "设置 → 通用 → 键盘 → 键盘 → 添加新键盘 → 选「留影工具」（只加一次）。")
            numbered("2", "回到 App 点「隐藏键盘」→ 打开开关：输入法会被直接切到「留影工具」的空白键盘，屏幕底部只剩 1pt 的一条缝 —— 没有键盘、没有薄条、没有地球键、没有候选栏。")
            numbered("3", "要恢复系统键盘：回 App 把开关关掉（会自动切回原来那个输入法）；实在切不回就 设置 → 通用 → 键盘 → 键盘 → 左滑「留影工具」→ 删除。")
            numbered("4", "如果键盘已经不出来了、屏幕下方却还贴着一条「撤销 / 重做 / 粘贴」的横条：设置 → 通用 → 键盘 → 关闭「快捷键」。那条是 iPad 给外接键盘用的快捷键栏，不归输入法管，只能在系统设置里关。")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .wnCard()
    }

    // MARK: - 快捷指令

    private var shortcutCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("在游戏里一键开关（推荐）", systemImage: "hand.tap")
                .font(.headline)

            Text("断网 / 恢复不用切出游戏：把「切换断网」挂到辅助触控的小白点上。")
                .font(.footnote)
                .foregroundStyle(.secondary)

            numbered("1", "打开「快捷指令」App → 右上角 ＋ 新建快捷指令。")
            numbered("2", "「添加操作」→ 搜索「切换断网」→ 选中它 → 点「完成」保存。")
            numbered("3", "设置 → 辅助功能 → 触控 → 辅助触控 → 打开 → 自定操作 → 轻点一下 → 选这个快捷指令。")
            numbered("4", "回到游戏，点一下小白点：会提示「已断网」或「已恢复网络」。")

            Divider()

            Text("也可以把同一个快捷指令挂到「设置 → 辅助功能 → 触控 → 轻点背面 → 轻点两下 / 三下」。")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .wnCard()
    }

    private func numbered(_ index: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(index + ".")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.accentColor)
            Text(text)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - 常见问题

    private var faqCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("常见问题", systemImage: "questionmark.bubble")
                .font(.headline)

            faq("断网了，为什么游戏里有些东西看起来还正常？",
                "有些内容在断网前就已经被客户端缓存（或已渲染在内存里），断网不会让它消失。杀一次 App 重进，或在断网前先清掉它，就按断网状态走了。")

            faq("为什么状态栏的时间 / 信号没变？",
                "「留影工具」是在网络栈层面丢包，不是飞行模式。系统仍然认为自己有网，所以图标不变。")

            faq("开了「留影工具」，别的 VPN / 加速器还能用吗？",
                "不能。iOS 同时只允许一个 VPN 隧道在跑，后开的会把「留影工具」顶掉。")

            faq("支持哪些系统？",
                "iOS 16 及以上（iPhone / iPad）。系统版本 ≥ 26 的设备会自动用上液态玻璃界面。")

            faq("要连网络才能用吗？",
                "不需要。App 本身不联网、没有账号、没有广告，断网功能完全在本机完成。")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .wnCard()
    }

    private func faq(_ q: String, _ a: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(q)
                .font(.footnote.weight(.semibold))
            Text(a)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - 隐私

    private var privacyCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("隐私", systemImage: "lock.shield")
                .font(.headline)
            Text("「留影工具」不收集、不上传任何数据，也不包含任何第三方 SDK。断网 = 本机的 VPN 隧道把流量丢掉，流量不会经过任何服务器。")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .wnCard()
    }
}

#Preview {
    TutorialView()
}
