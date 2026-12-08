import SwiftUI

struct TasksManageView: View {
    @ObservedObject var store: SessionStore

    @Environment(\.theme) private var theme
    @State private var editing: ChoreTask?
    @State private var creating = false

    private var grouped: [(Category, [ChoreTask])] {
        Category.allCases.compactMap { cat in
            let items = store.tasks.filter { $0.cat == cat.rawValue }
            return items.isEmpty ? nil : (cat, items)
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Metric.sectionSpacing) {
                header
                if grouped.isEmpty {
                    GlassCard(cornerRadius: Metric.radiusMedium) {
                        EmptyState(icon: "🗒️", title: "清单是空的", detail: "点右上角加一件，孩子端马上能看到")
                    }
                } else {
                    ForEach(grouped, id: \.0) { pair in
                        section(pair.0, pair.1)
                    }
                }
            }
            .padding(.horizontal, Metric.gutter)
            .padding(.top, 8)
            .padding(.bottom, 30)
        }
        .scrollIndicators(.hidden)
        .refreshable { await store.refresh(showErrors: true) }
        .sheet(isPresented: $creating) {
            TaskEditSheet(store: store, task: nil)
                .presentationDetents([.large])
                .presentationBackground(.clear)
        }
        .sheet(item: $editing) { task in
            TaskEditSheet(store: store, task: task)
                .presentationDetents([.large])
                .presentationBackground(.clear)
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 3) {
                Text("清单")
                    .font(.xgf(21, .bold))
                    .foregroundStyle(theme.ink)
                Text("\(store.tasks.count) 件 · 分值越低越容易坚持")
                    .font(.xgf(11))
                    .foregroundStyle(theme.inkTertiary)
            }
            Spacer()
            GlassIconButton(systemName: "plus") {
                creating = true
            }
        }
    }

    private func section(_ cat: Category, _ items: [ChoreTask]) -> some View {
        VStack(spacing: 10) {
            SectionHeader(title: cat.label, trailing: "\(items.count) 件")
            VStack(spacing: Metric.rowSpacing) {
                ForEach(items) { task in
                    row(task)
                }
            }
        }
    }

    private func row(_ task: ChoreTask) -> some View {
        Button {
            editing = task
        } label: {
            HStack(spacing: 12) {
                Text(task.icon)
                    .font(.system(size: 21))
                    .frame(width: 34, height: 34)
                    .background(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(theme.surface.opacity(0.85))
                    )
                VStack(alignment: .leading, spacing: 3) {
                    Text(task.name)
                        .font(.xgf(14, .semibold))
                        .foregroundStyle(theme.ink)
                        .lineLimit(1)
                    HStack(spacing: 6) {
                        Text(RepeatRule(rawValue: task.repeatRule)?.label ?? "每天")
                            .font(.xgf(10.5))
                            .foregroundStyle(theme.inkTertiary)
                        if task.forceApproval {
                            Text("要确认")
                                .font(.xgf(10.5))
                                .foregroundStyle(theme.warn)
                        }
                    }
                }
                Spacer(minLength: 4)
                ScorePill(points: task.points, compact: true)
                Image(systemName: "pencil")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(theme.inkTertiary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .glassSurface(cornerRadius: Metric.radiusMedium, interactive: true)
        }
        .buttonStyle(PressableStyle())
    }
}

struct RewardsManageView: View {
    @ObservedObject var store: SessionStore

    @Environment(\.theme) private var theme
    @State private var editing: Reward?
    @State private var creating = false

    var body: some View {
        ScrollView {
            VStack(spacing: Metric.sectionSpacing) {
                header
                if store.rewards.isEmpty {
                    GlassCard(cornerRadius: Metric.radiusMedium) {
                        EmptyState(icon: "🎁", title: "还没有奖励", detail: "加几个孩子真想要的东西，比加分数管用")
                    }
                } else {
                    VStack(spacing: Metric.rowSpacing) {
                        ForEach(store.rewards) { reward in
                            row(reward)
                        }
                    }
                }
            }
            .padding(.horizontal, Metric.gutter)
            .padding(.top, 8)
            .padding(.bottom, 30)
        }
        .scrollIndicators(.hidden)
        .refreshable { await store.refresh(showErrors: true) }
        .sheet(isPresented: $creating) {
            RewardEditSheet(store: store, reward: nil)
                .presentationDetents([.height(430)])
                .presentationBackground(.clear)
        }
        .sheet(item: $editing) { reward in
            RewardEditSheet(store: store, reward: reward)
                .presentationDetents([.height(430)])
                .presentationBackground(.clear)
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 3) {
                Text("奖励")
                    .font(.xgf(21, .bold))
                    .foregroundStyle(theme.ink)
                Text("\(store.rewards.count) 个 · 兑换要家长同意")
                    .font(.xgf(11))
                    .foregroundStyle(theme.inkTertiary)
            }
            Spacer()
            GlassIconButton(systemName: "plus") {
                creating = true
            }
        }
    }

    private func row(_ reward: Reward) -> some View {
        Button {
            editing = reward
        } label: {
            HStack(spacing: 12) {
                Text(reward.icon)
                    .font(.system(size: 21))
                    .frame(width: 34, height: 34)
                    .background(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(theme.surface.opacity(0.85))
                    )
                Text(reward.name)
                    .font(.xgf(14, .semibold))
                    .foregroundStyle(theme.ink)
                    .lineLimit(1)
                Spacer(minLength: 4)
                ScorePill(points: -reward.cost)
                Image(systemName: "pencil")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(theme.inkTertiary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .glassSurface(cornerRadius: Metric.radiusMedium, interactive: true)
        }
        .buttonStyle(PressableStyle())
    }
}

struct MembersManageView: View {
    @ObservedObject var store: SessionStore

    @Environment(\.theme) private var theme
    @State private var editing: Member?
    @State private var creating = false

    var body: some View {
        ScrollView {
            VStack(spacing: Metric.sectionSpacing) {
                header
                if store.members.isEmpty {
                    GlassCard(cornerRadius: Metric.radiusMedium) {
                        EmptyState(icon: "👶", title: "还没有孩子档案", detail: "至少加一个才能记账")
                    }
                } else {
                    VStack(spacing: Metric.rowSpacing) {
                        ForEach(store.members) { member in
                            row(member)
                        }
                    }
                }
                keyHint
            }
            .padding(.horizontal, Metric.gutter)
            .padding(.top, 8)
            .padding(.bottom, 30)
        }
        .scrollIndicators(.hidden)
        .refreshable { await store.refresh(showErrors: true) }
        .sheet(isPresented: $creating) {
            MemberEditSheet(store: store, member: nil)
                .presentationDetents([.height(410)])
                .presentationBackground(.clear)
        }
        .sheet(item: $editing) { member in
            MemberEditSheet(store: store, member: member)
                .presentationDetents([.height(410)])
                .presentationBackground(.clear)
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 3) {
                Text("孩子")
                    .font(.xgf(21, .bold))
                    .foregroundStyle(theme.ink)
                Text("\(store.members.count) 位 · 头像用 emoji 最省事")
                    .font(.xgf(11))
                    .foregroundStyle(theme.inkTertiary)
            }
            Spacer()
            GlassIconButton(systemName: "plus") {
                creating = true
            }
        }
    }

    private func row(_ member: Member) -> some View {
        Button {
            editing = member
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
                    Text(member.name)
                        .font(.xgf(14.5, .semibold))
                        .foregroundStyle(theme.ink)
                    Text("\(store.score(member)) 分 · 连续 \(store.streak(member).streak) 天")
                        .font(.xgf(10.5))
                        .foregroundStyle(theme.inkTertiary)
                }
                Spacer(minLength: 4)
                Image(systemName: "pencil")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(theme.inkTertiary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .glassSurface(cornerRadius: Metric.radiusMedium, interactive: true)
        }
        .buttonStyle(PressableStyle())
    }

    private var keyHint: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "key.fill")
                .font(.system(size: 11))
                .foregroundStyle(theme.inkTertiary)
                .padding(.top, 2)
            Text("孩子端不需要单独账号，用同一组家庭名称和密钥配对就进来了。要换密钥在「设置」里改，改完其他设备要重新配对。")
                .font(.xgf(11))
                .foregroundStyle(theme.inkTertiary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 4)
    }
}
