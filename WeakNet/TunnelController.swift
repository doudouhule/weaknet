import Foundation
import NetworkExtension
import Combine

/// 管理本地 VPN 隧道（Packet Tunnel）配置的创建、启动与停止。
final class TunnelController: NSObject, ObservableObject {

    static let shared = TunnelController()

    /// 必须与扩展 target 的 PRODUCT_BUNDLE_IDENTIFIER 一致，
    /// 且必须是主 App bundle id 的子级（iOS 要求）。
    static let tunnelBundleID = "com.weaknet.tool.tunnel"

    @Published var status: NEVPNStatus = .disconnected
    @Published var message: String = ""
    @Published var busy: Bool = false

    private var manager: NETunnelProviderManager?
    private var observer: NSObjectProtocol?

    override init() {
        super.init()
        observer = NotificationCenter.default.addObserver(
            forName: .NEVPNStatusDidChange,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard let self = self else { return }
            if let connection = note.object as? NEVPNConnection {
                self.status = connection.status
            } else {
                self.status = self.manager?.connection.status ?? .disconnected
            }
        }
        reload()
    }

    deinit {
        if let observer = observer {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    var isOn: Bool {
        switch status {
        case .connected, .connecting, .reasserting:
            return true
        default:
            return false
        }
    }

    var statusText: String {
        switch status {
        case .invalid:       return "未配置"
        case .disconnected:  return "网络正常"
        case .connecting:    return "正在断网…"
        case .connected:     return "已断网"
        case .reasserting:   return "正在重连…"
        case .disconnecting: return "正在恢复…"
        @unknown default:    return "未知状态"
        }
    }

    // MARK: - 配置读取

    func reload() {
        NETunnelProviderManager.loadAllFromPreferences { [weak self] managers, error in
            DispatchQueue.main.async {
                guard let self = self else { return }
                if let error = error {
                    self.message = "读取 VPN 配置失败：\(error.localizedDescription)"
                    return
                }
                let list = managers ?? []
                let match = list.first(where: {
                    ($0.protocolConfiguration as? NETunnelProviderProtocol)?.providerBundleIdentifier
                        == TunnelController.tunnelBundleID
                }) ?? list.first
                if let match = match {
                    self.manager = match
                    self.status = match.connection.status
                }
            }
        }
    }

    // MARK: - 开关

    func toggle() {
        setOn(!isOn)
    }

    /// 同步版（不等待结果），给 App 里的按钮用。
    func setOn(_ on: Bool, completion: ((Bool) -> Void)? = nil) {
        if busy {
            completion?(false)
            return
        }
        busy = true
        message = ""

        if on {
            let mgr = manager ?? makeManager()
            manager = mgr
            start(mgr, completion: completion)
        } else {
            stop(completion: completion)
        }
    }

    /// 给快捷指令 / App Intent 用：等隧道真的起来（或停掉）再返回。
    func setOnAndWait(_ on: Bool) async -> Bool {
        await withCheckedContinuation { (cont: CheckedContinuation<Bool, Never>) in
            DispatchQueue.main.async {
                self.setOn(on) { ok in cont.resume(returning: ok) }
            }
        }
    }

    /// 把「所有流量都必须进隧道」的开关全部打开。
    ///
    /// 默认（includeAllNetworks = false）时，系统只按路由表把包送进隧道，
    /// 还会默认排除一部分流量（本地网络、APNs、蜂窝服务等）；
    /// App 如果自己把 socket 绑到具体网卡，也可能整条绕开隧道。
    /// 打开 includeAllNetworks 后，系统在网络栈层面强制所有接口的流量都走隧道。
    private func applyTrafficFlags(to proto: NETunnelProviderProtocol) {
        proto.includeAllNetworks = true          // iOS 14+
        proto.enforceRoutes = true               // iOS 16+
        proto.excludeLocalNetworks = false
        if #available(iOS 16.4, *) {
            proto.excludeAPNs = false
            proto.excludeCellularServices = false
        }
        if #available(iOS 17.4, *) {
            proto.excludeDeviceCommunication = false
        }
    }

    private func finish() {
        DispatchQueue.main.async { self.busy = false }
    }

    private func makeManager() -> NETunnelProviderManager {
        let m = NETunnelProviderManager()
        let proto = NETunnelProviderProtocol()
        proto.providerBundleIdentifier = TunnelController.tunnelBundleID
        proto.serverAddress = "weaknet"
        applyTrafficFlags(to: proto)
        m.protocolConfiguration = proto
        m.localizedDescription = "留影工具"
        m.isEnabled = true
        m.isOnDemandEnabled = false
        return m
    }

    /// 启动：顺便打开「按需重连」——扩展万一被系统回收，iOS 会自动把它拉起来。
    private func start(_ manager: NETunnelProviderManager, completion: ((Bool) -> Void)?) {
        manager.localizedDescription = "留影工具"
        manager.isEnabled = true
        manager.isOnDemandEnabled = true
        manager.onDemandRules = [NEOnDemandRuleConnect()]
        if let proto = manager.protocolConfiguration as? NETunnelProviderProtocol {
            applyTrafficFlags(to: proto)
        }
        manager.saveToPreferences { [weak self] error in
            guard let self = self else { completion?(false); return }
            if let error = error {
                DispatchQueue.main.async {
                    self.message = "保存 VPN 配置失败：\(error.localizedDescription)"
                    self.finish()
                    completion?(false)
                }
                return
            }
            manager.loadFromPreferences { _ in
                DispatchQueue.main.async {
                    do {
                        try manager.connection.startVPNTunnel()
                        self.finish()
                        completion?(true)
                    } catch {
                        self.message = "启动失败：\(error.localizedDescription)"
                        self.finish()
                        completion?(false)
                    }
                }
            }
        }
    }

    /// 停止：必须先关掉按需重连，否则系统会立刻把隧道又拉起来。
    private func stop(completion: ((Bool) -> Void)?) {
        guard let manager = manager else {
            finish()
            completion?(true)
            return
        }
        manager.isOnDemandEnabled = false
        manager.saveToPreferences { [weak self] _ in
            manager.loadFromPreferences { _ in
                DispatchQueue.main.async {
                    manager.connection.stopVPNTunnel()
                    self?.finish()
                    completion?(true)
                }
            }
        }
    }
}
