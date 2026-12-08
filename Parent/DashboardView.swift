import SwiftUI

struct DashboardView: View {
    @EnvironmentObject private var store: SessionStore
    @Environment(\.theme) private var theme
    @State private var showSettings = false
    @State private var adjustTarget: Member?
    @State private var makeupTarget: Member?
    @State private var detailTarget: Member?

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(spacing: Metric.sectionGap) {
                        familyCard
                        ForEach(store.members) { member in
                            memberCard(member)
                        }
                        quickTasks
                        recentRecords
                        footerNote
                    }
                    .padding(.horizontal, Metric.gutter)
                    .padding(.top, 8)
                    .padding(.bottom, 34)
                }
                .scrollIndicators(.hidden)
                .refreshable { await store.refresh() }
                .overlay(alignment: .top) {
                    if let banner = store.banner {
                        BannerView(banner: banner)
                            .padding(.top, 6)
                            .animation(.spring(response: 0.36, dampingFraction: 0.86), value: banner.id)
                            .onTapGesture { store.showBanner(" ", kind: .info) }
                    }
                }
            }
            .navigationTitle("总览")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(theme.ink)
                    }
                    .accessibilityLabel("设置")
                }
            }
            .navigationDestination(isPresented: $showSettings) {
                SettingsView()
            }
            .sheet(item: $adjustTarget) { member in
                AdjustSheet(member: member)
                    .presentationDetents([.height(420)])
                    .presentationDragIndicator(.hidden)
                    .presentationBackground(.clear)
            }
            .sheet(item: $makeupTarget) { member in
                MakeupSheet(member: member)
                    .presentationDetents([.large])
                    .presentationDragIndicator(.hidden)
                    .presentationBackground(.clear)
            }
            .sheet(item: $detailTarget) { member in
                MemberDetailSheet(member: member)
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.hidden)
                    .presentationBackground(.clear)
            }
        }
    }

    private var familyCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(store.familyName)
                        .font(.xgf(23, .bold))
                        .foregroundStyle(theme.ink)
                    Text(store.settings.requireApproval ? "任务先记再批：等你在审批里点一下" : "任务直接入账，不用审批")
                        .font(.xgf(12))
                        .foregroundStyle(theme.inkSecondary)
                }
                Spacer(minLength: 8)
                VStack(spacing: 2) {
                    Text("\(store.pendingCount())")
                        .font(.xgf(20, .bold))
                        .foregroundStyle(store.pendingCount() > 0 ? theme.warn : theme.inkTertiary)
                    Text("待确认")
                        .font(.xgf(10.5))
                        .foregroundStyle(theme.inkTertiary)
                }
            }
            HStack(spacing: 10) {
                statChip("成员", value: "\(store.members.count)", span: "人")
                statChip("任务", value: "\(store.tasks.count)", span: "项")
                statChip("奖励", value: "\(store.rewards.count)", span: "个")
                statChip("每日", value: "\(store.settings.dailyGoal)", span: "分")
            }
        }
        .padding(Metric.cardPadding)
        .glassCard()
    }

    private func statChip(_ label: String, value: String, span: String) -> some View {
        VStack(spacing: 1) {
            Text(value)
                .font(.xgf(15, .bold))
                .foregroundStyle(theme.ink)
            Text("\(label) \(span)")
                .font(.xgf(10.5))
                .foregroundStyle(theme.inkTertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: Metric.radiusSmall, style: .continuous)
                .fill(theme.ink.opacity(0.05))
        )
    }

    private func memberCard(_ member: Member) -> some View {
        let score = store.score(member)
        let streak = store.streak(member)
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 14) {
                Text(member.avatar.isEmpty ? "🙂" : member.avatar)
                    .font(.system(size: 34))
                    .frame(width: 58, height: 58)
                    .background(
                        Circle().fill(theme.ink.opacity(0.06))
                    )
                VStack(alignment: .leading, spacing: 5) {
                    Text(member.name)
                        .font(.xgf(18, .semibold))
                        .foregroundStyle(theme.ink)
                    HStack(spacing: 6) {
                        if streak.streak > 0 {
                            Text("连练 \(streak.streak) 天")
                                .font(.xgf(11.5, .medium))
                                .foregroundStyle(theme.accent)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(theme.accent.opacity(0.12)))
                        }
                        Text(streak.today ? "今天已完成" : "今天还差一点")
                            .font(.xgf(11.5))
                            .foregroundStyle(streak.today ? theme.accent : theme.inkTertiary)
                    }
                }
                Spacer(minLength: 4)
                ScoreRing(score: score, goal: store.settings.dailyGoal, size: 72)
            }
            HStack(spacing: 8) {
                pillButton("加分", icon: "plus", tint: theme.accent) {
                    adjustTarget = member
                }
                pillButton("扣分", icon: "minus", tint: theme.warn) {
                    adjustTarget = member
                }
                pillButton("补记", icon: "clock.arrow.circlepath", tint: theme.ink) {
                    makeupTarget = member
                }
                Spacer(minLength: 0)
                Button {
                    detailTarget = member
                } label: {
                    HStack(spacing: 3) {
                        Text("详情")
                        Image(systemName: "chevron.right")
                            .font(.system(size: 9, weight: .bold))
                    }
                    .font(.xgf(12, .medium))
                    .foregroundStyle(theme.inkSecondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(Metric.cardPadding)
        .glassCard()
    }

    private func pillButton(_ title: String, icon: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .bold))
                Text(title)
                    .font(.xgf(12, .semibold))
            }
            .foregroundStyle(tint)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(tint.opacity(0.12))
            )
        }
        .buttonStyle(PressableStyle())
    }

    private var quickTasks: some View {
        VStack(spacing: 8) {
            SectionHeader(title: "今日可做", trailing: "全部任务") { }
            if store.tasks.isEmpty {
                EmptyState(icon: "🗒️", title: "还没有任务", detail: "到清单里加一个吧")
                    .glassCard()
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(store.tasks.prefix(4).enumerated()), id: \.element.id) { index, task in
                        HStack(spacing: 12) {
                            Text(task.icon)
                                .font(.system(size: 20))
                                .frame(width: 34, height: 34)
                                .background(Circle().fill(theme.ink.opacity(0.06)))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(task.name)
                                    .font(.xgf(14, .medium))
                                    .foregroundStyle(theme.ink)
                                Text(task.cat.title + " · " + task.repeatRule.title)
                                    .font(.xgf(11))
                                    .foregroundStyle(theme.inkTertiary)
                            }
                            Spacer(minLength: 4)
                            ScorePill(points: task.points, compact: true)
                        }
                        .padding(.vertical, 9)
                        if index < min(3, store.tasks.count - 1) {
                            Divider().overlay(theme.ink.opacity(0.06))
                        }
                    }
                }
                .padding(.horizontal, Metric.cardPadding)
                .padding(.vertical, 4)
                .glassCard()
            }
        }
    }

    private var recentRecords: some View {
        VStack(spacing: 8) {
            SectionHeader(title: "最近动态")
            if store.snapshot?.records.isEmpty ?? true {
                EmptyState(icon: "🌱", title: "还没有记录", detail: "孩子端点一下就记上了")
                    .glassCard()
            } else {
                VStack(spacing: 0) {
                    ForEach(Array((store.snapshot?.records ?? []).prefix(6).enumerated()), id: \.element.id) { index, record in
                        RecordLine(record: record, showMember: true)
                            .padding(.vertical, 8)
                        if index < 5 {
                            Divider().overlay(theme.ink.opacity(0.06))
                        }
                    }
                }
                .padding(.horizontal, Metric.cardPadding)
                .padding(.vertical, 4)
                .glassCard()
            }
        }
    }

    private var footerNote: some View {
        Text("数据存在你自己的服务器上，换设备配对就能接着用")
            .font(.xgf(11.5))
            .foregroundStyle(theme.inkTertiary)
            .frame(maxWidth: .infinity)
            .multilineTextAlignment(.center)
            .padding(.top, 4)
    }
}
