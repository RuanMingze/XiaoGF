import Foundation

enum APIError: LocalizedError, Equatable {
    case unauthorized
    case server(code: String, message: String)
    case transport(message: String)
    case decoding(message: String)
    case badURL

    var errorDescription: String? {
        switch self {
        case .unauthorized:
            return "登录状态已失效，请重新配对"
        case .server(_, let message):
            return message
        case .transport(let message):
            return message
        case .decoding(let message):
            return "数据解析失败：\(message)"
        case .badURL:
            return "服务器地址无效，检查设置里的地址"
        }
    }

    var code: String {
        switch self {
        case .unauthorized: return "unauthorized"
        case .server(let code, _): return code
        case .transport: return "transport"
        case .decoding: return "decoding"
        case .badURL: return "bad_url"
        }
    }

    /// 可以重试的错误（断网、超时），与业务拒绘区分，用来决定是否回滚乐观更新。
    var isRetryable: Bool {
        switch self {
        case .transport: return true
        default: return false
        }
    }
}

/* 无状态的客户端：每次调用把 token 显式传进来，不缓存任何东西。
   这样切账号、退出登录不会留下悬空凭据，也便于单元测试。 */
struct APIClient {
    var baseURL: URL
    var token: String?

    private static let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 20
        config.timeoutIntervalForResource = 40
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.waitsForConnectivity = false
        return URLSession(configuration: config)
    }()

    init(baseURL: URL, token: String? = nil) {
        self.baseURL = baseURL
        self.token = token
    }

    init?(baseURLString: String, token: String? = nil) {
        guard let url = URL(string: baseURLString.trimmingCharacters(in: .whitespacesAndNewlines)),
              url.scheme == "https" || url.scheme == "http",
              url.host != nil else { return nil }
        self.init(baseURL: url, token: token)
    }

    // MARK: - 底层请求

    private func request<T: ChannelDecodable>(_ method: String, _ path: String, body: [String: Any]? = nil) async throws -> T {
        var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false)
        let basePath = baseURL.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let joined = "/" + [basePath, "api", path].filter { !$0.isEmpty }.joined(separator: "/")
        components?.path = joined
        guard let url = components?.url else { throw APIError.badURL }

        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        if let token, !token.isEmpty {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if let body {
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            do {
                req.httpBody = try JSONSerialization.data(withJSONObject: body, options: [])
            } catch {
                throw APIError.transport(message: "请求内容无法编码")
            }
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await APIClient.session.data(for: req)
        } catch let error as URLError {
            throw APIError.transport(message: APIClient.transportMessage(error))
        } catch {
            throw APIError.transport(message: "网络请求失败：\(error.localizedDescription)")
        }

        let status = (response as? HTTPURLResponse)?.statusCode ?? 0

        if status == 401 {
            throw APIError.unauthorized
        }

        let envelope: ApiEnvelope<T>
        do {
            envelope = try JSONDecoder().decode(ApiEnvelope<T>.self, from: data)
        } catch {
            if status == 0 || status >= 500 {
                throw APIError.transport(message: "服务器没有正常响应（HTTP \(status)）")
            }
            let raw = String(data: data.prefix(200), encoding: .utf8) ?? ""
            throw APIError.decoding(message: raw.isEmpty ? "HTTP \(status)" : "HTTP \(status) \(raw)")
        }

        if envelope.ok, let value = envelope.data {
            return value
        }
        if let error = envelope.error {
            throw APIError.server(code: error.code, message: error.message)
        }
        throw APIError.server(code: "unknown", message: "服务器返回了空数据")
    }

    private static func transportMessage(_ error: URLError) -> String {
        switch error.code {
        case .notConnectedToInternet: return "没有网络连接，检查 Wi-Fi 或蜂窝数据"
        case .timedOut: return "连接超时，网络太慢或被拦了"
        case .cannotFindHost, .cannotConnectToHost: return "连不上服务器，检查设置里的地址是否正确"
        case .networkConnectionLost: return "网络中断了"
        case .appTransportSecurityRequiresSecureConnection: return "服务器地址必须是 https"
        case .secureConnectionFailed: return "安全连接失败，检查证书或域名"
        default: return "网络错误：\(error.localizedDescription)"
        }
    }

    // MARK: - 接口

    func health() async throws -> Bool {
        struct HealthPayload: Decodable { let db: Bool }
        let payload: HealthPayload = try await request("GET", "health")
        return payload.db
    }

    static func login(baseURL: URL, family: String, key: String, role: String) async throws -> LoginResult {
        let client = APIClient(baseURL: baseURL)
        return try await client.request(
            "POST",
            "auth/login",
            body: ["family": family, "key": key, "role": role]
        )
    }

    func snapshot() async throws -> Snapshot {
        try await request("GET", "snapshot")
    }

    func createRecord(
        memberId: String,
        kind: RecordKind,
        taskId: String? = nil,
        rewardId: String? = nil,
        points: Int? = nil,
        title: String? = nil,
        icon: String? = nil,
        note: String? = nil,
        dayKey: String? = nil
    ) async throws -> RecordCreateResult {
        var body: [String: Any] = ["memberId": memberId, "kind": kind.rawValue]
        if let taskId { body["taskId"] = taskId }
        if let rewardId { body["rewardId"] = rewardId }
        if let points { body["points"] = points }
        if let title { body["title"] = title }
        if let icon { body["icon"] = icon }
        if let note, !note.isEmpty { body["note"] = note }
        if let dayKey { body["dayKey"] = dayKey }
        return try await request("POST", "records", body: body)
    }

    func patchRecord(id: String, action: String) async throws -> RecordPatchResult {
        try await request("PATCH", "records/\(id)", body: ["action": action])
    }

    func deleteRecord(id: String) async throws -> RecordDeleteResult {
        try await request("DELETE", "records/\(id)")
    }

    func createTask(
        name: String,
        icon: String,
        cat: Category,
        points: Int,
        repeatRule: RepeatRule,
        forceApproval: Bool
    ) async throws -> TaskResult {
        try await request(
            "POST",
            "tasks",
            body: [
                "name": name,
                "icon": icon,
                "cat": cat.rawValue,
                "points": points,
                "repeat": repeatRule.rawValue,
                "forceApproval": forceApproval
            ]
        )
    }

    func patchTask(
        id: String,
        name: String,
        icon: String,
        cat: Category,
        points: Int,
        repeatRule: RepeatRule,
        forceApproval: Bool
    ) async throws -> TaskResult {
        try await request(
            "PATCH",
            "tasks/\(id)",
            body: [
                "name": name,
                "icon": icon,
                "cat": cat.rawValue,
                "points": points,
                "repeat": repeatRule.rawValue,
                "forceApproval": forceApproval
            ]
        )
    }

    func deleteTask(id: String) async throws -> DeleteResult {
        try await request("DELETE", "tasks/\(id)")
    }

    func createReward(name: String, icon: String, cost: Int) async throws -> RewardResult {
        try await request("POST", "rewards", body: ["name": name, "icon": icon, "cost": cost])
    }

    func patchReward(id: String, name: String, icon: String, cost: Int) async throws -> RewardResult {
        try await request("PATCH", "rewards/\(id)", body: ["name": name, "icon": icon, "cost": cost])
    }

    func deleteReward(id: String) async throws -> DeleteResult {
        try await request("DELETE", "rewards/\(id)")
    }

    func createMember(name: String, avatar: String) async throws -> MemberResult {
        try await request("POST", "members", body: ["name": name, "avatar": avatar])
    }

    func patchMember(id: String, name: String, avatar: String) async throws -> MemberResult {
        try await request("PATCH", "members/\(id)", body: ["name": name, "avatar": avatar])
    }

    func deleteMember(id: String) async throws -> DeleteResult {
        try await request("DELETE", "members/\(id)")
    }

    func patchSettings(requireApproval: Bool?, dailyGoal: Int?, theme: ThemeName?) async throws -> SettingsResult {
        var body: [String: Any] = [:]
        if let requireApproval { body["requireApproval"] = requireApproval }
        if let dailyGoal { body["dailyGoal"] = dailyGoal }
        if let theme { body["theme"] = theme.rawValue }
        return try await request("PATCH", "settings", body: body)
    }

    func changeKey(_ key: String) async throws -> ChangeKeyResult {
        try await request("POST", "change-key", body: ["key": key])
    }
}
