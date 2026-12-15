import Foundation
import NetworkExtension

/// 隧道扩展：把收到的每一个 IP 包都丢掉，且永远不报错、不主动断开。
///
/// 于是设备「看起来有网」——路由、DNS 都还在，只是任何服务器都收不到我们的包，
/// 任何响应也回不来，App 的请求只能等到超时。等效「100% 丢包」。
final class PacketTunnelProvider: NEPacketTunnelProvider {

    /// 所有读包都放在这条串行队列上，避免和 stopTunnel 抢 packetFlow。
    private let queue = DispatchQueue(label: "weaknet.tunnel")

    override func startTunnel(options: [String: NSObject]?,
                              completionHandler: @escaping (Error?) -> Void) {
        let settings = NEPacketTunnelNetworkSettings(tunnelRemoteAddress: "10.7.0.1")

        // 标准 MTU，避免部分 App 因为"巨型包"行为异常。
        settings.mtu = 1400

        let ipv4 = NEIPv4Settings(addresses: ["10.7.0.2"], subnetMasks: ["255.255.255.0"])
        ipv4.includedRoutes = [NEIPv4Route.default()]
        settings.ipv4Settings = ipv4

        let ipv6 = NEIPv6Settings(addresses: ["fd00:7::2"], networkPrefixLengths: [64])
        ipv6.includedRoutes = [NEIPv6Route.default()]
        settings.ipv6Settings = ipv6

        // DNS 指到隧道内的黑洞地址：解析请求也一并被丢掉。
        let dns = NEDNSSettings(servers: ["10.7.0.1"])
        dns.matchDomains = [""]
        settings.dnsSettings = dns

        setTunnelNetworkSettings(settings) { error in
            if let error = error {
                completionHandler(error)
                return
            }
            self.queue.async { [weak self] in
                self?.drain()
            }
            completionHandler(nil)
        }
    }

    override func stopTunnel(with reason: NEProviderStopReason,
                             completionHandler: @escaping () -> Void) {
        completionHandler()
    }

    /// 不断把包读出来，然后一声不响地扔掉。
    private func drain() {
        packetFlow.readPackets { [weak self] _, _ in
            guard let self = self else { return }
            self.queue.async { self.drain() }
        }
    }
}
