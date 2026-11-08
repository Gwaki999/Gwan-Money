import SwiftUI

struct HabitsView: View {
    @Environment(HabitStore.self) private var habits
    @Environment(TransactionStore.self) private var txs
    @Environment(SettingsStore.self) private var settings
    @State private var showReminders = false

    private static let actionLabel: [String: String] = [
        "No Fap": "Check in: stayed clean",
        "No crazy spending": "Check in: spent smart",
        "Grind hard": "Check in: put in the work",
    ]

    var body: some View {
        let now = Date()
        let done = habits.doneTodayCount(now: now)
        let total = habits.habits.count
        let overspent = settings.dailySpendLimit > 0 && txs.personalSpend(on: now) > settings.dailySpendLimit

        ZStack {
            OrbBackground(orbs: [
                Orb(color: GM.violet, alignment: .topLeading, offset: CGSize(width: -60, height: -90), duration: 12),
                Orb(color: GM.expense, size: 320, alignment: .center, offset: CGSize(width: 90, height: 70), duration: 10),
                Orb(color: GM.gold, alignment: .bottomLeading, offset: CGSize(width: -80, height: 90), duration: 14),
            ])
            ScrollView {
                VStack(spacing: 12) {
                    ScreenHeader(title: "Habits", subtitle: "Check in every night. Streaks build the man.") { EmptyView() }
                        .padding(.top, 8)
                    summary(done: done, total: total)
                    if overspent { SpendBanner(spent: txs.personalSpend(on: now), limit: settings.dailySpendLimit) }
                    ForEach(habits.habits, id: \.id) { h in habitCard(h, now: now) }
                }
                .padding(.horizontal, 20)
                .tabBarInset()
            }
            .scrollIndicators(.hidden)
        }
        .sheet(isPresented: $showReminders) { ReminderTimesSheet() }
    }

    private func summary(done: Int, total: Int) -> some View {
        let all = total > 0 && done == total
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(all ? "All locked in today" : "Finish the day strong").gm(19, .bold).foregroundStyle(.white)
                Spacer()
                HStack(spacing: 0) {
                    Text("\(done)").contentTransition(.numericText(value: Double(done)))
                    Text(" / \(total)")
                }
                .gm(17, .bold)
                .foregroundStyle(all ? GM.income : GM.gold)
                .animation(.spring(response: 0.35, dampingFraction: 0.7), value: done)
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.1))
                    Capsule()
                        .fill(LinearGradient(colors: [GM.incomeLight, GM.gold], startPoint: .leading, endPoint: .trailing))
                        .frame(width: g.size.width * (total > 0 ? Double(done) / Double(total) : 0))
                        .animation(.easeInOut(duration: 0.5), value: done)
                }
            }
            .frame(height: 12)
        }
        .padding(18)
        .glassCard(radius: 24, tint: GM.violet)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(all ? "All locked in today" : "Finish the day strong"), \(done) of \(total) habits checked in")
    }

    private func habitCard(_ h: Habit, now: Date) -> some View {
        let tint = Catalog.habit(iconName: h.iconName)
        let isDone = habits.isDoneToday(h, now: now)
        let streak = habits.streak(h, now: now)
        let states = habits.weekStates(h, now: now)
        let letters = ["M", "T", "W", "T", "F", "S", "S"]

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                Image(systemName: h.iconName).font(.system(size: 20, weight: .semibold)).foregroundStyle(tint.text)
                    .frame(width: 44, height: 44)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(tint.tint.opacity(0.28)))
                VStack(alignment: .leading, spacing: 2) {
                    Text(h.name).gm(17, .bold).foregroundStyle(.white).lineLimit(2)
                    Button { showReminders = true } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "bell").font(.system(size: 12, weight: .semibold))
                            Text("Reminder \(DateFmt.hhmm(hour: h.reminderHour, minute: h.reminderMinute))").gm(13.5)
                        }
                        .foregroundStyle(GM.textSecondary)
                        .frame(minHeight: 28, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Reminder at \(DateFmt.hhmm(hour: h.reminderHour, minute: h.reminderMinute))")
                    .accessibilityHint("Edit reminder time")
                }
                Spacer(minLength: 6)
                VStack(alignment: .trailing, spacing: 0) {
                    HStack(spacing: 6) {
                        Image(systemName: "flame.fill").font(.system(size: 17)).foregroundStyle(GM.gold)
                        CountUpText(value: streak).gm(26, .heavy, tracking: -0.5).foregroundStyle(.white)
                    }
                    Text("day streak").gm(13).foregroundStyle(GM.textSecondary)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(streak) day streak")
            }

            HStack {
                ForEach(0..<7, id: \.self) { i in
                    VStack(spacing: 6) {
                        dayCircle(states[i])
                        Text(letters[i]).gm(13, states[i] == .todayPending ? .bold : .regular)
                            .foregroundStyle(states[i] == .todayPending ? .white : GM.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"][i]), \(states[i] == .done ? "done" : "not done")")
                }
            }

            Button { toggle(h) } label: {
                Group {
                    if isDone {
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark").font(.system(size: 16, weight: .bold))
                            Text("Checked in today").gm(17, .bold)
                        }
                        .foregroundStyle(GM.income)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(GM.income.opacity(0.14)))
                        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(GM.income.opacity(0.6), lineWidth: 1.5))
                    } else {
                        Text(Self.actionLabel[h.name] ?? "Check in")
                            .gm(17, .bold).foregroundStyle(GM.onAccent.opacity(0.9))
                            .foregroundStyle(Color(hex: 0x2B1D04))
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(GM.goldGradient))
                            .shadow(color: GM.gold.opacity(0.25), radius: 12, y: 4)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(isDone ? "Double tap to undo today's check-in" : "")
        }
        .padding(16)
        .glassCard(radius: 26, tint: tint.tint, border: isDone ? GM.income.opacity(0.35) : Color.white.opacity(0.15))
        .animation(.spring(response: 0.35, dampingFraction: 0.7), value: isDone)
    }

    @ViewBuilder
    private func dayCircle(_ s: HabitLogic.DayState) -> some View {
        switch s {
        case .done:
            Image(systemName: "checkmark").font(.system(size: 12, weight: .heavy)).foregroundStyle(GM.onAccent)
                .frame(width: 26, height: 26).background(Circle().fill(GM.income))
        case .todayPending:
            Circle().strokeBorder(GM.gold, lineWidth: 2).frame(width: 26, height: 26)
        case .missedOrFuture:
            Circle().fill(Color.white.opacity(0.07)).frame(width: 26, height: 26)
                .overlay(Circle().strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
        }
    }

    private func toggle(_ h: Habit) {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
            if habits.toggleToday(h) { Haptics.success() } else { Haptics.light() }
        }
    }
}
