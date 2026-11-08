import XCTest
@testable import GwanMoney

private struct T: TxLike {
    var kind: Transaction.Kind
    var amount: Int
    var category: String
    var date: Date
}

final class GwanMoneyTests: XCTestCase {
    private var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Africa/Dar_es_Salaam")! // UTC+3
        return c
    }()

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12, _ min: Int = 0) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    // MARK: Formatting

    func testFormatTSh() {
        XCTAssertEqual(formatTSh(1_234_000), "TSh 1,234,000")
        XCTAssertEqual(formatTSh(0), "TSh 0")
        XCTAssertEqual(formatTSh(950), "TSh 950")
        XCTAssertEqual(formatGrouped(3_862_500), "3,862,500")
    }

    func testCompact() {
        XCTAssertEqual(formatCompact(6_480_000), "6.48M")
        XCTAssertEqual(formatCompact(2_617_500), "2.62M")
        XCTAssertEqual(formatCompact(850_000), "850K")
        XCTAssertEqual(formatCompact(2_000_000), "2M")
        XCTAssertEqual(formatCompact(6_500_000), "6.5M")
        XCTAssertEqual(formatCompact(0), "0")
    }

    func testSignedUsesRealMinus() {
        XCTAssertEqual(formatSigned(650_000, kind: .sale), "+650,000")
        XCTAssertEqual(formatSigned(45_000, kind: .expense), "\u{2212}45,000")
        XCTAssertFalse(formatSigned(45_000, kind: .expense).contains("-"))
    }

    func testSpoken() {
        XCTAssertEqual(spokenTSh(6_480_000), "6 million 480 thousand Tanzanian shillings")
        XCTAssertEqual(spokenTSh(0), "0 Tanzanian shillings")
    }

    func testNoOtherCurrencySymbols() {
        for s in [formatTSh(5), formatGrouped(5), formatCompact(5_000_000)] {
            XCTAssertFalse(s.contains("$") || s.contains("€") || s.contains("£") || s.contains("KSh"))
        }
    }

    // MARK: Goal maths

    func testGoalMathMatchesDesign() {
        let g = GoalProgress(target: 8_000_000, earned: 6_480_000, daysLeft: 3)
        XCTAssertEqual(g.remaining, 1_520_000)
        XCTAssertEqual(g.neededPerDay, 506_667)
        XCTAssertEqual(g.percent, 81)
        XCTAssertEqual(g.milestoneAmounts, [2_000_000, 4_000_000, 6_000_000, 8_000_000])
        XCTAssertEqual(g.suitsText(averageSale: 925_714), "About 1 to 2 suits a day finishes it")
    }

    func testGoalOverAchieved() {
        let g = GoalProgress(target: 5_000_000, earned: 6_000_000, daysLeft: 5)
        XCTAssertEqual(g.remaining, 0)
        XCTAssertEqual(g.neededPerDay, 0)
        XCTAssertTrue(g.reached)
        XCTAssertEqual(g.percent, 120)
    }

    func testPercentFloors() {
        XCTAssertEqual(GoalProgress(target: 1000, earned: 996, daysLeft: 1).percent, 99)
    }

    func testNoTargetIsSafe() {
        let g = GoalProgress(target: 0, earned: 100, daysLeft: 3)
        XCTAssertEqual(g.percent, 0)
        XCTAssertEqual(g.neededPerDay, 0)
    }

    func testDaysLeftIncludesToday() {
        XCTAssertEqual(cal.daysLeftInMonth(from: date(2026, 10, 29)), 3)
        XCTAssertEqual(cal.daysLeftInMonth(from: date(2026, 10, 31, 23, 59)), 1)
        XCTAssertEqual(cal.daysLeftInMonth(from: date(2026, 10, 1, 0, 1)), 31)
        XCTAssertEqual(cal.daysLeftInMonth(from: date(2028, 2, 28)), 2) // leap year
    }

    func testGoalCarriesForward() {
        let goals = [MonthlyGoalValue(year: 2026, month: 8, target: 6_500_000),
                     MonthlyGoalValue(year: 2026, month: 10, target: 8_000_000)]
        XCTAssertEqual(Calc.resolveTarget(goals: goals, year: 2026, month: 10), 8_000_000)
        XCTAssertEqual(Calc.resolveTarget(goals: goals, year: 2026, month: 9), 6_500_000)
        XCTAssertEqual(Calc.resolveTarget(goals: goals, year: 2026, month: 12), 8_000_000)
        XCTAssertNil(Calc.resolveTarget(goals: goals, year: 2026, month: 7))
        XCTAssertEqual(Calc.resolveTarget(goals: goals, year: 2027, month: 1), 8_000_000)
    }

    // MARK: Month boundaries (UTC+3)

    func testMonthBoundaryUsesLocalTime() {
        let lateOct = date(2026, 10, 31, 23, 30) // 20:30 UTC, still October locally
        let earlyNov = date(2026, 11, 1, 0, 30)  // 21:30 UTC on Oct 31, but November locally
        let txs = [T(kind: .sale, amount: 100, category: "Tuxedo", date: lateOct),
                   T(kind: .sale, amount: 999, category: "Tuxedo", date: earlyNov)]
        let oct = cal.monthRange(of: date(2026, 10, 15))
        XCTAssertEqual(Calc.income(txs, in: oct), 100)
        XCTAssertEqual(Calc.income(txs, in: cal.monthRange(of: date(2026, 11, 15))), 999)
    }

    func testWholeShillingTotals() {
        let txs = (0..<3).map { _ in T(kind: .sale, amount: 333_333, category: "Blazer", date: date(2026, 10, 5)) }
        XCTAssertEqual(Calc.income(txs, in: cal.monthRange(of: date(2026, 10, 1))), 999_999)
        XCTAssertEqual(Calc.averageSale(txs), 333_333)
        XCTAssertEqual(Calc.averageSale([T(kind: .sale, amount: 1, category: "", date: date(2026, 10, 1)),
                                         T(kind: .sale, amount: 2, category: "", date: date(2026, 10, 1))]), 2)
    }

    // MARK: Streaks

    private func days(_ offsets: [Int], from today: Date) -> Set<Date> {
        Set(offsets.map { cal.startOfDay(for: cal.date(byAdding: .day, value: -$0, to: today)!) })
    }

    func testStreakEndingToday() {
        let today = date(2026, 10, 29, 21)
        XCTAssertEqual(HabitLogic.streak(days: days(Array(0..<21), from: today), today: today, cal: cal), 21)
    }

    func testStreakEndingYesterdayStillCounts() {
        let today = date(2026, 10, 29, 9)
        XCTAssertEqual(HabitLogic.streak(days: days(Array(1...13), from: today), today: today, cal: cal), 13)
    }

    func testMissedDayResetsToZero() {
        let today = date(2026, 10, 29, 9)
        XCTAssertEqual(HabitLogic.streak(days: days(Array(2...10), from: today), today: today, cal: cal), 0)
    }

    func testStreakStopsAtGap() {
        let today = date(2026, 10, 29, 9)
        XCTAssertEqual(HabitLogic.streak(days: days([0, 1, 2, 4, 5], from: today), today: today, cal: cal), 3)
    }

    func testStreakAcrossMonthBoundary() {
        let today = date(2026, 11, 2)
        XCTAssertEqual(HabitLogic.streak(days: days([0, 1, 2, 3], from: today), today: today, cal: cal), 4)
    }

    func testWeekStates() {
        let thursday = date(2026, 10, 29) // Thu
        let s = HabitLogic.weekStates(days: days([0, 1, 2, 3], from: thursday), today: thursday, cal: cal)
        XCTAssertEqual(s, [.done, .done, .done, .done, .missedOrFuture, .missedOrFuture, .missedOrFuture])
        let pending = HabitLogic.weekStates(days: days([1, 2, 3], from: thursday), today: thursday, cal: cal)
        XCTAssertEqual(pending[3], .todayPending)
    }

    // MARK: Stats

    func testBucketsMonth() {
        let now = date(2026, 10, 29)
        let txs = [T(kind: .sale, amount: 100, category: "Tuxedo", date: date(2026, 10, 1)),
                   T(kind: .sale, amount: 200, category: "Tuxedo", date: date(2026, 10, 29)),
                   T(kind: .expense, amount: 50, category: "Travel", date: date(2026, 10, 8))]
        let b = Calc.buckets(txs, period: .month, now: now, cal: cal)
        XCTAssertEqual(b.map(\.label), ["W1", "W2", "W3", "W4", "W5"])
        XCTAssertEqual(b[0].income, 100)
        XCTAssertEqual(b[1].expense, 50)
        XCTAssertEqual(b[4].income, 200)
    }

    func testBucketsWeekAndYear() {
        let now = date(2026, 10, 29)
        let monday = date(2026, 10, 26, 8)
        let txs = [T(kind: .sale, amount: 10, category: "Tuxedo", date: monday),
                   T(kind: .sale, amount: 20, category: "Tuxedo", date: now)]
        let w = Calc.buckets(txs, period: .week, now: now, cal: cal)
        XCTAssertEqual(w.map(\.label).first, "Mon")
        XCTAssertEqual(w[0].income, 10)
        XCTAssertEqual(w[3].income, 20)
        let y = Calc.buckets(txs, period: .year, now: now, cal: cal)
        XCTAssertEqual(y.count, 12)
        XCTAssertEqual(y[9].income, 30)
    }

    func testKeptPercentAndCategories() {
        XCTAssertEqual(Calc.keptPercent(income: 6_480_000, expenses: 2_617_500), 60)
        XCTAssertEqual(Calc.keptPercent(income: 0, expenses: 100), 0)
        let now = date(2026, 10, 29)
        let txs = [T(kind: .expense, amount: 10, category: "Travel", date: now),
                   T(kind: .expense, amount: 30, category: "Business ads", date: now),
                   T(kind: .sale, amount: 999, category: "Tuxedo", date: now)]
        let totals = Calc.categoryTotals(txs, in: cal.monthRange(of: now))
        XCTAssertEqual(totals.map(\.category), [.businessAds, .travel])
        XCTAssertEqual(Calc.businessExpenses(txs, in: cal.monthRange(of: now)), 30)
        XCTAssertEqual(Calc.personalExpenses(txs, in: cal.monthRange(of: now)), 10)
    }

    func testInsightText() {
        let now = date(2026, 10, 29)
        let txs = [T(kind: .expense, amount: 60, category: "Business costs", date: now),
                   T(kind: .expense, amount: 40, category: "Shopping", date: now),
                   T(kind: .expense, amount: 50, category: "Shopping", date: date(2026, 9, 10))]
        let text = Calc.insight(txs, period: .month, now: now, cal: cal)
        XCTAssertTrue(text.hasPrefix("60% of your spending is business (ads and costs)."))
        XCTAssertTrue(text.contains("Personal spending is down 20% from September."))
    }

    func testDateLabels() {
        let now = date(2026, 10, 29, 16)
        XCTAssertEqual(DateFmt.dayLabel(date(2026, 10, 29, 9), now: now, cal: cal), "Today")
        XCTAssertEqual(DateFmt.dayLabel(date(2026, 10, 28, 9), now: now, cal: cal), "Yesterday")
        XCTAssertEqual(DateFmt.greeting(date(2026, 10, 29, 9), cal: cal), "Good morning")
        XCTAssertEqual(DateFmt.greeting(date(2026, 10, 29, 20), cal: cal), "Good evening")
    }
}
