import Foundation
import SwiftData

/// Demo data from the approved design. Used for previews, the `-GwanDemo` launch argument
/// and the "Load demo data" row in Profile. A real install starts empty.
enum DemoData {
    static func load(into context: ModelContext, now: Date = Date(), cal: Calendar = .current) {
        let today = cal.startOfDay(for: now)
        let monthStart = cal.monthRange(of: now).lowerBound

        /// A moment `daysAgo` days back (clamped into this month), at hh:mm.
        func at(_ daysAgo: Int, _ h: Int, _ m: Int, clampToMonth: Bool = true) -> Date {
            var day = cal.date(byAdding: .day, value: -daysAgo, to: today)!
            if clampToMonth && day < monthStart { day = monthStart }
            return cal.date(bySettingHour: h, minute: m, second: 0, of: day)!
        }
        func sale(_ amt: Int, _ cat: SuitType, _ note: String, _ d: Date) {
            context.insert(Transaction(kind: .sale, amount: amt, category: cat.rawValue, note: note, date: d))
        }
        func spend(_ amt: Int, _ cat: ExpenseCategory, _ note: String, _ d: Date) {
            context.insert(Transaction(kind: .expense, amount: amt, category: cat.rawValue, note: note, date: d))
        }

        // This month: income 6,480,000 and expenses 2,617,500.
        sale(650_000, .twoPiece, "Navy two-piece suit", at(0, 15, 20))
        spend(45_000, .businessAds, "Instagram ads", at(0, 9, 5))
        spend(13_000, .other, "Lunch", at(0, 13, 10))
        sale(820_000, .threePiece, "Charcoal three-piece", at(1, 17, 40))
        spend(280_000, .businessCosts, "Fabric & tailoring", at(1, 11, 30))
        spend(33_000, .travel, "Taxi to fitting", at(1, 8, 15))
        sale(1_150_000, .tuxedo, "Wedding tuxedo", at(3, 14, 0))
        spend(165_000, .shopping, "New sneakers", at(3, 12, 20))
        sale(1_200_000, .customFit, "Custom fit, grey wool", at(5, 16, 10))
        sale(980_000, .blazer, "Linen blazer", at(8, 13, 30))
        sale(870_000, .twoPiece, "Wedding guest suit", at(12, 11, 0))
        sale(810_000, .threePiece, "Office three-piece", at(17, 15, 45))
        spend(360_000, .businessCosts, "Buttons and lining", at(6, 10, 0))
        spend(300_000, .businessCosts, "Shop rent share", at(15, 9, 0))
        spend(300_000, .businessAds, "Billboard flyers", at(10, 10, 30))
        spend(285_000, .businessAds, "Facebook ads", at(19, 18, 0))
        spend(305_000, .shopping, "Shirts and shoes", at(13, 17, 0))
        spend(150_000, .travel, "Fuel", at(9, 8, 0))
        spend(132_000, .travel, "Bus to Arusha", at(21, 6, 30))
        spend(185_000, .entertainment, "Dinner out", at(7, 20, 0))
        spend(64_500, .other, "Airtime and data", at(14, 19, 0))

        // Previous months, so Stats comparisons and Past months have something to show.
        let prev = cal.addingMonths(-1, to: now)
        func earlier(_ months: Int, _ day: Int, _ h: Int) -> Date {
            let base = cal.addingMonths(-months, to: now)
            var c = cal.dateComponents([.year, .month], from: base)
            c.day = min(day, cal.daysInMonth(of: base)); c.hour = h; c.minute = 0
            return cal.date(from: c)!
        }
        _ = prev
        // Sep-like: income 7,420,000, personal 1,190,000, business 2,793,500
        sale(3_000_000, .threePiece, "Group order", earlier(1, 6, 12))
        sale(2_420_000, .tuxedo, "Tuxedo set", earlier(1, 14, 12))
        sale(2_000_000, .twoPiece, "Suits", earlier(1, 22, 12))
        spend(1_500_000, .businessCosts, "Fabric stock", earlier(1, 5, 10))
        spend(1_293_500, .businessAds, "Ads", earlier(1, 12, 10))
        spend(700_000, .shopping, "Shopping", earlier(1, 18, 10))
        spend(300_000, .travel, "Travel", earlier(1, 20, 10))
        spend(190_000, .entertainment, "Outings", earlier(1, 25, 10))
        // Aug-like and Jul-like
        sale(6_310_000, .twoPiece, "August sales", earlier(2, 15, 12))
        spend(2_100_000, .businessCosts, "August costs", earlier(2, 10, 10))
        spend(900_000, .shopping, "August personal", earlier(2, 20, 10))
        sale(6_550_000, .threePiece, "July sales", earlier(3, 15, 12))
        spend(2_000_000, .businessCosts, "July costs", earlier(3, 10, 10))
        spend(850_000, .shopping, "July personal", earlier(3, 20, 10))

        // Goals: Oct 8M, then Sep hit, Aug miss, Jul hit.
        for (months, target) in [(0, 8_000_000), (1, 7_000_000), (2, 6_500_000), (3, 6_500_000)] {
            let d = cal.addingMonths(-months, to: now)
            let c = cal.dateComponents([.year, .month], from: d)
            context.insert(MonthlyGoal(year: c.year!, month: c.month!, targetIncome: target))
        }

        // Habits: streaks 21 / 9 / 13. First two checked today, third ends yesterday.
        let habits = (try? context.fetch(FetchDescriptor<Habit>(sortBy: [SortDescriptor(\.sortOrder)]))) ?? []
        let plan: [(streak: Int, today: Bool)] = [(21, true), (9, true), (13, false)]
        for (h, p) in zip(habits, plan) {
            let existing = (try? context.fetch(FetchDescriptor<HabitCheckIn>())) ?? []
            existing.filter { $0.habitID == h.id }.forEach { context.delete($0) }
            let startOffset = p.today ? 0 : 1
            for i in 0..<p.streak {
                let day = cal.date(byAdding: .day, value: -(startOffset + i), to: today)!
                context.insert(HabitCheckIn(habitID: h.id, day: day))
            }
        }
        try? context.save()
    }
}
