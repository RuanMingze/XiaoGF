import SwiftUI

/// 所有 sheet 的外壳：顶部拖动条 + 标题 + 玻璃底 + 底部安全区。
struct SheetShell<Content: View>: View {
    let title: String
    var subtitle: String? = nil
    @ViewBuilder let content: () -> Content

    @Environment(\.theme) private var theme

    var body: some View {
        ZStack {
            theme.background
                .ignoresSafeArea()
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 3) {
                    Capsule()
                        .fill(theme.ink.opacity(0.18))
                        .frame(width: 38, height: 5)
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, 12)
                    Text(title)
                        .font(.xgf(19, .bold))
                        .foregroundStyle(theme.ink)
                    if let subtitle {
                        Text(subtitle)
                            .font(.xgf(12))
                            .foregroundStyle(theme.inkTertiary)
                    }
                }
                .padding(.horizontal, Metric.gutter)
                .padding(.top, 14)
                .padding(.bottom, 6)
                content()
            }
        }
    }
}

/// 输入框外框，保证键盘弹出时不被遮。
struct FieldBox<Content: View>: View {
    let label: String
    @ViewBuilder let content: () -> Content

    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.xgf(11.5, .semibold))
                .foregroundStyle(theme.inkTertiary)
            content()
                .font(.xgf(14))
                .foregroundStyle(theme.ink)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: Metric.radiusSmall, style: .continuous)
                        .fill(theme.ink.opacity(0.05))
                )
        }
    }
}

// MARK: - 加减分

struct AdjustSheet: View {
    let member: Member

    @EnvironmentObject private var store: SessionStore
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss

    @State private var positive = true
    @State private var points = 1
    @State private var title = ""
    @State private var working = false

    private let quickPoints = [1, 2, 3, 5, 10]

    var body: some View {
        SheetShell(title: positive ? "给 \(member.name) 加分" : "给 \(member.name) 扣分") {
            ScrollView {
                VStack(spacing: 16) {
                    HStack(spacing: 0) {
                        segment("加分", active: positive) {
                            positive = true
                            points = abs(points)
                        }
                        segment("扣分", active: !positive) {
                            positive = false
                            points = abs(points)
                        }
                    }
                    .padding(3)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(theme.ink.opacity(0.06))
                    )

                    HStack(spacing: 14) {
                        Button {
                            points = max(1, points - 1)
                        } label: {
                            Image(systemName: "minus.circle")
                                .font(.system(size: 26, weight: .regular))
                                .foregroundStyle(theme.inkSecondary)
                        }
                        .buttonStyle(PressableStyle())
                        VStack(spacing: 0) {
                            Text("\(points)")
                                .font(.xgf(34, .bold))
                                .foregroundStyle(positive ? theme.accent : theme.warn)
                                .contentTransition(.numericText())
                            Text("分")
                                .font(.xgf(11))
                                .foregroundStyle(theme.inkTertiary)
                        }
                        .frame(maxWidth: .infinity)
                        Button {
                            points = min(50, points + 1)
                        } label: {
                            Image(systemName: "plus.circle")
                                .font(.system(size: 26, weight: .regular))
                                .foregroundStyle(theme.inkSecondary)
                        }
                        .buttonStyle(PressableStyle())
                    }
                    .padding(.vertical, 6)

                    HStack(spacing: 8) {
                        ForEach(quickPoints, id: \.self) { value in
                            Button {
                                points = value
                            } label: {
                                Text("\(value)")
                                    .font(.xgf(13, .semibold))
                                    .foregroundStyle(points == value ? theme.onAccent : theme.inkSecondary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .fill(points == value ? theme.accent : theme.ink.opacity(0.06))
                                    )
                            }
                            .buttonStyle(PressableStyle())
                        }
                    }

                    FieldBox(label: "事由（可不填）") {
                        TextField("比如：主动倒垃圾", text: $title)
                            .textInputAutocapitalization(.never)
                            .onChange(of: title) { _, value in
                                if value.count > 40 {
                                    title = String(value.prefix(40))
                                }
                            }
                    }

                    PrimaryButton(
                        title: positive ? "加 \(points) 分" : "扣 \(points) 分",
                        busy: working
                    ) {
                        working = true
                        Task {
                            let signed = positive ? points : -points
                            await store.adjust(
                                member: member,
                                points: signed,
                                title: title.isEmpty ? (positive ? "家长加分" : "家长扣分") : title,
                                icon: positive ? "⭐️" : "⚠️"
                            )
                            working = false
                            dismiss()
                        }
                    }
                    .padding(.top, 4)
                }
                .padding(.horizontal, Metric.gutter)
                .padding(.top, 6)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
        }
    }

    private func segment(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.xgf(13, .semibold))
                .foregroundStyle(active ? theme.ink : theme.inkTertiary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 7)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(active ? theme.background : Color.clear)
                )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 补记

struct MakeupSheet: View {
    let member: Member

    @EnvironmentObject private var store: SessionStore
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss

    @State private var selectedTask: ChoreTask?
    @State private var dayOffset = 1
    @State private var note = ""
    @State private var working = false

    private let columns = [GridItem(.adaptive(minimum: 92), spacing: 8)]

    private var availableDays: [(offset: Int, key: String, label: String)] {
        (1...7).map { offset in
            (offset, DayKey.offset(-offset), DayKey.offsetLabel(-offset))
        }
    }

    var body: some View {
        SheetShell(title: "给 \(member.name) 补记", subtitle: "补记会进待确认，家长审一下才算") {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("选一个任务")
                        .font(.xgf(11.5, .semibold))
                        .foregroundStyle(theme.inkTertiary)
                    if store.tasks.isEmpty {
                        EmptyState(icon: "🗒️", title: "还没有任务", detail: "先去清单里加一个")
                    } else {
                        LazyVGrid(columns: columns, spacing: 8) {
                            ForEach(store.tasks) { task in
                                Button {
                                    selectedTask = task
                                } label: {
                                    VStack(spacing: 4) {
                                        Text(task.icon)
                                            .font(.system(size: 22))
                                        Text(task.name)
                                            .font(.xgf(11.5, .medium))
                                            .foregroundStyle(theme.ink)
                                            .lineLimit(1)
                                        Text("+ \(task.points)")
                                            .font(.xgf(10.5, .semibold))
                                            .foregroundStyle(theme.accent)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(
                                        RoundedRectangle(cornerRadius: Metric.radiusSmall, style: .continuous)
                                            .fill(selectedTask?.id == task.id ? theme.accent.opacity(0.16) : theme.ink.opacity(0.05))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: Metric.radiusSmall, style: .continuous)
                                            .stroke(selectedTask?.id == task.id ? theme.accent.opacity(0.6) : Color.clear, lineWidth: 1)
                                    )
                                }
                                .buttonStyle(PressableStyle())
                            }
                        }
                    }

                    Text("哪天做的")
                        .font(.xgf(11.5, .semibold))
                        .foregroundStyle(theme.inkTertiary)
                    ScrollView(.horizontal) {
                        HStack(spacing: 7) {
                            ForEach(availableDays, id: \.offset) { day in
                                Button {
                                    dayOffset = day.offset
                                } label: {
                                    Text(day.label)
                                        .font(.xgf(12, .medium))
                                        .foregroundStyle(dayOffset == day.offset ? theme.onAccent : theme.inkSecondary)
                                        .padding(.horizontal, 11)
                                        .padding(.vertical, 7)
                                        .background(
                                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                                .fill(dayOffset == day.offset ? theme.accent : theme.ink.opacity(0.06))
                                        )
                                }
                                .buttonStyle(PressableStyle())
                            }
                        }
                        .padding(.horizontal, 1)
                    }
                    .scrollIndicators(.hidden)

                    FieldBox(label: "备注（可不填）") {
                        TextField("比如：那天做的没来得及记", text: $note, axis: .vertical)
                            .lineLimit(2...4)
                            .onChange(of: note) { _, value in
                                if value.count > 60 {
                                    note = String(value.prefix(60))
                                }
                            }
                    }

                    PrimaryButton(title: "提交补记", enabled: selectedTask != nil, busy: working) {
                        guard let task = selectedTask else { return }
                        working = true
                        Task {
                            await store.makeUp(
                                task: task,
                                member: member,
                                dayKey: DayKey.offset(-dayOffset),
                                note: note
                            )
                            working = false
                            dismiss()
                        }
                    }
                    .padding(.top, 4)
                }
                .padding(.horizontal, Metric.gutter)
                .padding(.top, 6)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
        }
    }
}

// MARK: - 孩子详情

struct MemberDetailSheet: View {
    let member: Member

    @EnvironmentObject private var store: SessionStore
    @Environment(\.theme) private var theme

    @State private var adjust = false
    @State private var makeup = false

    private var records: [ScoreRecord] {
        (store.snapshot?.records ?? []).filter { $0.memberId == member.id }
    }

    var body: some View {
        SheetShell(title: member.name, subtitle: member.avatar) {
            ScrollView {
                VStack(spacing: 16) {
                    HStack(spacing: 10) {
                        metricBox("当前积分", value: "\(store.score(member))").foregroundStyle(theme.accent)
                        metricBox("连续天数", value: "\(store.streak(member).streak)")
                        metricBox("待确认", value: "\(records.filter { $0.status == "pending" }.count)")
                    }

                    HStack(spacing: 10) {
                        SecondaryButton(title: "加减分") { adjust = true }
                        SecondaryButton(title: "补记") { makeup = true }
                    }

                    VStack(spacing: 8) {
                        SectionHeader(title: "最近记录")
                        if records.isEmpty {
                            EmptyState(icon: "🌱", title: "还没有记录")
                        } else {
                            VStack(spacing: 0) {
                                ForEach(Array(records.prefix(8).enumerated()), id: \.element.id) { index, record in
                                    RecordLine(record: record, showMember: false)
                                        .padding(.vertical, 8)
                                    if index < min(7, records.count - 1) {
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
                .padding(.horizontal, Metric.gutter)
                .padding(.top, 6)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
        }
        .sheet(isPresented: $adjust) {
            AdjustSheet(member: member)
                .presentationDetents([.height(420)])
                .presentationDragIndicator(.hidden)
                .presentationBackground(.clear)
        }
        .sheet(isPresented: $makeup) {
            MakeupSheet(member: member)
                .presentationDetents([.large])
                .presentationDragIndicator(.hidden)
                .presentationBackground(.clear)
        }
    }

    private func metricBox(_ label: String, value: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.xgf(19, .bold))
                .foregroundStyle(theme.ink)
            Text(label)
                .font(.xgf(10.5))
                .foregroundStyle(theme.inkTertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: Metric.radiusSmall, style: .continuous)
                .fill(theme.ink.opacity(0.05))
        )
    }
}

// MARK: - 任务编辑

struct TaskEditSheet: View {
    let task: ChoreTask?

    @EnvironmentObject private var store: SessionStore
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var icon = "🧹"
    @State private var cat: Category = .chore
    @State private var points = 2
    @State private var repeatRule: RepeatRule = .daily
    @State private var forceApproval = false
    @State private var working = false
    @State private var confirmDelete = false

    private let icons = ["🧹", "🗑️", "🧺", "🍽️", "📚", "✏️", "🚿", "🦷", "🐕", "🌱", "🛏️", "🧸", "🎒", "🧴", "🚲", "🍚"]

    var body: some View {
        SheetShell(title: task == nil ? "新建任务" : "修改任务") {
            ScrollView {
                VStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("挑个图标")
                            .font(.xgf(11.5, .semibold))
                            .foregroundStyle(theme.inkTertiary)
                        ScrollView(.horizontal) {
                            HStack(spacing: 7) {
                                ForEach(icons, id: \.self) { emoji in
                                    Button {
                                        icon = emoji
                                    } label: {
                                        Text(emoji)
                                            .font(.system(size: 20))
                                            .frame(width: 40, height: 40)
                                            .background(
                                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                                    .fill(icon == emoji ? theme.accent.opacity(0.18) : theme.ink.opacity(0.05))
                                            )
                                    }
                                    .buttonStyle(PressableStyle())
                                }
                            }
                            .padding(.horizontal, 1)
                        }
                        .scrollIndicators(.hidden)
                    }

                    FieldBox(label: "任务名称") {
                        TextField("比如：自己整理书桌", text: $name)
                            .onChange(of: name) { _, value in
                                if value.count > 24 {
                                    name = String(value.prefix(24))
                                }
                            }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("分类")
                            .font(.xgf(11.5, .semibold))
                            .foregroundStyle(theme.inkTertiary)
                        HStack(spacing: 0) {
                            ForEach(Category.allCases, id: \.self) { item in
                                Button {
                                    cat = item
                                } label: {
                                    Text(item.title)
                                        .font(.xgf(12, .medium))
                                        .foregroundStyle(cat == item ? theme.onAccent : theme.inkSecondary)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 8)
                                        .background(
                                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                                .fill(cat == item ? theme.accent : Color.clear)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(3)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(theme.ink.opacity(0.06))
                        )
                    }

                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("分值")
                                .font(.xgf(11.5, .semibold))
                                .foregroundStyle(theme.inkTertiary)
                            Stepper(value: $points, in: 1...50) {
                                Text("\(points) 分")
                                    .font(.xgf(13, .medium))
                                    .foregroundStyle(theme.ink)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: Metric.radiusSmall, style: .continuous)
                                    .fill(theme.ink.opacity(0.05))
                            )
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text("重复")
                                .font(.xgf(11.5, .semibold))
                                .foregroundStyle(theme.inkTertiary)
                            HStack(spacing: 0) {
                                ForEach(RepeatRule.allCases, id: \.self) { item in
                                    Button {
                                        repeatRule = item
                                    } label: {
                                        Text(item.title)
                                            .font(.xgf(11.5, .medium))
                                            .foregroundStyle(repeatRule == item ? theme.onAccent : theme.inkSecondary)
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 7)
                                            .background(
                                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                                    .fill(repeatRule == item ? theme.accent : Color.clear)
                                            )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(3)
                            .background(
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .fill(theme.ink.opacity(0.06))
                            )
                        }
                    }

                    Toggle(isOn: $forceApproval) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("这个任务要单独确认")
                                .font(.xgf(13.5, .medium))
                                .foregroundStyle(theme.ink)
                            Text("即使全局免审批，这一项也要你点了才算")
                                .font(.xgf(11))
                                .foregroundStyle(theme.inkTertiary)
                        }
                    }
                    .tint(theme.accent)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: Metric.radiusSmall, style: .continuous)
                            .fill(theme.ink.opacity(0.05))
                    )

                    PrimaryButton(
                        title: task == nil ? "加进清单" : "保存修改",
                        enabled: !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                        busy: working
                    ) {
                        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        working = true
                        Task {
                            do {
                                try await store.saveTask(
                                    task, name: trimmed, icon: icon, cat: cat,
                                    points: points, repeatRule: repeatRule, forceApproval: forceApproval
                                )
                                working = false
                                dismiss()
                            } catch {
                                working = false
                            }
                        }
                    }

                    if task != nil {
                        Button {
                            confirmDelete = true
                        } label: {
                            Text("删除这个任务")
                                .font(.xgf(13.5, .medium))
                                .foregroundStyle(theme.warn)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 11)
                                .background(
                                    RoundedRectangle(cornerRadius: Metric.radiusMedium, style: .continuous)
                                        .fill(theme.warn.opacity(0.10))
                                )
                        }
                        .buttonStyle(PressableStyle())
                    }
                }
                .padding(.horizontal, Metric.gutter)
                .padding(.top, 6)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
        }
        .onAppear(perform: hydrate)
        .confirmationDialog(
            "删掉就不能恢复了",
            isPresented: $confirmDelete,
            titleVisibility: .visible
        ) {
            Button("删除", role: .destructive) {
                guard let task else { return }
                Task {
                    await store.deleteTask(task)
                    dismiss()
                }
            }
            Button("取消", role: .cancel) { }
        }
    }

    private func hydrate() {
        guard let task else { return }
        name = task.name
        icon = task.icon
        cat = task.cat
        points = task.points
        repeatRule = task.repeatRule
        forceApproval = task.forceApproval
    }
}

// MARK: - 奖励编辑

struct RewardEditSheet: View {
    let reward: Reward?

    @EnvironmentObject private var store: SessionStore
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var icon = "🎁"
    @State private var cost = 10
    @State private var working = false
    @State private var confirmDelete = false

    private let icons = ["🎁", "🍦", "🍿", "🎮", "📺", "🍫", "🎈", "🚲", "🎬", "🧩", "🐣", "🍭"]

    var body: some View {
        SheetShell(title: reward == nil ? "新建奖励" : "修改奖励") {
            ScrollView {
                VStack(spacing: 16) {
                    ScrollView(.horizontal) {
                        HStack(spacing: 7) {
                            ForEach(icons, id: \.self) { emoji in
                                Button {
                                    icon = emoji
                                } label: {
                                    Text(emoji)
                                        .font(.system(size: 21))
                                        .frame(width: 42, height: 42)
                                        .background(
                                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                                .fill(icon == emoji ? theme.accent.opacity(0.18) : theme.ink.opacity(0.05))
                                        )
                                }
                                .buttonStyle(PressableStyle())
                            }
                        }
                        .padding(.horizontal, 1)
                    }
                    .scrollIndicators(.hidden)

                    FieldBox(label: "奖励名称") {
                        TextField("比如：看一集动画", text: $name)
                            .onChange(of: name) { _, value in
                                if value.count > 24 {
                                    name = String(value.prefix(24))
                                }
                            }
                    }

                    FieldBox(label: "花费分数") {
                        Stepper(value: $cost, in: 1...200, step: 1) {
                            Text("\(cost) 分")
                                .font(.xgf(14, .medium))
                                .foregroundStyle(theme.ink)
                        }
                    }

                    PrimaryButton(
                        title: reward == nil ? "加进奖励" : "保存修改",
                        enabled: !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                        busy: working
                    ) {
                        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        working = true
                        Task {
                            do {
                                try await store.saveReward(reward, name: trimmed, icon: icon, cost: cost)
                                working = false
                                dismiss()
                            } catch {
                                working = false
                            }
                        }
                    }

                    if reward != nil {
                        Button {
                            confirmDelete = true
                        } label: {
                            Text("删除这个奖励")
                                .font(.xgf(13.5, .medium))
                                .foregroundStyle(theme.warn)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 11)
                                .background(
                                    RoundedRectangle(cornerRadius: Metric.radiusMedium, style: .continuous)
                                        .fill(theme.warn.opacity(0.10))
                                )
                        }
                        .buttonStyle(PressableStyle())
                    }
                }
                .padding(.horizontal, Metric.gutter)
                .padding(.top, 6)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
        }
        .onAppear(perform: hydrate)
        .confirmationDialog(
            "删掉就不能恢复了",
            isPresented: $confirmDelete,
            titleVisibility: .visible
        ) {
            Button("删除", role: .destructive) {
                guard let reward else { return }
                Task {
                    await store.deleteReward(reward)
                    dismiss()
                }
            }
            Button("取消", role: .cancel) { }
        }
    }

    private func hydrate() {
        guard let reward else { return }
        name = reward.name
        icon = reward.icon
        cost = reward.cost
    }
}

// MARK: - 孩子编辑

struct MemberEditSheet: View {
    let member: Member?

    @EnvironmentObject private var store: SessionStore
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var avatar = "🙂"
    @State private var working = false
    @State private var confirmDelete = false

    private let avatars = ["🙂", "😄", "🦊", "🐱", "🐰", "🐯", "🌻", "🚀", "🍀", "⭐️", "🐼", "🦁"]

    var body: some View {
        SheetShell(title: member == nil ? "添加孩子" : "修改资料") {
            ScrollView {
                VStack(spacing: 16) {
                    ScrollView(.horizontal) {
                        HStack(spacing: 8) {
                            ForEach(avatars, id: \.self) { emoji in
                                Button {
                                    avatar = emoji
                                } label: {
                                    Text(emoji)
                                        .font(.system(size: 24))
                                        .frame(width: 48, height: 48)
                                        .background(
                                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                                .fill(avatar == emoji ? theme.accent.opacity(0.18) : theme.ink.opacity(0.05))
                                        )
                                }
                                .buttonStyle(PressableStyle())
                            }
                        }
                        .padding(.horizontal, 1)
                    }
                    .scrollIndicators(.hidden)

                    FieldBox(label: "名字") {
                        TextField("孩子叫什么", text: $name)
                            .onChange(of: name) { _, value in
                                if value.count > 12 {
                                    name = String(value.prefix(12))
                                }
                            }
                    }

                    PrimaryButton(
                        title: member == nil ? "添加" : "保存修改",
                        enabled: !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                        busy: working
                    ) {
                        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        working = true
                        Task {
                            do {
                                try await store.saveMember(member, name: trimmed, avatar: avatar)
                                working = false
                                dismiss()
                            } catch {
                                working = false
                            }
                        }
                    }

                    if member != nil {
                        Button {
                            confirmDelete = true
                        } label: {
                            Text("移出这个孩子")
                                .font(.xgf(13.5, .medium))
                                .foregroundStyle(theme.warn)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 11)
                                .background(
                                    RoundedRectangle(cornerRadius: Metric.radiusMedium, style: .continuous)
                                        .fill(theme.warn.opacity(0.10))
                                )
                        }
                        .buttonStyle(PressableStyle())
                    }
                }
                .padding(.horizontal, Metric.gutter)
                .padding(.top, 6)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
        }
        .onAppear(perform: hydrate)
        .confirmationDialog(
            "移出后这个孩子的记录也会一起删掉",
            isPresented: $confirmDelete,
            titleVisibility: .visible
        ) {
            Button("移出", role: .destructive) {
                guard let member else { return }
                Task {
                    await store.deleteMember(member)
                    dismiss()
                }
            }
            Button("取消", role: .cancel) { }
        }
    }

    private func hydrate() {
        guard let member else { return }
        name = member.name
        avatar = member.avatar
    }
}
