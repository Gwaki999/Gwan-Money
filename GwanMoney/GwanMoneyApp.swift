import SwiftUI
import SwiftData

@main
struct GwanMoneyApp: App {
    @State private var env = AppEnvironment()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(env.settings)
                .environment(env.transactions)
                .environment(env.goals)
                .environment(env.habits)
                .environment(env.router)
                .environment(env.lock)
                .environment(env)
                .modelContainer(env.container)
                .preferredColorScheme(.dark)
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                .onChange(of: scenePhase) { _, phase in
                    switch phase {
                    case .active:
                        env.refreshNotifications()
                        env.lock.authenticate()
                    case .background:
                        env.lock.lockIfNeeded(enabled: env.settings.faceIDLock)
                    default: break
                    }
                }
        }
    }
}

/// Owns the SwiftData container and one observable store per domain.
@MainActor
@Observable
final class AppEnvironment {
    @ObservationIgnored let container: ModelContainer
    @ObservationIgnored let settings: SettingsStore
    @ObservationIgnored let transactions: TransactionStore
    @ObservationIgnored let goals: GoalStore
    @ObservationIgnored let habits: HabitStore
    @ObservationIgnored let router = Router()
    @ObservationIgnored let lock: AppLock
    @ObservationIgnored let notifications = NotificationService()
    @ObservationIgnored private var refreshTask: Task<Void, Never>?

    static let cloudContainerID = "iCloud.com.gwan.GwanMoney"

    init(demo overrideDemo: Bool? = nil) {
        let args = ProcessInfo.processInfo.arguments
        let demo = overrideDemo ?? args.contains("-GwanDemo")
        let settings = SettingsStore()
        let schema = Schema([Transaction.self, MonthlyGoal.self, Habit.self, HabitCheckIn.self])
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        if let appSupport {
            try? FileManager.default.createDirectory(at: appSupport, withIntermediateDirectories: true)
        }

        let config: ModelConfiguration
        if demo {
            config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        } else {
            config = ModelConfiguration(schema: schema, cloudKitDatabase: .none)
        }

        let container: ModelContainer
        do { container = try ModelContainer(for: schema, configurations: config) }
        catch {
            // Last resort: fall back to local-only storage rather than crash.
            let local = ModelConfiguration(schema: schema, cloudKitDatabase: .none)
            container = try! ModelContainer(for: schema, configurations: local)
        }
        let ctx = container.mainContext
        self.container = container
        self.settings = settings
        transactions = TransactionStore(context: ctx)
        goals = GoalStore(context: ctx)
        habits = HabitStore(context: ctx)
        lock = AppLock(enabled: settings.faceIDLock && !demo)

        if demo { DemoData.load(into: ctx); reloadAll() }

        transactions.onChange = { [weak self] in self?.dataChanged(evaluateGoal: true) }
        goals.onChange = { [weak self] in self?.dataChanged(evaluateGoal: true) }
        habits.onChange = { [weak self] in self?.dataChanged(evaluateGoal: false) }
        notifications.requestAuthorization()
    }

    func reloadAll() {
        transactions.reload(); goals.reload(); habits.reload()
    }

    // MARK: Goal progress

    func currentGoalProgress(now: Date = Date()) -> GoalProgress? {
        let cal = Calendar.current
        guard let target = goals.target(for: now) else { return nil }
        let earned = transactions.income(in: cal.monthRange(of: now))
        return GoalProgress(target: target, earned: earned, daysLeft: cal.daysLeftInMonth(from: now))
    }

    private func dataChanged(evaluateGoal: Bool) {
        if evaluateGoal {
            notifications.evaluateGoalThresholds(enabled: settings.goalAlerts, progress: currentGoalProgress())
        }
        refreshNotifications()
    }

    func refreshNotifications() {
        refreshTask?.cancel()
        refreshTask = Task { @MainActor in
            let cal = Calendar.current
            let todayRange = cal.startOfDay(for: Date())..<cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: Date()))!
            await notifications.refreshHabitReminders(habits: habits.habits, checkedDays: habits.checkedDays)
            await notifications.refreshDailySummary(enabled: settings.dailySummary, todayNet: Calc.net(transactions.items, in: todayRange))
            await notifications.refreshGoalNudge(enabled: settings.goalAlerts, progress: currentGoalProgress())
        }
    }

    // MARK: Data management

    func eraseTransactionsAndGoals() {
        let ctx = container.mainContext
        for t in transactions.items { ctx.delete(t) }
        for g in goals.goals { ctx.delete(g) }
        for c in (try? ctx.fetch(FetchDescriptor<HabitCheckIn>())) ?? [] { ctx.delete(c) }
        try? ctx.save()
        reloadAll()
        refreshNotifications()
    }

    func loadDemo() {
        eraseTransactionsAndGoals()
        DemoData.load(into: container.mainContext)
        reloadAll()
        notifications.evaluateGoalThresholds(enabled: settings.goalAlerts, progress: currentGoalProgress(), silent: true)
        refreshNotifications()
    }
}

// MARK: - Root

struct RootView: View {
    @Environment(Router.self) private var router
    @Environment(AppLock.self) private var lock
    @Environment(AppEnvironment.self) private var env

    var body: some View {
        @Bindable var router = router
        ZStack(alignment: .bottom) {
            TabView(selection: $router.tab) {
                HomeNavigation().tag(AppTab.home).toolbar(.hidden, for: .tabBar)
                StatsView().tag(AppTab.stats).toolbar(.hidden, for: .tabBar)
                GoalsView().tag(AppTab.goals).toolbar(.hidden, for: .tabBar)
                HabitsView().tag(AppTab.habits).toolbar(.hidden, for: .tabBar)
            }
            .toolbar(.hidden, for: .tabBar)

            if router.path.isEmpty {
                FloatingTabBar(selection: $router.tab) { router.openAdd() }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            if lock.isLocked { LockView().transition(.opacity).zIndex(10) }
        }
        .background(GM.bg)
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: router.path.isEmpty)
        .animation(.easeInOut(duration: 0.25), value: lock.isLocked)
        .fullScreenCover(isPresented: $router.showAdd, onDismiss: { router.editing = nil }) {
            AddEntryView(editing: router.editing)
        }
        .sheet(isPresented: $router.showBell) { NotificationsSheet() }
        .onAppear { lock.authenticate(); env.refreshNotifications() }
    }
}

struct HomeNavigation: View {
    @Environment(Router.self) private var router

    var body: some View {
        @Bindable var router = router
        NavigationStack(path: $router.path) {
            HomeView()
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .transactions: TransactionsView().toolbar(.hidden, for: .navigationBar)
                    case .profile: ProfileView().toolbar(.hidden, for: .navigationBar)
                    }
                }
        }
    }
}

struct LockView: View {
    @Environment(AppLock.self) private var lock

    var body: some View {
        ZStack {
            OrbBackground(orbs: [Orb(color: GM.income, alignment: .topLeading, offset: CGSize(width: -60, height: -60)),
                                 Orb(color: GM.violet, alignment: .bottomTrailing, offset: CGSize(width: 60, height: 60), duration: 13)])
            VStack(spacing: 18) {
                Image(systemName: "faceid").font(.system(size: 52, weight: .semibold)).foregroundStyle(GM.income)
                Text("Gwan Money").screenTitle()
                Text("Locked").gm(15).foregroundStyle(GM.textSecondary)
                Button { lock.authenticate() } label: {
                    Text("Unlock").gm(17, .bold).foregroundStyle(GM.onAccent)
                        .frame(maxWidth: 220, minHeight: 52)
                        .background(Capsule().fill(GM.incomeGradient))
                }
                .padding(.top, 8)
            }
        }
        .onAppear { lock.authenticate() }
    }
}
