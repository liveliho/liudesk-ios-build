import SwiftUI

enum DawnPalette {
    static let skyTop = Color(red: 0.937, green: 0.969, blue: 1.0)
    static let skyMid = Color(red: 0.875, green: 0.933, blue: 1.0)
    static let skyBottom = Color(red: 0.969, green: 0.984, blue: 1.0)
    static let accent = Color(red: 0.114, green: 0.549, blue: 1.0)
    static let accentSoft = Color(red: 0.220, green: 0.741, blue: 0.973)
    static let ink = Color(red: 0.059, green: 0.090, blue: 0.165)
}

/// Liquid Glass 只用于功能层：导航、工具条、卡片与按钮。
/// iOS 26+ 使用 Apple 官方 `glassEffect` / `GlassEffectContainer`；
/// iOS 17–25 使用超薄材质、破晓蓝染色、镜面高光与环境阴影作为回退。
struct DawnGlassBackground: ViewModifier {
    var cornerRadius: CGFloat = 28
    var interactive: Bool = true

    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            content
                .glassEffect(
                    interactive ? .regular.tint(DawnPalette.accent.opacity(0.18)).interactive() : .regular.tint(DawnPalette.accent.opacity(0.18)),
                    in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                )
        } else {
            fallbackContent(content)
        }
        #else
        fallbackContent(content)
        #endif
    }

    private func fallbackContent(_ content: Content) -> some View {
        content
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .background(
                LinearGradient(
                    colors: [Color.white.opacity(0.72), DawnPalette.skyTop.opacity(0.42)],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [Color.white.opacity(0.95), DawnPalette.accentSoft.opacity(0.28)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 1
                    )
            )
            .shadow(color: DawnPalette.accent.opacity(0.14), radius: 24, y: 10)
    }
}

struct DawnGlassContainer<Content: View>: View {
    var spacing: CGFloat = 18
    @ViewBuilder var content: Content

    var body: some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) { content }
        } else {
            content
        }
        #else
        content
        #endif
    }
}

extension View {
    func dawnGlass(cornerRadius: CGFloat = 28, interactive: Bool = true) -> some View {
        modifier(DawnGlassBackground(cornerRadius: cornerRadius, interactive: interactive))
    }

    @ViewBuilder
    func dawnGlassID(_ id: String, in namespace: Namespace.ID) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            glassEffectID(id, in: namespace)
        } else {
            self
        }
        #else
        self
        #endif
    }
}

struct DawnBackdrop: View {
    var body: some View {
        LinearGradient(
            colors: [DawnPalette.skyTop, DawnPalette.skyMid, DawnPalette.skyBottom],
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
        .overlay(alignment: .topLeading) {
            Circle()
                .fill(DawnPalette.accentSoft.opacity(0.28))
                .frame(width: 280, height: 280)
                .blur(radius: 40)
                .offset(x: -60, y: -80)
        }
    }
}
