import SwiftUI

struct ChildTasksView: View {
    @ObservedObject var store: SessionStore

    @Environment(\.theme) private var theme
    @AppStorage("xgf.native.memberId") private var memberId: String = ""
    @State private var filter: Category?

    private var member: Member? {
        if let match = store.members.first(where: { $0.id == memberId }) { return match }
        return store.members.first
    }

    private var grouped: [(Category, [ChoreTask])] {
        let source = store.tasks
        return Category.allCases.compactMap { cat in
            let items = source.filter { $0.cat == cat.rawValue }
            return items.isEmpty ? nil : (cat, items)
        }
    }

    private var visible: [(Category, [ChoreTask])] {
        guard let filter else { return grouped }
        return grouped.filter { $0.0 == filter }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Metric.sectionSpacing) {
                header
                chips
                if visible.isEmpty {
                    GlassCard(cornerRadius: Metric.radiusMedium) {
                        EmptyState(icon: "📋", title: "这一组还没有事情", detail: "家长可以在家长端把这个类别加几条")
                    }
                } else {
                    ForEach(visible, id: \.0) { pair in
                        categorySection(pair.0, pair.1)
                    }
                }
            }
            .padding(.horizontal, Metric.gutter)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
        .scrollIndicators(.hidden)
        .refreshable { await store.refresh(showErrors: true) }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 3) {
                Text("做事情")
                    .font(.xgf(22, .bold))
                    .foregroundStyle(theme.ink)
                Text("点一下就行，不用再确认")
                    .font(.xgf(11.5))
                    .foregroundStyle(theme.inkTertiary)
            }
            Spacer()
            MemberPickerBar(store: store)
        }
    }

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip(title: "全部", active: filter == nil) {
                    filter = nil
                }
                ForEach(Category.allCases) { cat in
                    chip(title: cat.label, active: filter == cat) {
                        filter = filter == cat ? nil : cat
                    }
                }
            }
            .padding(.horizontal, 2)
            .padding(.vertical, 2)
        }
    }

    private func chip(title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.xgf(12, .semibold))
                .foregroundStyle(active ? theme.onAccent : theme.inkSecondary)
                .padding(.horizontal, 13)
                .padding(.vertical, 7)
                .background(
                    Capsule().fill(active ? theme.accent : theme.surface.opacity(0.6))
                )
                .overlay(
                    Capsule().strokeBorder(active ? Color.clear : theme.line, lineWidth: 1)
                )
        }
        .buttonStyle(PressableStyle())
    }

    private func categorySection(_ cat: Category, _ items: [ChoreTask]) -> some View {
        VStack(spacing: 10) {
            SectionHeader(title: cat.label, trailing: "\(items.count) 件")
            GlassGroup(spacing: 10) {
                VStack(spacing: Metric.rowSpacing) {
                    ForEach(items) { task in
                        TaskTapRow(store: store, task: task, member: member)
                    }
                }
            }
        }
    }
}
