import SwiftUI

// MARK: - Count-up number

private struct AnimatableNumber: View, Animatable {
    var value: Double
    let format: (Int) -> String
    var animatableData: Double {
        get { value }
        set { value = newValue }
    }
    var body: some View { Text(format(Int(value.rounded()))) }
}

/// Animates 0 → value on first appearance (ease-out-quart, 1.6 s by default),
/// then follows value changes with a short spring. Reduce Motion: 0.2 s fade only.
struct CountUpText: View {
    let value: Int
    var duration: Double = 1.6
    var format: (Int) -> String = formatGrouped
    var spoken: ((Int) -> String)? = nil

    @State private var shown: Double = 0
    @State private var opacity: Double = 1
    @State private var started = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        AnimatableNumber(value: shown, format: format)
            .opacity(opacity)
            .onAppear {
                guard !started else { return }
                started = true
                if reduceMotion {
                    shown = Double(value)
                    opacity = 0
                    withAnimation(.easeInOut(duration: 0.2)) { opacity = 1 }
                } else {
                    withAnimation(Motion.countUp(duration)) { shown = Double(value) }
                }
            }
            .onChange(of: value) { _, new in
                if reduceMotion {
                    shown = Double(new)
                } else {
                    withAnimation(Motion.valueChange) { shown = Double(new) }
                }
            }
            .accessibilityElement()
            .accessibilityLabel((spoken ?? { formatGrouped($0) })(value))
    }
}

/// Integer counter that rolls with `.numericText()` (used for streaks).
struct RollingInt: View {
    let value: Int
    var body: some View {
        Text("\(value)")
            .contentTransition(.numericText(value: Double(value)))
            .animation(.spring(response: 0.35, dampingFraction: 0.7), value: value)
    }
}

// MARK: - Ring

struct RingView: View {
    let progress: Double          // 0...1
    var lineWidth: CGFloat = 14
    var glow: Bool = true
    var duration: Double = 1.6

    @State private var p: Double = 0
    @State private var started = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let clamped = min(max(progress, 0), 1)
        ZStack {
            Circle().stroke(Color.white.opacity(0.1), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(p, 0.0001))
                .stroke(GM.goldGradient, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .shadow(color: glow ? GM.gold.opacity(0.55) : .clear, radius: lineWidth * 1.1)
        }
        .padding(lineWidth / 2)
        .onAppear {
            guard !started else { return }
            started = true
            if reduceMotion { withAnimation(.easeInOut(duration: 0.2)) { p = clamped } }
            else { withAnimation(Motion.countUp(duration)) { p = clamped } }
        }
        .onChange(of: clamped) { _, new in
            if reduceMotion { p = new } else { withAnimation(Motion.valueChange) { p = new } }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Donut

struct DonutSegment: Identifiable {
    let id: String
    let color: Color
    let value: Int
}

struct DonutView: View {
    let segments: [DonutSegment]
    var lineWidth: CGFloat = 24
    var size: CGFloat = 128
    var gap: CGFloat = 2

    var body: some View {
        Reveal { p in
            let total = max(1, segments.reduce(0) { $0 + $1.value })
            let radius = size / 2 - lineWidth / 2
            let gapFraction = gap / (2 * .pi * radius)
            let starts = segments.indices.map { i in
                segments[..<i].reduce(0.0) { $0 + Double($1.value) / Double(total) }
            }
            ZStack {
                Circle().stroke(Color.white.opacity(0.06), lineWidth: lineWidth)
                ForEach(Array(segments.enumerated()), id: \.element.id) { i, seg in
                    let frac = Double(seg.value) / Double(total)
                    let s = starts[i] * p + gapFraction / 2
                    let e = (starts[i] + frac) * p - gapFraction / 2
                    Circle()
                        .trim(from: s, to: max(s, e))
                        .stroke(seg.color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt))
                        .rotationEffect(.degrees(-90))
                }
            }
            .padding(lineWidth / 2)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// MARK: - Keypad

struct KeypadView: View {
    @Binding var digits: String
    var keyHeight: CGFloat = 48
    var spacing: CGFloat = 8
    static let maxDigits = 9

    private let keys = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "000", "0", "⌫"]

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: spacing), count: 3), spacing: spacing) {
            ForEach(keys, id: \.self) { key in
                Button { tap(key) } label: {
                    Group {
                        if key == "⌫" { Image(systemName: "delete.left").font(.system(size: 20, weight: .semibold)) }
                        else { Text(key).gm(22, .semibold) }
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: keyHeight)
                    .glassChip(radius: 18)
                    .contentShape(Rectangle())
                }
                .buttonStyle(KeyStyle())
                .accessibilityLabel(key == "⌫" ? "Delete" : key)
            }
        }
    }

    private func tap(_ key: String) {
        Haptics.light()
        if key == "⌫" {
            if !digits.isEmpty { digits.removeLast() }
            return
        }
        var next = digits + key
        // Strip leading zeros.
        while next.hasPrefix("0") { next.removeFirst() }
        if next.count > Self.maxDigits { return }
        digits = next
    }

    private struct KeyStyle: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .opacity(configuration.isPressed ? 0.6 : 1)
                .scaleEffect(configuration.isPressed ? 0.97 : 1)
                .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
        }
    }
}

// MARK: - Toggle & segmented

struct GlassToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle(); Haptics.light() } label: {
            HStack {
                configuration.label
                Spacer()
                ZStack(alignment: configuration.isOn ? .trailing : .leading) {
                    Capsule()
                        .fill(configuration.isOn ? GM.income : Color.white.opacity(0.14))
                        .animation(.easeInOut(duration: 0.25), value: configuration.isOn)
                    Circle().fill(.white).padding(3)
                        .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
                }
                .frame(width: 50, height: 30)
                .animation(.spring(response: 0.3, dampingFraction: 0.7), value: configuration.isOn)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(configuration.isOn ? "On" : "Off")
    }
}

struct GlassSegmented<T: Hashable>: View {
    let items: [T]
    @Binding var selection: T
    let title: (T) -> String
    var selectedFill: (T) -> AnyShapeStyle = { _ in AnyShapeStyle(Color.white) }
    var selectedText: (T) -> Color = { _ in .black }
    var height: CGFloat = 44
    @Namespace private var ns

    var body: some View {
        HStack(spacing: 0) {
            ForEach(items, id: \.self) { item in
                let on = item == selection
                Button {
                    guard !on else { return }
                    Haptics.light()
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { selection = item }
                } label: {
                    Text(title(item))
                        .gm(15, .bold)
                        .foregroundStyle(on ? selectedText(item) : GM.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: height)
                        .background {
                            if on {
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(selectedFill(item))
                                    .matchedGeometryEffect(id: "pill", in: ns)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(4)
        .glassChip(radius: 18, fill: Color.white.opacity(0.07), border: Color.white.opacity(0.14))
    }
}

// MARK: - Rows and headers

struct TransactionRow: View {
    let tx: Transaction
    var subtitle: String

    var body: some View {
        let style = Catalog.style(kind: tx.kind, category: tx.category)
        HStack(spacing: 12) {
            Image(systemName: style.icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(style.iconColor)
                .frame(width: 38, height: 38)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(style.color.opacity(0.22)))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).gm(14.5, .semibold).foregroundStyle(.white).lineLimit(1)
                Text(subtitle).gm(12.5).foregroundStyle(GM.textSecondary).lineLimit(1)
            }
            Spacer(minLength: 8)
            Text(formatSigned(tx.amount, kind: tx.kind))
                .gm(16, .bold)
                .foregroundStyle(tx.kind == .sale ? GM.income : GM.expense)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
        .frame(minHeight: 58)
        .glassChip(radius: 20, fill: Color.white.opacity(0.07))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title), \(tx.category), \(tx.kind == .sale ? "sale" : "expense") of \(spokenTSh(tx.amount)), \(subtitle)")
    }

    private var title: String {
        tx.note.isEmpty ? (tx.kind == .sale ? "\(tx.category) sale" : tx.category) : tx.note
    }
}

struct ScreenHeader<Trailing: View>: View {
    let title: String
    var subtitle: String? = nil
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).screenTitle()
                if let subtitle { Text(subtitle).gm(14.5).foregroundStyle(GM.textSecondary) }
            }
            Spacer(minLength: 8)
            trailing
        }
    }
}

/// Header used by pushed screens: back button, centred title, trailing slot.
struct PushedHeader<Trailing: View>: View {
    let title: String
    var back: () -> Void
    @ViewBuilder var trailing: Trailing

    var body: some View {
        ZStack {
            Text(title).gm(18, .bold).foregroundStyle(.white)
            HStack {
                GlassIconButton(systemName: "chevron.left", label: "Back", action: back)
                Spacer()
                trailing.frame(minWidth: 44)
            }
        }
    }
}

extension View {
    /// Space so content clears the floating tab bar.
    func tabBarInset() -> some View { padding(.bottom, 100) }
}
