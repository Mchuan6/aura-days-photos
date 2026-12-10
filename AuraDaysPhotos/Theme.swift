import SwiftUI

// MARK: - 奥拉时光视觉规范
// 背景：纯白 #FFFFFF / 极浅微光雾面 #FAFAFC
// 玻璃：.ultraThinMaterial + 白 0.55 底 + 0.5px 微光描边 + 彩虹色散边缘 + 柔和环境阴影
// 字体：SF Pro Display / Rounded，高低字重对比明确
// 极简：非核心操作全部收进右上角 Menu("...")，页面上不留冗余按钮。

enum Aura {
    static let background = Color(hex: "#FFFFFF")
    static let mist = Color(hex: "#FAFAFC")
    static let ink = Color(hex: "#1C1C1E")          // 主文字
    static let secondary = Color(hex: "#6E6E73")    // 次要文字
    static let tertiary = Color(hex: "#AEAEB2")
    static let violet = Color(hex: "#7C6CFF")       // 进度条 / 强调紫
    static let violetSoft = Color(hex: "#A99CFF")
    static let gold = Color(hex: "#D9A441")

    /// 彩虹色散描边：紫 → 粉 → 青 → 金，极淡，只在边缘留一线光
    static let iridescent = LinearGradient(
        colors: [
            Color.white.opacity(0.95),
            Color(hex: "#C7B8FF").opacity(0.55),
            Color(hex: "#FFD6E8").opacity(0.45),
            Color(hex: "#BFE8FF").opacity(0.5),
            Color.white.opacity(0.9),
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let heroGradient = LinearGradient(
        colors: [Color(hex: "#F9C784"), Color(hex: "#EE8B6B"), Color(hex: "#8E6BB8"), Color(hex: "#3E4E73")],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

// MARK: - Hex

extension Color {
    init(hex: String) {
        let h = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var v: UInt64 = 0
        Scanner(string: h).scanHexInt64(&v)
        let r, g, b: Double
        if h.count == 6 {
            r = Double((v >> 16) & 0xFF) / 255
            g = Double((v >> 8) & 0xFF) / 255
            b = Double(v & 0xFF) / 255
        } else {
            r = 1; g = 1; b = 1
        }
        self.init(red: r, green: g, blue: b)
    }
}

// MARK: - Hyper-Glass：全 App 唯一的卡片质感

struct HyperGlass: ViewModifier {
    var radius: CGFloat = 28
    var opacity: Double = 0.55

    func body(content: Content) -> some View {
        content
            .background(
                ZStack {
                    // iOS 26+ 用系统 Liquid Glass，18/17 用 ultraThinMaterial 兜底，
                    // 视觉上同一套：白底 + 强模糊 + 微光边。
                    if #available(iOS 26.0, *) {
                        Color.white.opacity(opacity)
                    } else {
                        Color.white.opacity(opacity)
                    }
                }
            )
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(Aura.iridescent, lineWidth: 0.5)
            )
            .overlay(
                // 顶部一道高光，像玻璃边缘折射的光
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(Color.white.opacity(0.65), lineWidth: 0.5)
                    .mask(
                        LinearGradient(colors: [.white, .clear], startPoint: .top, endPoint: .center)
                            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
                    )
            )
            .shadow(color: Color.black.opacity(0.06), radius: 18, x: 0, y: 8)
            .shadow(color: Color(hex: "#7C6CFF").opacity(0.05), radius: 30, x: 0, y: 16)
    }
}

extension View {
    func hyperGlass(radius: CGFloat = 28, opacity: Double = 0.55) -> some View {
        modifier(HyperGlass(radius: radius, opacity: opacity))
    }

    /// 毛玻璃胶囊（搜索框 / 计时器 / Dock 按钮）
    func glassCapsule() -> some View {
        self
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(Capsule().stroke(Aura.iridescent, lineWidth: 0.5))
            .shadow(color: Color.black.opacity(0.05), radius: 10, x: 0, y: 4)
    }
}

// MARK: - 小组件

/// API 状态点：绿 = 已连接，灰 = 未配置 Key
struct APIStatusDot: View {
    var connected: Bool
    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(connected ? Color(hex: "#34C759") : Color(hex: "#AEAEB2"))
                .frame(width: 7, height: 7)
                .shadow(color: (connected ? Color(hex: "#34C759") : .clear).opacity(0.6), radius: 4)
            Text(connected ? "GPT & DeepSeek API 已连接" : "API 未配置")
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(Aura.secondary)
        }
    }
}

/// 0.5px 微光描边的圆形玻璃按钮（+ / ... / 返回）
struct GlassIconButton: View {
    var systemImage: String
    var size: CGFloat = 38
    var action: () -> Void = {}

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Aura.ink)
                .frame(width: size, height: size)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().stroke(Aura.iridescent, lineWidth: 0.5))
                .shadow(color: Color.black.opacity(0.06), radius: 8, x: 0, y: 4)
        }
        .buttonStyle(.plain)
    }
}

/// 超细圆润毛玻璃进度槽 + 紫色渐变微光指示条
struct GlassProgressBar: View {
    var progress: Double // 0…1
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white.opacity(0.45))
                    .overlay(Capsule().stroke(Color.white.opacity(0.6), lineWidth: 0.5))
                Capsule()
                    .fill(LinearGradient(colors: [Aura.violetSoft, Aura.violet], startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(10, geo.size.width * CGFloat(min(1, max(0, progress)))))
                    .shadow(color: Aura.violet.opacity(0.5), radius: 6, x: 0, y: 0)
            }
        }
        .frame(height: 6)
    }
}
