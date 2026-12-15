import SwiftUI

struct ContentView: View {
    @EnvironmentObject var tunnel: TunnelController
    @State private var showTutorial = false

    private var accent: Color { tunnel.isOn ? .red : .green }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    statusBlock
                    actionButton

                    if !tunnel.message.isEmpty {
                        Text(tunnel.message)
                            .font(.footnote)
                            .foregroundStyle(.orange)
                            .multilineTextAlignment(.center)
                    }

                    hintCard
                    tutorialButton
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 32)
            }
            .background(backgroundView.ignoresSafeArea())
            .navigationTitle("弱网")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showTutorial = true
                    } label: {
                        Label("使用教程", systemImage: "questionmark.circle")
                    }
                    .accessibilityLabel("使用教程")
                }
            }
            .sheet(isPresented: $showTutorial) {
                TutorialView()
            }
        }
        .onAppear { tunnel.reload() }
    }

    // MARK: - 背景

    private var backgroundView: some View {
        ZStack {
            Color(.systemGroupedBackground)
            RadialGradient(
                colors: [accent.opacity(0.28), .clear],
                center: .top,
                startRadius: 20,
                endRadius: 420
            )
            .blendMode(.plusLighter)
        }
    }

    // MARK: - 状态

    private var statusBlock: some View {
        VStack(spacing: 14) {
            Image(systemName: tunnel.isOn ? "wifi.slash" : "wifi")
                .font(.system(size: 44, weight: .semibold))
                .foregroundStyle(accent)
                .frame(width: 108, height: 108)
                .wnCircle(tint: accent)

            Text(tunnel.statusText)
                .font(.title2.bold())

            Text(tunnel.isOn
                 ? "所有流量都被丢弃了 —— 设备看起来有网，其实什么都发不出去。"
                 : "网络正常。点下面的按钮即可一键断网。")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 8)
        }
        .padding(.top, 6)
        .frame(maxWidth: .infinity)
    }

    // MARK: - 一键断网

    private var actionButton: some View {
        Button {
            tunnel.toggle()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: tunnel.isOn ? "wifi" : "wifi.slash")
                Text(tunnel.isOn ? "恢复网络" : "立即断网")
                    .fontWeight(.semibold)
            }
            .font(.title3)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .wnPrimary(tint: tunnel.isOn ? .red : .green)
        .opacity(tunnel.busy ? 0.6 : 1)
        .disabled(tunnel.busy)
        .accessibilityLabel(tunnel.isOn ? "恢复网络" : "立即断网")
    }

    // MARK: - 提示

    private var hintCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("怎么用", systemImage: "sparkles")
                .font(.headline)

            tipRow("1.", "第一次点「立即断网」，系统弹窗问「是否允许添加 VPN 配置」时选「允许」。")
            tipRow("2.", "断网期间所有 App 都上不了网（包括游戏服务器），这是预期行为。")
            tipRow("3.", "想恢复：回到这里点「恢复网络」。")
            tipRow("4.", "想在游戏里直接开关：用「快捷指令」里的「切换断网」+ 辅助触控小白点，详见使用教程。")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .wnCard()
    }

    private func tipRow(_ index: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(index)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(accent)
            Text(text)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var tutorialButton: some View {
        Button {
            showTutorial = true
        } label: {
            Label("打开使用教程", systemImage: "book")
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .wnCard(cornerRadius: 18)
    }
}

#Preview {
    ContentView().environmentObject(TunnelController.shared)
}
