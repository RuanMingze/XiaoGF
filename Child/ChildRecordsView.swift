import SwiftUI

struct ChildRecordsView: View {
    @ObservedObject var store: SessionStore

    @Environment(\.theme) private var theme
    @AppStorage("xgf.native.memberId") private var memberId: String = ""

    private var member: Member? {
        if let match = store.members.first(where: { $0.id == memberId }) { return match }
        return store.members.first
    }

    private var records: [ScoreRecord] {
        guard let member, let snapshot = store.snapshot else { return [] }
        return snapshot.records.filter { $0.memberId == member.id }
    }

    private var sections: [(String, [ScoreRecord])] {
        let grouped = Dictionary(grouping: records) { $0.dayKey }
        return grouped.keys.sorted(by: >).map { key in
            (key, grouped[key]?.sorted { $0.createdAt > $1.createdAt } ?? [])
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Metric.sectionSpacing) {
                header
                summary
                if sections.isEmpty {
                    GlassCard(cornerRadius: Metric.radiusMedium) {
                        EmptyState(icon: "🧾", title: "还没有记录", detail: "做一件事就会出现在这里")
                    }
                } else {
                    ForEach(sections, id: \.0) { section in
                        daySection(key: section.0, items: section.1)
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
                Text("记录")
                    .font(.xgf(22, .bold))
                    .foregroundStyle(theme.ink)
                Text("每一笔都在这里，家长删不掉的只有历史")
                    .font(.xgf(11.5))
                    .foregroundStyle(theme.inkTertiary)
            }
            Spacer()
            MemberPickerBar(store: store)
        }
    }

    private var scoreValue: Int {
        guard let member else { return 0 }
        return store.score(member)
    }

    private var summary: some View {
        let count = records.filter { $0.isDone }.count
        return GlassCard(cornerRadius: Metric.radiusMedium, padding: 14) {
            HStack(spacing: 0) {
                summaryColumn(title: "累计积分", value: "\(scoreValue)")
                Rectangle().fill(theme.line.opacity(0.6)).frame(width: 1, height: 22)
                summaryColumn(title: "记账笔数", value: "\(count)")
                Rectangle().fill(theme.line.opacity(0.6)).frame(width: 1, height: 22)
                summaryColumn(title: "本周净分", value: "\(weekTotal)")
            }
        }
    }

    private var weekTotal: Int {
        let week = DayKey.weekKey(of: DayKey.today())
        return records.filter { $0.isDone && DayKey.weekKey(of: $0.dayKey) == week }
            .reduce(0) { $0 + $1.points }
    }

    private func summaryColumn(title: String, value: String) -> some View {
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

    private func daySection(key: String, items: [ScoreRecord]) -> some View {
        let dayTotal = items.filter { $0.isDone }.reduce(0) { $0 + $1.points }
        return VStack(spacing: 10) {
            SectionHeader(
                title: DayKey.display(key),
                trailing: dayTotal == 0 ? nil : (dayTotal > 0 ? "+\(dayTotal)" : "\(dayTotal)")
            )
            VStack(spacing: Metric.rowSpacing) {
                ForEach(items) { item in
                    RecordLine(record: item)
                }
            }
        }
    }
}
