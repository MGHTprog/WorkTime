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
}
