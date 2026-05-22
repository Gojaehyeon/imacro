import SwiftUI

@main
struct iMacroHostApp: App {
    @StateObject private var server = HostServer()

    var body: some Scene {
        MenuBarExtra("iMacro Host", systemImage: server.isRunning ? "rectangle.grid.3x2.fill" : "rectangle.grid.3x2") {
            MenuContentView(server: server)
        }
        .menuBarExtraStyle(.window)
    }
}
