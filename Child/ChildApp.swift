import SwiftUI

@main
@MainActor
struct ChildApp: App {
    @StateObject private var store = SessionStore(requiredRole: .child)

    var body: some Scene {
        WindowGroup {
            ChildRootView(store: store)
                .environmentObject(store)
                .environment(\.theme, Theme.of(store.settings.themeName))
                .preferredColorScheme(store.settings.themeName == .dark ? .dark : .light)
        }
    }
}

struct ChildRootView: View {
    @ObservedObject var store: SessionStore
    @Environment(\.theme) private var theme

    var body: some View {
        ZStack(alignment: .top) {
            AppBackground()

            if store.isSignedIn {
                ChildTabs(store: store)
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

private struct ChildTabs: View {
    @ObservedObject var store: SessionStore
    @Environment(\.theme) private var theme
    @State private var selection: Tab = .home

    enum Tab: Hashable {
        case home
        case tasks
        case rewards
        case records
    }

    var body: some View {
        TabView(selection: $selection) {
            ChildHomeView(store: store)
                .tabItem {
                    Label("首页", systemImage: "house.fill")
                }
                .tag(Tab.home)

            ChildTasksView(store: store)
                .tabItem {
                    Label("做事情", systemImage: "checklist")
                }
                .tag(Tab.tasks)

            ChildRewardsView(store: store)
                .tabItem {
                    Label("换奖励", systemImage: "gift.fill")
                }
                .tag(Tab.rewards)

            ChildRecordsView(store: store)
                .tabItem {
                    Label("记录", systemImage: "clock.fill")
                }
                .tag(Tab.records)
        }
        .tint(theme.accent)
        .background(theme.background.opacity(0.001))
    }
}

/* 孩子端用一个固定的「我是谁」。多孩家庭里切换身份只影响记账归属，
   不影响登录角色，所以放在本地而不是服务端。 */
struct MemberPickerBar: View {
    @ObservedObject var store: SessionStore
    @AppStorage("xgf.native.memberId") private var memberId: String = ""

    @Environment(\.theme) private var theme

    private var selected: Member? {
        if let match = store.members.first(where: { $0.id == memberId }) { return match }
        return store.members.first
    }

    private var multiple: Bool { store.members.count > 1 }

    var body: some View {
        if multiple {
            Menu {
                ForEach(store.members) { member in
                    Button {
                        memberId = member.id
                    } label: {
                        Label("\(member.avatar) \(member.name)",
                              systemImage: member.id == selected?.id ? "checkmark" : "person")
                    }
                }
            } label: {
                bar
            }
        } else {
            bar
        }
    }

    private var bar: some View {
        HStack(spacing: 7) {
            if let member = selected {
                Text(member.avatar)
                    .font(.system(size: multiple ? 18 : 16))
                Text(member.name)
                    .font(.xgf(13, .semibold))
                    .foregroundStyle(theme.ink)
                if multiple {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(theme.inkTertiary)
                }
            } else {
                Text("还没有孩子档案")
                    .font(.xgf(12))
                    .foregroundStyle(theme.inkTertiary)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .glassSurface(cornerRadius: 16, interactive: multiple)
    }
}

extension SessionStore {
    /// 孩子端当前操作人：优先本机记住的 id，其次第一个档案。
    func currentChild() -> Member? {
        let remembered = UserDefaults.standard.string(forKey: "xgf.native.memberId") ?? ""
        if let match = members.first(where: { $0.id == remembered }) { return match }
        return members.first
    }
}
