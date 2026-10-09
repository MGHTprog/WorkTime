import Foundation

enum CalendarDayRule: Equatable {
    case working
    case resting

    static func classify(title: String) -> CalendarDayRule {
        let text = title.lowercased()
        // Negations must be checked before the positive "补班" / "工作日" markers.
        if ["不补班", "无需补班", "不上班", "非工作日", "非上班日", "non-working", "non working", "nonworking", "not a workday"].contains(where: text.contains) {
            return .resting
        }
        let workMarkers = ["补班", "调休上班", "调休工作", "上班日", "工作日", "make-up workday", "makeup workday", "working day"]
        if workMarkers.contains(where: text.contains) || text.range(of: #"(^|[\s（(\[【])(班|上班|工作|workday)([\s）)\]】]|$)"#, options: .regularExpression) != nil {
            return .working
        }
        // The selected calendar is explicitly a holiday calendar: other all-day entries are rest days.
        return .resting
    }

    static func resolve(events: [CalendarDayEvent], start: Date, end: Date) -> CalendarDayRule? {
        let rules = events.filter { $0.isAllDay && $0.start < end && $0.end > start }
            .map { classify(title: $0.title) }
        // A specific make-up workday overrides a broad multi-day holiday event.
        if rules.contains(.working) { return .working }
        return rules.isEmpty ? nil : .resting
    }
}

struct CalendarDayEvent {
    let title: String
    let start: Date
    let end: Date
    let isAllDay: Bool
}
