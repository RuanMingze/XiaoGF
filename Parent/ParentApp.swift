import SwiftUI

@main
@MainActor
struct ParentApp: App {
    @StateObject private var store = SessionStore(requiredRole: .admin)

    var body: some Scene {
        WindowGroup {
            ParentRootView(store: store)
                .environmentObject(store)
                .environment(\.theme, Theme.of(store.settings.themeName))
                .preferredColorScheme(store.settings.themeName == .dark ? .dark : .light)
        }
    }
}

struct ParentRootView: View {
    @ObservedObject var store: SessionStore
    @Environment(\.theme) private var theme

    var body: some View {
        ZStack(alignment: .top) {
            AppBackground()

            if store.isSignedIn {
                ParentTabs(store: store)
            } else {
                LoginView(store: store)
            }

            if let banner = store.banner {
                BannerView(banner: banner)
                    .padding(.top, 6)
                    .zIndex(2)
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.86), value: store.banner?.id)
        .task {
            if store.isSignedIn {
                await store.refresh(showErrors: false)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
            guard store.isSignedIn else { return }
            Task { await store.refresh(showErrors: false) }
        }
    }
}

private struct ParentTabs: View {
    @ObservedObject var store: SessionStore
    @Environment(\.theme) private var theme
    @State private var selection: Tab = .dashboard

    enum Tab: Hashable {
        case dashboard
        case approval
        case tasks
        case rewards
        case members
    }

    private var pending: Int { store.pendingCount() }

    var body: some View {
        TabView(selection: $selection) {
            DashboardView(store: store)
                .tabItem {
                    Label("总览", systemImage: "square.grid.2x2.fill")
                }
                .tag(Tab.dashboard)

            ApprovalView(store: store)
                .tabItem {
                    Label("审批", systemImage: pending > 0 ? "checkmark.seal.fill" : "checkmark.seal")
                }
                .badge(pending)
                .tag(Tab.approval)

            TasksManageView(store: store)
                .tabItem {
                    Label("清单", systemImage: "checklist")
                }
                .tag(Tab.tasks)

            RewardsManageView(store: store)
                .tabItem {
                    Label("奖励", systemImage: "gift.fill")
                }
                .tag(Tab.rewards)

            MembersManageView(store: store)
                .tabItem {
                    Label("孩子", systemImage: "person.2.fill")
                }
                .tag(Tab.members)
        }
        .tint(theme.accent)
        .background(theme.background.opacity(0.001))
    }
}
