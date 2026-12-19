import SwiftUI
import UIKit
import ObjectiveC

/// 「隐藏键盘」用到的系统能力。
///
/// iOS 没有公开 API 让 App 切换系统输入法，这里走的是系统私有方法
/// （`UIKeyboardInputModeController -sharedInputModeController` 的 `currentInputMode`，
/// 以及 `UIKeyboardImpl -sharedInstance` 的 `-setInputMode:`）：把当前输入法直接切到
/// 「留影工具」的空白键盘（1pt 高、没有按键），就等价于「键盘不弹出来」。
/// 调用不通的时候页面会明说，并把诊断信息给出来。
enum KeyboardHider {

    static let keyboardBundleID = "com.weaknet.tool.keyboard"
    private static let previousKey = "wn.keyboard.previous"
    private static let identifierSelector = NSSelectorFromString("identifier")

    /// 最近一次切换尝试的过程记录（诊断用）。
    static private(set) var attemptLog: [String] = []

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

    /// 打开「隐藏键盘」：把输入法切到「留影工具」空白键盘。
    @discardableResult
    static func turnOn() -> Bool {
        guard let target = ourIdentifier else { return false }
        return switchInputMode(to: target)
    }

    /// 关掉「隐藏键盘」：切回其它输入法（优先切回上次记录的那个）。
    @discardableResult
    static func turnOff() -> Bool {
        let others = allIdentifiers.filter { !$0.hasPrefix(keyboardBundleID) }
        guard let fallback = others.first else { return false }
        let previous = UserDefaults.standard.string(forKey: previousKey)
        let target = others.first { $0 == previous } ?? fallback
        return switchInputMode(to: target)
    }

    /// 私有接口切换输入法：把能想到的路子都试一遍，哪条存在就走哪条。
    /// 返回 true 表示至少成功调到了一个 setter（不一定确认生效 —— 回读结果记在 attemptLog）。
    /// 回读确认之后还要「写偏好」（persist）—— 否则只有当前 App 里生效，换到别的 App 就露馅。
    private static func switchInputMode(to target: String) -> Bool {
        attemptLog = []
        let targetMode = mode(for: target)
        attemptLog.append("目标: \(target)")
        attemptLog.append("目标对象: \(targetMode.map { String(describing: type(of: $0)) } ?? "nil")")
        attemptLog.append("切换前: \(currentIdentifier() ?? "nil")")
        let argument: AnyObject = (targetMode as AnyObject?) ?? (target as NSString)
        var called = false

        // ① UIKeyboardInputModeController：controller.currentInputMode = <mode>
        if let controller = controller() {
            attemptLog.append("UIKeyboardInputModeController.sharedInputModeController：拿到")
            if call(controller, "setCurrentInputMode:", argument: argument) { called = true }
            if call(controller, "_setCurrentInputMode:force:", argument: argument) { called = true }
            if call(controller, "setInputMode:", argument: argument) { called = true }
            if verify(target) {
                persist(controller, argument: argument)
                return true
            }
            if call(controller, "updateCurrentInputMode", argument: nil) { called = true }
            if verify(target) {
                persist(controller, argument: argument)
                return true
            }
        }

        // ② UIKeyboardImpl：impl.setInputMode(<mode>)
        for classSelector in ["sharedInstance", "activeInstance"] {
            guard let impl = singleton(className: "UIKeyboardImpl", classSelector: classSelector) else {
                attemptLog.append("UIKeyboardImpl.\(classSelector)：nil")
                continue
            }
            attemptLog.append("UIKeyboardImpl.\(classSelector)：拿到")
            if call(impl, "setInputMode:", argument: argument) { called = true }
            if verify(target) {
                persist(controller(), argument: argument)
                return true
            }
            if call(impl, "setKeyboardInputMode:", argument: argument) { called = true }
            if verify(target) {
                persist(controller(), argument: argument)
                return true
            }
            if call(impl, "setInputMode:userInitiated:", argument: argument) { called = true }
            if verify(target) {
                persist(controller(), argument: argument)
                return true
            }
        }

        return called
    }

    // MARK: - 实验 B：把输入法清空

    /// 实验 B（build 16）：把当前输入法设成 nil —— 看系统是不是干脆什么键盘都不弹（于是底栏也没有）。
    /// 返回 true 表示回读到 currentInputMode == nil。
    @discardableResult
    static func experimentClearInputMode() -> Bool {
        attemptLog = ["实验 B：把当前输入法设为 nil"]
        guard let controller = controller() else {
            attemptLog.append("拿不到 UIKeyboardInputModeController")
            return false
        }
        for name in ["setCurrentInputMode:", "_setCurrentInputMode:force:",
                     "setCurrentInputModeInPreference:", "setCurrentUsedInputMode:",
                     "setLastUsedInputMode:", "setNextInputModeToUse:"] {
            callWithNil(controller, name)
        }
        attemptLog.append("回读 currentInputMode: \(currentIdentifier() ?? "nil")")
        attemptLog.append("回读 偏好: \(preferenceIdentifier() ?? "nil")")
        return currentIdentifier() == nil
    }

    /// 和 call 一样，只是第一个参数传 nil（实验 B 用）。
    private static func callWithNil(_ object: NSObject, _ selectorName: String) {
        let sel = NSSelectorFromString(selectorName)
        guard object.responds(to: sel) else {
            attemptLog.append("  \(selectorName)：没有")
            return
        }
        let imp = object.method(for: sel)
        let arity = selectorName.filter { $0 == ":" }.count
        if arity == 0 {
            typealias Fn0 = @convention(c) (AnyObject, Selector) -> Void
            unsafeBitCast(imp, to: Fn0.self)(object, sel)
        } else if arity == 1 {
            typealias Fn1 = @convention(c) (AnyObject, Selector, AnyObject?) -> Void
            unsafeBitCast(imp, to: Fn1.self)(object, sel, nil)
        } else {
            typealias Fn2 = @convention(c) (AnyObject, Selector, AnyObject?, Bool) -> Void
            unsafeBitCast(imp, to: Fn2.self)(object, sel, nil, true)
        }
        attemptLog.append("  \(selectorName)(nil)：已调用")
    }

    private static func controller() -> NSObject? {
        singleton(className: "UIKeyboardInputModeController", classSelector: "sharedInputModeController")
    }

    /// 把「当前输入法」写进系统偏好。
    ///
    /// 只改 `currentInputMode` 只是改了当前进程里的内存：别的 App（以及回到本 App 重新弹键盘时）
    /// 读的是偏好值，于是会出现「这里刚关掉，切到别的 App 还是没键盘；来回开关几次才好」。
    /// 这里调的是系统「地球键」切输入法时走的同一批方法（名字取自 UIKit 的运行时方法表）。
    private static func persist(_ controller: NSObject?, argument: AnyObject) {
        guard let controller = controller else { return }
        attemptLog.append("写偏好:")
        call(controller, "setCurrentInputModeInPreference:", argument: argument)
        call(controller, "setCurrentUsedInputMode:", argument: argument)
        call(controller, "setLastUsedInputMode:", argument: argument)
        call(controller, "updateLastUsedInputMode:", argument: argument)
        call(controller, "setNextInputModeToUse:", argument: argument)
        call(controller, "_setCurrentAndNextInputModePreference", argument: nil)
        call(controller, "updateCurrentAndNextInputModes", argument: nil)
        attemptLog.append("偏好里的输入法: \(preferenceIdentifier() ?? "nil")")
    }

    /// 系统偏好里记着的当前输入法 —— 别的 App / 重新弹键盘时读的是这个。
    static func preferenceIdentifier() -> String? {
        guard let controller = controller(),
              controller.responds(to: NSSelectorFromString("currentInputModeInPreference")),
              let mode = controller.value(forKey: "currentInputModeInPreference") as? UITextInputMode else { return nil }
        return identifier(of: mode)
    }

    /// 给界面看的当前输入法名字。
    static var currentDisplay: String {
        guard let id = currentIdentifier() else { return "未知" }
        if id.hasPrefix(keyboardBundleID) { return "留影工具键盘（隐藏键盘中）" }
        return "系统输入法（\(id)）"
    }

    /// 回读当前输入法 identifier（读得到才会返回；读不到返回 nil）。
    static func currentIdentifier() -> String? {
        guard let controller = controller(),
              controller.responds(to: NSSelectorFromString("currentInputMode")),
              let mode = controller.value(forKey: "currentInputMode") as? UITextInputMode else { return nil }
        return identifier(of: mode)
    }

    private static func verify(_ target: String) -> Bool {
        guard let current = currentIdentifier() else {
            attemptLog.append("回读: nil")
            return false
        }
        attemptLog.append("回读: \(current)")
        return current == target
    }

    /// 调一个 +sharedInstance 之类的类方法（用运行时取 IMP，不要求 Swift 认识它的类型）。
    private static func singleton(className: String, classSelector: String) -> NSObject? {
        guard let cls = NSClassFromString(className) else { return nil }
        let sel = NSSelectorFromString(classSelector)
        // 注意：class_respondsToSelector(cls, sel) 只查「实例方法」，类方法必须走 class_getClassMethod。
        guard let method = class_getClassMethod(cls, sel) else { return nil }
        let imp = method_getImplementation(method)
        typealias ClassMethod = @convention(c) (AnyClass, Selector) -> Unmanaged<AnyObject>?
        let fn = unsafeBitCast(imp, to: ClassMethod.self)
        return fn(cls, sel)?.takeUnretainedValue() as? NSObject
    }

    /// 调一个 0 参数 / 1 参数 / 2 参数（第二个传 true）的私有方法。
    @discardableResult
    private static func call(_ object: NSObject, _ selectorName: String, argument: AnyObject?) -> Bool {
        let sel = NSSelectorFromString(selectorName)
        guard object.responds(to: sel) else {
            attemptLog.append("  \(selectorName)：没有")
            return false
        }
        let imp = object.method(for: sel)
        let arity = selectorName.filter { $0 == ":" }.count
        if arity == 0 {
            typealias Fn0 = @convention(c) (AnyObject, Selector) -> Void
            unsafeBitCast(imp, to: Fn0.self)(object, sel)
        } else if arity == 1 {
            typealias Fn1 = @convention(c) (AnyObject, Selector, AnyObject) -> Void
            unsafeBitCast(imp, to: Fn1.self)(object, sel, argument ?? NSNull())
        } else {
            typealias Fn2 = @convention(c) (AnyObject, Selector, AnyObject, Bool) -> Void
            unsafeBitCast(imp, to: Fn2.self)(object, sel, argument ?? NSNull(), true)
        }
        attemptLog.append("  \(selectorName)：已调用")
        return true
    }

    private static func methodNames(_ cls: AnyClass, classMethods: Bool) -> [String] {
        guard let target: AnyClass = classMethods ? object_getClass(cls) : cls else { return [] }
        var count: UInt32 = 0
        guard let list = class_copyMethodList(target, &count) else { return [] }
        defer { free(list) }
        var names: [String] = []
        for i in 0..<Int(count) {
            names.append(NSStringFromSelector(method_getName(list[i])))
        }
        return names
    }

    /// 诊断文本：给「开关不生效」的时候发给开发者看。
    static func diagnostics() -> String {
        var out: [String] = []
        let device = UIDevice.current
        out.append("\(device.systemName) \(device.systemVersion) · \(device.model)")
        out.append("")
        out.append("activeInputModes:")
        for mode in UITextInputMode.activeInputModes {
            out.append("  \(identifier(of: mode) ?? "?")  <\(String(describing: type(of: mode)))>")
        }
        out.append("")
        out.append("当前输入法(currentInputMode): \(currentIdentifier() ?? "nil")")
        out.append("偏好里的输入法(currentInputModeInPreference): \(preferenceIdentifier() ?? "nil")")
        for name in ["UIKeyboardImpl", "UIKeyboardInputModeController", "UIKeyboardInputMode"] {
            guard let cls = NSClassFromString(name) else {
                out.append("✗ \(name)：不存在")
                continue
            }
            let classNames = methodNames(cls, classMethods: true)
            let instanceNames = methodNames(cls, classMethods: false)
            out.append("✓ \(name)：类方法 \(classNames.count) 个，实例方法 \(instanceNames.count) 个")
            let filteredClass = classNames.filter { n in
                let s = n.lowercased()
                return s.contains("shared") || s.contains("instance") || s.contains("current") || s.contains("default")
            }
            out.append("  类方法: " + (filteredClass.isEmpty ? "—" : filteredClass.prefix(16).joined(separator: ", ")))
            let filteredInstance = instanceNames.filter { n in
                let s = n.lowercased()
                return s.contains("inputmode") || s.contains("currentinput")
            }
            out.append("  实例方法: " + (filteredInstance.isEmpty ? "—" : filteredInstance.prefix(40).joined(separator: ", ")))
            let shortcutNames = instanceNames.filter { n in
                let s = n.lowercased()
                return s.contains("shortcut") || s.contains("assistant")
            }
            out.append("  shortcut/assistant: " + (shortcutNames.isEmpty ? "—" : shortcutNames.prefix(40).joined(separator: ", ")))
        }
        out.append("")
        out.append("上次切换:")
        out.append(contentsOf: attemptLog.map { "  " + $0 })
        return out.joined(separator: "\n")
    }

    /// 键盘窗口的视图层级（诊断用）——
    /// 找「底部那条地球 / 麦克风栏」是系统哪个视图画的，好决定下一版藏谁。
    /// 用法：开着隐藏键盘，点一下「试一下」的输入框（键盘那块区域出来），再点按钮生成。
    static func windowTree() -> String {
        var lines: [String] = []
        var budget = 260

        func walk(_ v: UIView, _ depth: Int) {
            guard budget > 0, depth <= 8 else { return }
            let f = v.frame
            var line = String(repeating: "  ", count: depth) + String(describing: type(of: v))
            line += " \(Int(f.size.width))x\(Int(f.size.height))"
            line += " y=\(Int(f.origin.y))"
            if v.isHidden { line += " hidden" }
            if v.alpha < 0.999 { line += " a=\(String(format: "%.2f", v.alpha))" }
            lines.append(line)
            budget -= 1
            for sub in v.subviews { walk(sub, depth + 1) }
        }

        let windows = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
        lines.append("windows: \(windows.count)")
        for (i, w) in windows.enumerated() {
            lines.append("win\(i) \(type(of: w)) level=\(w.windowLevel.rawValue) hidden=\(w.isHidden) \(Int(w.frame.size.width))x\(Int(w.frame.size.height))")
            // 普通窗口（App 自己）跳过，只看键盘/系统浮在外面的窗口
            if w.windowLevel == .normal || w.isHidden { continue }
            walk(w, 1)
        }
        return lines.joined(separator: "\n")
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
    @State private var diagText = ""
    @State private var current = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    switchCard
                    shortcutCard
                    if !KeyboardHider.isEnabled { installCard }
                    testCard
                    fallbackCard
                    experimentCard
                    diagCard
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
            refreshCurrent()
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

            Text("当前输入法：\(current.isEmpty ? "…" : current)")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .wnCard()
    }

    // MARK: - 快捷键横条

    private var shortcutCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("键盘没了，但底下还有一条横条？", systemImage: "keyboard")
                .font(.headline)

            Text("把系统的「快捷键」关掉：设置 → 通用 → 键盘 → 关闭「快捷键」。关掉之后那一条（撤销 / 重做 / 粘贴）就彻底没了。")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Text("这条横条是 iPad 给外接键盘用的「快捷键栏」，不归输入法管 —— 输入法再空也挡不住它，只能在系统设置里关。")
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

    // MARK: - 实验（build 16）

    private var experimentCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("实验（build 16）")
                .font(.headline)

            Text("实验 A（这版已经生效）：键盘扩展把「切换键我自己给」打开了。开着隐藏键盘时，去光遇里点一下输入框，看 iPhone 底部那条地球栏还在不在。")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Text("实验 B：把当前输入法直接清空（nil）。点完去光遇点一下输入框，看键盘和底栏是不是干脆都不出来。做完把上面的总开关拨一下（关→开）就能恢复输入法。")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Button("实验 B：清空当前输入法") {
                _ = KeyboardHider.experimentClearInputMode()
                diagText = KeyboardHider.attemptLog.map { "  " + $0 }.joined(separator: "\n")
                note = "已清空当前输入法（回读 \(KeyboardHider.currentIdentifier() ?? "nil")）"
                refreshCurrent()
            }
            .font(.subheadline.weight(.semibold))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .wnCard()
    }

    // MARK: - 诊断

    private var diagCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("诊断")
                .font(.headline)

            Text("开关不生效的时候用：点「生成诊断信息」，再点「复制」，把文字发给我。")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Text("找 iPhone 底部那条地球 / 麦克风栏：开着隐藏键盘时先点一下「试一下」的输入框，再点「键盘视图」，把出来的文字截图或复制发我。")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 12) {
                Button("生成诊断信息") {
                    diagText = KeyboardHider.diagnostics()
                }
                .font(.subheadline.weight(.semibold))

                Button("键盘视图") {
                    diagText = KeyboardHider.windowTree()
                }
                .font(.subheadline.weight(.semibold))

                if !diagText.isEmpty {
                    Button("复制") {
                        UIPasteboard.general.string = diagText
                    }
                    .font(.subheadline.weight(.semibold))
                }
            }

            if !diagText.isEmpty {
                Text(diagText)
                    .font(.system(size: 10, design: .monospaced))
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .wnCard()
    }

    // MARK: - 动作

    private func refreshCurrent() {
        current = KeyboardHider.currentDisplay
    }

    private func apply(_ value: Bool) {
        defer { refreshCurrent() }
        if value {
            guard KeyboardHider.isEnabled else {
                note = "系统里还没有「留影工具」键盘：先按下面「第一次用」的三步加进去（只做一次）。"
                isOn = false
                return
            }
            guard KeyboardHider.turnOn() else {
                note = "切换失败：这台系统上没找到能用的输入法切换接口 —— 点最下面的「生成诊断信息」复制发我。"
                isOn = false
                return
            }
            isOn = true
            note = "已打开：输入法已经切到「留影工具」空白键盘。现在点下面的输入框试试 —— 键盘整块不出来就对了。"
        } else {
            guard KeyboardHider.turnOff() else {
                isOn = false
                note = "切回其它输入法失败：这台系统上没找到能切回去的键盘 —— 看下面「如果不生效」。"
                return
            }
            isOn = false
            note = "已关闭：输入法已切回其它键盘，系统键盘恢复正常。"
        }
    }
}

#Preview {
    HideKeyboardView()
}
