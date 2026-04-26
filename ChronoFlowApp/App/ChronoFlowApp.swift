import SwiftUI

@main
struct ChronoFlowApp: App {
    @StateObject private var store = ChronoFlowStore()

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environmentObject(store)
                .background(FlowTheme.background)
                .tint(FlowTheme.primary)
                .task {
                    await store.bootstrap()
                }
        }
    }
}
