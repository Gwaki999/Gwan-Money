import Foundation
import SwiftData

// All stored properties have defaults and there are no unique constraints,
// so the schema stays CloudKit-compatible.

@Model
final class Transaction {
    enum Kind: String, Codable, CaseIterable {
        case sale
        case expense
    }

    var id: UUID = UUID()
    var kind: Kind = Kind.sale
    /// Whole TSh, always positive.
    var amount: Int = 0
    /// Suit type for sales, expense category for expenses.
    var category: String = ""
    var note: String = ""
    var date: Date = Date()

    init(id: UUID = UUID(), kind: Kind, amount: Int, category: String, note: String = "", date: Date = Date()) {
        self.id = id
        self.kind = kind
        self.amount = amount
        self.category = category
        self.note = note
        self.date = date
    }
}

@Model
final class MonthlyGoal {
    var year: Int = 2026
    /// 1...12
    var month: Int = 1
    /// TSh
    var targetIncome: Int = 0

    init(year: Int, month: Int, targetIncome: Int) {
        self.year = year
        self.month = month
        self.targetIncome = targetIncome
    }
}

@Model
final class Habit {
    var id: UUID = UUID()
    var name: String = ""
    var iconName: String = "bolt"
    var reminderHour: Int = 21
    var reminderMinute: Int = 0
    var sortOrder: Int = 0

    init(id: UUID = UUID(), name: String, iconName: String, reminderHour: Int, reminderMinute: Int = 0, sortOrder: Int) {
        self.id = id
        self.name = name
        self.iconName = iconName
        self.reminderHour = reminderHour
        self.reminderMinute = reminderMinute
        self.sortOrder = sortOrder
    }
}

@Model
final class HabitCheckIn {
    var habitID: UUID = UUID()
    /// Start of day, local time zone.
    var day: Date = Date()

    init(habitID: UUID, day: Date) {
        self.habitID = habitID
        self.day = day
    }
}

// MARK: - Categories

enum SuitType: String, CaseIterable, Identifiable {
    case twoPiece = "Two-piece"
    case threePiece = "Three-piece"
    case tuxedo = "Tuxedo"
    case blazer = "Blazer"
    case customFit = "Custom fit"
    case other = "Other"
    var id: String { rawValue }
}

enum ExpenseCategory: String, CaseIterable, Identifiable {
    case shopping = "Shopping"
    case travel = "Travel"
    case entertainment = "Entertainment"
    case businessAds = "Business ads"
    case businessCosts = "Business costs"
    case other = "Other"
    var id: String { rawValue }

    var isBusiness: Bool { self == .businessAds || self == .businessCosts }
}

/// Minimal read-only view of a transaction so the maths can be tested without SwiftData.
protocol TxLike {
    var kind: Transaction.Kind { get }
    var amount: Int { get }
    var category: String { get }
    var date: Date { get }
}

extension Transaction: TxLike {}

extension TxLike {
    var isBusinessExpense: Bool {
        kind == .expense && (ExpenseCategory(rawValue: category)?.isBusiness ?? false)
    }
}
