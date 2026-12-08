import SwiftUI

/* 配对页。两个 App 共用一份，角色由 SessionStore.requiredRole 决定，
   所以同一套代码进来就是「家长端 · 配对」或「孩子端 · 配对」。
   服务端是「家庭名 + 密钥」即登录，家庭不存在会自动创建，
   所以这里不区分注册与登录，只提示后果。 */
struct LoginView: View {
    @ObservedObject var store: SessionStore

    @Environment(\.theme) private var theme
    @State private var family: String = ""
    @State private var key: String = ""
    @State private var revealingKey = false
    @State private var busy = false
    @State private var errorText: String?
    @State private var showAdvanced = false
    @State private var baseURLText: String = AppConfig.baseURLString
    @State private var testing = false
    @State private var testResult: String?
    @FocusState private var focusedField: Field?

    private enum Field { case family, key }

    private var canSubmit: Bool {
        family.trimmingCharacters(in: .whitespacesAndNewlines).count >= 1
            && key.trimmingCharacters(in: .whitespacesAndNewlines).count >= 4
            && !busy
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                header
                card
                foot
                if showAdvanced { advanced }
                Spacer(minLength: 20)
            }
            .padding(.horizontal, Metric.gutter)
            .padding(.top, 48)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(theme.background)
    }

    private var header: some View {
        VStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(theme.accent.opacity(0.88))
                    .frame(width: 56, height: 56)
                Image(systemName: "checklist")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(theme.onAccent)
            }
            Text("小工分 · \(store.requiredRole.title)配对")
                .font(.xgf(20, .bold))
                .foregroundStyle(theme.ink)
            Text(store.requiredRole == .admin
                 ? "填上孩子端用过的家庭名称和密钥，就能看到全部记录、审批和积分"
                 : "填上家长建好的家庭名称和密钥，填对了就进来")
                .font(.xgf(12.5))
                .foregroundStyle(theme.inkSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
        }
        .padding(.bottom, 6)
    }

    private var card: some View {
        GlassCard(cornerRadius: Metric.radiusLarge, padding: 18) {
            VStack(spacing: 14) {
                LabeledField(title: "家庭名称", hint: "比如：我们家、小行星") {
                    TextField("给这个家起个名字", text: $family)
                        .focused($focusedField, equals: .family)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.next)
                        .onSubmit { focusedField = .key }
                }

                LabeledField(title: "密钥", hint: "建议 6 位以上，两边一样") {
                    HStack(spacing: 8) {
                        Group {
                            if revealingKey {
                                TextField("只有家里人知道", text: $key)
                            } else {
                                SecureField("只有家里人知道", text: $key)
                            }
                        }
                        .focused($focusedField, equals: .key)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.go)
                        .onSubmit { submit() }

                        Button {
                            revealingKey.toggle()
                        } label: {
                            Image(systemName: revealingKey ? "eye.slash" : "eye")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(theme.inkTertiary)
                        }
                        .buttonStyle(.plain)
                    }
                }

                if let errorText {
                    HStack(alignment: .top, spacing: 6) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(theme.warn)
                            .padding(.top, 2)
                        Text(errorText)
                            .font(.xgf(12))
                            .foregroundStyle(theme.warn)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                }

                PrimaryButton(title: "进入\(store.requiredRole.title)", enabled: canSubmit, busy: busy) {
                    submit()
                }
                .padding(.top, 2)
            }
        }
    }

    private var foot: some View {
        VStack(spacing: 8) {
            Text(store.requiredRole == .admin
                 ? "名称 + 密钥就是全部凭证，不需要注册手机号或邮箱。密钥忘了没法找回来，只能在另一台已登录的设备上重设。"
                 : "名称和密钥都不区分大小写以外的空格，注意别多打了空格。")
                .font(.xgf(11.5))
                .foregroundStyle(theme.inkTertiary)
                .multilineTextAlignment(.center)
                .lineSpacing(2)

            Button {
                withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) {
                    showAdvanced.toggle()
                }
            } label: {
                HStack(spacing: 3) {
                    Image(systemName: "server.rack")
                        .font(.system(size: 10))
                    Text(AppConfig.hasCustomBaseURL ? "服务器：\(AppConfig.baseURLString)" : "服务器设置")
                        .font(.xgf(11, .medium))
                }
                .foregroundStyle(theme.inkTertiary)
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 4)
    }

    private var advanced: some View {
        GlassCard(cornerRadius: Metric.radiusMedium, padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                Text("接口地址")
                    .font(.xgf(12, .semibold))
                    .foregroundStyle(theme.inkSecondary)
                TextField("https://xiaogongfen.pages.dev", text: $baseURLText)
                    .font(.xgf(12))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(theme.backgroundDeep.opacity(0.5))
                    )
                if let testResult {
                    Text(testResult)
                        .font(.xgf(11))
                        .foregroundStyle(theme.inkTertiary)
                }
                HStack(spacing: 10) {
                    SecondaryButton(title: testing ? "检测中…" : "保存并检测") {
                        saveAndTest()
                    }
                    SecondaryButton(title: "恢复默认") {
                        baseURLText = AppConfig.defaultBaseURL
                        AppConfig.baseURLString = AppConfig.defaultBaseURL
                        testResult = "已恢复默认地址"
                    }
                }
            }
        }
        .transition(.opacity.combined(with: .move(edge: .top)))
    }

    private func submit() {
        guard canSubmit else { return }
        focusedField = nil
        errorText = nil
        busy = true
        let name = family.trimmingCharacters(in: .whitespacesAndNewlines)
        let secret = key.trimmingCharacters(in: .whitespacesAndNewlines)
        Task {
            do {
                try await store.signIn(family: name, key: secret)
                await MainActor.run {
                    busy = false
                }
            } catch {
                await MainActor.run {
                    busy = false
                    if let apiError = error as? APIError {
                        errorText = apiError.errorDescription
                    } else {
                        errorText = error.localizedDescription
                    }
                }
            }
        }
    }

    private func saveAndTest() {
        let trimmed = baseURLText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed), url.host != nil else {
            testResult = "地址格式不对，要带 https://"
            return
        }
        AppConfig.baseURLString = trimmed
        testing = true
        testResult = "正在连 \(url.host ?? "")…"
        Task {
            do {
                let client = APIClient(baseURL: url)
                let alive = try await client.health()
                await MainActor.run {
                    testing = false
                    testResult = alive ? "连上了，数据库正常" : "连上了，但数据库没绑定"
                }
            } catch {
                await MainActor.run {
                    testing = false
                    testResult = "连不上：\((error as? APIError)?.errorDescription ?? error.localizedDescription)"
                }
            }
        }
    }
}

struct LabeledField<Content: View>: View {
    let title: String
    let hint: String
    @ViewBuilder var content: () -> Content

    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(title)
                    .font(.xgf(12, .semibold))
                    .foregroundStyle(theme.inkSecondary)
                Spacer()
                Text(hint)
                    .font(.xgf(10.5))
                    .foregroundStyle(theme.inkTertiary)
            }
            content()
                .font(.xgf(14))
                .foregroundStyle(theme.ink)
                .padding(.horizontal, 12)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(theme.surface.opacity(0.92))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(theme.line, lineWidth: 1)
                )
        }
    }
}
