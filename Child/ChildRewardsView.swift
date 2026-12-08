import SwiftUI

struct ChildRewardsView: View {
    @ObservedObject var store: SessionStore

    @Environment(\.theme) private var theme
    @AppStorage("xgf.native.memberId") private var memberId: String = ""
    @State private var pendingReward: Reward?
    @State private var pendingMember: Member?

    private var member: Member? {
        if let match = store.members.first(where: { $0.id == memberId }) { return match }
        return store.members.first
    }

    private var score: Int {
        guard let member else { return 0 }
        return store.score(member)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Metric.sectionSpacing) {
                header
                scoreCard
                list
            }
            .padding(.horizontal, Metric.gutter)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
        .scrollIndicators(.hidden)
        .refreshable { await store.refresh(showErrors: true) }
        .sheet(item: $pendingReward) { reward in
            RewardConfirmSheet(
                reward: reward,
                score: score,
                memberName: pendingMember?.name ?? "孩子"
            ) {
                let target = pendingMember
                pendingReward = nil
                guard let target else { return }
                Task { await store.requestReward(reward, member: target) }
            } onCancel: {
                pendingReward = nil
            }
            .presentationDetents([.height(300)])
            .presentationBackground(.clear)
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 3) {
                Text("换奖励")
                    .font(.xgf(22, .bold))
                    .foregroundStyle(theme.ink)
                Text("攒够了就申请，家长同意了才扣分")
                    .font(.xgf(11.5))
                    .foregroundStyle(theme.inkTertiary)
            }
            Spacer()
            MemberPickerBar(store: store)
        }
    }

    private var scoreCard: some View {
        GlassCard(cornerRadius: Metric.radiusLarge, padding: 16) {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(theme.accent.opacity(0.14))
                        .frame(width: 44, height: 44)
                    Image(systemName: "star.fill")
                        .font(.system(size: 17))
                        .foregroundStyle(theme.accent)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("现在有 \(score) 分")
                        .font(.xgf(15, .bold))
                        .foregroundStyle(theme.ink)
                        .contentTransition(.numericText())
                    Text("兑换申请提交后，家长确认了才会真的扣")
                        .font(.xgf(11))
                        .foregroundStyle(theme.inkTertiary)
                }
                Spacer(minLength: 0)
            }
        }
    }

    private var list: some View {
        VStack(spacing: 10) {
            SectionHeader(title: "奖励清单", trailing: store.rewards.isEmpty ? nil : "\(store.rewards.count) 个")
            if store.rewards.isEmpty {
                GlassCard(cornerRadius: Metric.radiusMedium) {
                    EmptyState(icon: "🎁", title: "还没有奖励", detail: "让家长在家长端加几个，比如看动画片 15 分钟")
                }
            } else {
                GlassGroup(spacing: 10) {
                    VStack(spacing: Metric.rowSpacing) {
                        ForEach(store.rewards) { reward in
                            rewardRow(reward)
                        }
                    }
                }
            }
        }
    }

    private func rewardRow(_ reward: Reward) -> some View {
        let enough = score >= reward.cost
        return Button {
            pendingMember = member
            pendingReward = reward
        } label: {
            HStack(spacing: 12) {
                Text(reward.icon)
                    .font(.system(size: 22))
                    .frame(width: 34, height: 34)
                    .background(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(theme.surface.opacity(0.85))
                    )
                VStack(alignment: .leading, spacing: 3) {
                    Text(reward.name)
                        .font(.xgf(14, .semibold))
                        .foregroundStyle(theme.ink)
                        .lineLimit(1)
                    Text(enough ? "够换" : "还差 \(reward.cost - score) 分")
                        .font(.xgf(10.5))
                        .foregroundStyle(enough ? theme.accent : theme.inkTertiary)
                }
                Spacer(minLength: 4)
                ScorePill(points: -reward.cost)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .glassSurface(cornerRadius: Metric.radiusMedium, interactive: true)
        }
        .buttonStyle(PressableStyle())
        .disabled(member == nil)
    }
}

struct RewardConfirmSheet: View {
    let reward: Reward
    let score: Int
    let memberName: String
    let onConfirm: () -> Void
    let onCancel: () -> Void

    @Environment(\.theme) private var theme

    private var enough: Bool { score >= reward.cost }

    var body: some View {
        VStack(spacing: 16) {
            Capsule()
                .fill(theme.inkTertiary.opacity(0.35))
                .frame(width: 36, height: 4)
                .padding(.top, 8)

            Text(reward.icon)
                .font(.system(size: 34))

            VStack(spacing: 6) {
                Text("\(memberName) 想换「\(reward.name)」")
                    .font(.xgf(16, .bold))
                    .foregroundStyle(theme.ink)
                    .multilineTextAlignment(.center)
                Text(enough
                     ? "换完剩 \(score - reward.cost) 分，申请提交后等家长同意"
                     : "现在 \(score) 分，还差 \(reward.cost - score) 分。也可以先申请，家长会看到")
                    .font(.xgf(12))
                    .foregroundStyle(theme.inkSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(2)
            }
            .padding(.horizontal, 8)

            Spacer(minLength: 0)

            VStack(spacing: 10) {
                PrimaryButton(title: "提交兑换申请") {
                    onConfirm()
                }
                SecondaryButton(title: "再想想") {
                    onCancel()
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            ZStack {
                AppBackground()
                theme.background.opacity(0.35)
            }
        )
    }
}
