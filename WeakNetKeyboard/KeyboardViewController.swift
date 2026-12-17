import UIKit

/// 「留影工具」的空白键盘 —— 用来把系统键盘"藏起来"。
///
/// 用法：设置 → 通用 → 键盘 → 键盘 → 添加新键盘 → 留影工具；
/// 之后在任何输入框点左下角地球键切到它，键盘就不再占屏幕了（和连了外置键盘一样）。
///
/// 要点：
/// 1. 根视图高度约束成 1pt（优先级必须 required，低了会被系统自带的键盘高度约束压掉，
///    键盘照旧弹 216pt 出来）；背景透明、不放任何按键；
/// 2. 宿主 App 的输入框依然保持聚焦，光标照常闪 —— 绝不能调用 dismissKeyboard()，
///    那会结束当前输入会话（游戏里的聊天窗会直接关掉）；
/// 3. 不显示系统自带的输入法切换键 / 底部 Dock，键盘才是真的空白。
final class KeyboardViewController: UIInputViewController {

    private static let hiddenHeight: CGFloat = 1

    private var heightConstraint: NSLayoutConstraint?
    private var clampAttempts = 0

    /// 不要系统生成输入法切换键（地球键 / 底部 Dock 栏）。
    override var needsInputModeSwitchKey: Bool { false }

    override func viewDidLoad() {
        super.viewDidLoad()

        view.backgroundColor = .clear
        view.isOpaque = false
        view.clipsToBounds = true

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
