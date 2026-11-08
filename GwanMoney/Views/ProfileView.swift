import SwiftUI

struct ProfileView: View {
    @Environment(SettingsStore.self) private var settings
    @Environment(HabitStore.self) private var habits
    @Environment(TransactionStore.self) private var txs
    @Environment(GoalStore.self) private var goals
    @Environment(AppEnvironment.self) private var env
    @Environment(Router.self) private var router

    @State private var showReminders = false
    @State private var editGoal = false
    @State private var editLimit = false
    @State private var exportURL: URL?
    @State private var confirmErase = false
    @State private var confirmDemo = false

    var body: some View {
        @Bindable var settings = settings
        let now = Date()
        let goalTarget = goals.target(for: now) ?? 0

        ZStack {
            OrbBackground(orbs: [
                Orb(color: GM.gold, alignment: .topLeading, offset: CGSize(width: -80, height: -80), duration: 11),
                Orb(color: GM.violet, alignment: .trailing, offset: CGSize(width: 100, height: 120), duration: 13),
                Orb(color: GM.income, size: 320, alignment: .bottomLeading, offset: CGSize(width: -90, height: 60), duration: 9.5),
            ])
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    PushedHeader(title: "Profile", back: { router.path.removeLast() }) { Color.clear.frame(width: 44) }
                        .padding(.top, 8)
                    headerCard.padding(.top, 4)

                    sectionLabel("Reminders")
                    card {
                        valueRow("Habit check-in time", value: reminderSummary) { showReminders = true }
                        divider
                        toggleRow("Goal progress alerts", isOn: $settings.goalAlerts)
                        divider
                        toggleRow("Daily money summary", isOn: $settings.dailySummary)
                    }

                    sectionLabel("Preferences")
                    card {
                        valueRow("Monthly income goal", value: goalTarget > 0 ? formatGrouped(goalTarget) : "Not set") { editGoal = true }
                        divider
                        valueRow("Daily spending limit", value: settings.dailySpendLimit > 0 ? formatGrouped(settings.dailySpendLimit) : "Off") { editLimit = true }
                        divider
                        toggleRow("Face ID lock", isOn: $settings.faceIDLock)
                        divider
                        toggleRow("Hide balance on open", isOn: $settings.hideBalanceOnOpen)
                    }

                    sectionLabel("Data")
                    card {
                        valueRow("Export to CSV", value: "") { exportURL = CSVExport.write(txs.items) }
                        divider
                        toggleRow("iCloud backup", isOn: $settings.iCloudBackup)
                        divider
                        valueRow("Load demo data", value: "") { confirmDemo = true }
                        divider
                        Button { confirmErase = true } label: {
                            HStack {
                                Text("Erase sales, expenses and goals").gm(17, .medium).foregroundStyle(GM.expense)
                                Spacer()
                            }
                            .frame(minHeight: 52).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    Text("iCloud changes apply the next time you open the app.")
                        .gm(12.5).foregroundStyle(GM.textTertiary).padding(.horizontal, 8).padding(.top, 2)

                    Text("Gwan Money 1.0 · Stays on your iPhone")
                        .gm(14).foregroundStyle(GM.textTertiary)
                        .frame(maxWidth: .infinity).padding(.top, 18).padding(.bottom, 30)
                }
                .padding(.horizontal, 20)
            }
            .scrollIndicators(.hidden)
        }
        .sheet(isPresented: $showReminders) { ReminderTimesSheet() }
        .sheet(isPresented: $editGoal) {
            AmountEditSheet(title: "Monthly income goal", footnote: "Counts suit sales only.", initial: goalTarget) {
                goals.setTarget($0, for: now)
            }
        }
        .sheet(isPresented: $editLimit) {
            AmountEditSheet(title: "Daily spending limit",
                            footnote: "Personal spending only. Set 0 to turn the gentle warning off.",
                            initial: settings.dailySpendLimit, allowZero: true) { settings.dailySpendLimit = $0 }
        }
        .sheet(item: $exportURL) { ShareSheet(url: $0) }
        .confirmationDialog("Erase all sales, expenses and goals?", isPresented: $confirmErase, titleVisibility: .visible) {
            Button("Erase", role: .destructive) { env.eraseTransactionsAndGoals(); Haptics.success() }
            Button("Cancel", role: .cancel) {}
        } message: { Text("Habits stay. This can't be undone.") }
        .confirmationDialog("Replace your data with demo data?", isPresented: $confirmDemo, titleVisibility: .visible) {
            Button("Load demo data", role: .destructive) { env.loadDemo() }
            Button("Cancel", role: .cancel) {}
        } message: { Text("Your current sales, expenses, goals and check-ins are replaced.") }
    }

    private var reminderSummary: String {
        let times = habits.habits.map { DateFmt.hhmm(hour: $0.reminderHour, minute: $0.reminderMinute) }.sorted()
        guard let first = times.first, let last = times.last else { return "" }
        return first == last ? first : "\(first)–\(last)"
    }

    private var headerCard: some View {
        HStack(spacing: 14) {
            Text(settings.initial).gm(30, .heavy).foregroundStyle(GM.onAccent)
                .frame(width: 60, height: 60)
                .background(Circle().fill(LinearGradient(colors: [GM.income, GM.gold], startPoint: .topLeading, endPoint: .bottomTrailing)))
                .shadow(color: GM.income.opacity(0.4), radius: 12)
            VStack(alignment: .leading, spacing: 2) {
                Text(settings.userName).gm(22, .heavy).foregroundStyle(.white)
                Text("Suit sales · Gwan Money").gm(13.5).foregroundStyle(GM.textSecondary)
            }
            Spacer(minLength: 4)
            HStack(spacing: 6) {
                Image(systemName: "flame.fill").font(.system(size: 12))
                Text("\(habits.longestStreak) day run").gm(14, .bold)
            }
            .foregroundStyle(GM.gold)
            .padding(.horizontal, 12).frame(minHeight: 36)
            .background(Capsule().fill(GM.gold.opacity(0.14)))
            .overlay(Capsule().strokeBorder(GM.gold.opacity(0.45), lineWidth: 1))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Longest current streak, \(habits.longestStreak) days")
        }
        .padding(16)
        .glassCard(radius: 26, tint: GM.gold)
    }

    private func sectionLabel(_ t: String) -> some View {
        Text(t).gm(13.5, .semibold, tracking: 0.6).textCase(.uppercase)
            .foregroundStyle(GM.textSecondary)
            .padding(.leading, 8).padding(.top, 16).padding(.bottom, 2)
            .accessibilityAddTraits(.isHeader)
    }

    private func card<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        VStack(spacing: 0, content: content)
            .padding(.horizontal, 18)
            .glassCard(radius: 24)
    }

    private var divider: some View { Divider().overlay(Color.white.opacity(0.1)) }

    private func valueRow(_ title: String, value: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title).gm(17, .medium).foregroundStyle(.white)
                Spacer()
                if !value.isEmpty { Text(value).gm(16).foregroundStyle(GM.textSecondary) }
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(GM.textTertiary)
            }
            .frame(minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func toggleRow(_ title: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) { Text(title).gm(17, .medium).foregroundStyle(.white) }
            .toggleStyle(GlassToggleStyle())
            .frame(minHeight: 52)
    }
}
