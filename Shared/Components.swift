import SwiftUI

struct SectionHeader: View {
    let title: String
    var trailing: String? = nil
    var action: (() -> Void)? = nil

    @Environment(\.theme) private var theme

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.xgf(12, .semibold))
                .tracking(1.3)
                .foregroundStyle(theme.inkSecondary)
            Spacer(minLength: 8)
            if let trailing {
                if let action {
                    Button(action: action) {
                        HStack(spacing: 2) {
                            Text(trailing)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 9, weight: .bold))
                        }
                        .font(.xgf(11.5, .medium))
                        .foregroundStyle(theme.inkTertiary)
                    }
                    .buttonStyle(.plain)
                } else {
                    Text(trailing)
                        .font(.xgf(11.5, .medium))
                        .foregroundStyle(theme.inkTertiary)
                }
            }
        }
        .padding(.horizontal, 4)
    }
}

struct ScorePill: View {
    let points: Int
    var compact: Bool = false

    @Environment(\.theme) private var theme

    var body: some View {
        Text(PointTint.label(for: points))
            .font(.xgf(compact ? 12 : 13, .bold))
            .foregroundStyle(PointTint.color(for: points, theme: theme))
            .padding(.horizontal, compact ? 7 : 9)
            .padding(.vertical, compact ? 3 : 4)
            .background(
                Capsule().fill(PointTint.color(for: points, theme: theme).opacity(0.14))
            )
    }
}

struct ScoreRing: View {
    let score: Int
    let goal: Int
    var size: CGFloat = 96

    @Environment(\.theme) private var theme

    private var progress: Double {
        guard goal > 0 else { return 0 }
        return min(1, Double(score) / Double(goal))
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(theme.ink.opacity(0.10), lineWidth: 9)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    AngularGradient(
                        colors: [theme.accent.opacity(0.65), theme.accent],
                        center: .center,
                        startAngle: .degrees(-90),
                        endAngle: .degrees(270)
                    ),
                    style: StrokeStyle(lineWidth: 9, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.spring(response: 0.5, dampingFraction: 0.8), value: progress)
            VStack(spacing: 1) {
                Text("\(score)")
                    .font(.xgf(size * 0.32, .bold))
                    .foregroundStyle(theme.ink)
                    .contentTransition(.numericText())
                Text("分")
                    .font(.xgf(size * 0.13, .medium))
                    .foregroundStyle(theme.inkTertiary)
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("当前 \(score) 分，今日目标 \(goal) 分")
    }
}

struct EmptyState: View {
    let icon: String
    let title: String
    var detail: String? = nil

    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: 6) {
            Text(icon)
                .font(.system(size: 30))
                .padding(.bottom, 2)
            Text(title)
                .font(.xgf(14, .semibold))
                .foregroundStyle(theme.inkSecondary)
            if let detail {
                Text(detail)
                    .font(.xgf(12))
                    .foregroundStyle(theme.inkTertiary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 26)
    }
}

struct BannerView: View {
    let banner: SessionStore.Banner

    @Environment(\.theme) private var theme

    private var tint: Color {
        switch banner.kind {
        case .info: return theme.accent
        case .success: return theme.accent
        case .failure: return theme.warn
        }
    }

    private var icon: String {
        switch banner.kind {
        case .info: return "info.circle.fill"
        case .success: return "checkmark.circle.fill"
        case .failure: return "exclamationmark.triangle.fill"
        }
    }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(tint)
            Text(banner.text)
                .font(.xgf(13, .medium))
                .foregroundStyle(theme.ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .glassSurface(cornerRadius: Metric.radiusSmall, tint: tint.opacity(0.16))
        .padding(.horizontal, Metric.gutter)
        .transition(.move(edge: .top).combined(with: .opacity))
    }
}

struct PendingBadge: View {
    @Environment(\.theme) private var theme

    var body: some View {
        Text("待确认")
            .font(.xgf(10, .semibold))
            .foregroundStyle(theme.warn)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Capsule().fill(theme.warn.opacity(0.13)))
    }
}

struct RejectedBadge: View {
    @Environment(\.theme) private var theme

    var body: some View {
        Text("已驳回")
            .font(.xgf(10, .semibold))
            .foregroundStyle(theme.inkTertiary)
            .strikethrough()
    }
}

struct LoadingOverlay: View {
    let text: String?

    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: 10) {
            ProgressView()
                .progressViewStyle(.circular)
                .tint(theme.accent)
            if let text {
                Text(text)
                    .font(.xgf(12))
                    .foregroundStyle(theme.inkSecondary)
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 18)
        .glassSurface(cornerRadius: Metric.radiusMedium)
    }
}

/// 底部主按钮，够了就置灰，按下立即响应。
struct PrimaryButton: View {
    let title: String
    var enabled: Bool = true
    var busy: Bool = false
    let action: () -> Void

    @Environment(\.theme) private var theme

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if busy {
                    ProgressView()
                        .progressViewStyle(.circular)
                        .tint(theme.onAccent)
                        .scaleEffect(0.8)
                }
                Text(title)
                    .font(.xgf(15, .semibold))
            }
            .foregroundStyle(theme.onAccent)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: Metric.radiusMedium, style: .continuous)
                    .fill(theme.accent.opacity(enabled && !busy ? 1 : 0.42))
            )
        }
        .buttonStyle(PressableStyle())
        .disabled(!enabled || busy)
    }
}

struct SecondaryButton: View {
    let title: String
    let action: () -> Void

    @Environment(\.theme) private var theme

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.xgf(14, .semibold))
                .foregroundStyle(theme.ink)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .glassSurface(cornerRadius: Metric.radiusMedium, interactive: true)
        }
        .buttonStyle(PressableStyle())
    }
}
