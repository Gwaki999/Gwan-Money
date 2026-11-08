import SwiftUI
import Charts

/// Compact number ("6.48M") whose unit suffix is smaller, with count-up.
struct CompactValue: View {
    let value: Int
    var size: CGFloat = 24
    var color: Color = .white

    private var divisor: Double {
        let a = abs(value)
        return a >= 1_000_000 ? 1_000_000 : (a >= 1_000 ? 1_000 : 1)
    }
    private var suffix: String { divisor == 1_000_000 ? "M" : (divisor == 1_000 ? "K" : "") }

    var body: some View {
        let d = divisor
        HStack(alignment: .firstTextBaseline, spacing: 1) {
            CountUpText(value: value, format: { v in
                var s = String(format: "%.2f", Double(abs(v)) / d)
                while s.hasSuffix("0") { s.removeLast() }
                if s.hasSuffix(".") { s.removeLast() }
                return (v < 0 ? "\u{2212}" : "") + s
            }, spoken: spokenTSh)
            .gm(size, .heavy, tracking: -0.4)
            Text(suffix).gm(size * 0.6, .bold)
        }
        .foregroundStyle(color)
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }
}

struct StatsView: View {
    @Environment(TransactionStore.self) private var txs
    @State private var period: StatsPeriod = .month

    private struct Point: Identifiable {
        let id: String
        let label: String
        let series: String
        let value: Int
    }

    var body: some View {
        let now = Date()
        let cal = Calendar.current
        let range = Calc.range(for: period, containing: now, cal: cal)
        let income = txs.income(in: range)
        let expenses = txs.expenses(in: range)
        let kept = Calc.keptPercent(income: income, expenses: expenses)
        let cats = Calc.categoryTotals(txs.items, in: range)
        let buckets = Calc.buckets(txs.items, period: period, now: now, cal: cal)

        ZStack {
            OrbBackground(orbs: [
                Orb(color: GM.violet, alignment: .topTrailing, offset: CGSize(width: 90, height: -60), duration: 12),
                Orb(color: GM.income, alignment: .leading, offset: CGSize(width: -110, height: 160), duration: 10),
                Orb(color: GM.gold, size: 320, alignment: .bottomTrailing, offset: CGSize(width: 90, height: 40), duration: 14),
            ])
            ScrollView {
                VStack(spacing: 12) {
                    ScreenHeader(title: "Stats") {
                        Text(monthLabel(now)).gm(16, .medium).foregroundStyle(GM.textSecondary).padding(.top, 12)
                    }
                    .padding(.top, 8)
                    GlassSegmented(items: StatsPeriod.allCases, selection: $period, title: { $0.rawValue }, height: 42)
                    chips(income: income, expenses: expenses, kept: kept)
                    flowCard(buckets)
                    donutCard(cats, total: expenses)
                    insightCard(Calc.insight(txs.items, period: period, now: now, cal: cal))
                }
                .padding(.horizontal, 20)
                .tabBarInset()
            }
            .scrollIndicators(.hidden)
        }
    }

    private func monthLabel(_ now: Date) -> String {
        switch period {
        case .week: return "This week"
        case .month: return DateFmt.monthYear(now)
        case .year: return String(Calendar.current.component(.year, from: now))
        }
    }

    private func chips(income: Int, expenses: Int, kept: Int) -> some View {
        HStack(spacing: 10) {
            statChip("Suit sales", color: GM.income) { CompactValue(value: income, size: 24, color: GM.income) }
            statChip("Expenses", color: GM.expense) { CompactValue(value: expenses, size: 24, color: GM.expense) }
            statChip("Kept", color: GM.gold, gold: true) {
                HStack(alignment: .firstTextBaseline, spacing: 1) {
                    CountUpText(value: kept, spoken: { "\($0) percent" }).gm(24, .heavy, tracking: -0.4)
                    Text("%").gm(14, .bold)
                }
                .foregroundStyle(GM.gold)
            }
        }
    }

    private func statChip<V: View>(_ title: String, color: Color, gold: Bool = false, @ViewBuilder value: () -> V) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).gm(13.5).foregroundStyle(GM.textSecondary).lineLimit(1)
            value()
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassChip(radius: 18, fill: gold ? GM.gold.opacity(0.1) : Color.white.opacity(0.065),
                   border: gold ? GM.gold.opacity(0.4) : Color.white.opacity(0.11))
    }

    // MARK: Money flow

    private func flowCard(_ buckets: [FlowBucket]) -> some View {
        let points = buckets.flatMap { b in
            [Point(id: "\(b.id)i", label: b.label, series: "In", value: b.income),
             Point(id: "\(b.id)o", label: b.label, series: "Out", value: b.expense)]
        }
        let yMax = max(1, points.map(\.value).max() ?? 1)
        let chartHeight: CGFloat = 170
        let minBar = Double(yMax) * 2 / Double(chartHeight)
        let title = period == .week ? "Money flow by day" : (period == .month ? "Money flow by week" : "Money flow by month")

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(title).gm(17, .bold).foregroundStyle(.white)
                Spacer()
                legendDot(GM.income, "In")
                legendDot(GM.expense, "Out").padding(.leading, 6)
            }
            Reveal { p in
                Chart(points) { pt in
                    BarMark(x: .value("Period", pt.label),
                            y: .value("TSh", max(Double(pt.value) * p, minBar * (pt.value >= 0 ? 1 : 0))),
                            width: .fixed(period == .year ? 8 : 18))
                        .foregroundStyle(by: .value("Series", pt.series))
                        .position(by: .value("Series", pt.series), axis: .horizontal, span: .ratio(1))
                        .cornerRadius(6)
                }
                .chartForegroundStyleScale([
                    "In": LinearGradient(colors: [GM.incomeLight, GM.incomeDeep], startPoint: .top, endPoint: .bottom),
                    "Out": LinearGradient(colors: [GM.expenseSoft, Color(hex: 0xE04560)], startPoint: .top, endPoint: .bottom),
                ])
                .chartLegend(.hidden)
                .chartYScale(domain: 0...Double(yMax))
                .chartYAxis {
                    AxisMarks(values: [0]) { _ in AxisGridLine().foregroundStyle(Color.white.opacity(0.18)) }
                }
                .chartXAxis {
                    AxisMarks { _ in
                        AxisValueLabel().font(.system(size: 13)).foregroundStyle(GM.textSecondary)
                    }
                }
                .frame(height: chartHeight)
            }
            .animation(.spring(duration: 0.6), value: period)
        }
        .padding(18)
        .glassCard(radius: 24)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title). " + buckets.map { "\($0.label): in \(spokenTSh($0.income)), out \(spokenTSh($0.expense))" }.joined(separator: ". "))
    }

    private func legendDot(_ c: Color, _ t: String) -> some View {
        HStack(spacing: 6) {
            Circle().fill(c).frame(width: 9, height: 9)
            Text(t).gm(13.5).foregroundStyle(GM.textSecondary)
        }
    }

    // MARK: Donut

    private func donutCard(_ cats: [(category: ExpenseCategory, total: Int)], total: Int) -> some View {
        HStack(spacing: 18) {
            ZStack {
                if cats.isEmpty {
                    Circle().stroke(Color.white.opacity(0.08), lineWidth: 24).padding(12)
                } else {
                    DonutView(segments: cats.map { DonutSegment(id: $0.category.rawValue, color: Catalog.style($0.category).color, value: $0.total) },
                              lineWidth: 24, size: 128)
                }
                VStack(spacing: 0) {
                    CompactValue(value: total, size: 22)
                    Text("spent").gm(12.5).foregroundStyle(GM.textSecondary)
                }
            }
            .frame(width: 128, height: 128)

            VStack(spacing: 8) {
                if cats.isEmpty {
                    Text("No spending yet").gm(14.5).foregroundStyle(GM.textSecondary).frame(maxWidth: .infinity, alignment: .leading)
                }
                ForEach(cats, id: \.category) { c in
                    HStack(spacing: 8) {
                        Circle().fill(Catalog.style(c.category).color).frame(width: 10, height: 10)
                        Text(c.category.rawValue).gm(13.5).foregroundStyle(.white.opacity(0.92)).lineLimit(1).minimumScaleFactor(0.8)
                        Spacer(minLength: 4)
                        Text(formatPercent(Double(c.total) / Double(max(total, 1)))).gm(13.5, .bold).foregroundStyle(.white)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .padding(16)
        .glassCard(radius: 24, tint: GM.income)
    }

    // MARK: Insight

    private func insightCard(_ text: String) -> some View {
        var attr = AttributedString(text)
        if let r = text.range(of: "is business"),
           let lower = AttributedString.Index(text.startIndex, within: attr),
           let upper = AttributedString.Index(r.upperBound, within: attr) {
            attr[lower..<upper].font = .system(size: 15, weight: .bold)
        }
        return HStack(alignment: .top, spacing: 12) {
            Image(systemName: "lightbulb").font(.system(size: 16, weight: .semibold)).foregroundStyle(GM.gold)
                .frame(width: 34, height: 34)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(GM.gold.opacity(0.2)))
            Text(attr).font(.system(size: 15)).foregroundStyle(.white.opacity(0.92))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(16)
        .glassChip(radius: 22, fill: GM.gold.opacity(0.09), border: GM.gold.opacity(0.4))
    }
}
