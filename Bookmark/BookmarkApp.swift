import SwiftUI

@main
struct BookmarkApp: App {
    @StateObject private var mc = MusicController.shared
    @StateObject private var store = Store.shared
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(mc)
                .environmentObject(store)
                .onAppear { mc.start() }
        }
        .onChange(of: phase) { _, newPhase in
            if newPhase == .active { mc.start() }
            if newPhase == .background { mc.saveResume() }
        }
    }
}
