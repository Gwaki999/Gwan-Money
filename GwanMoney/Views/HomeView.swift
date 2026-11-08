import SwiftUI

struct HomeView: View {
    @Environment(SettingsStore.self) private var settings
    @Environment(TransactionStore.self) private var txs
    @Environment(GoalStore.self) private var goals
    @Environment(HabitStore.self) private var habits
    @Environment(Router.self) private var router
    @Environment(AppEnvironment.self) private var env
    @State private var revealed = false
    @State private var revealInit = false

    private let cal = Calendar.current

    var body: some View {
        let now = Date()
        let month = cal.monthRange(of: now)
        let prevMonth = cal.monthRange(of: cal.addingMonths(-1, to: now))
        let income = txs.income(in: month)
        let expenses = txs.expenses(in: month)
        let net = income - expenses
        let prevNet = Calc.net(txs.items, in: prevMonth)
        let hasPrev = txs.items.contains { prevMonth.contains($0.date) }
        let progress = env.currentGoalProgress(now: now)

        ZStack {
            OrbBackground(orbs: [
                Orb(color: GM.income, alignment: .topLeading, offset: CGSize(width: -80, height: -90), duration: 11),
                Orb(color: GM.violet, alignment: .trailing, offset: CGSize(width: 90, height: 80), duration: 13),
                Orb(color: GM.gold, size: 320, alignment: .bottomLeading, offset: CGSize(width: -90, height: 60), duration: 9.5),
            ])
            ScrollView {
                VStack(spacing: 12) {
                    header(now)
                    hero(net: net, income: income, expenses: expenses, prevNet: prevNet, hasPrev: hasPrev, now: now)
                    goalCard(progress)
                    if let banner = overspendBanner(now) { banner }
                    habitTiles(now)
                    recent(now)
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .tabBarInset()
            }
            .scrollIndicators(.hidden)
        }
        .onAppear {
            if !revealInit { revealInit = true; revealed = !settings.hideBalanceOnOpen }
        }
    }

    // MARK: Header

    private func header(_ now: Date) -> some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(DateFmt.header(now)).gm(15).foregroundStyle(GM.textSecondary)
                Text(DateFmt.greeting(now)).gm(26, .bold, tracking: -0.4).foregroundStyle(.white)
            }
            Spacer()
            ZStack(alignment: .topTrailing) {
                GlassIconButton(systemName: "bell", label: "Notifications") { router.showBell = true }
                if hasUnread(now) {
                    Circle().fill(GM.expense).frame(width: 9, height: 9)
                        .overlay(Circle().strokeBorder(GM.bg, lineWidth: 1.5))
                        .offset(x: -9, y: 9)
                        .accessibilityHidden(true)
                }
            }
            Button { router.path.append(.profile) } label: {
                Text(settings.initial).gm(18, .heavy).foregroundStyle(GM.onAccent)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(LinearGradient(colors: [GM.income, GM.gold], startPoint: .topLeading, endPoint: .bottomTrailing)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Profile")
        }
        .padding(.top, 8)
    }

    private func hasUnread(_ now: Date) -> Bool {
        habits.doneTodayCount(now: now) < habits.habits.count || overspent(now)
    }

    // MARK: Hero

    private func hero(net: Int, income: Int, expenses: Int, prevNet: Int, hasPrev: Bool, now: Date) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Net this month").gm(15.5).foregroundStyle(GM.textSecondary)
                Spacer()
                if hasPrev && prevNet != 0 { changePill(net: net, prevNet: prevNet, now: now) }
            }
            Button { withAnimation(.easeInOut(duration: 0.25)) { revealed.toggle() } } label: {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("TSh").gm(18, .semibold).foregroundStyle(GM.textSecondary)
                    Group {
                        if revealed {
                            CountUpText(value: net, spoken: spokenTSh)
                        } else {
                            Text("••••••").accessibilityLabel("Hidden")
                        }
                    }
                    .gm(42, .heavy, tracking: -1.2)
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(revealed ? "Double tap to hide balance" : "Double tap to show balance")
            .padding(.vertical, 2)

            HStack(spacing: 12) {
                flowChip(title: "Suit sales", value: income, color: GM.income, icon: "arrow.down.left")
                flowChip(title: "Expenses", value: expenses, color: GM.expense, icon: "arrow.up.right")
            }
        }
        .padding(20)
        .glassCard(radius: 28)
    }

    private func changePill(net: Int, prevNet: Int, now: Date) -> some View {
        let change = Double(net - prevNet) / Double(abs(prevNet)) * 100
        let up = change >= 0
        let color = up ? GM.income : GM.expense
        let prev = DateFmt.shortMonth(cal.addingMonths(-1, to: now))
        return HStack(spacing: 5) {
            Image(systemName: up ? "arrow.up.right" : "arrow.down.right").font(.system(size: 11, weight: .bold))
            Text(String(format: "%.1f%% vs %@", abs(change), prev)).gm(13.5, .bold)
        }
        .foregroundStyle(color)
        .padding(.horizontal, 12).padding(.vertical, 7)
        .background(Capsule().fill(color.opacity(0.16)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(up ? "Up" : "Down") \(String(format: "%.1f", abs(change))) percent versus \(prev)")
    }

    private func flowChip(title: String, value: Int, color: Color, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: icon).font(.system(size: 12, weight: .bold)).foregroundStyle(color)
                    .frame(width: 26, height: 26)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(color.opacity(0.2)))
                Text(title).gm(14.5).foregroundStyle(GM.textSecondary).lineLimit(1)
            }
            CountUpText(value: value, spoken: spokenTSh)
                .gm(20, .bold)
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassChip(radius: 20, fill: Color.white.opacity(0.07), border: Color.white.opacity(0.12))
    }

    // MARK: Goal card

    private func goalCard(_ p: GoalProgress?) -> some View {
        Button { router.tab = .goals } label: {
            HStack(spacing: 14) {
                ZStack {
                    RingView(progress: p?.fraction ?? 0, lineWidth: 6)
                    HStack(spacing: 0) {
                        CountUpText(value: p?.percent ?? 0)
                        Text("%")
                    }
                    .gm(15, .bold).foregroundStyle(.white)
                }
                .frame(width: 56, height: 56)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Monthly income goal").gm(17, .bold).foregroundStyle(.white)
                    Text(goalSubtitle(p)).gm(13.5).foregroundStyle(GM.textSecondary).lineLimit(2)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right").font(.system(size: 15, weight: .semibold)).foregroundStyle(GM.textSecondary)
            }
            .padding(14)
            .glassCard(radius: 24, tint: GM.violet)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Monthly income goal, \(p?.percent ?? 0) percent. \(goalSubtitle(p))")
        .accessibilityHint("Opens Goals")
    }

    private func goalSubtitle(_ p: GoalProgress?) -> String {
        guard let p, p.target > 0 else { return "Set your monthly target" }
        if p.reached { return "Goal reached" }
        return "\(formatTSh(p.remaining)) to go · \(p.daysLeft) \(p.daysLeft == 1 ? "day" : "days") left"
    }

    // MARK: Spend banner

    private func overspent(_ now: Date) -> Bool {
        settings.dailySpendLimit > 0 && txs.personalSpend(on: now) > settings.dailySpendLimit
    }

    private func overspendBanner(_ now: Date) -> AnyView? {
        guard overspent(now) else { return nil }
        return AnyView(SpendBanner(spent: txs.personalSpend(on: now), limit: settings.dailySpendLimit))
    }

    // MARK: Habit tiles

    private func habitTiles(_ now: Date) -> some View {
        HStack(spacing: 10) {
            ForEach(habits.habits.prefix(3), id: \.id) { h in
                let tint = Catalog.habit(iconName: h.iconName)
                let done = habits.isDoneToday(h, now: now)
                Button { router.tab = .habits } label: {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Image(systemName: h.iconName).font(.system(size: 14, weight: .semibold)).foregroundStyle(tint.text)
                                .frame(width: 28, height: 28)
                                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(tint.tint.opacity(0.25)))
                            Spacer()
                            if done {
                                Image(systemName: "checkmark").font(.system(size: 11, weight: .heavy)).foregroundStyle(GM.onAccent)
                                    .frame(width: 20, height: 20).background(Circle().fill(GM.income))
                            } else {
                                Circle().strokeBorder(Color.white.opacity(0.4), lineWidth: 1.5).frame(width: 20, height: 20)
                            }
                        }
                        Text(h.name).gm(13.5, .medium).foregroundStyle(.white.opacity(0.9))
                            .lineLimit(2).frame(maxWidth: .infinity, minHeight: 36, alignment: .topLeading)
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            CountUpText(value: habits.streak(h, now: now)).gm(24, .heavy).foregroundStyle(.white)
                            Text("days").gm(12.5, .medium).foregroundStyle(GM.textSecondary)
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity)
                    .glassCard(radius: 22, tint: tint.tint)
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(h.name), \(habits.streak(h, now: now)) day streak, \(done ? "checked in today" : "not checked in")")
            }
        }
    }

    // MARK: Recent

    private func recent(_ now: Date) -> some View {
        VStack(spacing: 12) {
            HStack {
                Text("Recent").sectionTitle()
                Spacer()
                Button { router.path.append(.transactions) } label: {
                    Text("See all").gm(15.5, .semibold).foregroundStyle(GM.income).frame(minHeight: 44)
                }
            }
            .padding(.top, 8)
            if txs.items.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "tshirt").font(.system(size: 30, weight: .semibold)).foregroundStyle(GM.income)
                    Text("Add your first suit sale").gm(17, .bold).foregroundStyle(.white)
                    Text("Sales and expenses you add will show up here.").gm(13.5).foregroundStyle(GM.textSecondary)
                        .multilineTextAlignment(.center)
                    Button { router.openAdd() } label: {
                        Text("Add sale").gm(15, .bold).foregroundStyle(GM.onAccent)
                            .padding(.horizontal, 24).frame(minHeight: 44)
                            .background(Capsule().fill(GM.incomeGradient))
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(24)
                .glassCard(radius: 24)
            } else {
                ForEach(txs.items.prefix(3), id: \.id) { t in
                    Button { router.openAdd(editing: t) } label: {
                        TransactionRow(tx: t, subtitle: "\(t.category) · \(DateFmt.listStamp(t.date, now: now))")
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

struct SpendBanner: View {
    let spent: Int
    let limit: Int

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "creditcard").font(.system(size: 16, weight: .semibold)).foregroundStyle(GM.gold)
                .frame(width: 34, height: 34)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(GM.gold.opacity(0.2)))
            Text("Personal spending today is \(formatTSh(spent)), over your \(formatTSh(limit)) limit. Ease off a little.")
                .gm(13.5).foregroundStyle(.white.opacity(0.9))
            Spacer(minLength: 0)
        }
        .padding(12)
        .glassChip(radius: 20, fill: GM.gold.opacity(0.1), border: GM.gold.opacity(0.35))
        .accessibilityElement(children: .combine)
    }
}
