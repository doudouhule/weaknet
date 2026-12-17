import SwiftUI
import UIKit
import ObjectiveC

/// 「隐藏键盘」用到的系统能力。
///
/// iOS 没有公开 API 让 App 切换系统输入法，这里走的是系统私有方法
/// （`UIKeyboardImpl -sharedInstance` 的 `-setInputMode:`，退一步还有
/// `UIKeyboardInputModeController -setCurrentInputMode:`）：把当前输入法直接切到
/// 「留影工具」的空白键盘（1pt 高、没有按键），就等价于「键盘不弹出来」。
/// 调用不通的时候页面会明说，并给出去设置里删键盘的兜底路径。
enum KeyboardHider {

    static let keyboardBundleID = "com.weaknet.tool.keyboard"
    private static let previousKey = "wn.keyboard.previous"
    private static let identifierSelector = NSSelectorFromString("identifier")

    private static func identifier(of mode: UITextInputMode) -> String? {
        let object = mode as NSObject
        guard object.responds(to: identifierSelector) else { return nil }
        return object.value(forKey: "identifier") as? String
    }

    private static func mode(for identifier: String) -> UITextInputMode? {
        UITextInputMode.activeInputModes.first { self.identifier(of: $0) == identifier }
    }

    /// 系统里已启用的全部输入法（含第三方键盘）的 identifier。
    static var allIdentifiers: [String] {
        UITextInputMode.activeInputModes.compactMap { identifier(of: $0) }
    }

    /// 「留影工具」空白键盘的 identifier —— 没在设置里添加过这个键盘时为 nil。
    static var ourIdentifier: String? {
        allIdentifiers.first { $0.hasPrefix(keyboardBundleID) }
    }

    static var isEnabled: Bool { ourIdentifier != nil }

    /// 现在用的输入法 identifier（要有输入框在聚焦才有值）。
    static var currentIdentifier: String? {
        guard let mode = UITextInputMode.current else { return nil }
        return identifier(of: mode)
    }

    /// 现在是不是「隐藏键盘」生效中。
    static var isHiding: Bool {
        guard let current = currentIdentifier else { return false }
        return current.hasPrefix(keyboardBundleID)
    }

    /// 打开「隐藏键盘」：把输入法切到「留影工具」空白键盘。
    @discardableResult
    static func turnOn() -> Bool {
        guard let target = ourIdentifier else { return false }
        if let current = currentIdentifier, !current.hasPrefix(keyboardBundleID) {
            UserDefaults.standard.set(current, forKey: previousKey)
        }
        return switchInputMode(to: target)
    }

    /// 关掉「隐藏键盘」：切回打开之前的那个输入法。
    @discardableResult
    static func turnOff() -> Bool {
        let others = allIdentifiers.filter { !$0.hasPrefix(keyboardBundleID) }
        guard let fallback = others.first else { return false }
        let previous = UserDefaults.standard.string(forKey: previousKey)
        let target = others.first { $0 == previous } ?? fallback
        return switchInputMode(to: target)
    }

    /// 私有接口切换输入法。两个候选都试一遍，哪个存在用哪个。
    private static func switchInputMode(to identifier: String) -> Bool {
        // 1) [[UIKeyboardImpl sharedInstance] setInputMode:<mode>]
        if let impl = singleton(className: "UIKeyboardImpl", classSelector: "sharedInstance") {
            if invoke(impl, "setInputMode:", identifier) { return true }
            if invoke(impl, "setKeyboardInputMode:", identifier) { return true }
        }
        // 2) [[UIKeyboardInputModeController sharedInputModeController] setCurrentInputMode:<mode>]
        if let controller = singleton(className: "UIKeyboardInputModeController",
                                      classSelector: "sharedInputModeController") {
            if invoke(controller, "setCurrentInputMode:", identifier) { return true }
        }
        return false
    }

    /// 调一个 +sharedInstance 之类的类方法（用运行时取 IMP，不要求 Swift 认识它的类型）。
    private static func singleton(className: String, classSelector: String) -> NSObject? {
        guard let cls = NSClassFromString(className) else { return nil }
        let sel = NSSelectorFromString(classSelector)
        guard class_respondsToSelector(cls, sel),
              let meta = object_getClass(cls as AnyObject),
              let imp = class_getMethodImplementation(meta, sel) else { return nil }
        typealias ClassMethod = @convention(c) (AnyClass, Selector) -> Unmanaged<AnyObject>?
        let fn = unsafeBitCast(imp, to: ClassMethod.self)
        return fn(cls, sel)?.takeUnretainedValue() as? NSObject
    }

    /// 能传 UITextInputMode 对象就传对象（系统内部多半要的是它），否则退回传 identifier 字符串。
    private static func invoke(_ object: NSObject, _ selectorName: String, _ identifier: String) -> Bool {
        let sel = NSSelectorFromString(selectorName)
        guard object.responds(to: sel) else { return false }
        if let mode = mode(for: identifier) {
            _ = object.perform(sel, with: mode)
            return true
        }
        _ = object.perform(sel, with: identifier)
        return true
    }

    /// 跳到 设置 → 通用 → 键盘 → 键盘。
    static func openKeyboardSettings() {
        openNext([
            "App-Prefs:root=General&path=Keyboard",
            "App-Prefs:root=General&path=Keyboard/KEYBOARDS",
            "prefs:root=General&path=Keyboard",
            "App-prefs:root=General&path=Keyboard"
        ])
    }

    private static func openNext(_ list: [String]) {
        guard let first = list.first else {
            if let url = URL(string: UIApplication.openSettingsURLString) {
                UIApplication.shared.open(url)
            }
            return
        }
        guard let url = URL(string: first) else {
            openNext(Array(list.dropFirst()))
            return
        }
        UIApplication.shared.open(url, options: [:]) { ok in
            if !ok { openNext(Array(list.dropFirst())) }
        }
    }
}

/// 「隐藏键盘」页面 —— 就一个 App 内的开关。
struct HideKeyboardView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("wn.hideKeyboard.on") private var isOn = false
    @State private var testText = ""
    @State private var note = ""
    @State private var probeResult = ""
    @FocusState private var probing: Bool

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    switchCard
                    if !KeyboardHider.isEnabled { installCard }
                    testCard
                    fallbackCard
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
            }
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("隐藏键盘")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .onAppear {
            if isOn && !KeyboardHider.isEnabled { isOn = false }
        }
    }

    // MARK: - 开关

    private var switchCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle(isOn: Binding(get: { isOn }, set: { apply($0) })) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("隐藏键盘")
                        .font(.headline)
                    Text(isOn ? "已开启：点输入框不会再弹出系统键盘" : "已关闭：系统键盘正常弹出")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .tint(Color.accentColor)

            if !note.isEmpty {
                Text(note)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text("开关在 App 里，键盘不会再有任何可见的东西（没有薄条、没有地球键、没有候选栏）—— 和连了外置键盘一样。")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .wnCard()
    }

    // MARK: - 第一次用

    private var installCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("第一次用：先把它加进系统键盘（只做一次）")
                .font(.headline)

            step("1", "点下面的「打开键盘设置」→ 设置 → 通用 → 键盘 → 键盘。")
            step("2", "点「添加新键盘」→ 选「留影工具」。")
            step("3", "回到 App，把上面的「隐藏键盘」开关打开就行。以后开关都在 App 里，不用再碰输入法列表。")

            Button {
                KeyboardHider.openKeyboardSettings()
            } label: {
                Label("打开键盘设置", systemImage: "gear")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .wnCard(cornerRadius: 18)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .wnCard()
    }

    private func step(_ index: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(index + ".")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.accentColor)
            Text(text)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - 试一下

    private var testCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("试一下")
                .font(.headline)

            TextField("点这里，看键盘还会不会弹出来", text: $testText)
                .textFieldStyle(.roundedBorder)
                .focused($probing)

            if !probeResult.isEmpty {
                Text(probeResult)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Text("开着开关点这个输入框：键盘整块不出来（只剩底部一条缝）就说明生效了。")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .wnCard()
    }

    // MARK: - 兜底

    private var fallbackCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("如果不生效 / 怎么切回来", systemImage: "arrow.uturn.backward")
                .font(.headline)

            Text("设置 → 通用 → 键盘 → 键盘 → 左滑「留影工具」→ 删除：删掉之后系统键盘立刻回来（想再开就在同一页重新添加）。")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Text("关掉开关会自动切回你原来用的输入法；要是哪种都不对，就去上面那一步把「留影工具」键盘删掉。")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .wnCard()
    }

    // MARK: - 动作

    private func apply(_ value: Bool) {
        if value {
            guard KeyboardHider.isEnabled else {
                note = "系统里还没有「留影工具」键盘：先按下面「第一次用」的三步加进去（只做一次）。"
                isOn = false
                return
            }
            guard KeyboardHider.turnOn() else {
                note = "切换失败：这台系统上没找到能用的输入法切换接口 —— 看下面「如果不生效」。"
                isOn = false
                return
            }
            isOn = true
            note = "已把输入法切到「留影工具」空白键盘…"
            probe()
        } else {
            guard KeyboardHider.turnOff() else {
                note = "切回原来的输入法失败 —— 看下面「如果不生效」。"
                return
            }
            isOn = false
            note = "已关闭，输入法已切回原来那个。"
            probe()
        }
    }

    /// 借下面那个输入框确认一下当前输入法到底变成什么了。
    private func probe() {
        probeResult = ""
        probing = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
            let current = KeyboardHider.currentIdentifier
            let name = current.map { $0.hasPrefix(KeyboardHider.keyboardBundleID) ? "留影工具（隐藏键盘）" : $0 } ?? "没读到"
            probeResult = "当前输入法：" + name + (KeyboardHider.isHiding ? " · 隐藏中" : "")
            probing = false
        }
    }
}

#Preview {
    HideKeyboardView()
}
