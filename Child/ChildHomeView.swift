import SwiftUI

struct ChildHomeView: View {
    @ObservedObject var store: SessionStore

    @Environment(\.theme) private var theme
    @AppStorage("xgf.native.memberId") private var memberId: String = ""

    private var member: Member? {
        if let match = store.members.first(where: { $0.id == memberId }) { return match }
        return store.members.first
    }

    private var todayDone: [ScoreRecord] {
        guard let member, let snapshot = store.snapshot else { return [] }
        return snapshot.todayRecords().filter { $0.memberId == member.id }
    }

    private var quickTasks: [ChoreTask] {
        guard let member else { return [] }
        return store.tasks.filter { !store.isDoneToday(task: $0, member: member) }.prefix(6).map { $0 }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Metric.sectionSpacing) {
                topBar
                heroCard
                if store.settings.requireApproval {
                    approvalNotice
                }
                todaySection
                quickSection
            }
            .padding(.horizontal, Metric.gutter)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
        .background(Color.clear)
        .scrollIndicators(.hidden)
        .refreshable { await store.refresh(showErrors: true) }
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            Text(store.familyName)
                .font(.xgf(16, .bold))
                .foregroundStyle(theme.ink)
                .lineLimit(1)
            Spacer(minLength: 6)
            MemberPickerBar(store: store)
        }
    }

    private var heroCard: some View {
        GlassCard(cornerRadius: Metric.radiusLarge, padding: 18) {
            VStack(spacing: 14) {
                HStack(alignment: .center, spacing: 16) {
                    if let member {
                        ScoreRing(score: store.score(member), goal: max(1, store.settings.dailyGoal), size: 104)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text(greeting)
                            .font(.xgf(15, .semibold))
                            .foregroundStyle(theme.ink)
                        if let member {
                            let streak = store.streak(member)
                            streakRow(streak)
                        }
                        Text("今天可以挣到 \(todayPotential) 分")
                            .font(.xgf(11.5))
                            .foregroundStyle(theme.inkTertiary)
                    }
                    Spacer(minLength: 0)
                }
                Divider().opacity(0.35)
                HStack(spacing: 0) {
                    statColumn(title: "今天入账", value: "\(todayEarned) 分")
                    statDivider
                    statColumn(title: "等家长确认", value: "\(pendingCount) 条")
                    statDivider
                    statColumn(title: "可做的事情", value: "\(availableTaskCount) 件")
                }
            }
        }
    }

    private var approvalNotice: some View {
        HStack(spacing: 8) {
            Image(systemName: "hand.raised.fill")
                .font(.system(size: 12))
                .foregroundStyle(theme.warn)
            Text("家长打开了「做完要确认」，你点的每一件都会先进入待确认")
                .font(.xgf(11.5))
                .foregroundStyle(theme.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .glassSurface(cornerRadius: Metric.radiusSmall, tint: theme.warn.opacity(0.12))
    }

    private var todaySection: some View {
        VStack(spacing: 10) {
            SectionHeader(title: "今天记下的", trailing: todayDone.isEmpty ? nil : "\(todayDone.count) 条")
            if todayDone.isEmpty {
                GlassCard(cornerRadius: Metric.radiusMedium) {
                    EmptyState(icon: "🌱", title: "今天还没开始", detail: "去「做事情」里点一下，第一笔就记上了")
                }
            } else {
                VStack(spacing: Metric.rowSpacing) {
                    ForEach(todayDone.prefix(8)) { item in
                        RecordLine(record: item)
                    }
                }
            }
        }
    }

    private var quickSection: some View {
        VStack(spacing: 10) {
            SectionHeader(title: "还没做的", trailing: quickTasks.isEmpty ? nil : "全部")
            if quickTasks.isEmpty {
                GlassCard(cornerRadius: Metric.radiusMedium) {
                    EmptyState(icon: "🎉", title: "清单上的都做完了", detail: "今天很棒，明天继续")
                }
            } else {
                GlassGroup(spacing: 10) {
                    VStack(spacing: Metric.rowSpacing) {
                        ForEach(quickTasks) { task in
                            TaskTapRow(store: store, task: task, member: member)
                        }
                    }
                }
            }
        }
    }

    private func streakRow(_ info: StreakInfo) -> some View {
        HStack(spacing: 5) {
            Text("🔥")
                .font(.system(size: 12))
            Text(info.streak > 0
                 ? (info.today ? "连续 \(info.streak) 天，今天也记上了" : "连续 \(info.streak) 天，今天还差一笔")
                 : "今天记第一笔，连击就开始了")
                .font(.xgf(11.5))
                .foregroundStyle(theme.inkSecondary)
        }
    }

    private func statColumn(title: String, value: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.xgf(15, .bold))
                .foregroundStyle(theme.ink)
                .contentTransition(.numericText())
            Text(title)
                .font(.xgf(10.5))
                .foregroundStyle(theme.inkTertiary)
        }
        .frame(maxWidth: .infinity)
    }

    private var statDivider: some View {
        Rectangle()
            .fill(theme.line.opacity(0.6))
            .frame(width: 1, height: 24)
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<11: return "早上好"
        case 11..<14: return "中午好"
        case 14..<18: return "下午好"
        default: return "晚上好"
        }
    }

    private var todayEarned: Int {
        guard let member, let snapshot = store.snapshot else { return 0 }
        return snapshot.todayRecords()
            .filter { $0.memberId == member.id && $0.isDone }
            .reduce(0) { $0 + $1.points }
    }

    private var pendingCount: Int {
        guard let member, let snapshot = store.snapshot else { return 0 }
        return snapshot.pendingRecords().filter { $0.memberId == member.id }.count
    }

    private var availableTaskCount: Int {
        guard let member else { return 0 }
        return store.tasks.filter { !store.isDoneToday(task: $0, member: member) }.count
    }

    private var todayPotential: Int {
        guard let member else { return 0 }
        return store.tasks.filter { !store.isDoneToday(task: $0, member: member) }.reduce(0) { $0 + $1.points }
    }
}
