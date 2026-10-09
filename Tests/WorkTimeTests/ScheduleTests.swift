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
        print("全部 25 项倒计时与进度断言通过")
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
}
