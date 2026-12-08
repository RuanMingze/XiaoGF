import SwiftUI

/* 玻璃是 iOS 26 SDK 才有的材质（Glass / glassEffect / GlassEffectContainer）。
   - 用 Xcode 26 构建：走系统材质，背景真的被模糊、被折射、被边缘聚光。
   - 用 Xcode 16 构建：在 target 的 Other Swift Flags 里加 -DNO_LIQUID_GLASS，
     下面 #if 里的那段完全不参与编译，退化成 .ultraThinMaterial，能编能跑。
   - 无论哪种构建，部署目标低于 iOS 26 的设备运行时都走降级分支，
     所以同一个包能在老 iPad 上装。 */

struct GlassSurface: ViewModifier {
    var cornerRadius: CGFloat = Metric.radiusMedium
    var tint: Color?
    var interactive: Bool = false
    var strokeOpacity: Double = 0.20

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
    }

    @ViewBuilder
    func body(content: Content) -> some View {
        #if NO_LIQUID_GLASS
        fallback(content)
        #else
        if #available(iOS 26.0, *) {
            liquid(content)
        } else {
            fallback(content)
        }
        #endif
    }

    #if !NO_LIQUID_GLASS
    @available(iOS 26.0, *)
    @ViewBuilder
    private func liquid(_ content: Content) -> some View {
        let glass = makeGlass()
        content
            .glassEffect(glass, in: shape)
            .clipShape(shape)
    }

    @available(iOS 26.0, *)
    private func makeGlass() -> Glass {
        var glass = Glass.regular
        if let tint {
            glass = glass.tint(tint)
        }
        if interactive {
            glass = glass.interactive()
        }
        return glass
    }
    #endif

    @ViewBuilder
    private func fallback(_ content: Content) -> some View {
        content
            .background(.ultraThinMaterial, in: shape)
            .overlay(shape.strokeBorder(Color.white.opacity(strokeOpacity), lineWidth: 1))
            .clipShape(shape)
            .shadow(color: Color.black.opacity(0.10), radius: 14, x: 0, y: 8)
    }
}

/* 多个玻璃元素放在一起时，iOS 26 需要 GlassEffectContainer 才能
   「靠近就融合成一张、分开再脱离」，并显著降低合成开销。
   老系统没有这个概念，直接 Group 包一层，视觉上无差异。 */
struct GlassGroup<Content: View>: View {
    var spacing: CGFloat = 12
    @ViewBuilder var content: () -> Content

    var body: some View {
        #if NO_LIQUID_GLASS
        content()
        #else
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content()
            }
        } else {
            content()
        }
        #endif
    }
}

extension View {
    func glassSurface(
        cornerRadius: CGFloat = Metric.radiusMedium,
        tint: Color? = nil,
        interactive: Bool = false
    ) -> some View {
        modifier(GlassSurface(cornerRadius: cornerRadius, tint: tint, interactive: interactive))
    }
}

/// 卡片：玻璃底 + 内容内边距。行级卡片用小圆角，容器卡用大圆角。
struct GlassCard<Content: View>: View {
    var cornerRadius: CGFloat = Metric.radiusMedium
    var tint: Color?
    var padding: CGFloat = Metric.cardPadding
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassSurface(cornerRadius: cornerRadius, tint: tint)
    }
}

/// 图标按钮的玻璃底座，按下时有缩放与透明度反馈（原生没有 CSS 那种 hover）。
struct GlassIconButton: View {
    let systemName: String
    var size: CGFloat = 34
    let action: () -> Void

    @Environment(\.theme) private var theme

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(theme.ink)
                .frame(width: size, height: size)
                .glassSurface(cornerRadius: size / 2, interactive: true)
        }
        .buttonStyle(PressableStyle())
    }
}

struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.955 : 1)
            .opacity(configuration.isPressed ? 0.82 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.7), value: configuration.isPressed)
    }
}
