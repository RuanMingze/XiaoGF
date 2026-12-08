import SwiftUI

struct ApprovalView: View {
    @ObservedObject var store: SessionStore

    @Environment(\.theme) private var theme

    private var pending: [ScoreRecord] {
        (store.snapshot?.pendingRecords() ?? []).sorted { $0.createdAt > $1.createdAt }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Metric.sectionSpacing) {
                header
                if pending.isEmpty {
                    GlassCard(cornerRadius: Metric.radiusMedium) {
                        EmptyState(icon: "✅", title: "没有待确认的事", detail: "孩子提交后会自动排到这里")
                    }
                } else {
                    VStack(spacing: Metric.rowSpacing) {
                        ForEach(pending) { record in
                            approvalCard(record)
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
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 3) {
                Text("审批")
                    .font(.xgf(21, .bold))
                    .foregroundStyle(theme.ink)
                Text(pending.isEmpty ? "都处理完了" : "\(pending.count) 条等着你点头")
                    .font(.xgf(11))
                    .foregroundStyle(theme.inkTertiary)
            }
            Spacer()
            if !pending.isEmpty {
                Button {
                    Task { await approveAll() }
                } label: {
                    Text("全部通过")
                        .font(.xgf(12, .semibold))
                        .foregroundStyle(theme.accent)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .glassSurface(cornerRadius: 14, tint: theme.accent.opacity(0.12), interactive: true)
                }
                .buttonStyle(PressableStyle())
            }
        }
    }

    private func approvalCard(_ record: ScoreRecord) -> some View {
        let busy = store.busyKeys.contains(record.id)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Text(record.icon)
                    .font(.system(size: 22))
                    .frame(width: 34, height: 34)
                    .background(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(theme.surface.opacity(0.85))
                    )
                VStack(alignment: .leading, spacing: 3) {
                    Text(record.title)
                        .font(.xgf(14.5, .semibold))
                        .foregroundStyle(theme.ink)
                    HStack(spacing: 6) {
                        Text(record.memberName)
                            .font(.xgf(11))
                            .foregroundStyle(theme.inkSecondary)
                        Text(record.dayLabel)
                            .font(.xgf(11))
                            .foregroundStyle(theme.inkTertiary)
                        Text(DayKey.clock(record.createdAt))
                            .font(.xgf(11))
                            .foregroundStyle(theme.inkTertiary)
                    }
                    if !record.note.isEmpty {
                        Text(record.note)
                            .font(.xgf(11))
                            .foregroundStyle(theme.inkTertiary)
                            .lineLimit(2)
                    }
                }
                Spacer(minLength: 4)
                ScorePill(points: record.points)
            }

            HStack(spacing: 10) {
                Button {
                    Task { await store.reject(record) }
                } label: {
                    Text("驳回")
                        .font(.xgf(13, .semibold))
                        .foregroundStyle(theme.ink)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .glassSurface(cornerRadius: Metric.radiusSmall, interactive: true)
                }
                .buttonStyle(PressableStyle())
                .disabled(busy)

                Button {
                    Task { await store.approve(record) }
                } label: {
                    HStack(spacing: 6) {
                        if busy {
                            ProgressView()
                                .progressViewStyle(.circular)
                                .scaleEffect(0.7)
                                .tint(theme.onAccent)
                        }
                        Text("通过")
                            .font(.xgf(13, .semibold))
                    }
                    .foregroundStyle(theme.onAccent)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: Metric.radiusSmall, style: .continuous)
                            .fill(theme.accent.opacity(busy ? 0.5 : 1))
                    )
                }
                .buttonStyle(PressableStyle())
                .disabled(busy)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassSurface(cornerRadius: Metric.radiusMedium)
    }

    private func approveAll() async {
        // 先固定一份列表：每次通过都会改动 snapshot，边遍历边算会漏掉后面的条目。
        let list = pending
        for record in list {
            await store.approve(record)
        }
    }
}
