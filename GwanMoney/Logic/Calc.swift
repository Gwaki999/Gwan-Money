import Foundation

// MARK: - Calendar helpers

extension Calendar {
    /// Month range [start, nextMonthStart).
    func monthRange(of date: Date) -> Range<Date> {
        let start = self.date(from: dateComponents([.year, .month], from: date))!
        let end = self.date(byAdding: .month, value: 1, to: start)!
        return start..<end
    }

    func yearRange(of date: Date) -> Range<Date> {
        let start = self.date(from: dateComponents([.year], from: date))!
        let end = self.date(byAdding: .year, value: 1, to: start)!
        return start..<end
    }

    /// Monday-first week range.
    func weekRange(of date: Date) -> Range<Date> {
        var c = self
        c.firstWeekday = 2
        c.minimumDaysInFirstWeek = 4
        let i = c.dateInterval(of: .weekOfYear, for: date)!
        return i.start..<i.end
    }

    /// Days remaining in the month, including `date`'s day.
    func daysLeftInMonth(from date: Date) -> Int {
        let total = range(of: .day, in: .month, for: date)?.count ?? 30
        return total - component(.day, from: date) + 1
    }

    func daysInMonth(of date: Date) -> Int {
        range(of: .day, in: .month, for: date)?.count ?? 30
    }

    func addingMonths(_ n: Int, to date: Date) -> Date {
        self.date(byAdding: .month, value: n, to: date)!
    }
}

// MARK: - Goal maths

struct GoalProgress: Equatable {
    let target: Int
    let earned: Int
    let daysLeft: Int

    var remaining: Int { max(0, target - earned) }

    /// Still to make / days left, rounded to whole TSh.
    var neededPerDay: Int {
        guard daysLeft > 0 else { return remaining }
        return (remaining + daysLeft / 2) / daysLeft
    }

    var fraction: Double { target > 0 ? Double(earned) / Double(target) : 0 }
    /// Floor, so 99.6% never reads as a finished goal.
    var percent: Int { target > 0 ? Int((Double(earned) * 100 / Double(target)).rounded(.down)) : 0 }
    var reached: Bool { target > 0 && earned >= target }

    /// 25 / 50 / 75 / 100 % amounts.
    var milestoneAmounts: [Int] { (1...4).map { target * $0 / 4 } }

    /// "About 1 to 2 suits a day finishes it"
    func suitsText(averageSale: Int) -> String {
        if target == 0 { return "Set a target to see your plan" }
        if remaining == 0 { return "Goal reached. Everything now is a bonus" }
        guard averageSale > 0 else { return "Add a sale to see your pace" }
        let r = Double(neededPerDay) / Double(averageSale)
        let lo = max(1, Int(r.rounded(.up)))
        return "About \(lo) to \(lo + 1) suits a day finishes it"
    }
}

// MARK: - Habit maths

enum HabitLogic {
    /// Consecutive days ending today (or yesterday when today is not yet checked).
    static func streak(days: Set<Date>, today: Date, cal: Calendar = .current) -> Int {
        var day = cal.startOfDay(for: today)
        if !days.contains(day) {
            guard let y = cal.date(byAdding: .day, value: -1, to: day) else { return 0 }
            day = y
        }
        var count = 0
        while days.contains(day) {
            count += 1
            guard let p = cal.date(byAdding: .day, value: -1, to: day) else { break }
            day = p
        }
        return count
    }

    enum DayState: Equatable { case done, todayPending, missedOrFuture }

    /// Monday-first states for the week containing `today`.
    static func weekStates(days: Set<Date>, today: Date, cal: Calendar = .current) -> [DayState] {
        let start = cal.weekRange(of: today).lowerBound
        let t = cal.startOfDay(for: today)
        return (0..<7).map { i in
            let d = cal.date(byAdding: .day, value: i, to: start)!
            if days.contains(d) { return .done }
            return d == t ? .todayPending : .missedOrFuture
        }
    }
}

// MARK: - Stats

enum StatsPeriod: String, CaseIterable, Identifiable {
    case week = "Week", month = "Month", year = "Year"
    var id: String { rawValue }
}

struct FlowBucket: Identifiable, Equatable {
    let id: Int
    let label: String
    let income: Int
    let expense: Int
}

enum Calc {
    static func income(_ txs: [some TxLike], in r: Range<Date>) -> Int {
        txs.reduce(0) { $0 + ($1.kind == .sale && r.contains($1.date) ? $1.amount : 0) }
    }

    static func expenses(_ txs: [some TxLike], in r: Range<Date>) -> Int {
        txs.reduce(0) { $0 + ($1.kind == .expense && r.contains($1.date) ? $1.amount : 0) }
    }

    static func net(_ txs: [some TxLike], in r: Range<Date>) -> Int {
        income(txs, in: r) - expenses(txs, in: r)
    }

    static func businessExpenses(_ txs: [some TxLike], in r: Range<Date>) -> Int {
        txs.reduce(0) { $0 + ($1.isBusinessExpense && r.contains($1.date) ? $1.amount : 0) }
    }

    static func personalExpenses(_ txs: [some TxLike], in r: Range<Date>) -> Int {
        expenses(txs, in: r) - businessExpenses(txs, in: r)
    }

    /// % of income kept, whole number (floored toward the real value, never NaN).
    static func keptPercent(income: Int, expenses: Int) -> Int {
        guard income > 0 else { return 0 }
        return Int((Double(income - expenses) * 100 / Double(income)).rounded())
    }

    /// Expense totals per category, high to low, zero totals omitted.
    static func categoryTotals(_ txs: [some TxLike], in r: Range<Date>) -> [(category: ExpenseCategory, total: Int)] {
        var totals: [ExpenseCategory: Int] = [:]
        for t in txs where t.kind == .expense && r.contains(t.date) {
            let c = ExpenseCategory(rawValue: t.category) ?? .other
            totals[c, default: 0] += t.amount
        }
        return totals.filter { $0.value > 0 }
            .map { (category: $0.key, total: $0.value) }
            .sorted { $0.total != $1.total ? $0.total > $1.total : $0.category.rawValue < $1.category.rawValue }
    }

    static func averageSale(_ txs: [some TxLike]) -> Int {
        let sales = txs.filter { $0.kind == .sale }
        guard !sales.isEmpty else { return 0 }
        let sum = sales.reduce(0) { $0 + $1.amount }
        return (sum + sales.count / 2) / sales.count
    }

    static func range(for period: StatsPeriod, containing date: Date, cal: Calendar = .current) -> Range<Date> {
        switch period {
        case .week: return cal.weekRange(of: date)
        case .month: return cal.monthRange(of: date)
        case .year: return cal.yearRange(of: date)
        }
    }

    static func previousRange(for period: StatsPeriod, containing date: Date, cal: Calendar = .current) -> Range<Date> {
        let current = range(for: period, containing: date, cal: cal)
        let shifted: Date
        switch period {
        case .week: shifted = cal.date(byAdding: .day, value: -7, to: current.lowerBound)!
        case .month: shifted = cal.date(byAdding: .month, value: -1, to: current.lowerBound)!
        case .year: shifted = cal.date(byAdding: .year, value: -1, to: current.lowerBound)!
        }
        return range(for: period, containing: shifted, cal: cal)
    }

    static func buckets(_ txs: [some TxLike], period: StatsPeriod, now: Date, cal: Calendar = .current) -> [FlowBucket] {
        let r = range(for: period, containing: now, cal: cal)
        let count: Int
        let labels: [String]
        switch period {
        case .week:
            count = 7
            labels = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
        case .month:
            count = Int((Double(cal.daysInMonth(of: now)) / 7).rounded(.up))
            labels = (1...count).map { "W\($0)" }
        case .year:
            count = 12
            labels = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        }
        var inc = Array(repeating: 0, count: count)
        var exp = Array(repeating: 0, count: count)
        for t in txs where r.contains(t.date) {
            let i: Int
            switch period {
            case .week: i = cal.dateComponents([.day], from: r.lowerBound, to: cal.startOfDay(for: t.date)).day ?? 0
            case .month: i = (cal.component(.day, from: t.date) - 1) / 7
            case .year: i = cal.component(.month, from: t.date) - 1
            }
            guard i >= 0 && i < count else { continue }
            if t.kind == .sale { inc[i] += t.amount } else { exp[i] += t.amount }
        }
        return (0..<count).map { FlowBucket(id: $0, label: labels[$0], income: inc[$0], expense: exp[$0]) }
    }

    /// One or two sentences: business share of spending, and personal spend vs previous period.
    static func insight(_ txs: [some TxLike], period: StatsPeriod, now: Date, cal: Calendar = .current) -> String {
        let cur = range(for: period, containing: now, cal: cal)
        let prev = previousRange(for: period, containing: now, cal: cal)
        let total = expenses(txs, in: cur)
        let when: String
        switch period {
        case .week: when = "this week"
        case .month: when = "this month"
        case .year: when = "this year"
        }
        guard total > 0 else { return "No expenses \(when) yet. Every shilling you keep counts." }

        let business = businessExpenses(txs, in: cur)
        let share = Int((Double(business) * 100 / Double(total)).rounded())
        var text = "\(share)% of your spending is business (ads and costs)."

        let personalNow = personalExpenses(txs, in: cur)
        let personalPrev = personalExpenses(txs, in: prev)
        if personalPrev > 0 {
            let from: String
            switch period {
            case .week: from = "last week"
            case .month: from = DateFmt.month(prev.lowerBound)
            case .year: from = String(cal.component(.year, from: prev.lowerBound))
            }
            let change = Int((Double(personalNow - personalPrev) * 100 / Double(personalPrev)).rounded())
            if change == 0 {
                text += " Personal spending is flat compared with \(from)."
            } else {
                text += " Personal spending is \(change < 0 ? "down" : "up") \(abs(change))% from \(from)."
            }
        }
        return text
    }

    /// Goal target for a month: stored target, else the latest earlier month's target, else nil.
    static func resolveTarget(goals: [MonthlyGoalValue], year: Int, month: Int) -> Int? {
        let key = year * 12 + (month - 1)
        if let exact = goals.first(where: { $0.year * 12 + ($0.month - 1) == key }) { return exact.target }
        return goals.filter { $0.year * 12 + ($0.month - 1) < key }
            .max { $0.year * 12 + $0.month < $1.year * 12 + $1.month }?.target
    }
}

struct MonthlyGoalValue: Equatable {
    let year: Int
    let month: Int
    let target: Int
}
