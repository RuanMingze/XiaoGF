import SwiftUI

struct DashboardView: View {
    @ObservedObject var store: SessionStore

    @Environment(\.theme) private var theme
    @State private var showSettings = false
    @State private var adjustTarget: Member?
    @State private var makeupTarget: Member?
    @State private var detailTarget: Member?

    private var todayEarned: Int {
        store.snapshot?.todayEarned() ?? 0
    }

    private var recent: [ScoreRecord] {
        Array((store.snapshot?.records ?? []).prefix(6))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Metric.sectionSpacing) {
                    topBar
                    statsRow
                    childrenSection
                    quickSection
                    recentSection
                }
                .padding(.horizontal, Metric.gutter)
                .padding(.top, 8)
                .padding(.bottom, 30)
            }
            .scrollIndicators(.hidden)
            .refreshable { await store.refresh(showErrors: true) }
            .background(Color.clear)
            .navigationDestination(isPresented: $showSettings) {
                SettingsView(store: store)
            }
            .sheet(item: $adjustTarget) { member in
                AdjustSheet(store: store, member: member)
                    .presentationDetents([.height(420)])
                    .presentationBackground(.clear)
            }
            .sheet(item: $makeupTarget) { member in
                MakeupSheet(store: store, member: member)
                    .presentationDetents([.large])
                    .presentationBackground(.clear)
            }
            .sheet(item: $detailTarget) { member in
                MemberDetailSheet(store: store, member: member)
                    .presentationDetents([.medium, .large])
                    .presentationBackground(.clear)
            }
        }
    }

    private var topBar: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(store.familyName)
                    .font(.xgf(21, .bold))
                    .foregroundStyle(theme.ink)
                    .lineLimit(1)
                Text(store.isRefreshing ? "同步中…" : "家长端 · 全部记录都在这里")
                    .font(.xgf(11))
                    .foregroundStyle(theme.inkTertiary)
            }
            Spacer(minLength: 6)
            GlassIconButton(systemName: "arrow.triangle.2.circlepath") {
                Task { await store.refresh(showErrors: true) }
            }
            GlassIconButton(systemName: "gearshape.fill") {
                showSettings = true
            }
        }
    }

    private var statsRow: some View {
        HStack(spacing: 10) {
            statCard(title: "今天全家入账", value: "\(todayEarned)", unit: "分", accent: theme.accent)
            statCard(title: "等确认", value: "\(store.pendingCount())", unit: "条", accent: store.pendingCount() > 0 ? theme.warn : theme.inkTertiary)
            statCard(title: "清单", value: "\(store.tasks.count)", unit: "件", accent: theme.inkSecondary)
        }
    }

    private func statCard(title: String, value: String, unit: String, accent: Color) -> some View {
        GlassCard(cornerRadius: Metric.radiusMedium, padding: 13) {
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.xgf(10.5))
                    .foregroundStyle(theme.inkTertiary)
                    .lineLimit(1)
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(value)
                        .font(.xgf(19, .bold))
                        .foregroundStyle(accent)
                        .contentTransition(.numericText())
                    Text(unit)
                        .font(.xgf(10))
                        .foregroundStyle(theme.inkTertiary)
                }
            }
        }
    }

    private var childrenSection: some View {
        VStack(spacing: 10) {
            SectionHeader(title: "孩子们", trailing: store.members.isEmpty ? nil : "\(store.members.count) 位")
            if store.members.isEmpty {
                GlassCard(cornerRadius: Metric.radiusMedium) {
                    EmptyState(icon: "👶", title: "还没有孩子档案", detail: "去「孩子」页加一个，才能开始记账")
                }
            } else {
                GlassGroup(spacing: 10) {
                    VStack(spacing: Metric.rowSpacing) {
                        ForEach(store.members) { member in
                            memberRow(member)
                        }
                    }
                }
            }
        }
    }

    private func memberRow(_ member: Member) -> some View {
        let streak = store.streak(member)
        let pending = store.snapshot?.pendingRecords().filter { $0.memberId == member.id }.count ?? 0
        return Button {
            detailTarget = member
        } label: {
            HStack(spacing: 12) {
                Text(member.avatar)
                    .font(.system(size: 24))
                    .frame(width: 38, height: 38)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(theme.surface.opacity(0.85))
                    )
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(member.name)
                            .font(.xgf(14.5, .semibold))
                            .foregroundStyle(theme.ink)
                        if pending > 0 {
                            PendingBadge()
                        }
                    }
                    Text(streak.streak > 0 ? "连续 \(streak.streak) 天 · 今天 \(streak.today ? "已记" : "未记")" : "今天还没记")
                        .font(.xgf(10.5))
                        .foregroundStyle(theme.inkTertiary)
                }
                Spacer(minLength: 4)
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text("\(store.score(member))")
                        .font(.xgf(17, .bold))
                        .foregroundStyle(theme.ink)
                        .contentTransition(.numericText())
                    Text("分")
                        .font(.xgf(10))
                        .foregroundStyle(theme.inkTertiary)
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(theme.inkTertiary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .glassSurface(cornerRadius: Metric.radiusMedium, interactive: true)
        }
        .buttonStyle(PressableStyle())
    }

    private var quickSection: some View {
        VStack(spacing: 10) {
            SectionHeader(title: "快捷操作")
            GlassCard(cornerRadius: Metric.radiusMedium, padding: 0) {
                VStack(spacing: 0) {
                    quickRow(
                        icon: "clock.arrow.circlepath",
                        title: "补记",
                        detail: "前几天忘了记，补上再确认入账"
                    ) {
                        makeupTarget = store.members.first
                    }
                    Divider().opacity(0.4).padding(.leading, 52)
                    quickRow(
                        icon: "plus.forwardslash.minus",
                        title: "手动加减分",
                        detail: "奖励一次、扣一点，写清原因"
                    ) {
                        adjustTarget = store.members.first
                    }
                }
            }
        }
    }

    private func quickRow(icon: String, title: String, detail: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(theme.accent)
                    .frame(width: 26)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.xgf(14, .semibold))
                        .foregroundStyle(theme.ink)
                    Text(detail)
                        .font(.xgf(10.5))
                        .foregroundStyle(theme.inkTertiary)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(theme.inkTertiary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var recentSection: some View {
        VStack(spacing: 10) {
            SectionHeader(title: "最近记录", trailing: store.snapshot == nil ? nil : "\(store.snapshot?.records.count ?? 0) 条")
            if recent.isEmpty {
                GlassCard(cornerRadius: Metric.radiusMedium) {
                    EmptyState(icon: "🕊️", title: "还没有记录", detail: "孩子完成一件事就会出现在这里")
                }
            } else {
                VStack(spacing: Metric.rowSpacing) {
                    ForEach(recent) { record in
                        RecordLine(record: record, showMember: true)
                    }
                }
            }
        }
    }
}
