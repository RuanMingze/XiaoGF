import SwiftUI

/// 所有底部弹层的统一外壳：拖动条 + 标题 + 玻璃背景。
struct SheetShell<Content: View>: View {
    let title: String
    var subtitle: String? = nil
    @ViewBuilder var content: () -> Content

    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: 12) {
            Capsule()
                .fill(theme.inkTertiary.opacity(0.35))
                .frame(width: 36, height: 4)
                .padding(.top, 8)

            VStack(spacing: 3) {
                Text(title)
                    .font(.xgf(17, .bold))
                    .foregroundStyle(theme.ink)
                if let subtitle {
                    Text(subtitle)
                        .font(.xgf(11.5))
                        .foregroundStyle(theme.inkTertiary)
                        .multilineTextAlignment(.center)
                }
            }

            content()
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 18)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(ZStack { AppBackground(); theme.background.opacity(0.32) })
    }
}

struct FieldBox<Content: View>: View {
    @ViewBuilder var content: () -> Content
    @Environment(\.theme) private var theme

    var body: some View {
        content()
            .font(.xgf(14))
            .foregroundStyle(theme.ink)
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(theme.surface.opacity(0.92)))
            .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(theme.line, lineWidth: 1))
    }
}

// MARK: - 手动加减分

struct AdjustSheet: View {
    @ObservedObject var store: SessionStore
    let member: Member

    @Environment(\.theme) private var theme
    @State private var sign: Int = 1
    @State private var amount: Int = 1
    @State private var reason: String = ""
    @State private var busy = false

    private let quickValues = [1, 2, 3, 5, 10]

    private var valid: Bool {
        amount > 0 && !reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        SheetShell(title: "给 \(member.name) 加减分", subtitle: "写清原因，孩子端也能看到这条") {
            VStack(spacing: 14) {
                HStack(spacing: 8) {
                    signButton(title: "加分", value: 1)
                    signButton(title: "扣分", value: -1)
                    Spacer()
                    Text("\(sign > 0 ? "+" : "-")\(amount)")
                        .font(.xgf(20, .bold))
                        .foregroundStyle(sign > 0 ? theme.accent : theme.warn)
                        .contentTransition(.numericText())
                }

                HStack(spacing: 8) {
                    ForEach(quickValues, id: \.self) { value in
                        Button {
                            amount = value
                        } label: {
                            Text("\(value)")
                                .font(.xgf(13, .semibold))
                                .foregroundStyle(amount == value ? theme.onAccent : theme.inkSecondary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .background(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(amount == value ? theme.accent : theme.surface.opacity(0.7))
                                )
                        }
                        .buttonStyle(PressableStyle())
                    }
                }

                Stepper("自定义分数", value: $amount, in: 1...999)
                    .font(.xgf(12))
                    .foregroundStyle(theme.inkSecondary)
                    .tint(theme.accent)

                FieldBox {
                    TextField("原因，比如：主动帮妹妹整理书包", text: $reason)
                        .onChange(of: reason) { _, value in
                            if value.count > 40 { reason = String(value.prefix(40)) }
                        }
                }

                PrimaryButton(title: "确认\(sign > 0 ? "加分" : "扣分")", enabled: valid, busy: busy) {
                    busy = true
                    let points = sign * amount
                    Task {
                        await store.adjust(member: member, points: points, title: reason, icon: sign > 0 ? "✨" : "⚖️")
                        await MainActor.run { busy = false }
                    }
                }
            }
        }
    }

    private func signButton(title: String, value: Int) -> some View {
        let active = sign == value
        return Button {
            sign = value
        } label: {
            Text(title)
                .font(.xgf(13, .semibold))
                .foregroundStyle(active ? theme.onAccent : theme.inkSecondary)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(
                    Capsule().fill(active ? (value > 0 ? theme.accent : theme.warn) : theme.surface.opacity(0.7))
                )
        }
        .buttonStyle(PressableStyle())
    }
}

// MARK: - 补记

struct MakeupSheet: View {
    @ObservedObject var store: SessionStore
    let member: Member

    @Environment(\.theme) private var theme
    @State private var taskId: String = ""
    @State private var dayOffset: Int = 1
    @State private var note: String = ""
    @State private var busy = false

    private var selectedTask: ChoreTask? {
        store.tasks.first { $0.id == taskId }
    }

    private var dayKey: String { DayKey.shift(DayKey.today(), by: -dayOffset) }

    private var offsets: [(Int, String)] {
        (1...7).map { ($0, DayKey.display(DayKey.shift(DayKey.today(), by: -$0))) }
    }

    var body: some View {
        SheetShell(title: "补记一件事", subtitle: "给 \(member.name) 补上之前忘了记的") {
            ScrollView {
                VStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("哪件事")
                            .font(.xgf(11.5, .semibold))
                            .foregroundStyle(theme.inkSecondary)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 8)], spacing: 8) {
                            ForEach(store.tasks) { task in
                                Button {
                                    taskId = task.id
                                } label: {
                                    HStack(spacing: 8) {
                                        Text(task.icon)
                                            .font(.system(size: 16))
                                        Text(task.name)
                                            .font(.xgf(12, .medium))
                                            .foregroundStyle(taskId == task.id ? theme.onAccent : theme.ink)
                                            .lineLimit(1)
                                        Spacer(minLength: 0)
                                    }
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 9)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .fill(taskId == task.id ? theme.accent : theme.surface.opacity(0.7))
                                    )
                                }
                                .buttonStyle(PressableStyle())
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("补哪一天")
                            .font(.xgf(11.5, .semibold))
                            .foregroundStyle(theme.inkSecondary)
                        Picker("日期", selection: $dayOffset) {
                            ForEach(offsets, id: \.0) { item in
                                Text(item.1).tag(item.0)
                            }
                        }
                        .pickerStyle(.segmented)
                    }

                    FieldBox {
                        TextField("备注，可留空", text: $note)
                            .onChange(of: note) { _, value in
                                if value.count > 60 { note = String(value.prefix(60)) }
                            }
                    }

                    if let task = selectedTask {
                        Text("补记会进待确认，确认后 \(task.points) 分才入账")
                            .font(.xgf(11))
                            .foregroundStyle(theme.inkTertiary)
                    }

                    PrimaryButton(title: "提交补记", enabled: selectedTask != nil, busy: busy) {
                        guard let task = selectedTask else { return }
                        busy = true
                        Task {
                            await store.makeUp(task: task, member: member, dayKey: dayKey, note: note)
                            await MainActor.run { busy = false }
                        }
                    }
                }
                .padding(.bottom, 8)
            }
        }
    }
}

// MARK: - 孩子详情

struct MemberDetailSheet: View {
    @ObservedObject var store: SessionStore
    let member: Member

    @Environment(\.theme) private var theme
    @State private var showAdjust = false
    @State private var showMakeup = false

    private var records: [ScoreRecord] {
        (store.snapshot?.records ?? []).filter { $0.memberId == member.id }.prefix(8).map { $0 }
    }

    var body: some View {
        SheetShell(title: "\(member.avatar) \(member.name)") {
            VStack(spacing: 14) {
                HStack(spacing: 0) {
                    infoCell(title: "积分", value: "\(store.score(member))")
                    Rectangle().fill(theme.line.opacity(0.6)).frame(width: 1, height: 26)
                    infoCell(title: "连续", value: "\(store.streak(member).streak) 天")
                    Rectangle().fill(theme.line.opacity(0.6)).frame(width: 1, height: 26)
                    infoCell(title: "待确认", value: "\(pendingCount) 条")
                }
                .padding(.vertical, 4)

                HStack(spacing: 10) {
                    SecondaryButton(title: "加减分") { showAdjust = true }
                    SecondaryButton(title: "补记") { showMakeup = true }
                }

                if !records.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("最近 8 条")
                            .font(.xgf(11.5, .semibold))
                            .foregroundStyle(theme.inkSecondary)
                        ScrollView {
                            VStack(spacing: 8) {
                                ForEach(records) { record in
                                    RecordLine(record: record)
                                }
                            }
                        }
                        .frame(maxHeight: 220)
                    }
                }
            }
        }
        .sheet(isPresented: $showAdjust) {
            AdjustSheet(store: store, member: member)
                .presentationDetents([.height(420)])
                .presentationBackground(.clear)
        }
        .sheet(isPresented: $showMakeup) {
            MakeupSheet(store: store, member: member)
                .presentationDetents([.large])
                .presentationBackground(.clear)
        }
    }

    private var pendingCount: Int {
        (store.snapshot?.pendingRecords() ?? []).filter { $0.memberId == member.id }.count
    }

    private func infoCell(title: String, value: String) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.xgf(16, .bold))
                .foregroundStyle(theme.ink)
            Text(title)
                .font(.xgf(10.5))
                .foregroundStyle(theme.inkTertiary)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - 任务编辑

struct TaskEditSheet: View {
    @ObservedObject var store: SessionStore
    let task: ChoreTask?

    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss

    @State private var name: String
    @State private var icon: String
    @State private var cat: Category
    @State private var points: Int
    @State private var repeatRule: RepeatRule
    @State private var forceApproval: Bool
    @State private var busy = false
    @State private var showDeleteConfirm = false

    private let emojiChoices = ["🧹", "🪥", "🛏️", "🎒", "📘", "✍️", "🧼", "🗑️", "🪴", "🧸", "🥢", "👕", "🎨", "🎹", "🏃", "⭐"]

    init(store: SessionStore, task: ChoreTask?) {
        self.store = store
        self.task = task
        _name = State(initialValue: task?.name ?? "")
        _icon = State(initialValue: task?.icon ?? "🧹")
        _cat = State(initialValue: Category(rawValue: task?.cat ?? "chore") ?? .chore)
        _points = State(initialValue: task?.points ?? 1)
        _repeatRule = State(initialValue: RepeatRule(rawValue: task?.repeatRule ?? "daily") ?? .daily)
        _forceApproval = State(initialValue: task?.forceApproval ?? false)
    }

    private var valid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !icon.isEmpty
    }

    var body: some View {
        SheetShell(title: task == nil ? "加一件事" : "改这件事") {
            ScrollView {
                VStack(spacing: 14) {
                    HStack(spacing: 10) {
                        FieldBox {
                            TextField("图标", text: $icon)
                                .frame(width: 40)
                                .multilineTextAlignment(.center)
                                .onChange(of: icon) { _, value in
                                    if value.count > 2 { icon = String(value.prefix(2)) }
                                }
                        }
                        FieldBox {
                            TextField("比如：自己收拾书包", text: $name)
                                .onChange(of: name) { _, value in
                                    if value.count > 24 { name = String(value.prefix(24)) }
                                }
                        }
                    }

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 7) {
                            ForEach(emojiChoices, id: \.self) { item in
                                Button {
                                    icon = item
                                } label: {
                                    Text(item)
                                        .font(.system(size: 18))
                                        .frame(width: 36, height: 36)
                                        .background(
                                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                .fill(icon == item ? theme.accent.opacity(0.18) : theme.surface.opacity(0.7))
                                        )
                                }
                                .buttonStyle(PressableStyle())
                            }
                        }
                        .padding(.vertical, 2)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("分类")
                            .font(.xgf(11.5, .semibold))
                            .foregroundStyle(theme.inkSecondary)
                        Picker("分类", selection: $cat) {
                            ForEach(Category.allCases) { item in
                                Text(item.label).tag(item)
                            }
                        }
                        .pickerStyle(.segmented)
                    }

                    HStack {
                        Text("分值")
                            .font(.xgf(13, .medium))
                            .foregroundStyle(theme.ink)
                        Spacer()
                        Text("\(points) 分")
                            .font(.xgf(14, .bold))
                            .foregroundStyle(theme.accent)
                            .contentTransition(.numericText())
                    }
                    Stepper("分值", value: $points, in: 1...50)
                        .labelsHidden()
                        .tint(theme.accent)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("多久做一次")
                            .font(.xgf(11.5, .semibold))
                            .foregroundStyle(theme.inkSecondary)
                        Picker("重复", selection: $repeatRule) {
                            ForEach(RepeatRule.allCases) { item in
                                Text(item.label).tag(item)
                            }
                        }
                        .pickerStyle(.segmented)
                    }

                    Toggle(isOn: $forceApproval) {
                        Text("这件事要家长确认")
                            .font(.xgf(13))
                            .foregroundStyle(theme.ink)
                    }
                    .tint(theme.accent)

                    PrimaryButton(title: task == nil ? "加进清单" : "保存", enabled: valid, busy: busy) {
                        save()
                    }

                    if task != nil {
                        Button {
                            showDeleteConfirm = true
                        } label: {
                            Text("删除这件事")
                                .font(.xgf(12.5, .semibold))
                                .foregroundStyle(theme.warn)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .glassSurface(cornerRadius: Metric.radiusSmall, tint: theme.warn.opacity(0.10))
                        }
                        .buttonStyle(PressableStyle())
                    }
                }
                .padding(.bottom, 8)
            }
        }
        .alert("删除后这条清单就没了", isPresented: $showDeleteConfirm) {
            Button("删除", role: .destructive) {
                guard let task else { return }
                Task {
                    await store.deleteTask(task)
                    await MainActor.run { dismiss() }
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("如果已经有记录，服务端会拒绍删除，避免历史断档。")
        }
    }

    private func save() {
        busy = true
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        Task {
            do {
                try await store.saveTask(
                    task, name: trimmed, icon: icon, cat: cat,
                    points: points, repeatRule: repeatRule, forceApproval: forceApproval
                )
                await MainActor.run {
                    busy = false
                    dismiss()
                }
            } catch {
                await MainActor.run { busy = false }
            }
        }
    }
}

// MARK: - 奖励编辑

struct RewardEditSheet: View {
    @ObservedObject var store: SessionStore
    let reward: Reward?

    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss

    @State private var name: String
    @State private var icon: String
    @State private var cost: Int
    @State private var busy = false
    @State private var showDeleteConfirm = false

    private let emojiChoices = ["🎁", "🍦", "🎬", "🎮", "📚", "🍪", "🚲", "🎡", "🧩", "🎨"]

    init(store: SessionStore, reward: Reward?) {
        self.store = store
        self.reward = reward
        _name = State(initialValue: reward?.name ?? "")
        _icon = State(initialValue: reward?.icon ?? "🎁")
        _cost = State(initialValue: reward?.cost ?? 10)
    }

    private var valid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && cost > 0
    }

    var body: some View {
        SheetShell(title: reward == nil ? "加一个奖励" : "改这个奖励") {
            VStack(spacing: 14) {
                HStack(spacing: 10) {
                    FieldBox {
                        TextField("图标", text: $icon)
                            .frame(width: 40)
                            .multilineTextAlignment(.center)
                    }
                    FieldBox {
                        TextField("比如：看动画片 15 分钟", text: $name)
                            .onChange(of: name) { _, value in
                                if value.count > 24 { name = String(value.prefix(24)) }
                            }
                    }
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(emojiChoices, id: \.self) { item in
                            Button {
                                icon = item
                            } label: {
                                Text(item)
                                    .font(.system(size: 18))
                                    .frame(width: 36, height: 36)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .fill(icon == item ? theme.accent.opacity(0.18) : theme.surface.opacity(0.7))
                                    )
                            }
                            .buttonStyle(PressableStyle())
                        }
                    }
                }

                HStack {
                    Text("需要多少分")
                        .font(.xgf(13, .medium))
                        .foregroundStyle(theme.ink)
                    Spacer()
                    Text("\(cost) 分")
                        .font(.xgf(14, .bold))
                        .foregroundStyle(theme.accent)
                        .contentTransition(.numericText())
                }
                Stepper("分数", value: $cost, in: 1...999, step: 5)
                    .labelsHidden()
                    .tint(theme.accent)

                PrimaryButton(title: reward == nil ? "加进奖励" : "保存", enabled: valid, busy: busy) {
                    save()
                }

                if reward != nil {
                    Button {
                        showDeleteConfirm = true
                    } label: {
                        Text("删除这个奖励")
                            .font(.xgf(12.5, .semibold))
                            .foregroundStyle(theme.warn)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .glassSurface(cornerRadius: Metric.radiusSmall, tint: theme.warn.opacity(0.10))
                    }
                    .buttonStyle(PressableStyle())
                }
                Spacer(minLength: 0)
            }
        }
        .alert("删除后这个奖励就没了", isPresented: $showDeleteConfirm) {
            Button("删除", role: .destructive) {
                guard let reward else { return }
                Task {
                    await store.deleteReward(reward)
                    await MainActor.run { dismiss() }
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("已经兑换过的奖励服务端会拒绍删除。")
        }
    }

    private func save() {
        busy = true
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        Task {
            do {
                try await store.saveReward(reward, name: trimmed, icon: icon, cost: cost)
                await MainActor.run {
                    busy = false
                    dismiss()
                }
            } catch {
                await MainActor.run { busy = false }
            }
        }
    }
}

// MARK: - 孩子档案编辑

struct MemberEditSheet: View {
    @ObservedObject var store: SessionStore
    let member: Member?

    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss

    @State private var name: String
    @State private var avatar: String
    @State private var busy = false
    @State private var showDeleteConfirm = false

    private let avatars = ["🐣", "🐰", "🐻", "🦊", "🐼", "🐯", "🐸", "🦄", "🐶", "🐱"]

    init(store: SessionStore, member: Member?) {
        self.store = store
        self.member = member
        _name = State(initialValue: member?.name ?? "")
        _avatar = State(initialValue: member?.avatar ?? "🐣")
    }

    private var valid: Bool { !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        SheetShell(title: member == nil ? "加一个孩子" : "改这个孩子") {
            VStack(spacing: 14) {
                FieldBox {
                    TextField("孩子叫什么", text: $name)
                        .onChange(of: name) { _, value in
                            if value.count > 12 { name = String(value.prefix(12)) }
                        }
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(avatars, id: \.self) { item in
                            Button {
                                avatar = item
                            } label: {
                                Text(item)
                                    .font(.system(size: 20))
                                    .frame(width: 40, height: 40)
                                    .background(
                                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                                            .fill(avatar == item ? theme.accent.opacity(0.18) : theme.surface.opacity(0.7))
                                    )
                            }
                            .buttonStyle(PressableStyle())
                        }
                    }
                }

                PrimaryButton(title: member == nil ? "加进来" : "保存", enabled: valid, busy: busy) {
                    save()
                }

                if member != nil {
                    Button {
                        showDeleteConfirm = true
                    } label: {
                        Text("删除这个档案")
                            .font(.xgf(12.5, .semibold))
                            .foregroundStyle(theme.warn)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .glassSurface(cornerRadius: Metric.radiusSmall, tint: theme.warn.opacity(0.10))
                    }
                    .buttonStyle(PressableStyle())
                }
                Spacer(minLength: 0)
            }
        }
        .alert("删除这个孩子档案？", isPresented: $showDeleteConfirm) {
            Button("删除", role: .destructive) {
                guard let member else { return }
                Task {
                    await store.deleteMember(member)
                    await MainActor.run { dismiss() }
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("至少留一个档案；已有记录的孩子删不掉，改名字就行。")
        }
    }

    private func save() {
        busy = true
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        Task {
            do {
                try await store.saveMember(member, name: trimmed, avatar: avatar)
                await MainActor.run {
                    busy = false
                    dismiss()
                }
            } catch {
                await MainActor.run { busy = false }
            }
        }
    }
}
