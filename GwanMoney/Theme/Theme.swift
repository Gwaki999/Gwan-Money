import SwiftUI
import UIKit

// MARK: - Color tokens

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }
}

enum GM {
    static let bg = Color(hex: 0x06080F)
    static let income = Color(hex: 0x2EE6A6)
    static let incomeDeep = Color(hex: 0x16A874)
    static let incomeLight = Color(hex: 0x5CF2BD)
    static let incomeButtonEnd = Color(hex: 0x1DC98A)
    static let expense = Color(hex: 0xFF6B81)
    static let expenseSoft = Color(hex: 0xFF8A9B)
    static let gold = Color(hex: 0xF6C768)
    static let goldDeep = Color(hex: 0xF0A93B)
    static let goldLight = Color(hex: 0xFFE19A)
    static let violet = Color(hex: 0x7D6CFF)
    static let violetText = Color(hex: 0xB3A9FF)
    static let sky = Color(hex: 0x5CC8FF)
    static let orange = Color(hex: 0xFF9F5C)
    static let grey = Color(hex: 0x8A93A6)

    static let textPrimary = Color.white
    static let textSecondary = Color.white.opacity(0.62)
    static let textTertiary = Color.white.opacity(0.50)
    /// Dark text used on bright green / gold fills.
    static let onAccent = Color(hex: 0x04271B)

    static let incomeGradient = LinearGradient(colors: [incomeLight, incomeButtonEnd], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let expenseGradient = LinearGradient(colors: [Color(hex: 0xFF8A9B), Color(hex: 0xFF5570)], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let goldGradient = LinearGradient(colors: [goldLight, goldDeep], startPoint: .topLeading, endPoint: .bottomTrailing)
}

// MARK: - Category styling

struct CatStyle {
    let icon: String
    let color: Color      // fill tint / bars
    let iconColor: Color  // glyph on the tinted square
}

enum Catalog {
    static func style(kind: Transaction.Kind, category: String) -> CatStyle {
        if kind == .sale { return CatStyle(icon: category == SuitType.other.rawValue ? "ellipsis" : "tshirt", color: GM.income, iconColor: GM.income) }
        switch ExpenseCategory(rawValue: category) ?? .other {
        case .shopping: return CatStyle(icon: "bag", color: GM.expense, iconColor: GM.expenseSoft)
        case .travel: return CatStyle(icon: "paperplane", color: GM.sky, iconColor: GM.sky)
        case .entertainment: return CatStyle(icon: "film", color: GM.orange, iconColor: GM.orange)
        case .businessAds: return CatStyle(icon: "megaphone", color: GM.violet, iconColor: GM.violetText)
        case .businessCosts: return CatStyle(icon: "briefcase", color: GM.gold, iconColor: GM.gold)
        case .other: return CatStyle(icon: "ellipsis", color: GM.grey, iconColor: GM.grey)
        }
    }

    static func style(_ c: ExpenseCategory) -> CatStyle { style(kind: .expense, category: c.rawValue) }
    static func style(_ s: SuitType) -> CatStyle { style(kind: .sale, category: s.rawValue) }

    static func habit(iconName: String) -> (tint: Color, text: Color) {
        switch iconName {
        case "shield": return (GM.violet, GM.violetText)
        case "creditcard": return (GM.expense, GM.expenseSoft)
        default: return (GM.gold, GM.gold)
        }
    }
}

// MARK: - Typography

struct GMFont: ViewModifier {
    @ScaledMetric private var size: CGFloat
    let weight: Font.Weight
    let tracking: CGFloat

    init(size: CGFloat, weight: Font.Weight, tracking: CGFloat) {
        _size = ScaledMetric(wrappedValue: size, relativeTo: .body)
        self.weight = weight
        self.tracking = tracking
    }

    func body(content: Content) -> some View {
        content
            .font(.system(size: size, weight: weight))
            .monospacedDigit()
            .tracking(tracking)
    }
}

extension View {
    /// System font, tabular figures, scales with Dynamic Type.
    func gm(_ size: CGFloat, _ weight: Font.Weight = .regular, tracking: CGFloat = 0) -> some View {
        modifier(GMFont(size: size, weight: weight, tracking: tracking))
    }

    func screenTitle() -> some View { gm(28, .heavy, tracking: -0.6).foregroundStyle(GM.textPrimary) }
    func eyebrow() -> some View { gm(12, .semibold, tracking: 0.6).textCase(.uppercase).foregroundStyle(GM.textSecondary) }
    func sectionTitle() -> some View { gm(17, .bold).foregroundStyle(GM.textPrimary) }
    func cardTitle() -> some View { gm(15, .semibold).foregroundStyle(GM.textPrimary) }
    func caption2GM() -> some View { gm(12.5).foregroundStyle(GM.textSecondary) }
}

// MARK: - Glass surfaces

struct GlassCard: ViewModifier {
    var radius: CGFloat = 24
    var tint: Color? = nil
    var borderColor: Color = Color.white.opacity(0.15)
    var strong: Bool = false

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .background {
                ZStack {
                    shape.fill(strong ? AnyShapeStyle(.regularMaterial) : AnyShapeStyle(.ultraThinMaterial))
                    shape.fill(LinearGradient(colors: [Color.white.opacity(0.14), Color.white.opacity(0.05)],
                                              startPoint: .topLeading, endPoint: .bottomTrailing))
                    if let tint {
                        shape.fill(RadialGradient(colors: [tint.opacity(0.22), .clear],
                                                  center: .bottomTrailing, startRadius: 0, endRadius: 260))
                    }
                }
            }
            .overlay { shape.strokeBorder(borderColor, lineWidth: 1) }
            .overlay {
                shape.strokeBorder(LinearGradient(colors: [Color.white.opacity(0.18), .clear],
                                                  startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.35)), lineWidth: 1)
            }
            .clipShape(shape)
            .shadow(color: .black.opacity(0.3), radius: 30, y: 10)
    }
}

struct GlassChip: ViewModifier {
    var radius: CGFloat = 18
    var fill: Color = Color.white.opacity(0.065)
    var border: Color = Color.white.opacity(0.11)

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .background(shape.fill(fill))
            .overlay(shape.strokeBorder(border, lineWidth: 1))
    }
}

extension View {
    func glassCard(radius: CGFloat = 24, tint: Color? = nil, border: Color = Color.white.opacity(0.15), strong: Bool = false) -> some View {
        modifier(GlassCard(radius: radius, tint: tint, borderColor: border, strong: strong))
    }

    func glassChip(radius: CGFloat = 18, fill: Color = Color.white.opacity(0.065), border: Color = Color.white.opacity(0.11)) -> some View {
        modifier(GlassChip(radius: radius, fill: fill, border: border))
    }
}

/// 40–44 pt circular glass icon button.
struct GlassIconButton: View {
    let systemName: String
    let label: String
    var size: CGFloat = 44
    var tint: Color = .white
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: size, height: size)
                .background(Circle().fill(.ultraThinMaterial))
                .overlay(Circle().strokeBorder(Color.white.opacity(0.15), lineWidth: 1))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

// MARK: - Orb background

struct Orb {
    var color: Color
    var size: CGFloat = 340
    var alignment: Alignment
    var offset: CGSize = .zero
    var duration: Double = 11
}

struct OrbBackground: View {
    var orbs: [Orb]
    @State private var drift = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            GM.bg
            ForEach(Array(orbs.enumerated()), id: \.offset) { _, o in
                Circle()
                    .fill(RadialGradient(colors: [o.color.opacity(0.55), o.color.opacity(0)],
                                         center: .center, startRadius: 0, endRadius: o.size / 2))
                    .frame(width: o.size, height: o.size)
                    .blur(radius: 26)
                    .offset(x: o.offset.width + (drift ? 26 : 0), y: o.offset.height + (drift ? -20 : 0))
                    .animation(reduceMotion ? nil : .easeInOut(duration: o.duration).repeatForever(autoreverses: true), value: drift)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: o.alignment)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .onAppear { if !reduceMotion { drift = true } }
        .animation(.easeInOut(duration: 0.6), value: orbs.map { $0.color.description })
    }
}

// MARK: - Haptics & motion

enum Haptics {
    static func light() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    static func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
}

enum Motion {
    /// ease-out-quart: 1 - (1 - p)^4, as a cubic bezier.
    static func countUp(_ duration: Double = 1.6) -> Animation { .timingCurve(0.25, 1, 0.5, 1, duration: duration) }
    static let valueChange: Animation = .spring(duration: 0.6)
}

/// Drives a 0→1 progress with the shared curve once, on first appearance.
struct Reveal<Content: View>: View {
    var duration: Double = 1.6
    @ViewBuilder var content: (Double) -> Content
    @State private var p: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        content(p)
            .onAppear {
                if reduceMotion {
                    withAnimation(.easeInOut(duration: 0.2)) { p = 1 }
                } else {
                    withAnimation(Motion.countUp(duration)) { p = 1 }
                }
            }
    }
}

// MARK: - Swipe-back with hidden navigation bar

extension UINavigationController: @retroactive UIGestureRecognizerDelegate {
    open override func viewDidLoad() {
        super.viewDidLoad()
        interactivePopGestureRecognizer?.delegate = self
    }

    public func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        viewControllers.count > 1
    }
}
