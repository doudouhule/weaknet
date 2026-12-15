import SwiftUI

@main
struct WeakNetApp: App {
    @StateObject private var tunnel = TunnelController.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(tunnel)
        }
    }
}
