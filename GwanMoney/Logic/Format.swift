import Foundation

// MARK: - Money

private func grouped(_ n: Int) -> String {
    let digits = String(n.magnitude)
    var out = ""
    for (i, ch) in digits.reversed().enumerated() {
        if i > 0 && i % 3 == 0 { out.append(",") }
        out.append(ch)
    }
    return String(out.reversed())
}

/// "1,234,000" (en_US grouping, no symbol).
func formatGrouped(_ n: Int) -> String {
    (n < 0 ? "\u{2212}" : "") + grouped(n)
}

/// "TSh 1,234,000"
func formatTSh(_ n: Int) -> String {
    "TSh " + formatGrouped(n)
}

/// Compact form for chips: "6.48M", "850K". Up to two decimals, trailing zeros trimmed.
func formatCompact(_ n: Int) -> String {
    let sign = n < 0 ? "\u{2212}" : ""
    let a = Double(n.magnitude)
    func trim(_ v: Double) -> String {
        var s = String(format: "%.2f", v)
        while s.hasSuffix("0") { s.removeLast() }
        if s.hasSuffix(".") { s.removeLast() }
        return s
    }
    if a >= 1_000_000 { return sign + trim(a / 1_000_000) + "M" }
    if a >= 1_000 { return sign + trim(a / 1_000) + "K" }
    return sign + String(n.magnitude)
}

/// Signed row amount with a real minus sign and no currency prefix: "+650,000" / "−45,000".
func formatSigned(_ n: Int, kind: Transaction.Kind) -> String {
    (kind == .sale ? "+" : "\u{2212}") + grouped(n)
}

/// Signed net for group headers: "+592,000" / "−13,000" / "0".
func formatNet(_ n: Int) -> String {
    if n == 0 { return "0" }
    return (n > 0 ? "+" : "\u{2212}") + grouped(n)
}

/// Whole-number percent.
func formatPercent(_ fraction: Double) -> String {
    "\(Int((fraction * 100).rounded()))%"
}

/// VoiceOver: "6 million 480 thousand Tanzanian shillings".
func spokenTSh(_ n: Int) -> String {
    let a = abs(n)
    if a == 0 { return "0 Tanzanian shillings" }
    var parts: [String] = []
    let millions = a / 1_000_000
    let thousands = (a % 1_000_000) / 1_000
    let rest = a % 1_000
    if millions > 0 { parts.append("\(millions) million") }
    if thousands > 0 { parts.append("\(thousands) thousand") }
    if rest > 0 { parts.append("\(rest)") }
    return (n < 0 ? "minus " : "") + parts.joined(separator: " ") + " Tanzanian shillings"
}

// MARK: - Dates

enum DateFmt {
    private static func make(_ format: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = format
        return f
    }
    private static let long = make("EEEE, d MMM")
    private static let short = make("EEE, d MMM")
    private static let time = make("HH:mm")
    private static let monthYear = make("MMMM yyyy")
    private static let monthName = make("MMMM")

    /// "Thursday, 29 Oct"
    static func header(_ d: Date) -> String { long.string(from: d) }
    /// "Mon, 26 Oct"
    static func shortDay(_ d: Date) -> String { short.string(from: d) }
    /// "15:20"
    static func clock(_ d: Date) -> String { time.string(from: d) }
    /// "October 2026"
    static func monthYear(_ d: Date) -> String { monthYear.string(from: d) }
    /// "October"
    static func month(_ d: Date) -> String { monthName.string(from: d) }

    /// "Sept" for September, otherwise the 3-letter month.
    static func shortMonth(_ d: Date) -> String {
        let name = month(d)
        return name == "September" ? "Sept" : String(name.prefix(3))
    }

    static func dayLabel(_ d: Date, now: Date = Date(), cal: Calendar = .current) -> String {
        if cal.isDate(d, inSameDayAs: now) { return "Today" }
        if let y = cal.date(byAdding: .day, value: -1, to: now), cal.isDate(d, inSameDayAs: y) { return "Yesterday" }
        return shortDay(d)
    }

    /// "Today, 15:20" / "Yesterday, 17:40" / "Mon, 26 Oct"
    static func listStamp(_ d: Date, now: Date = Date(), cal: Calendar = .current) -> String {
        let label = dayLabel(d, now: now, cal: cal)
        if label == "Today" || label == "Yesterday" { return "\(label), \(clock(d))" }
        return label
    }

    static func greeting(_ now: Date = Date(), cal: Calendar = .current) -> String {
        let h = cal.component(.hour, from: now)
        if h >= 5 && h < 12 { return "Good morning" }
        if h >= 12 && h < 17 { return "Good afternoon" }
        return "Good evening"
    }

    static func hhmm(hour: Int, minute: Int) -> String {
        String(format: "%02d:%02d", hour, minute)
    }
}
