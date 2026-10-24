import Foundation

enum CalendarDayRule: Equatable {
    case working
    case resting

    static func classify(title: String) -> CalendarDayRule? {
        let text = title.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        // Negations must be checked before the positive "补班" / "工作日" markers.
        if ["不补班", "无需补班", "不上班", "非工作日", "非上班日", "non-working", "non working", "nonworking", "not a workday"].contains(where: text.contains) {
            return .resting
        }
        let workMarkers = ["补班", "调休上班", "调休工作", "照常上班", "正常上班", "不放假", "不休息", "上班日", "工作日", "make-up workday", "makeup workday", "working day"]
        if workMarkers.contains(where: text.contains) || text.range(of: #"(^|[\s（(\[【])(班|上班|工作|workday)([\s）)\]】]|$)"#, options: .regularExpression) != nil {
            return .working
        }
        let restMarkers = ["放假", "休息", "假期", "长假", "休假", "调休", "day off", "holiday"]
        if restMarkers.contains(where: text.contains) { return .resting }
        // Ignore solar terms and observances instead of assuming every all-day event is time off.
        if text.range(of: #"^(中国)?(元旦|春节|清明节|劳动节|端午节|中秋节|国庆节)([\s（(]|$)"#, options: .regularExpression) != nil {
            return .resting
        }
        return nil
    }

    static func resolve(events: [CalendarDayEvent], start: Date, end: Date) -> CalendarDayRule? {
        let rules = events.filter { $0.isAllDay && $0.start < end && $0.end > start }
            .compactMap { classify(title: $0.title) }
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
