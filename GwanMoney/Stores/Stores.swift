import Foundation
import SwiftData
import SwiftUI

// MARK: - Settings

@Observable
final class SettingsStore {
    @ObservationIgnored private let defaults: UserDefaults

    var userName: String { didSet { defaults.set(userName, forKey: "userName") } }
    var goalAlerts: Bool { didSet { defaults.set(goalAlerts, forKey: "goalAlerts") } }
    var dailySummary: Bool { didSet { defaults.set(dailySummary, forKey: "dailySummary") } }
    var faceIDLock: Bool { didSet { defaults.set(faceIDLock, forKey: "faceIDLock") } }
    var hideBalanceOnOpen: Bool { didSet { defaults.set(hideBalanceOnOpen, forKey: "hideBalanceOnOpen") } }
    var iCloudBackup: Bool { didSet { defaults.set(iCloudBackup, forKey: "iCloudBackup") } }
    /// Daily personal-spend limit in TSh. 0 = off.
    var dailySpendLimit: Int { didSet { defaults.set(dailySpendLimit, forKey: "dailySpendLimit") } }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        func bool(_ key: String, _ fallback: Bool) -> Bool {
            defaults.object(forKey: key) == nil ? fallback : defaults.bool(forKey: key)
        }
        userName = defaults.string(forKey: "userName") ?? "Gwan"
        goalAlerts = bool("goalAlerts", true)
        dailySummary = bool("dailySummary", true)
        faceIDLock = bool("faceIDLock", true)
        hideBalanceOnOpen = bool("hideBalanceOnOpen", false)
        iCloudBackup = bool("iCloudBackup", false)
        dailySpendLimit = defaults.integer(forKey: "dailySpendLimit")
    }

    var initial: String { String(userName.first ?? "G").uppercased() }
}

// MARK: - Transactions

@Observable
final class TransactionStore {
    @ObservationIgnored private let context: ModelContext
    @ObservationIgnored var onChange: (() -> Void)?
    private(set) var items: [Transaction] = []

    init(context: ModelContext) {
        self.context = context
        reload()
    }

    func reload() {
        let d = FetchDescriptor<Transaction>(sortBy: [SortDescriptor(\.date, order: .reverse)])
        items = (try? context.fetch(d)) ?? []
    }

    private func commit() {
        try? context.save()
        reload()
        onChange?()
    }

    func add(kind: Transaction.Kind, amount: Int, category: String, note: String, date: Date) {
        context.insert(Transaction(kind: kind, amount: amount, category: category, note: note, date: date))
        commit()
    }

    func update(_ tx: Transaction, kind: Transaction.Kind, amount: Int, category: String, note: String, date: Date) {
        tx.kind = kind
        tx.amount = amount
        tx.category = category
        tx.note = note
        tx.date = date
        commit()
    }

    func delete(_ tx: Transaction) {
        context.delete(tx)
        commit()
    }

    func deleteAll() {
        for t in items { context.delete(t) }
        commit()
    }

    // Derived values (never stored)
    func income(in r: Range<Date>) -> Int { Calc.income(items, in: r) }
    func expenses(in r: Range<Date>) -> Int { Calc.expenses(items, in: r) }
    var averageSale: Int { Calc.averageSale(items) }

    /// Personal (non-business) spend for one calendar day.
    func personalSpend(on day: Date, cal: Calendar = .current) -> Int {
        let start = cal.startOfDay(for: day)
        let r = start..<cal.date(byAdding: .day, value: 1, to: start)!
        return Calc.personalExpenses(items, in: r)
    }
}

// MARK: - Goals

@Observable
final class GoalStore {
    @ObservationIgnored private let context: ModelContext
    @ObservationIgnored var onChange: (() -> Void)?
    private(set) var goals: [MonthlyGoal] = []

    init(context: ModelContext) {
        self.context = context
        reload()
    }

    func reload() {
        goals = (try? context.fetch(FetchDescriptor<MonthlyGoal>())) ?? []
    }

    private var values: [MonthlyGoalValue] {
        goals.map { MonthlyGoalValue(year: $0.year, month: $0.month, target: $0.targetIncome) }
    }

    /// Stored target for the month, else the most recent earlier target, else nil.
    func target(for date: Date, cal: Calendar = .current) -> Int? {
        let c = cal.dateComponents([.year, .month], from: date)
        return Calc.resolveTarget(goals: values, year: c.year!, month: c.month!)
    }

    func setTarget(_ amount: Int, for date: Date, cal: Calendar = .current) {
        let c = cal.dateComponents([.year, .month], from: date)
        if let g = goals.first(where: { $0.year == c.year! && $0.month == c.month! }) {
            g.targetIncome = amount
        } else {
            context.insert(MonthlyGoal(year: c.year!, month: c.month!, targetIncome: amount))
        }
        try? context.save()
        reload()
        onChange?()
    }
}

// MARK: - Habits

@Observable
final class HabitStore {
    @ObservationIgnored private let context: ModelContext
    @ObservationIgnored var onChange: (() -> Void)?
    private(set) var habits: [Habit] = []
    private(set) var checkedDays: [UUID: Set<Date>] = [:]
    @ObservationIgnored private let cal = Calendar.current

    init(context: ModelContext) {
        self.context = context
        seedDefaultsIfNeeded()
        reload()
    }

    static let defaults: [(name: String, icon: String, hour: Int)] = [
        ("No Fap", "shield", 22),
        ("No crazy spending", "creditcard", 21),
        ("Grind hard", "bolt", 20),
    ]

    private func seedDefaultsIfNeeded() {
        let count = (try? context.fetchCount(FetchDescriptor<Habit>())) ?? 0
        guard count == 0 else { return }
        for (i, d) in Self.defaults.enumerated() {
            context.insert(Habit(name: d.name, iconName: d.icon, reminderHour: d.hour, sortOrder: i))
        }
        try? context.save()
    }

    func reload() {
        habits = ((try? context.fetch(FetchDescriptor<Habit>(sortBy: [SortDescriptor(\.sortOrder)]))) ?? [])
        let all = (try? context.fetch(FetchDescriptor<HabitCheckIn>())) ?? []
        var map: [UUID: Set<Date>] = [:]
        for c in all { map[c.habitID, default: []].insert(cal.startOfDay(for: c.day)) }
        checkedDays = map
    }

    func days(for habit: Habit) -> Set<Date> { checkedDays[habit.id] ?? [] }

    func isDoneToday(_ habit: Habit, now: Date = Date()) -> Bool {
        days(for: habit).contains(cal.startOfDay(for: now))
    }

    func streak(_ habit: Habit, now: Date = Date()) -> Int {
        HabitLogic.streak(days: days(for: habit), today: now, cal: cal)
    }

    func weekStates(_ habit: Habit, now: Date = Date()) -> [HabitLogic.DayState] {
        HabitLogic.weekStates(days: days(for: habit), today: now, cal: cal)
    }

    func doneTodayCount(now: Date = Date()) -> Int {
        habits.filter { isDoneToday($0, now: now) }.count
    }

    var longestStreak: Int { habits.map { streak($0) }.max() ?? 0 }

    /// Check in for today, or undo today's check-in. Past days are never editable.
    @discardableResult
    func toggleToday(_ habit: Habit, now: Date = Date()) -> Bool {
        let today = cal.startOfDay(for: now)
        let id = habit.id
        let existing = (try? context.fetch(FetchDescriptor<HabitCheckIn>(predicate: #Predicate { $0.habitID == id }))) ?? []
        let todays = existing.filter { cal.startOfDay(for: $0.day) == today }
        let nowDone: Bool
        if todays.isEmpty {
            context.insert(HabitCheckIn(habitID: id, day: today))
            nowDone = true
        } else {
            todays.forEach { context.delete($0) }
            nowDone = false
        }
        try? context.save()
        reload()
        onChange?()
        return nowDone
    }

    func setReminder(_ habit: Habit, hour: Int, minute: Int) {
        habit.reminderHour = hour
        habit.reminderMinute = minute
        try? context.save()
        reload()
        onChange?()
    }
}

// MARK: - Router

enum AppTab: Int, CaseIterable { case home, stats, goals, habits }
enum Route: Hashable { case transactions, profile }

@Observable
final class Router {
    var tab: AppTab = .home
    var path: [Route] = []
    var showAdd = false
    var editing: Transaction?
    var showBell = false

    func openAdd(editing tx: Transaction? = nil) {
        editing = tx
        showAdd = true
    }
}
