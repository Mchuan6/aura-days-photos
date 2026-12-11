import SwiftUI
import UIKit

/// Shared palette, surfaces and motion. All motion respects Reduce Motion.
enum Aura {
    static let background = Color.white
    static let mist = Color(hex: "F2F7F5")
    static let ink = Color.primary
    static let secondary = Color.secondary
    static let tertiary = Color.secondary.opacity(0.75)
    static let sea = Color(hex: "076B62")
    static let seaMist = Color(hex: "A9CFC7")
    static let gold = Color(hex: "DA9E64")
    static let spring = Animation.spring(response: 0.44, dampingFraction: 0.68)
    static let iridescent = LinearGradient(colors: [.white.opacity(0.8), seaMist.opacity(0.6), .white.opacity(0.2)], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let heroGradient = LinearGradient(colors: [Color(hex: "D5EBE7"), Color(hex: "8BBCBA"), Color(hex: "47777A")], startPoint: .topLeading, endPoint: .bottomTrailing)
}

extension Color {
    init(hex: String) {
        let value = UInt64(hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted), radix: 16) ?? 0
        self.init(red: Double((value >> 16) & 255) / 255, green: Double((value >> 8) & 255) / 255, blue: Double(value & 255) / 255)
    }
}

struct HyperGlass: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    var radius: CGFloat = 28
    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(reduceTransparency ? AnyShapeStyle(Aura.mist) : AnyShapeStyle(.thinMaterial))
            }
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(Aura.iridescent, lineWidth: 1))
            .shadow(color: Color.black.opacity(0.065), radius: 11, y: 4)
    }
}

extension View {
    func hyperGlass(radius: CGFloat = 28) -> some View { modifier(HyperGlass(radius: radius)) }
    func glassCapsule() -> some View { hyperGlass(radius: 100) }
    func auraPage() -> some View {
        frame(maxWidth: 680).frame(maxWidth: .infinity).padding(.horizontal, 18)
    }
    func auraEntrance(_ index: Int = 0) -> some View { modifier(AuraEntrance(index: index)) }
}

struct AuraEntrance: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false
    var index: Int
    func body(content: Content) -> some View {
        content.opacity(appeared ? 1 : 0)
            .offset(y: appeared || reduceMotion ? 0 : 18)
            .onAppear {
                withAnimation(reduceMotion ? nil : Aura.spring.delay(Double(min(index, 6)) * 0.045)) { appeared = true }
            }
    }
}

struct BounceButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.955 : 1)
            .opacity(configuration.isPressed ? 0.82 : 1)
            .animation(reduceMotion ? nil : Aura.spring, value: configuration.isPressed)
    }
}

@MainActor
enum Haptics {
    static func tap() {
        guard UserDefaults.standard.object(forKey: "aura.haptics") as? Bool ?? true else { return }
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
    }
    static func success() {
        guard UserDefaults.standard.object(forKey: "aura.haptics") as? Bool ?? true else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}

struct GlassIconButton: View {
    var systemImage: String
    var size: CGFloat = 44
    var label: String = ""
    var action: () -> Void = {}
    var body: some View {
        Button { Haptics.tap(); action() } label: {
            Image(systemName: systemImage).font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Aura.ink).frame(width: size, height: size).glassCapsule()
        }
        .buttonStyle(BounceButtonStyle())
        .accessibilityLabel(label.isEmpty ? systemImage : label)
    }
}

struct APIStatusDot: View {
    var connected: Bool
    var body: some View {
        Label(connected ? "AI 密钥已配置" : "本地模式 · 安心记录", systemImage: connected ? "sparkle" : "lock.shield")
            .font(.caption).foregroundStyle(Aura.secondary)
    }
}

struct AuraEmptyState: View {
    var icon: String
    var title: String
    var message: String
    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: icon).font(.system(size: 32, weight: .light)).foregroundStyle(Aura.sea)
                .frame(width: 76, height: 76).background(Aura.sea.opacity(0.08), in: RoundedRectangle(cornerRadius: 26))
            Text(title).font(.title3.bold())
            Text(message).font(.subheadline).foregroundStyle(Aura.secondary).multilineTextAlignment(.center)
        }.frame(maxWidth: .infinity).padding(.vertical, 38).padding(.horizontal, 18)
    }
}

struct PrimaryButton: View {
    var title: String
    var icon: String = "arrow.right"
    var action: () -> Void
    var body: some View {
        Button { Haptics.tap(); action() } label: {
            Label(title, systemImage: icon).font(.headline).foregroundStyle(.white)
                .frame(maxWidth: .infinity).padding(17)
                .background(LinearGradient(colors: [Aura.sea, Color(hex: "287A72")], startPoint: .leading, endPoint: .trailing), in: RoundedRectangle(cornerRadius: 21))
        }.buttonStyle(BounceButtonStyle())
    }
}
