import Foundation

struct WorkdaySettings: Codable {
    // Calendar weekday: Sunday = 1, Monday = 2.
    var weekdays: Set<Int> = [2, 3, 4, 5, 6]
    var usesHolidayCalendar = false
    var holidayCalendarID: String?
    var overrideDate: String?
    var overrideIsWorking: Bool?

    static func dayKey(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return "\(c.year!)-\(c.month!)-\(c.day!)"
    }

    func isWorkingDay(_ date: Date, isHoliday: Bool, calendar: Calendar = .current, calendarOverride: CalendarDayRule? = nil) -> Bool {
        if overrideDate == Self.dayKey(date, calendar: calendar), let overrideIsWorking { return overrideIsWorking }
        if usesHolidayCalendar, let calendarOverride { return calendarOverride == .working }
        return weekdays.contains(calendar.component(.weekday, from: date)) && !(usesHolidayCalendar && isHoliday)
    }
}
