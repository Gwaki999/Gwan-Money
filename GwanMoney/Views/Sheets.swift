import SwiftUI

/// Edit a whole-TSh amount (goal, daily limit).
struct AmountEditSheet: View {
    let title: String
    let footnote: String
    let initial: Int
    var allowZero = false
    let onSave: (Int) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var text: String
    @FocusState private var focused: Bool

    init(title: String, footnote: String = "", initial: Int, allowZero: Bool = false, onSave: @escaping (Int) -> Void) {
        self.title = title
        self.footnote = footnote
        self.initial = initial
        self.allowZero = allowZero
        self.onSave = onSave
        _text = State(initialValue: initial > 0 ? String(initial) : "")
    }

    private var value: Int { Int(text) ?? 0 }

    var body: some View {
        ZStack {
            OrbBackground(orbs: [Orb(color: GM.gold, alignment: .topTrailing, offset: CGSize(width: 60, height: -80)),
                                 Orb(color: GM.violet, alignment: .bottomLeading, offset: CGSize(width: -60, height: 60), duration: 13)])
            VStack(alignment: .leading, spacing: 16) {
                Text(title).gm(20, .bold).foregroundStyle(.white).padding(.top, 8)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("TSh").gm(20, .bold).foregroundStyle(GM.textSecondary)
                    TextField("0", text: Binding(
                        get: { value == 0 ? "" : formatGrouped(value) },
                        set: { raw in
                            let d = String(raw.filter(\.isNumber).prefix(9))
                            text = d.drop(while: { $0 == "0" }).description
                        }))
                        .keyboardType(.numberPad)
                        .focused($focused)
                        .gm(34, .heavy, tracking: -0.8)
                        .foregroundStyle(GM.gold)
                        .accessibilityLabel(title)
                }
                .padding(16)
                .glassCard(radius: 22)
                if !footnote.isEmpty { Text(footnote).gm(13).foregroundStyle(GM.textSecondary) }
                Spacer(minLength: 0)
                Button {
                    onSave(value)
                    Haptics.success()
                    dismiss()
                } label: {
                    Text("Save").gm(17, .bold).foregroundStyle(GM.onAccent)
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .background(Capsule().fill(GM.goldGradient))
                }
                .disabled(value == 0 && !allowZero)
                .opacity(value == 0 && !allowZero ? 0.4 : 1)
            }
            .padding(20)
        }
        .presentationDetents([.height(340)])
        .presentationDragIndicator(.visible)
        .onAppear { focused = true }
    }
}

/// Per-habit reminder times.
struct ReminderTimesSheet: View {
    @Environment(HabitStore.self) private var habits
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            OrbBackground(orbs: [Orb(color: GM.violet, alignment: .topTrailing, offset: CGSize(width: 60, height: -80)),
                                 Orb(color: GM.income, alignment: .bottomLeading, offset: CGSize(width: -60, height: 60), duration: 13)])
            VStack(alignment: .leading, spacing: 16) {
                Text("Reminder times").gm(20, .bold).foregroundStyle(.white).padding(.top, 8)
                Text("A reminder only fires if you haven't checked in yet.").gm(13.5).foregroundStyle(GM.textSecondary)
                VStack(spacing: 0) {
                    ForEach(Array(habits.habits.enumerated()), id: \.element.id) { i, h in
                        if i > 0 { Divider().overlay(Color.white.opacity(0.1)) }
                        HStack {
                            Text(h.name).gm(16, .semibold).foregroundStyle(.white)
                            Spacer()
                            DatePicker("\(h.name) reminder", selection: Binding(
                                get: {
                                    Calendar.current.date(bySettingHour: h.reminderHour, minute: h.reminderMinute, second: 0, of: Date()) ?? Date()
                                },
                                set: { d in
                                    let c = Calendar.current.dateComponents([.hour, .minute], from: d)
                                    habits.setReminder(h, hour: c.hour ?? 21, minute: c.minute ?? 0)
                                }), displayedComponents: .hourAndMinute)
                                .labelsHidden()
                        }
                        .frame(minHeight: 56)
                    }
                }
                .padding(.horizontal, 16)
                .glassCard(radius: 22)
                Spacer(minLength: 0)
                Button { dismiss() } label: {
                    Text("Done").gm(17, .bold).foregroundStyle(GM.onAccent)
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .background(Capsule().fill(GM.incomeGradient))
                }
            }
            .padding(20)
        }
        .presentationDetents([.height(420)])
        .presentationDragIndicator(.visible)
    }
}

/// Bell: what needs attention today.
struct NotificationsSheet: View {
    @Environment(HabitStore.self) private var habits
    @Environment(TransactionStore.self) private var txs
    @Environment(SettingsStore.self) private var settings
    @Environment(AppEnvironment.self) private var env
    @Environment(Router.self) private var router
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let now = Date()
        let pending = habits.habits.filter { !habits.isDoneToday($0, now: now) }
        let spend = txs.personalSpend(on: now)
        let over = settings.dailySpendLimit > 0 && spend > settings.dailySpendLimit
        let goal = env.currentGoalProgress(now: now)

        ZStack {
            OrbBackground(orbs: [Orb(color: GM.income, alignment: .topLeading, offset: CGSize(width: -60, height: -80)),
                                 Orb(color: GM.gold, alignment: .bottomTrailing, offset: CGSize(width: 60, height: 60), duration: 13)])
            VStack(alignment: .leading, spacing: 12) {
                Text("Today").gm(20, .bold).foregroundStyle(.white).padding(.top, 8)
                if over { SpendBanner(spent: spend, limit: settings.dailySpendLimit) }
                ForEach(pending, id: \.id) { h in
                    Button { dismiss(); router.tab = .habits } label: {
                        HStack(spacing: 12) {
                            Image(systemName: h.iconName).foregroundStyle(Catalog.habit(iconName: h.iconName).text)
                                .frame(width: 34, height: 34)
                                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Catalog.habit(iconName: h.iconName).tint.opacity(0.22)))
                            Text("\(h.name): not checked in yet").gm(14.5, .semibold).foregroundStyle(.white)
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(GM.textSecondary)
                        }
                        .padding(12).frame(minHeight: 56)
                        .glassChip(radius: 18)
                    }
                    .buttonStyle(.plain)
                }
                if let goal, goal.target > 0 {
                    Text(goal.reached ? "Monthly goal reached." : "\(goal.percent)% of this month's goal. \(formatTSh(goal.remaining)) to go.")
                        .gm(14).foregroundStyle(GM.textSecondary).padding(.top, 4)
                }
                if !over && pending.isEmpty {
                    Text("You're all caught up.").gm(15).foregroundStyle(GM.textSecondary)
                }
                Spacer(minLength: 0)
            }
            .padding(20)
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }
}
