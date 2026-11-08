import SwiftUI

struct GoalsView: View {
    @Environment(TransactionStore.self) private var txs
    @Environment(GoalStore.self) private var goals
    @Environment(AppEnvironment.self) private var env
    @State private var editing = false
    private let duration = 1.8

    var body: some View {
        let now = Date()
        let cal = Calendar.current
        let p = env.currentGoalProgress(now: now)
        let progress = p ?? GoalProgress(target: 0, earned: txs.income(in: cal.monthRange(of: now)), daysLeft: cal.daysLeftInMonth(from: now))

        ZStack {
            OrbBackground(orbs: [
                Orb(color: GM.gold, alignment: .top, offset: CGSize(width: 0, height: -120), duration: 11),
                Orb(color: GM.violet, alignment: .trailing, offset: CGSize(width: 100, height: 120), duration: 13),
                Orb(color: GM.income, size: 320, alignment: .bottomLeading, offset: CGSize(width: -100, height: 80), duration: 9.5),
            ])
            ScrollView {
                VStack(spacing: 12) {
                    ScreenHeader(title: "Income goal") {
                        GlassIconButton(systemName: "pencil", label: "Edit goal") { editing = true }
                    }
                    .padding(.top, 8)
                    hero(progress, now: now)
                    chips(progress)
                    milestones(progress)
                    pastMonths(now: now)
                }
                .padding(.horizontal, 20)
                .tabBarInset()
            }
            .scrollIndicators(.hidden)
        }
        .sheet(isPresented: $editing) {
            AmountEditSheet(title: "\(DateFmt.month(now)) income goal",
                            footnote: "Counts suit sales only. New months start with this target.",
                            initial: progress.target) { goals.setTarget($0, for: now) }
        }
    }

    // MARK: Hero

    private func hero(_ p: GoalProgress, now: Date) -> some View {
        VStack(spacing: 14) {
            Text(p.target > 0 ? "\(DateFmt.month(now)) target · \(formatTSh(p.target))" : "\(DateFmt.month(now)) target")
                .eyebrow()
                .frame(maxWidth: .infinity)
            ZStack {
                RingView(progress: p.fraction, lineWidth: 14, glow: true, duration: duration)
                VStack(spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        CountUpText(value: p.percent, duration: duration).gm(46, .heavy, tracking: -1)
                        Text("%").gm(22, .bold).foregroundStyle(GM.gold)
                    }
                    .foregroundStyle(.white)
                    Text("of goal").gm(15).foregroundStyle(GM.textSecondary)
                }
            }
            .frame(width: 176, height: 176)
            .padding(.vertical, 4)
            if p.target == 0 {
                Button { editing = true } label: {
                    Text("Set your monthly target").gm(15, .bold).foregroundStyle(GM.onAccent)
                        .padding(.horizontal, 22).frame(minHeight: 44)
                        .background(Capsule().fill(GM.goldGradient))
                }
            }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("TSh").gm(17).foregroundStyle(GM.textSecondary)
                CountUpText(value: p.earned, duration: duration, spoken: spokenTSh).gm(24, .bold).foregroundStyle(.white)
                Text("earned from suits").gm(17).foregroundStyle(GM.textSecondary)
            }
            .lineLimit(1).minimumScaleFactor(0.6)
        }
        .padding(.vertical, 20).padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
        .glassCard(radius: 30, tint: GM.gold)
    }

    private func chips(_ p: GoalProgress) -> some View {
        HStack(spacing: 10) {
            chip("Still to make", value: p.remaining, color: GM.gold, flex: 1.45)
            chip("Days left", value: p.daysLeft, color: .white, flex: 1)
            chip("Needed / day", value: p.neededPerDay, color: .white, flex: 1.3)
        }
    }

    private func chip(_ title: String, value: Int, color: Color, flex: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).gm(13.5).foregroundStyle(GM.textSecondary).lineLimit(1).minimumScaleFactor(0.8)
            CountUpText(value: value, duration: duration, spoken: title == "Days left" ? { "\($0) days" } : spokenTSh)
                .gm(22, .heavy, tracking: -0.3).foregroundStyle(color)
                .lineLimit(1).minimumScaleFactor(0.6)
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .layoutPriority(Double(flex))
        .glassChip(radius: 18, fill: color == GM.gold ? GM.gold.opacity(0.08) : Color.white.opacity(0.065),
                   border: color == GM.gold ? GM.gold.opacity(0.35) : Color.white.opacity(0.11))
    }

    // MARK: Milestones

    private func milestones(_ p: GoalProgress) -> some View {
        let avg = txs.averageSale
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("Milestones").gm(18, .bold).foregroundStyle(.white)
                Spacer(minLength: 8)
                Text(p.suitsText(averageSale: avg)).gm(13).foregroundStyle(GM.textSecondary)
                    .multilineTextAlignment(.trailing).lineLimit(2)
            }
            MilestoneBar(progress: p.fraction, amounts: p.milestoneAmounts, duration: duration)
                .frame(height: 50)
        }
        .padding(18)
        .glassCard(radius: 24, tint: GM.violet)
    }

    // MARK: Past months

    private func pastMonths(now: Date) -> some View {
        let cal = Calendar.current
        let rows: [(label: String, earned: Int, target: Int?)] = (1...3).map { i in
            let d = cal.addingMonths(-i, to: now)
            let range = cal.monthRange(of: d)
            return (String(DateFmt.month(d).prefix(3)), txs.income(in: range), goals.target(for: d))
        }
        return VStack(alignment: .leading, spacing: 14) {
            Text("Past months").gm(18, .bold).foregroundStyle(.white)
            ForEach(rows, id: \.label) { r in
                let hit = r.target.map { r.earned >= $0 }
                let frac = r.target.map { $0 > 0 ? min(1, Double(r.earned) / Double($0)) : 0 } ?? 0
                let color = (hit ?? true) ? GM.income : GM.expense
                HStack(spacing: 12) {
                    Text(r.label).gm(16).foregroundStyle(GM.textSecondary).frame(width: 36, alignment: .leading)
                    Reveal(duration: duration) { p in
                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.white.opacity(0.1))
                                Capsule().fill(color).frame(width: max(8, g.size.width * frac * p))
                            }
                        }
                    }
                    .frame(height: 7)
                    Text(formatGrouped(r.earned)).gm(16, .semibold).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7)
                    Group {
                        if let hit {
                            Text(hit ? "Hit" : "Miss").gm(13.5, .bold)
                                .foregroundStyle(hit ? GM.income : GM.expense)
                                .frame(width: 52, height: 28)
                                .background(Capsule().fill((hit ? GM.income : GM.expense).opacity(0.16)))
                        } else {
                            Color.clear.frame(width: 52, height: 28)
                        }
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(r.label), \(spokenTSh(r.earned))\(hit.map { $0 ? ", goal hit" : ", goal missed" } ?? "")")
            }
        }
        .padding(18)
        .glassCard(radius: 24, tint: GM.income)
    }
}

struct MilestoneBar: View {
    let progress: Double
    let amounts: [Int]
    var duration: Double = 1.8

    var body: some View {
        Reveal(duration: duration) { p in
            GeometryReader { g in
                let inset: CGFloat = 10
                let w = g.size.width - inset * 2
                ZStack(alignment: .topLeading) {
                    Capsule().fill(Color.white.opacity(0.1)).frame(height: 10)
                        .offset(x: inset - 6, y: 4).frame(width: w + 12)
                    Capsule().fill(GM.goldGradient)
                        .frame(width: max(10, (w + 12) * min(progress, 1) * p), height: 10)
                        .offset(x: inset - 6, y: 4)
                    ForEach(0..<4, id: \.self) { i in
                        let frac = Double(i + 1) / 4
                        let reached = progress >= frac
                        let x = inset + w * frac
                        Circle()
                            .fill(reached ? GM.gold : GM.bg)
                            .overlay(Circle().strokeBorder(reached ? GM.goldDeep : Color.white.opacity(0.45), lineWidth: 2.5))
                            .frame(width: 18, height: 18)
                            .opacity(p > 0.05 ? 1 : 0)
                            .position(x: x, y: 9)
                        Text(formatCompact(amounts[i])).gm(14).foregroundStyle(GM.textSecondary)
                            .position(x: x, y: 40)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Milestones at " + amounts.map { spokenTSh($0) }.joined(separator: ", ") + ". \(Int(progress * 100)) percent reached.")
    }
}
