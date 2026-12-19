import UIKit

/// 「留影工具」的空白键盘 —— 让系统键盘"隐身"。
///
/// 用法（只需做一次）：设置 → 通用 → 键盘 → 键盘 → 添加新键盘 → 留影工具；
/// 之后在「留影工具」App 里打开「隐藏键盘」开关，App 会把输入法直接切到它，
/// 屏幕上就只剩 1pt 的一条缝 —— 没有键盘、没有地球键、没有候选栏，跟接了外置键盘一样。
///
/// 要点：
/// 1. 根视图高度 1pt（优先级必须 required，低了会被系统自带的键盘高度约束压掉，
///    键盘照旧弹 216pt 出来）；背景透明、不放任何按键、不要地球键 —— 开关都在 App 里，
///    录屏里必须是干干净净的；
/// 2. 宿主 App 的输入框依然保持聚焦，光标照常闪；
///    build 16 之前绝不调用 dismissKeyboard()（那会结束当前输入会话，游戏里的聊天窗会直接关掉），
///    build 17 的实验 C 反过来——故意调用它，看能不能让系统底栏连键盘一起消失；
/// 3. 清空 inputAssistantItem 的按钮组，去掉 iPadOS 键盘上方那条「输入辅助栏」
///    （听写 / 文本格式 / 收起键盘 那一排）；
/// 4. needsInputModeSwitchKey = false（build 16 试过 true，无效，改回 false）。
/// 5. 实验 C（build 17）：键盘一出现就调用公开接口 dismissKeyboard() 自己收起 ——
///    看宿主（光遇）的输入界面会不会被一起关掉；不关的话就是「屏幕上一个键盘都没有」。
final class KeyboardViewController: UIInputViewController {

    /// 键盘高度：1pt 的隐形高度（只剩屏幕底部一条缝）。
    private static let hiddenHeight: CGFloat = 1

    private var heightConstraint: NSLayoutConstraint?
    private var clampAttempts = 0

    /// 实验 A（build 16）试过 true：无效（系统照样画底栏），改回 false。
    override var needsInputModeSwitchKey: Bool { false }

    override init(nibName nibNameOrNil: String?, bundle nibBundleOrNil: Bundle?) {
        super.init(nibName: nibNameOrNil, bundle: nibBundleOrNil)
        hasDictationKey = true
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        hasDictationKey = true
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        // 告诉系统「听写键我自己有」—— iOS 就不会再在键盘底下画那个麦克风按钮
        // （Apple 文档：hasDictationKey = true 时系统不再显示自己的听写键）。
        hasDictationKey = true

        view.backgroundColor = .clear
        view.isOpaque = false
        view.clipsToBounds = true

        // 去掉键盘上方那条系统「输入辅助栏」（iPad 上那排 听写 / 文本格式 / 收起键盘 的图标）。
        inputAssistantItem.leadingBarButtonGroups = []
        inputAssistantItem.trailingBarButtonGroups = []
        inputAssistantItem.allowsHidingShortcuts = false

        // 放一个用 Auto Layout 撑满根视图的透明子视图：
        // 根视图里一个 Auto Layout 子视图都没有时，系统有时不会应用我们加的高度约束。
        let filler = UIView()
        filler.translatesAutoresizingMaskIntoConstraints = false
        filler.isUserInteractionEnabled = false
        filler.backgroundColor = .clear
        view.addSubview(filler)
        NSLayoutConstraint.activate([
            filler.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            filler.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            filler.topAnchor.constraint(equalTo: view.topAnchor),
            filler.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        hasDictationKey = true
        installHeightConstraintIfNeeded()
    }

    override func updateViewConstraints() {
        super.updateViewConstraints()
        installHeightConstraintIfNeeded()
        heightConstraint?.constant = Self.hiddenHeight
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        heightConstraint?.constant = Self.hiddenHeight
        clampFrameIfNeeded()
        hideShortcutBarIfVisible()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        hideShortcutBarIfVisible()

        // 实验 C（build 17）：键盘一出来就调公开接口 dismissKeyboard() 自己收起，
        // 屏幕上连那条 1pt 的缝和系统底栏（地球 / 麦克风）都不会留。
        // 代价未知：如果宿主（光遇）的输入界面跟着一起关掉，这个实验就不成立。
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            self?.dismissKeyboard()
        }
    }

    /// 试着藏掉 iPad 键盘上方那条「快捷键栏」（撤销 / 重做 / 粘贴 这一排）。
    /// 以及 iOS 26 iPhone 键盘底部那条「地球 / 麦克风」栏（UIKeyboardDockView 那一支）。
    ///
    /// 这条栏是宿主 App 按第一响应者的 inputAssistantItem 画的，正常不在我们进程里；
    /// 但如果它在我们的 window 视图树里出现（类名带 Assistant / Shortcut / Dock），就把它藏掉。
    /// 找不到就什么都不做。
    private func hideShortcutBarIfVisible() {
        guard let window = view.window else { return }
        func walk(_ v: UIView, _ depth: Int) {
            let name = NSStringFromClass(type(of: v))
            let lower = name.lowercased()
            if lower.contains("assistant") || lower.contains("shortcut") || name.contains("KeyboardDock") {
                v.isHidden = true
                v.alpha = 0
            }
            guard depth < 12 else { return }
            for sub in v.subviews { walk(sub, depth + 1) }
        }
        walk(window, 0)
    }

    private func installHeightConstraintIfNeeded() {
        guard heightConstraint == nil else { return }
        let constraint = view.heightAnchor.constraint(equalToConstant: Self.hiddenHeight)
        constraint.priority = .required
        constraint.isActive = true
        heightConstraint = constraint
    }

    /// 兜底：如果系统还是把根视图排成了整块键盘的高度，直接把 frame 压扁。
    /// 只试 3 次，避免和系统布局互相拉扯成死循环。
    private func clampFrameIfNeeded() {
        guard clampAttempts < 3, view.bounds.height > Self.hiddenHeight else { return }
        clampAttempts += 1
        var frame = view.frame
        frame.size.height = Self.hiddenHeight
        view.frame = frame
    }
}
