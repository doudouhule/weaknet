import SwiftUI
import UIKit

/// 「隐藏键盘」用到的系统能力。
///
/// iOS 不允许 App 直接切换当前键盘，所以「开启」= 把系统键盘切到「留影工具」（空白键盘）。
/// 这里只做两件事：检测这个键盘有没有被启用，以及一键跳到 设置 → 通用 → 键盘。
enum KeyboardHider {

    static let keyboardBundleID = "com.weaknet.tool.keyboard"

    /// 系统里有没有启用「留影工具」键盘。
    static var isEnabled: Bool {
        let sel = NSSelectorFromString("identifier")
        for mode in UITextInputMode.activeInputModes {
            let object = mode as NSObject
            guard object.responds(to: sel) else { continue }
            if let identifier = object.value(forKey: "identifier") as? String,
               identifier.hasPrefix(keyboardBundleID) {
                return true
            }
        }
        return false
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

/// 「隐藏键盘」页面。
struct HideKeyboardView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var enabled = KeyboardHider.isEnabled
    @State private var testText = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    introCard
                    stepsCard
                    testCard
                    offCard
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
        .onAppear { enabled = KeyboardHider.isEnabled }
    }

    private var introCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("隐藏键盘", systemImage: "keyboard.badge.ellipsis")
                .font(.headline)

            Text("开启之后，在任何 App 里点输入框都不会再弹出系统键盘 —— 和连了外置键盘一样，光标还在、屏幕不再被键盘占掉一半。")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .wnCard()
    }

    private var stepsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("怎么开")
                .font(.headline)

            step("1", "点下面的「打开键盘设置」，进入 设置 → 通用 → 键盘 → 键盘。")
            step("2", "点「添加新键盘」→ 选「留影工具」。")
            step("3", "回到这个页面，点下面的输入框，点键盘左下角的地球按钮 → 选「留影工具」。系统键盘就没了，只剩底部一条薄条 + 左下角一个小地球键（点它就能切回别的输入法）。")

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

    private var testCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("试一下")
                    .font(.headline)
                Spacer()
                Text(enabled ? "已启用" : "还没添加")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(enabled ? .green : .orange)
            }

            TextField("点这里，然后点键盘左下角的地球按钮", text: $testText)
                .textFieldStyle(.roundedBorder)

            Text(enabled
                 ? "点上面的输入框 → 点地球按钮 → 选「留影工具」→ 系统键盘就只剩底部一条薄条。"
                 : "现在系统里还没有启用「留影工具」键盘，先按上面三步把它加进去。")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .wnCard()
    }

    private var offCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("怎么关掉", systemImage: "arrow.uturn.backward")
                .font(.headline)

            Text("设置 → 通用 → 键盘 → 键盘 → 左滑「留影工具」→ 删除。删掉之后系统键盘就回来了（想再开就在同一页重新添加）。")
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
    HideKeyboardView()
}
