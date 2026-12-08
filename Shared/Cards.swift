import SwiftUI

/* 孩子端点一下就记账的行，以及记录时间轴上的单行。
   两个 App 都可能在列表里展示同一批记录，所以放在 Shared。 */

/* 首页与任务页共用的一行：点整行即记账，已完成的行置灰并显示对钩。
   点击后不等网络，本地立刻出现「待确认」记录，失败再撤回。 */
struct TaskTapRow: View {
    @ObservedObject var store: SessionStore
    let task: ChoreTask
    let member: Member?

    @Environment(\.theme) private var theme

    private var done: Bool {
        guard let member else { return false }
        return store.isDoneToday(task: task, member: member)
    }

    private var busy: Bool {
        guard let member else { return false }
        return store.busyKeys.contains("task:\(task.id):\(member.id)")
    }

    var body: some View {
        Button {
            guard let member, !done else { return }
            Task { await store.complete(task: task, member: member) }
        } label: {
            HStack(spacing: 12) {
                Text(task.icon)
                    .font(.system(size: 22))
                    .frame(width: 34, height: 34)
                    .background(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(theme.surface.opacity(done ? 0.35 : 0.85))
                    )
                VStack(alignment: .leading, spacing: 3) {
                    Text(task.name)
                        .font(.xgf(14, .semibold))
                        .foregroundStyle(done ? theme.inkTertiary : theme.ink)
                        .strikethrough(done, color: theme.inkTertiary)
                        .lineLimit(1)
                    HStack(spacing: 6) {
                        Text(Category(rawValue: task.cat)?.label ?? "其它")
                            .font(.xgf(10.5))
                            .foregroundStyle(theme.inkTertiary)
                        if task.repeatRule == RepeatRule.once.rawValue {
                            Text("一次")
                                .font(.xgf(10.5))
                                .foregroundStyle(theme.inkTertiary)
                        }
                        if task.forceApproval {
                            Text("要确认")
                                .font(.xgf(10.5))
                                .foregroundStyle(theme.warn)
                        }
                    }
                }
                Spacer(minLength: 6)
                if busy {
                    ProgressView()
                        .progressViewStyle(.circular)
                        .scaleEffect(0.7)
                        .tint(theme.accent)
                } else if done {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(theme.accent.opacity(0.7))
                } else {
                    ScorePill(points: task.points)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .glassSurface(cornerRadius: Metric.radiusMedium, interactive: !done)
        }
        .buttonStyle(PressableStyle())
        .disabled(done || member == nil)
    }
}

struct RecordLine: View {
    let record: ScoreRecord
    var showMember: Bool = false

    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: 12) {
            Text(record.icon)
                .font(.system(size: 19))
                .frame(width: 30, height: 30)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(theme.surface.opacity(0.7))
                )
            VStack(alignment: .leading, spacing: 2) {
                Text(record.title)
                    .font(.xgf(13.5, .medium))
                    .foregroundStyle(theme.ink)
                    .lineLimit(1)
                HStack(spacing: 6) {
                    if showMember {
                        Text(record.memberName)
                            .font(.xgf(10.5))
                            .foregroundStyle(theme.inkTertiary)
                    }
                    Text(DayKey.clock(record.createdAt))
                        .font(.xgf(10.5))
                        .foregroundStyle(theme.inkTertiary)
                    if !record.note.isEmpty {
                        Text(record.note)
                            .font(.xgf(10.5))
                            .foregroundStyle(theme.inkTertiary)
                            .lineLimit(1)
                    }
                }
            }
            Spacer(minLength: 4)
            if record.isPending { PendingBadge() }
            if record.isRejected { RejectedBadge() }
            if !record.isRejected {
                ScorePill(points: record.points, compact: true)
            }
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 10)
        .glassSurface(cornerRadius: Metric.radiusMedium)
    }
}
