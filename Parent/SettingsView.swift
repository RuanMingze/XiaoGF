import SwiftUI
import PhotosUI

/* 设置页全部是原生控件：Toggle 是系统开关，Picker 是系统分段控件，
   PhotosPicker 是系统的相册选择器。没有一处加载网页。 */
struct SettingsView: View {
    @ObservedObject var store: SessionStore

    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss

    @State private var themeSelection: ThemeName = .paper
    @State private var dailyGoal = 12
    @State private var requireApproval = false
    @State private var photoItem: PhotosPickerItem?
    @State private var wallpaperVersion = 0
    @State private var showKeySheet = false
    @State private var showSignOutConfirm = false
    @State private var hydrated = false

    var body: some View {
        ScrollView {
            VStack(spacing: Metric.sectionSpacing) {
                appearanceCard
                behaviorCard
                keyCard
                serverCard
                aboutCard
                signOutButton
            }
            .padding(.horizontal, Metric.gutter)
            .padding(.top, 8)
            .padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
        .background(Color.clear)
        .navigationTitle("设置")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .onAppear(perform: hydrate)
        .sheet(isPresented: $showKeySheet) {
            ChangeKeySheet(store: store)
                .presentationDetents([.height(340)])
                .presentationBackground(.clear)
        }
        .alert("要退出这台设备的配对吗？", isPresented: $showSignOutConfirm) {
            Button("退出", role: .destructive) {
                store.signOut()
                dismiss()
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("家庭数据和记录不会丢，重新用名称和密钥配对就能回来。")
        }
        .onChange(of: photoItem) { _, newValue in
            guard let newValue else { return }
            Task {
                if let data = try? await newValue.loadTransferable(type: Data.self) {
                    let ok = WallpaperStore.shared.replace(with: data)
                    await MainActor.run {
                        wallpaperVersion += 1
                        if ok {
                            store.showBanner("壁纸换好了，玻璃会折射它", kind: .success)
                        } else {
                            store.showBanner("这张图读不出来，换一张试试", kind: .failure)
                        }
                    }
                } else {
                    await MainActor.run {
                        store.showBanner("这张图读不出来，换一张试试", kind: .failure)
                    }
                }
            }
        }
    }

    private func hydrate() {
        guard !hydrated else { return }
        hydrated = true
        let settings = store.settings
        themeSelection = settings.themeName
        dailyGoal = settings.dailyGoal
        requireApproval = settings.requireApproval
    }

    private var appearanceCard: some View {
        GlassCard(cornerRadius: Metric.radiusLarge, padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                Text("外观")
                    .font(.xgf(12, .semibold))
                    .foregroundStyle(theme.inkSecondary)

                Picker("主题", selection: $themeSelection) {
                    ForEach(ThemeName.allCases) { item in
                        Text(item.label).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: themeSelection) { _, value in
                    Task { await store.updateSettings(theme: value) }
                }

                Divider().opacity(0.4)

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("背景壁纸")
                            .font(.xgf(14, .medium))
                            .foregroundStyle(theme.ink)
                        Text(WallpaperStore.shared.image == nil ? "现在用纸面底色" : "玻璃会折射这张图")
                            .font(.xgf(10.5))
                            .foregroundStyle(theme.inkTertiary)
                    }
                    Spacer()
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        Text("选一张")
                            .font(.xgf(12, .semibold))
                            .foregroundStyle(theme.accent)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .glassSurface(cornerRadius: 14, tint: theme.accent.opacity(0.12), interactive: true)
                    }
                    if WallpaperStore.shared.image != nil {
                        Button {
                            WallpaperStore.shared.clear()
                            wallpaperVersion += 1
                            store.showBanner("壁纸清掉了", kind: .info)
                        } label: {
                            Image(systemName: "trash")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(theme.warn)
                                .frame(width: 32, height: 32)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .id(wallpaperVersion)
    }

    private var behaviorCard: some View {
        GlassCard(cornerRadius: Metric.radiusLarge, padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                Text("规则")
                    .font(.xgf(12, .semibold))
                    .foregroundStyle(theme.inkSecondary)

                Toggle(isOn: $requireApproval) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("做完要确认")
                            .font(.xgf(14, .medium))
                            .foregroundStyle(theme.ink)
                        Text("打开后孩子每点一下都先进待确认，你点头才算分")
                            .font(.xgf(10.5))
                            .foregroundStyle(theme.inkTertiary)
                    }
                }
                .tint(theme.accent)
                .onChange(of: requireApproval) { _, value in
                    Task { await store.updateSettings(requireApproval: value) }
                }

                Divider().opacity(0.4)

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("每天的目标")
                            .font(.xgf(14, .medium))
                            .foregroundStyle(theme.ink)
                        Spacer()
                        Text("\(dailyGoal) 分")
                            .font(.xgf(14, .bold))
                            .foregroundStyle(theme.accent)
                            .contentTransition(.numericText())
                    }
                    Stepper(value: $dailyGoal, in: 1...200, step: 1) {
                        Text("调整每日目标分数")
                            .font(.xgf(10.5))
                            .foregroundStyle(theme.inkTertiary)
                    }
                    .tint(theme.accent)
                    .onChange(of: dailyGoal) { _, value in
                        Task { await store.updateSettings(dailyGoal: value) }
                    }
                }
            }
        }
    }

    private var keyCard: some View {
        GlassCard(cornerRadius: Metric.radiusLarge, padding: 16) {
            HStack(spacing: 12) {
                Image(systemName: "key.fill")
                    .font(.system(size: 15))
                    .foregroundStyle(theme.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text("家庭密钥")
                        .font(.xgf(14, .medium))
                        .foregroundStyle(theme.ink)
                    Text("改了之后，其他设备要重新配对")
                        .font(.xgf(10.5))
                        .foregroundStyle(theme.inkTertiary)
                }
                Spacer()
                Button {
                    showKeySheet = true
                } label: {
                    Text("更换")
                        .font(.xgf(12, .semibold))
                        .foregroundStyle(theme.accent)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .glassSurface(cornerRadius: 12, tint: theme.accent.opacity(0.12), interactive: true)
                }
                .buttonStyle(PressableStyle())
            }
        }
    }

    private var serverCard: some View {
        GlassCard(cornerRadius: Metric.radiusLarge, padding: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("服务器")
                    .font(.xgf(12, .semibold))
                    .foregroundStyle(theme.inkSecondary)
                Text(AppConfig.baseURLString)
                    .font(.xgf(12))
                    .foregroundStyle(theme.ink)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(AppConfig.hasCustomBaseURL ? "自定义地址（在配对页可以改）" : "默认地址")
                    .font(.xgf(10.5))
                    .foregroundStyle(theme.inkTertiary)
            }
        }
    }

    private var aboutCard: some View {
        GlassCard(cornerRadius: Metric.radiusLarge, padding: 16) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("小工分 · 家长端")
                        .font(.xgf(13, .semibold))
                        .foregroundStyle(theme.ink)
                    Spacer()
                    Text("v\(Bundle.main.appVersion)")
                        .font(.xgf(11))
                        .foregroundStyle(theme.inkTertiary)
                }
                Text("界面全部用系统原生组件绘制，玻璃是 iOS 26 的 Liquid Glass 材质，背后就是你的壁纸，没有任何网页容器。")
                    .font(.xgf(11))
                    .foregroundStyle(theme.inkTertiary)
                    .fixedSize(horizontal: false, vertical: true)
                    .lineSpacing(2)
            }
        }
    }

    private var signOutButton: some View {
        Button {
            showSignOutConfirm = true
        } label: {
            Text("退出这台设备的配对")
                .font(.xgf(13, .semibold))
                .foregroundStyle(theme.warn)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .glassSurface(cornerRadius: Metric.radiusMedium, tint: theme.warn.opacity(0.10), interactive: true)
        }
        .buttonStyle(PressableStyle())
    }
}

extension Bundle {
    var appVersion: String {
        (infoDictionary?["CFBundleShortVersionString"] as? String) ?? "0"
    }

    var buildNumber: String {
        (infoDictionary?["CFBundleVersion"] as? String) ?? "0"
    }
}

struct ChangeKeySheet: View {
    @ObservedObject var store: SessionStore

    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @State private var key = ""
    @State private var confirm = ""
    @State private var busy = false
    @State private var errorText: String?

    private var valid: Bool {
        key.count >= 6 && key == confirm
    }

    var body: some View {
        VStack(spacing: 14) {
            Capsule()
                .fill(theme.inkTertiary.opacity(0.35))
                .frame(width: 36, height: 4)
                .padding(.top, 8)

            Text("换一个新密钥")
                .font(.xgf(17, .bold))
                .foregroundStyle(theme.ink)

            VStack(spacing: 10) {
                SecureField("新密钥，至少 6 位", text: $key)
                    .font(.xgf(14))
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 11).fill(theme.surface.opacity(0.92)))
                    .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(theme.line, lineWidth: 1))
                SecureField("再输一遍", text: $confirm)
                    .font(.xgf(14))
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 11).fill(theme.surface.opacity(0.92)))
                    .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(theme.line, lineWidth: 1))
            }
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()

            if key.count > 0 && key.count < 6 {
                tip("至少 6 位")
            } else if confirm.count > 0 && key != confirm {
                tip("两次输入不一样")
            } else if let errorText {
                tip(errorText)
            }

            PrimaryButton(title: "确认更换", enabled: valid, busy: busy) {
                busy = true
                Task {
                    do {
                        _ = try await store.changeKey(key)
                        await MainActor.run {
                            busy = false
                            dismiss()
                        }
                    } catch {
                        await MainActor.run {
                            busy = false
                            errorText = (error as? APIError)?.errorDescription ?? error.localizedDescription
                        }
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(ZStack { AppBackground(); theme.background.opacity(0.3) })
    }

    private func tip(_ text: String) -> some View {
        HStack {
            Text(text)
                .font(.xgf(11.5))
                .foregroundStyle(theme.warn)
            Spacer()
        }
    }
}
