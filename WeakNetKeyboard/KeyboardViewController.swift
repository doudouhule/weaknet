import UIKit

/// 「留影工具」的空白键盘 —— 用来把系统键盘"藏起来"。
///
/// 用法：设置 → 通用 → 键盘 → 键盘 → 添加新键盘 → 留影工具；
/// 之后在任何输入框点左下角地球键切到它，键盘就不再占屏幕了（和连了外置键盘一样）。
///
/// 实现思路：
/// 1. 键盘高度压到 1pt（系统键盘 iPhone 上 216pt 起），背景透明、不放任何按键 —— 看上去就是没有键盘；
/// 2. 宿主 App 的输入框依然保持聚焦，光标照常闪，跟接硬件键盘时的表现一致；
/// 3. 万一某些系统版本不接受这么小的高度（实机拿到的高度仍然很大），0.8 秒后自动 dismissKeyboard()，
///    效果同样是「点了输入框也不会弹出键盘」。
final class KeyboardViewController: UIInputViewController {

    private var heightConstraint: NSLayoutConstraint?
    private var fallbackScheduled = false

    override func viewDidLoad() {
        super.viewDidLoad()

        view.backgroundColor = .clear
        view.isOpaque = false
        view.clipsToBounds = true

        let constraint = view.heightAnchor.constraint(equalToConstant: 1)
        constraint.priority = UILayoutPriority(999)
        constraint.isActive = true
        heightConstraint = constraint
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        view.backgroundColor = .clear
        scheduleFallbackCheck()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        fallbackScheduled = false
    }

    private func scheduleFallbackCheck() {
        guard !fallbackScheduled else { return }
        fallbackScheduled = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
            guard let self = self else { return }
            // 系统没接受 1pt 的高度（键盘还是很大）：直接把它收掉，观感上同样是「唤不出来」。
            if self.view.bounds.height > 80 {
                self.dismissKeyboard()
            }
        }
    }

    /// 这个键盘不产生任何文字。
    override var hasText: Bool { false }
}
