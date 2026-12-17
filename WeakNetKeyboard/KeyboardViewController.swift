import UIKit

/// 「留影工具」的空白键盘 —— 把系统键盘"藏起来"的同时，留一个切换输入法的小地球键。
///
/// 用法：设置 → 通用 → 键盘 → 键盘 → 添加新键盘 → 留影工具；
/// 之后在任何输入框点左下角地球键切到它，键盘就只剩底部一条 44pt 的透明薄条，
/// 左上（左下角）一个地球键可以切回别的输入法（和接了外置键盘很像）。
///
/// 要点：
/// 1. 根视图高度约束成 44pt（优先级必须 required，低了会被系统自带的键盘高度约束压掉，
///    键盘照旧弹 216pt 出来）；背景透明、不放任何按键；
/// 2. 宿主 App 的输入框依然保持聚焦，光标照常闪 —— 绝不能调用 dismissKeyboard()，
///    那会结束当前输入会话（游戏里的聊天窗会直接关掉）；
/// 3. 自己画一个地球键（handleInputModeList），不然切不回来；
/// 4. 清空 inputAssistantItem 的按钮组，去掉 iPadOS 键盘上方那条「输入辅助栏」
///    （听写 / 文本格式 / 收起键盘 那一排）。
final class KeyboardViewController: UIInputViewController {

    /// 键盘高度：只留一条薄条给小地球键，其余全透明。
    private static let hiddenHeight: CGFloat = 44

    private var heightConstraint: NSLayoutConstraint?
    private var clampAttempts = 0

    /// 需要输入法切换键 —— 由我们自己画（见 globeButton），系统自带的那套不显示。
    override var needsInputModeSwitchKey: Bool { true }

    override func viewDidLoad() {
        super.viewDidLoad()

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

        // 左下角：切换输入法（地球）键。点一下 / 长按都会弹出系统的输入法列表。
        let globe = UIButton(type: .system)
        globe.translatesAutoresizingMaskIntoConstraints = false
        globe.setImage(UIImage(systemName: "globe"), for: .normal)
        globe.tintColor = .white
        globe.backgroundColor = UIColor(white: 0, alpha: 0.45)
        globe.layer.cornerRadius = 9
        globe.accessibilityLabel = "切换输入法"
        globe.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents)
        view.addSubview(globe)
        NSLayoutConstraint.activate([
            globe.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            globe.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -6),
            globe.widthAnchor.constraint(equalToConstant: 34),
            globe.heightAnchor.constraint(equalToConstant: 34),
        ])
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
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
