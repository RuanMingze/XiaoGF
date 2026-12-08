import Foundation
import SwiftUI

/* 全局数据与动作的唯一入口。
   - 会话在钥匙串，快照在缓存，界面只读 @Published。
   - 每一次写操作都走「先改本地、立即重绘、再发请求、失败回滚」，
     这是孩子端点击后不等网络的关键，与 H5 版的乐观更新口径一致。 */

@MainActor
final class SessionStore: ObservableObject {
    @Published private(set) var session: StoredSession?
    @Published private(set) var snapshot: Snapshot?
    @Published private(set) var isRefreshing = false
    @Published private(set) var banner: Banner?
    @Published private(set) var busyKeys: Set<String> = []

    struct Banner: Equatable, Identifiable {
        enum Kind { case info, success, failure }
        let id = UUID()
        let kind: Kind
        let text: String
    }

    enum Role: String {
        case admin
        case child

        var title: String { self == .admin ? "家长端" : "孩子端" }
    }

    private(set) var requiredRole: Role = .child

    init(requiredRole: Role) {
        self.requiredRole = requiredRole
        if let stored = SessionVault.load(), stored.role == requiredRole.rawValue {
            session = stored
            snapshot = Self.loadCachedSnapshot()
            if let cached = snapshot {
                if cached.members.isEmpty {
                    snapshot = nil
                }
            }
        }
    }

    // MARK: - 派生状态

    var isSignedIn: Bool { session != nil }

    var familyName: String { snapshot?.family.name ?? session?.familyName ?? "" }

    var settings: FamilySettings { snapshot?.family.settings ?? .fallback }

    var members: [Member] { snapshot?.members ?? [] }

    var tasks: [ChoreTask] { snapshot?.tasks ?? [] }

    var rewards: [Reward] { snapshot?.rewards ?? [] }

    var activeMember: Member? {
        guard let snapshot else { return nil }
        if let first = snapshot.members.first { return first }
        return nil
    }

    func score(_ member: Member) -> Int { snapshot?.score(of: member) ?? 0 }

    func streak(_ member: Member) -> StreakInfo { snapshot?.streak(of: member) ?? .empty }

    func isDoneToday(task: ChoreTask, member: Member) -> Bool {
        guard let snapshot else { return false }
        let today = DayKey.today()
        return snapshot.records.contains {
            $0.taskId == task.id && $0.memberId == member.id && $0.dayKey == today && $0.isDone
        }
    }

    func pendingCount() -> Int { snapshot?.pendingRecords().count ?? 0 }

    func showBanner(_ text: String, kind: Banner.Kind = .info) {
        let banner = Banner(kind: kind, text: text)
        self.banner = banner
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            if self.banner?.id == banner.id {
                self.banner = nil
            }
        }
    }

    // MARK: - 会话

    func signIn(family: String, key: String) async throws {
        guard let baseURL = AppConfig.baseURL else { throw APIError.badURL }
        let result = try await APIClient.login(
            baseURL: baseURL,
            family: family,
            key: key,
            role: requiredRole.rawValue
        )
        let stored = StoredSession(
            token: result.token,
            familyId: result.family.id,
            familyName: result.family.name,
            role: result.role,
            savedAt: Int64(Date().timeIntervalSince1970 * 1000)
        )
        SessionVault.save(stored)
        session = stored
        await refresh(showErrors: false)
        if result.created {
            showBanner("新家庭建好了，任务和奖励已自动铺好", kind: .success)
        }
    }

    func signOut() {
        SessionVault.clear()
        session = nil
        snapshot = nil
        Self.clearCachedSnapshot()
    }

    func recoverFromUnauthorized() {
        signOut()
        showBanner("登录失效了，请重新配对", kind: .failure)
    }

    // MARK: - 读

    func refresh(showErrors: Bool = true) async {
        guard let session else { return }
        guard let baseURL = AppConfig.baseURL else {
            if showErrors { showBanner("服务器地址无效", kind: .failure) }
            return
        }
        isRefreshing = true
        defer { isRefreshing = false }
        let client = APIClient(baseURL: baseURL, token: session.token)
        do {
            let fresh = try await client.snapshot()
            snapshot = fresh
            Self.saveCachedSnapshot(fresh)
        } catch let error as APIError {
            if error == .unauthorized {
                recoverFromUnauthorized()
                return
            }
            if showErrors {
                showBanner(error.errorDescription ?? "刷新失败", kind: .failure)
            }
        } catch {
            if showErrors {
                showBanner("刷新失败：\(error.localizedDescription)", kind: .failure)
            }
        }
    }

    // MARK: - 写：孩子端

    func complete(task: ChoreTask, member: Member) async {
        let key = "task:\(task.id):\(member.id)"
        guard !busyKeys.contains(key) else { return }
        busyKeys.insert(key)
        defer { busyKeys.remove(key) }

        let optimistic = ScoreRecord(
            id: "local-\(UUID().uuidString)",
            memberId: member.id,
            memberName: member.name,
            taskId: task.id,
            title: task.name,
            icon: task.icon,
            points: task.points,
            kind: RecordKind.earn.rawValue,
            status: "pending",
            dayKey: DayKey.today(),
            note: "",
            createdAt: Int64(Date().timeIntervalSince1970 * 1000)
        )
        let needsApproval = task.forceApproval || settings.requireApproval

        applyLocal { snapshot in
            var records = snapshot.records
            records.insert(optimistic, at: 0)
            snapshot.records = records
            if !needsApproval {
                snapshot.scores[member.id, default: 0] += task.points
            }
        }

        guard let baseURL = AppConfig.baseURL, let token = session?.token else {
            rollback(optimistic.id, memberId: member.id, points: needsApproval ? 0 : task.points)
            return
        }
        let client = APIClient(baseURL: baseURL, token: token)
        do {
            let result = try await client.createRecord(memberId: member.id, kind: .earn, taskId: task.id)
            applyLocal { snapshot in
                snapshot.records.removeAll { $0.id == optimistic.id }
                snapshot.records.insert(result.record, at: 0)
                snapshot.scores[member.id] = result.score
                snapshot.streaks[member.id] = result.streak
            }
            if let bonus = result.bonus {
                showBanner("\(bonus.label)，额外 +\(bonus.points) 分", kind: .success)
            } else if result.record.status == "pending" {
                showBanner("已提交，等家长确认", kind: .info)
            } else {
                showBanner("记上了，+\(result.record.points) 分", kind: .success)
            }
        } catch let error as APIError {
            rollback(optimistic.id, memberId: member.id, points: needsApproval ? 0 : task.points)
            if error == .unauthorized {
                recoverFromUnauthorized()
            } else {
                showBanner(error.errorDescription ?? "没记上", kind: .failure)
            }
        } catch {
            rollback(optimistic.id, memberId: member.id, points: needsApproval ? 0 : task.points)
            showBanner("没记上：\(error.localizedDescription)", kind: .failure)
        }
    }

    func requestReward(_ reward: Reward, member: Member) async {
        let key = "reward:\(reward.id):\(member.id)"
        guard !busyKeys.contains(key) else { return }
        busyKeys.insert(key)
        defer { busyKeys.remove(key) }

        let optimistic = ScoreRecord(
            id: "local-\(UUID().uuidString)",
            memberId: member.id,
            memberName: member.name,
            taskId: "",
            title: reward.name,
            icon: reward.icon,
            points: -reward.cost,
            kind: RecordKind.reward.rawValue,
            status: "pending",
            dayKey: DayKey.today(),
            note: "",
            createdAt: Int64(Date().timeIntervalSince1970 * 1000)
        )
        applyLocal { snapshot in
            var records = snapshot.records
            records.insert(optimistic, at: 0)
            snapshot.records = records
        }

        guard let baseURL = AppConfig.baseURL, let token = session?.token else {
            rollback(optimistic.id)
            return
        }
        let client = APIClient(baseURL: baseURL, token: token)
        do {
            let result = try await client.createRecord(
                memberId: member.id,
                kind: .reward,
                rewardId: reward.id
            )
            applyLocal { snapshot in
                snapshot.records.removeAll { $0.id == optimistic.id }
                snapshot.records.insert(result.record, at: 0)
                snapshot.scores[member.id] = result.score
                snapshot.streaks[member.id] = result.streak
            }
            showBanner(result.record.isDone ? "兑换好了，-\(reward.cost) 分" : "兑换申请已发出，等家长确认", kind: .info)
        } catch let error as APIError {
            rollback(optimistic.id)
            if error == .unauthorized {
                recoverFromUnauthorized()
            } else {
                showBanner(error.errorDescription ?? "兑换没发出去", kind: .failure)
            }
        } catch {
            rollback(optimistic.id)
            showBanner("兑换没发出去：\(error.localizedDescription)", kind: .failure)
        }
    }

    // MARK: - 写：家长端

    func adjust(member: Member, points: Int, title: String, icon: String) async {
        guard points != 0 else {
            showBanner("分数不能是 0", kind: .failure)
            return
        }
        let key = "adjust:\(member.id)"
        guard !busyKeys.contains(key) else { return }
        busyKeys.insert(key)
        defer { busyKeys.remove(key) }

        let optimistic = ScoreRecord(
            id: "local-\(UUID().uuidString)",
            memberId: member.id,
            memberName: member.name,
            taskId: "",
            title: title,
            icon: icon,
            points: points,
            kind: RecordKind.adjust.rawValue,
            status: "pending",
            dayKey: DayKey.today(),
            note: "",
            createdAt: Int64(Date().timeIntervalSince1970 * 1000)
        )
        applyLocal { snapshot in
            var records = snapshot.records
            records.insert(optimistic, at: 0)
            snapshot.records = records
        }

        guard let baseURL = AppConfig.baseURL, let token = session?.token else {
            rollback(optimistic.id)
            return
        }
        let client = APIClient(baseURL: baseURL, token: token)
        do {
            let result = try await client.createRecord(
                memberId: member.id,
                kind: .adjust,
                points: points,
                title: title,
                icon: icon
            )
            applyLocal { snapshot in
                snapshot.records.removeAll { $0.id == optimistic.id }
                snapshot.records.insert(result.record, at: 0)
                snapshot.scores[member.id] = result.score
                snapshot.streaks[member.id] = result.streak
            }
            showBanner(points > 0 ? "加了 \(points) 分" : "扣了 \(abs(points)) 分", kind: .success)
        } catch let error as APIError {
            rollback(optimistic.id)
            if error == .unauthorized { recoverFromUnauthorized() } else if error.isRetryable {
                showBanner(error.errorDescription ?? "没改成", kind: .failure)
            } else {
                showBanner(error.errorDescription ?? "没改成", kind: .failure)
            }
        } catch {
            rollback(optimistic.id)
            showBanner("没改成：\(error.localizedDescription)", kind: .failure)
        }
    }

    func makeUp(task: ChoreTask, member: Member, dayKey: String, note: String) async {
        let key = "makeup:\(task.id):\(member.id)"
        guard !busyKeys.contains(key) else { return }
        busyKeys.insert(key)
        defer { busyKeys.remove(key) }

        guard let baseURL = AppConfig.baseURL, let token = session?.token else { return }
        let client = APIClient(baseURL: baseURL, token: token)
        do {
            let result = try await client.createRecord(
                memberId: member.id,
                kind: .makeup,
                taskId: task.id,
                note: note.isEmpty ? nil : note,
                dayKey: dayKey
            )
            applyLocal { snapshot in
                snapshot.records.insert(result.record, at: 0)
                snapshot.scores[member.id] = result.score
                snapshot.streaks[member.id] = result.streak
            }
            showBanner("补记提交了，等确认", kind: .info)
        } catch let error as APIError {
            if error == .unauthorized { recoverFromUnauthorized() } else {
                showBanner(error.errorDescription ?? "补记失败", kind: .failure)
            }
        } catch {
            showBanner("补记失败：\(error.localizedDescription)", kind: .failure)
        }
    }

    func approve(_ record: ScoreRecord) async {
        guard !busyKeys.contains(record.id) else { return }
        busyKeys.insert(record.id)
        defer { busyKeys.remove(record.id) }
        guard let baseURL = AppConfig.baseURL, let token = session?.token else { return }
        let client = APIClient(baseURL: baseURL, token: token)
        do {
            let result = try await client.patchRecord(id: record.id, action: "approve")
            applyLocal { snapshot in
                if let index = snapshot.records.firstIndex(where: { $0.id == record.id }) {
                    snapshot.records[index].status = "done"
                }
                snapshot.scores[record.memberId] = result.score
                if let streak = result.streak {
                    snapshot.streaks[record.memberId] = streak
                }
            }
            if let bonus = result.bonus {
                showBanner("通过。\(bonus.label)，+\(bonus.points) 分", kind: .success)
            } else {
                showBanner("通过了", kind: .success)
            }
        } catch let error as APIError {
            if error == .unauthorized { recoverFromUnauthorized() } else {
                showBanner(error.errorDescription ?? "没通过", kind: .failure)
            }
        } catch {
            showBanner("没通过：\(error.localizedDescription)", kind: .failure)
        }
    }

    func reject(_ record: ScoreRecord) async {
        guard !busyKeys.contains(record.id) else { return }
        busyKeys.insert(record.id)
        defer { busyKeys.remove(record.id) }
        guard let baseURL = AppConfig.baseURL, let token = session?.token else { return }
        let client = APIClient(baseURL: baseURL, token: token)
        do {
            let result = try await client.patchRecord(id: record.id, action: "reject")
            applyLocal { snapshot in
                if let index = snapshot.records.firstIndex(where: { $0.id == record.id }) {
                    snapshot.records[index].status = "rejected"
                }
                snapshot.scores[record.memberId] = result.score
            }
            showBanner("已驳回", kind: .info)
        } catch let error as APIError {
            if error == .unauthorized { recoverFromUnauthorized() } else {
                showBanner(error.errorDescription ?? "没驳回", kind: .failure)
            }
        } catch {
            showBanner("没驳回：\(error.localizedDescription)", kind: .failure)
        }
    }

    func deleteRecord(_ record: ScoreRecord) async {
        guard !busyKeys.contains(record.id) else { return }
        busyKeys.insert(record.id)
        defer { busyKeys.remove(record.id) }
        guard let baseURL = AppConfig.baseURL, let token = session?.token else { return }
        let client = APIClient(baseURL: baseURL, token: token)
        do {
            let result = try await client.deleteRecord(id: record.id)
            applyLocal { snapshot in
                snapshot.records.removeAll { $0.id == record.id }
                snapshot.scores[record.memberId] = result.score
            }
            showBanner("删掉了", kind: .info)
        } catch let error as APIError {
            if error == .unauthorized { recoverFromUnauthorized() } else {
                showBanner(error.errorDescription ?? "没删掉", kind: .failure)
            }
        } catch {
            showBanner("没删掉：\(error.localizedDescription)", kind: .failure)
        }
    }

    // MARK: - 写：清单维护（家长端）

    func saveTask(_ task: ChoreTask?, name: String, icon: String, cat: Category,
                  points: Int, repeatRule: RepeatRule, forceApproval: Bool) async throws {
        guard let baseURL = AppConfig.baseURL, let token = session?.token else { return }
        let client = APIClient(baseURL: baseURL, token: token)
        do {
            if let task {
                let result = try await client.patchTask(
                    id: task.id, name: name, icon: icon, cat: cat,
                    points: points, repeatRule: repeatRule, forceApproval: forceApproval
                )
                applyLocal { snapshot in
                    if let index = snapshot.tasks.firstIndex(where: { $0.id == task.id }) {
                        snapshot.tasks[index] = result.task
                    }
                }
                showBanner("改好了", kind: .success)
            } else {
                let result = try await client.createTask(
                    name: name, icon: icon, cat: cat,
                    points: points, repeatRule: repeatRule, forceApproval: forceApproval
                )
                applyLocal { snapshot in
                    snapshot.tasks.append(result.task)
                }
                showBanner("加进清单了", kind: .success)
            }
        } catch let error as APIError {
            if error == .unauthorized { recoverFromUnauthorized() } else {
                showBanner(error.errorDescription ?? "没保存", kind: .failure)
            }
            throw error
        } catch {
            showBanner("没保存：\(error.localizedDescription)", kind: .failure)
            throw error
        }
    }

    func deleteTask(_ task: ChoreTask) async {
        guard let baseURL = AppConfig.baseURL, let token = session?.token else { return }
        let client = APIClient(baseURL: baseURL, token: token)
        do {
            _ = try await client.deleteTask(id: task.id)
            applyLocal { snapshot in
                snapshot.tasks.removeAll { $0.id == task.id }
            }
            showBanner("删掉了", kind: .info)
        } catch let error as APIError {
            if error == .unauthorized { recoverFromUnauthorized() } else {
                showBanner(error.errorDescription ?? "没删掉", kind: .failure)
            }
        } catch {
            showBanner("没删掉：\(error.localizedDescription)", kind: .failure)
        }
    }

    func saveReward(_ reward: Reward?, name: String, icon: String, cost: Int) async throws {
        guard let baseURL = AppConfig.baseURL, let token = session?.token else { return }
        let client = APIClient(baseURL: baseURL, token: token)
        do {
            if let reward {
                let result = try await client.patchReward(id: reward.id, name: name, icon: icon, cost: cost)
                applyLocal { snapshot in
                    if let index = snapshot.rewards.firstIndex(where: { $0.id == reward.id }) {
                        snapshot.rewards[index] = result.reward
                    }
                }
                showBanner("改好了", kind: .success)
            } else {
                let result = try await client.createReward(name: name, icon: icon, cost: cost)
                applyLocal { snapshot in
                    snapshot.rewards.append(result.reward)
                }
                showBanner("加进奖励了", kind: .success)
            }
        } catch let error as APIError {
            if error == .unauthorized { recoverFromUnauthorized() } else {
                showBanner(error.errorDescription ?? "没保存", kind: .failure)
            }
            throw error
        } catch {
            showBanner("没保存：\(error.localizedDescription)", kind: .failure)
            throw error
        }
    }

    func deleteReward(_ reward: Reward) async {
        guard let baseURL = AppConfig.baseURL, let token = session?.token else { return }
        let client = APIClient(baseURL: baseURL, token: token)
        do {
            _ = try await client.deleteReward(id: reward.id)
            applyLocal { snapshot in
                snapshot.rewards.removeAll { $0.id == reward.id }
            }
            showBanner("删掉了", kind: .info)
        } catch let error as APIError {
            if error == .unauthorized { recoverFromUnauthorized() } else {
                showBanner(error.errorDescription ?? "没删掉", kind: .failure)
            }
        } catch {
            showBanner("没删掉：\(error.localizedDescription)", kind: .failure)
        }
    }

    func saveMember(_ member: Member?, name: String, avatar: String) async throws {
        guard let baseURL = AppConfig.baseURL, let token = session?.token else { return }
        let client = APIClient(baseURL: baseURL, token: token)
        do {
            if let member {
                let result = try await client.patchMember(id: member.id, name: name, avatar: avatar)
                applyLocal { snapshot in
                    if let index = snapshot.members.firstIndex(where: { $0.id == member.id }) {
                        snapshot.members[index] = result.member
                    }
                }
                showBanner("改好了", kind: .success)
            } else {
                let result = try await client.createMember(name: name, avatar: avatar)
                applyLocal { snapshot in
                    snapshot.members.append(result.member)
                    snapshot.scores[result.member.id] = 0
                }
                showBanner("加好了", kind: .success)
            }
        } catch let error as APIError {
            if error == .unauthorized { recoverFromUnauthorized() } else {
                showBanner(error.errorDescription ?? "没保存", kind: .failure)
            }
            throw error
        } catch {
            showBanner("没保存：\(error.localizedDescription)", kind: .failure)
            throw error
        }
    }

    func deleteMember(_ member: Member) async {
        guard let baseURL = AppConfig.baseURL, let token = session?.token else { return }
        let client = APIClient(baseURL: baseURL, token: token)
        do {
            _ = try await client.deleteMember(id: member.id)
            applyLocal { snapshot in
                snapshot.members.removeAll { $0.id == member.id }
                snapshot.scores.removeValue(forKey: member.id)
                snapshot.streaks.removeValue(forKey: member.id)
            }
            showBanner("删掉了", kind: .info)
        } catch let error as APIError {
            if error == .unauthorized { recoverFromUnauthorized() } else {
                showBanner(error.errorDescription ?? "没删掉", kind: .failure)
            }
        } catch {
            showBanner("没删掉：\(error.localizedDescription)", kind: .failure)
        }
    }

    func updateSettings(requireApproval: Bool? = nil, dailyGoal: Int? = nil, theme: ThemeName? = nil) async {
        guard let baseURL = AppConfig.baseURL, let token = session?.token else { return }
        let client = APIClient(baseURL: baseURL, token: token)
        do {
            let result = try await client.patchSettings(
                requireApproval: requireApproval,
                dailyGoal: dailyGoal,
                theme: theme
            )
            applyLocal { snapshot in
                snapshot.family.settings = result.settings
            }
        } catch let error as APIError {
            if error == .unauthorized { recoverFromUnauthorized() } else {
                showBanner(error.errorDescription ?? "设置没存上", kind: .failure)
            }
        } catch {
            showBanner("设置没存上：\(error.localizedDescription)", kind: .failure)
        }
    }

    func changeKey(_ key: String) async throws -> String {
        guard let baseURL = AppConfig.baseURL, let token = session?.token, let current = session else {
            throw APIError.badURL
        }
        let client = APIClient(baseURL: baseURL, token: token)
        let result = try await client.changeKey(key)
        let renewed = StoredSession(
            token: result.token,
            familyId: current.familyId,
            familyName: current.familyName,
            role: current.role,
            savedAt: Int64(Date().timeIntervalSince1970 * 1000)
        )
        SessionVault.save(renewed)
        session = renewed
        showBanner(result.message, kind: .success)
        return result.message
    }

    // MARK: - 本地状态工具

    private func applyLocal(_ mutate: (inout Snapshot) -> Void) {
        guard var current = snapshot else { return }
        mutate(&current)
        snapshot = current
        Self.saveCachedSnapshot(current)
    }

    /// 回滚一次乐观插入。已经本地加过分的（无需审批的完成）要同时把分退回去，
    /// 否则界面会显示一个服务端并不存在的分数，下一次刷新才跳变。
    private func rollback(_ localId: String, memberId: String? = nil, points: Int? = nil) {
        applyLocal { snapshot in
            snapshot.records.removeAll { $0.id == localId }
            if let memberId, let points, points != 0 {
                snapshot.scores[memberId, default: 0] -= points
            }
        }
    }

    private static func saveCachedSnapshot(_ snapshot: Snapshot) {
        guard let url = AppConfig.snapshotCacheURL else { return }
        if let data = try? JSONEncoder().encode(snapshot) {
            try? data.write(to: url, options: .atomic)
        }
    }

    private static func loadCachedSnapshot() -> Snapshot? {
        guard let url = AppConfig.snapshotCacheURL,
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Snapshot.self, from: data)
    }

    private static func clearCachedSnapshot() {
        guard let url = AppConfig.snapshotCacheURL else { return }
        try? FileManager.default.removeItem(at: url)
    }
}
