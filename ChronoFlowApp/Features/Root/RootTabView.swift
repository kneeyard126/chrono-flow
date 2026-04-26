import SwiftUI

struct RootTabView: View {
    @EnvironmentObject private var store: ChronoFlowStore

    var body: some View {
        TabView(selection: $store.selectedTab) {
            NavigationStack {
                LogDashboardView()
            }
            .tag(ChronoFlowStore.AppTab.log)
            .tabItem {
                Label("记录", systemImage: "dot.radiowaves.left.and.right")
            }

            NavigationStack {
                DailyReviewView()
            }
            .tag(ChronoFlowStore.AppTab.review)
            .tabItem {
                Label("复盘", systemImage: "calendar")
            }

            NavigationStack {
                ReportsView()
            }
            .tag(ChronoFlowStore.AppTab.reports)
            .tabItem {
                Label("报告", systemImage: "chart.bar.fill")
            }

            NavigationStack {
                SettingsView()
            }
            .tag(ChronoFlowStore.AppTab.settings)
            .tabItem {
                Label("设置", systemImage: "gearshape.fill")
            }
        }
        .toolbarBackground(.visible, for: .tabBar)
        .toolbarBackground(Color.white.opacity(0.92), for: .tabBar)
    }
}
