import Foundation

/* 与 Cloudflare 端 functions/api/[[path]].js 的返回结构严格对应。
   字段名一律按服务端 JSON 原样写，只有 Swift 关键字冲突的地方
   （task 的 repeat）用 CodingKeys 映射，不做别名联想。 */

struct FamilySettings: Codable, Equatable {
    var requireApproval: Bool
    var dailyGoal: Int
    var theme: String

    static let fallback = FamilySettings(requireApproval: false, dailyGoal: 12, theme: "paper")

    var themeName: ThemeName {
        ThemeName(rawValue: theme) ?? .paper
    }
}

enum ThemeName: String, CaseIterable, Identifiable {
    case paper
    case bright
    case dark

    var id: String { rawValue }

    var label: String {
        switch self {
        case .paper: return "米纸"
        case .bright: return "明亮"
        case .dark: return "夜间"
        }
    }
}

struct Family: Codable, Equatable {
    let id: String
    var name: String
    var settings: FamilySettings
}

struct Member: Codable, Identifiable, Equatable {
    let id: String
    var name: String
    var avatar: String
    var sort: Int
}

struct ChoreTask: Codable, Identifiable, Equatable {
    let id: String
    var name: String
    var icon: String
    var cat: String
    var points: Int
    var repeatRule: String
    var forceApproval: Bool
    var sort: Int

    enum CodingKeys: String, CodingKey {
        case id, name, icon, cat, points
        case repeatRule = "repeat"
        case forceApproval, sort
    }
}

struct Reward: Codable, Identifiable, Equatable {
    let id: String
    var name: String
    var icon: String
    var cost: Int
    var sort: Int
}

struct ScoreRecord: Codable, Identifiable, Equatable {
    let id: String
    var memberId: String
    var memberName: String
    var taskId: String
    var title: String
    var icon: String
    var points: Int
    var kind: String
    var status: String
    var dayKey: String
    var note: String
    var createdAt: Int64

    var isPending: Bool { status == "pending" }
    var isRejected: Bool { status == "rejected" }
    var isDone: Bool { status == "done" }
    var dayLabel: String { DayKey.display(dayKey) }
}

struct StreakInfo: Codable, Equatable {
    var streak: Int
    var today: Bool
    var carried: Int?

    static let empty = StreakInfo(streak: 0, today: false, carried: 0)
}

struct Snapshot: Codable {
    var role: String
    var family: Family
    var members: [Member]
    var tasks: [ChoreTask]
    var rewards: [Reward]
    var records: [ScoreRecord]
    var scores: [String: Int]
    var streaks: [String: StreakInfo]
    var serverNow: Int64

    func score(of member: Member) -> Int { scores[member.id] ?? 0 }
    func streak(of member: Member) -> StreakInfo { streaks[member.id] ?? .empty }

    func pendingRecords() -> [ScoreRecord] { records.filter { $0.isPending } }

    func todayRecords() -> [ScoreRecord] { records.filter { $0.dayKey == DayKey.today() } }

    func todayEarned() -> Int {
        records.filter { $0.isDone && $0.dayKey == DayKey.today() }.reduce(0) { $0 + $1.points }
    }

    func member(withId id: String) -> Member? { members.first { $0.id == id } }
}

struct LoginResult: Codable {
    let token: String
    let role: String
    let created: Bool
    let family: Family
}

struct RecordCreateResult: Codable {
    let record: ScoreRecord
    let bonus: StreakBonus?
    let score: Int
    let streak: StreakInfo
}

struct RecordPatchResult: Codable {
    let status: String
    let score: Int
    let streak: StreakInfo?
    let bonus: StreakBonus?
}

struct RecordDeleteResult: Codable {
    let score: Int
}

struct StreakBonus: Codable, Equatable {
    let label: String
    let points: Int
    let days: Int
}

struct TaskResult: Codable { let task: ChoreTask }
struct RewardResult: Codable { let reward: Reward }
struct MemberResult: Codable { let member: Member }
struct SettingsResult: Codable { let settings: FamilySettings }
struct ChangeKeyResult: Codable { let token: String; let message: String }
struct DeleteResult: Codable { let deleted: String }

struct ApiErrorBody: Codable, Equatable {
    let code: String
    let message: String
}

/* 服务端所有响应都是 { ok, data } 或 { ok, error } 两种形状，
   这里用一个泛型信封拆开，避免每处都写 JSONDecoder 样板。 */
struct ApiEnvelope<T: Decodable>: Decodable {
    let ok: Bool
    let data: T?
    let error: ApiErrorBody?
}

enum Category: String, CaseIterable, Identifiable {
    case life
    case chore
    case study
    case kindness

    var id: String { rawValue }

    var label: String {
        switch self {
        case .life: return "生活习惯"
        case .chore: return "家务"
        case .study: return "学习"
        case .kindness: return "待人"
        }
    }

    var order: Int {
        switch self {
        case .life: return 0
        case .chore: return 1
        case .study: return 2
        case .kindness: return 3
        }
    }
}

enum RepeatRule: String, CaseIterable, Identifiable {
    case daily
    case weekly
    case once

    var id: String { rawValue }

    var label: String {
        switch self {
        case .daily: return "每天"
        case .weekly: return "每周"
        case .once: return "一次"
        }
    }
}

enum RecordKind: String {
    case earn
    case reward
    case makeup
    case adjust
    case bonus
}
