import SwiftUI
import AppKit
import SolarMonCore

@main
struct SolarMonApp: App {
    private let store = SolarMonitorStore()

    init() {
        NSApplication.shared.setActivationPolicy(.regular)
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    var body: some Scene {
        Window("SolarMon — Solar Activity Monitor", id: "dashboard") {
            DashboardView(store: store)
                .task {
                    store.start()
                }
        }
        .defaultSize(width: 1060, height: 740)
    }
}
