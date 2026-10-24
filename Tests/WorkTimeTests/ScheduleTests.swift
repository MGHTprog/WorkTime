import Foundation

private func XCTAssertEqual<T: Equatable>(_ actual: T, _ expected: T) {
    precondition(actual == expected, "Expected \(expected), got \(actual)")
}
private func XCTAssertTrue(_ value: Bool) { precondition(value) }
private func XCTAssertFalse(_ value: Bool) { precondition(!value) }

@main
struct ScheduleTests {
    static func main() {
        let tests = ScheduleTests()
        tests.testBeforeWorkAndMorning()
        tests.testLunchAndAfternoonBoundaries()
        tests.testNoLunchAndInvalidSchedules()
        tests.testProgress()
        tests.testWorkdays()
        tests.testCalendarAdjustments()
        tests.testObservancesAreNotRestDays()
        print("全部倒计时、进度、工作日与假期规则测试通过")
    }
    private var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        return cal
    }
    private func state(_ hour: Int, _ minute: Int = 0, _ second: Int = 0, schedule: Schedule = Schedule()) -> Snapshot {
        let date = calendar.date(from: DateComponents(year: 2026, month: 10, day: 8, hour: hour, minute: minute, second: second))!
        return schedule.snapshot(at: date, calendar: calendar)
    }
    func testBeforeWorkAndMorning() {
        XCTAssertEqual(state(8).morning, 10800)
        XCTAssertEqual(state(8).afternoon, 18000)
        XCTAssertEqual(state(8).next, 3600)
        XCTAssertEqual(state(9).phase, "上午工作中")
        XCTAssertEqual(state(11, 59, 59).morning, 1)
    }
    func testLunchAndAfternoonBoundaries() {
        XCTAssertEqual(state(12).phase, "午休中")
        XCTAssertEqual(state(12).morning, 0)
        XCTAssertEqual(state(12, 30).afternoon, 18000)
        XCTAssertEqual(state(12, 30).next, 1800)
        XCTAssertEqual(state(13).phase, "下午工作中")
        XCTAssertEqual(state(17, 59, 59).afternoon, 1)
        XCTAssertEqual(state(18).phase, "已下班")
        XCTAssertEqual(state(23).afternoon, 0)
    }
    func testNoLunchAndInvalidSchedules() {
        let noLunch = Schedule(start: 540, lunchStart: 720, lunchEnd: 720, end: 1080)
        XCTAssertTrue(noLunch.isValid)
        XCTAssertEqual(state(12, schedule: noLunch).phase, "下午工作中")
        XCTAssertFalse(Schedule(start: 720, lunchStart: 540, lunchEnd: 780, end: 1080).isValid)
        XCTAssertFalse(Schedule(start: 540, lunchStart: 720, lunchEnd: 1100, end: 1080).isValid)
    }
    func testProgress() {
        XCTAssertEqual(state(8).morningProgress, 0)
        XCTAssertEqual(state(8).afternoonProgress, 0)
        XCTAssertEqual(state(10, 30).morningProgress, 0.5)
        XCTAssertEqual(state(12, 30).morningProgress, 1)
        XCTAssertEqual(state(12, 30).afternoonProgress, 0)
        XCTAssertEqual(state(15, 30).afternoonProgress, 0.5)
        XCTAssertEqual(state(18).afternoonProgress, 1)
        XCTAssertEqual(state(23).afternoonProgress, 1)
    }
    func testWorkdays() {
        func date(_ day: Int) -> Date {
            calendar.date(from: DateComponents(year: 2026, month: 10, day: day, hour: 10))!
        }
        var rule = WorkdaySettings()
        // Oct 5 is Monday; verify all seven weekdays and the Sunday mapping.
        for offset in 0..<7 {
            XCTAssertEqual(rule.isWorkingDay(date(5 + offset), isHoliday: false, calendar: calendar), offset < 5)
        }
        rule.weekdays = [1, 7]
        XCTAssertTrue(rule.isWorkingDay(date(10), isHoliday: false, calendar: calendar))
        XCTAssertTrue(rule.isWorkingDay(date(11), isHoliday: false, calendar: calendar))
        XCTAssertFalse(rule.isWorkingDay(date(9), isHoliday: false, calendar: calendar))
        rule.weekdays = [2, 3, 4, 5, 6]
        XCTAssertTrue(rule.isWorkingDay(date(9), isHoliday: true, calendar: calendar))
        rule.usesHolidayCalendar = true
        XCTAssertFalse(rule.isWorkingDay(date(9), isHoliday: true, calendar: calendar))
        XCTAssertTrue(rule.isWorkingDay(date(9), isHoliday: false, calendar: calendar))
        rule.overrideDate = WorkdaySettings.dayKey(date(10), calendar: calendar)
        rule.overrideIsWorking = true
        XCTAssertTrue(rule.isWorkingDay(date(10), isHoliday: true, calendar: calendar))
        XCTAssertFalse(rule.isWorkingDay(date(11), isHoliday: false, calendar: calendar))
        rule.overrideDate = WorkdaySettings.dayKey(date(9), calendar: calendar)
        rule.overrideIsWorking = false
        XCTAssertFalse(rule.isWorkingDay(date(9), isHoliday: false, calendar: calendar))
        rule.overrideIsWorking = nil
        XCTAssertTrue(rule.isWorkingDay(date(9), isHoliday: false, calendar: calendar))
        rule.weekdays = []
        XCTAssertFalse(rule.isWorkingDay(date(9), isHoliday: false, calendar: calendar))
        let rest = Schedule().snapshot(at: date(9), calendar: calendar, isWorkingDay: false)
        XCTAssertEqual(rest.phase, "非工作日")
        XCTAssertEqual(rest.morning, 0)
        XCTAssertEqual(rest.afternoon, 0)
        XCTAssertEqual(rest.next, 0)
        let encoded = try! JSONEncoder().encode(rule)
        let decoded = try! JSONDecoder().decode(WorkdaySettings.self, from: encoded)
        XCTAssertEqual(decoded.weekdays, rule.weekdays)
        XCTAssertEqual(decoded.overrideDate, rule.overrideDate)
        // Existing time settings remain readable without changing their storage schema.
        let old = Data("{\"start\":540,\"lunchStart\":720,\"lunchEnd\":780,\"end\":1080}".utf8)
        XCTAssertEqual(try! JSONDecoder().decode(Schedule.self, from: old), Schedule())
    }
    func testCalendarAdjustments() {
        for title in ["国庆节（补班）", "调休上班", "春节调休工作", "劳动节（工作日）", "上班", "春节 (班)", "Make-up workday"] {
            XCTAssertEqual(CalendarDayRule.classify(title: title), .working)
        }
        for title in ["调休休息", "国庆节", "放假", "不补班", "无需补班", "不上班", "非工作日", "non-working day", "non working day"] {
            XCTAssertEqual(CalendarDayRule.classify(title: title), .resting)
        }
        let start = calendar.date(from: DateComponents(year: 2026, month: 10, day: 10))!
        let end = calendar.date(byAdding: .day, value: 1, to: start)!
        let broadHoliday = CalendarDayEvent(title: "长假", start: start.addingTimeInterval(-86400), end: end.addingTimeInterval(86400), isAllDay: true)
        let makeup = CalendarDayEvent(title: "补班", start: start, end: end, isAllDay: true)
        let meeting = CalendarDayEvent(title: "补班安排会议", start: start, end: end, isAllDay: false)
        let yesterday = CalendarDayEvent(title: "补班", start: start.addingTimeInterval(-86400), end: start, isAllDay: true)
        XCTAssertEqual(CalendarDayRule.resolve(events: [], start: start, end: end), nil)
        XCTAssertEqual(CalendarDayRule.resolve(events: [meeting, yesterday], start: start, end: end), nil)
        XCTAssertEqual(CalendarDayRule.resolve(events: [broadHoliday], start: start, end: end), .resting)
        XCTAssertEqual(CalendarDayRule.resolve(events: [broadHoliday, makeup], start: start, end: end), .working)
        XCTAssertEqual(CalendarDayRule.resolve(events: [makeup, broadHoliday], start: start, end: end), .working)
        var rule = WorkdaySettings()
        rule.usesHolidayCalendar = true
        XCTAssertTrue(rule.isWorkingDay(start, isHoliday: false, calendar: calendar, calendarOverride: .working))
        XCTAssertFalse(rule.isWorkingDay(start, isHoliday: false, calendar: calendar, calendarOverride: .resting))
        rule.usesHolidayCalendar = false
        XCTAssertFalse(rule.isWorkingDay(start, isHoliday: false, calendar: calendar, calendarOverride: .working))
        rule.usesHolidayCalendar = true
        rule.overrideDate = WorkdaySettings.dayKey(start, calendar: calendar)
        rule.overrideIsWorking = false
        XCTAssertFalse(rule.isWorkingDay(start, isHoliday: false, calendar: calendar, calendarOverride: .working))
        rule.overrideIsWorking = true
        XCTAssertTrue(rule.isWorkingDay(start, isHoliday: true, calendar: calendar, calendarOverride: .resting))
    }
    func testObservancesAreNotRestDays() {
        for title in ["霜降", "寒露", "重阳节", "元宵节", "万圣节", "生日", "项目发布", "", "国庆节前夜"] {
            XCTAssertEqual(CalendarDayRule.classify(title: title), nil)
        }
        for title in ["国庆节", "春节", "元旦", "中秋节", "调休休息", "年假休假"] {
            XCTAssertEqual(CalendarDayRule.classify(title: title), .resting)
        }
        for title in ["正常上班", "照常上班", "不放假", "不休息"] {
            XCTAssertEqual(CalendarDayRule.classify(title: title), .working)
        }
        let start = calendar.date(from: DateComponents(year: 2026, month: 10, day: 23))!
        let end = calendar.date(byAdding: .day, value: 1, to: start)!
        let observance = CalendarDayEvent(title: "霜降", start: start, end: end, isAllDay: true)
        let result = CalendarDayRule.resolve(events: [observance], start: start, end: end)
        XCTAssertEqual(result, nil)
        var settings = WorkdaySettings()
        settings.usesHolidayCalendar = true
        XCTAssertTrue(settings.isWorkingDay(start, isHoliday: false, calendar: calendar, calendarOverride: result))
        let weekend = calendar.date(byAdding: .day, value: 1, to: start)!
        XCTAssertFalse(settings.isWorkingDay(weekend, isHoliday: false, calendar: calendar, calendarOverride: nil))
        let leave = CalendarDayEvent(title: "休假", start: start, end: end, isAllDay: true)
        XCTAssertEqual(CalendarDayRule.resolve(events: [observance, leave], start: start, end: end), .resting)
    }
}
