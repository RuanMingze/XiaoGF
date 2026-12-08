import SwiftUI

@main
@MainActor
struct ParentApp: App {
    @StateObject private var store = SessionStore(requiredRole: .admin)

    var body: some Scene {
        WindowGroup {
            ParentRootView()
                .environmentObject(store)
                .environment(\.theme, Theme(name: store.settings.theme))
                .preferredColorScheme(nil)
        }
    }
}

struct ParentRootView: View {
    @EnvironmentObject private var store: SessionStore

    var body: some View {
        Group {
            if store.isSignedIn {
                ParentTabs()
            } else {
                LoginView(role: .admin)
            }
        }
        .tint(Theme(name: store.settings.theme).accent)
        .animation(.easeInOut(duration: 0.22), value: store.isSignedIn)
    }
}

private struct ParentTabs: View {
    @EnvironmentObject private var store: SessionStore
    @Environment(\.theme) private var theme

    var body: some View {
        TabView {
            DashboardView()
                .tabItem { Label("总览", systemImage: "square.grid.2x2") }
            ApprovalView()
                .tabItem { Label("审批", systemImage: "checkmark.seal") }
                .badge(store.pendingCount())
            TasksManageView()
                .tabItem { Label("清单", systemImage: "list.bullet") }
            RewardsManageView()
                .tabItem { Label("奖励", systemImage: "gift") }
            MembersManageView()
                .tabItem { Label("孩子", systemImage: "person.2") }
        }
        .background(theme.background)
    }
}
