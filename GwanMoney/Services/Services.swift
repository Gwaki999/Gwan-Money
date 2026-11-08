import Foundation
import UserNotifications
import LocalAuthentication
import SwiftUI
import UIKit

// MARK: - Notifications

final class NotificationService: NSObject, UNUserNotificationCenterDelegate {
    private let center = UNUserNotificationCenter.current()
    private let cal = Calendar.current
    private let horizonDays = 14

    override init() {
        super.init()
        center.delegate = self
    }

    func requestAuthorization() {
        center.requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    // Show banners while the app is open too.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    private static let habitCopy: [String: String] = [
        "No Fap": "Gwan, did you stay clean today? Check in.",
        "No crazy spending": "Did you spend smart today?",
        "Grind hard": "Did you put in the work today?",
    ]

    private func removePending(prefix: String) async {
        let pending = await center.pendingNotificationRequests()
        let ids = pending.map(\.identifier).filter { $0.hasPrefix(prefix) }
        center.removePendingNotificationRequests(withIdentifiers: ids)
    }

    private func schedule(id: String, title: String, body: String, at date: Date) {
        guard date > Date() else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    /// Local notifications can't be conditional, so we queue the next two weeks and
    /// leave out today's reminder once the habit is checked in. Re-run after every change.
    func refreshHabitReminders(habits: [Habit], checkedDays: [UUID: Set<Date>]) async {
        await removePending(prefix: "habit.")
        let today = cal.startOfDay(for: Date())
        for h in habits {
            let body = Self.habitCopy[h.name] ?? "Time to check in on \(h.name)."
            for d in 0..<horizonDays {
                guard let day = cal.date(byAdding: .day, value: d, to: today),
                      let fire = cal.date(bySettingHour: h.reminderHour, minute: h.reminderMinute, second: 0, of: day) else { continue }
                if d == 0 && (checkedDays[h.id]?.contains(today) ?? false) { continue }
                schedule(id: "habit.\(h.id.uuidString).\(d)", title: "Gwan Money", body: body, at: fire)
            }
        }
    }

    /// 20:00 summary. Today's body carries the real net; later days link to the app.
    func refreshDailySummary(enabled: Bool, todayNet: Int) async {
        await removePending(prefix: "summary.")
        guard enabled else { return }
        let today = cal.startOfDay(for: Date())
        for d in 0..<horizonDays {
            guard let day = cal.date(byAdding: .day, value: d, to: today),
                  let fire = cal.date(bySettingHour: 20, minute: 0, second: 0, of: day) else { continue }
            let body = d == 0
                ? "Today's net: \(todayNet < 0 ? "\u{2212}" : "")TSh \(formatGrouped(abs(todayNet)))"
                : "Open Gwan Money to see today's net."
            schedule(id: "summary.\(d)", title: "Daily money summary", body: body, at: fire)
        }
    }

    /// Nudge 3 days before month end when below 90%.
    func refreshGoalNudge(enabled: Bool, progress: GoalProgress?, now: Date = Date()) async {
        await removePending(prefix: "goal.nudge")
        guard enabled, let progress, progress.target > 0, progress.fraction < 0.9 else { return }
        let range = cal.monthRange(of: now)
        guard let lastDay = cal.date(byAdding: .day, value: -1, to: range.upperBound),
              let nudgeDay = cal.date(byAdding: .day, value: -3, to: lastDay),
              let fire = cal.date(bySettingHour: 18, minute: 0, second: 0, of: nudgeDay) else { return }
        schedule(id: "goal.nudge", title: "Goal check",
                 body: "You're at \(progress.percent)% of your \(DateFmt.month(now)) goal. \(formatTSh(progress.remaining)) to go.",
                 at: fire)
    }

    /// Fires once per month per threshold (50, 75, 100). `silent` only records them.
    func evaluateGoalThresholds(enabled: Bool, progress: GoalProgress?, silent: Bool = false, now: Date = Date()) {
        guard enabled, let progress, progress.target > 0 else { return }
        let c = cal.dateComponents([.year, .month], from: now)
        let key = "goalAlert.\(c.year!)-\(c.month!)"
        let defaults = UserDefaults.standard
        var done = Set(defaults.array(forKey: key) as? [Int] ?? [])
        for t in [50, 75, 100] where progress.percent >= t && !done.contains(t) {
            done.insert(t)
            guard !silent else { continue }
            let content = UNMutableNotificationContent()
            content.title = t == 100 ? "Goal reached" : "\(t)% of your goal"
            content.body = t == 100
                ? "You hit \(formatTSh(progress.target)) this month. Well done, Gwan."
                : "\(formatTSh(progress.remaining)) to go in \(DateFmt.month(now))."
            content.sound = .default
            center.add(UNNotificationRequest(identifier: "goal.\(key).\(t)", content: content,
                                             trigger: UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)))
        }
        defaults.set(Array(done), forKey: key)
    }
}

// MARK: - Face ID lock

@Observable
final class AppLock {
    var isLocked: Bool
    private var authenticating = false

    init(enabled: Bool) { isLocked = enabled }

    func lockIfNeeded(enabled: Bool) {
        if enabled { isLocked = true }
    }

    /// Face ID (with passcode fallback). If the device has neither set up, there is nothing to ask, so we unlock.
    func authenticate() {
        guard isLocked, !authenticating else { return }
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            isLocked = false
            return
        }
        authenticating = true
        context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Unlock Gwan Money") { ok, _ in
            DispatchQueue.main.async {
                self.authenticating = false
                if ok { self.isLocked = false }
            }
        }
    }
}

// MARK: - CSV export

enum CSVExport {
    static func csv(_ items: [Transaction]) -> String {
        let iso = DateFormatter()
        iso.locale = Locale(identifier: "en_US_POSIX")
        iso.dateFormat = "yyyy-MM-dd HH:mm"
        func esc(_ s: String) -> String {
            var v = s
            // Stop spreadsheet apps treating text as a formula.
            if let f = v.first, "=+-@".contains(f) { v = "'" + v }
            return "\"" + v.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        var lines = ["Date,Type,Category,Note,Amount (TSh)"]
        for t in items.sorted(by: { $0.date < $1.date }) {
            let signed = t.kind == .sale ? t.amount : -t.amount
            lines.append([esc(iso.string(from: t.date)), t.kind == .sale ? "Suit sale" : "Expense",
                          esc(t.category), esc(t.note), String(signed)].joined(separator: ","))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    static func write(_ items: [Transaction]) -> URL? {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("GwanMoney-\(f.string(from: Date())).csv")
        do {
            try csv(items).write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch { return nil }
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}

extension URL: @retroactive Identifiable {
    public var id: String { absoluteString }
}
