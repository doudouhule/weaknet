import AppIntents
import Foundation

/// 给「快捷指令 / 辅助触控轻点一下」用的开关：不打开 App 就能一键断网 / 恢复。
/// 用法：快捷指令 App → 新建快捷指令 → 添加操作 → 搜索「切换断网」→
///       设置 → 辅助功能 → 触控 → 辅助触控 → 打开 → 自定操作 → 「轻点一下」→ 选这个快捷指令。
struct ToggleWeakNetIntent: AppIntent {

    static let title: LocalizedStringResource = "切换断网"
    static let description = IntentDescription("开启或关闭弱网：开启后本机所有流量被丢弃，等效断网。")
    static let openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let controller = TunnelController.shared
        let target = !controller.isOn

        // 关键：必须等隧道真的起来 / 真的停掉再返回。
        // 以前是「发起就返回」，快捷指令进程被系统挂起后隧道常常没启动成功。
        let ok = await controller.setOnAndWait(target)

        if ok {
            if target { return .result(dialog: "已断网") }
            return .result(dialog: "已恢复网络")
        }
        return .result(dialog: "切换失败，请回到「弱网」App 里再点一次")
    }
}
