import SwiftUI

@main
struct iMacroDeckApp: App {
    @StateObject private var client = DeckClient()
    @StateObject private var store = DeckStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(client)
                .environmentObject(store)
        }
    }
}
