import Foundation

struct Schedule: Codable, Equatable {
    var start = 9 * 60
    var lunchStart = 12 * 60
    var lunchEnd = 13 * 60
    var end = 18 * 60

    var isValid: Bool {
        start >= 0 && end < 1440 && start < lunchStart && lunchStart <= lunchEnd && lunchEnd < end
    }

    func snapshot(at date: Date, calendar: Calendar = .current, isWorkingDay: Bool = true) -> Snapshot {
        guard isWorkingDay else {
            return Snapshot(morning: 0, afternoon: 0, phase: "非工作日", next: 0, morningProgress: 0, afternoonProgress: 0)
        }
        let midnight = calendar.startOfDay(for: date)
        func boundary(_ minute: Int) -> Date {
            calendar.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: midnight)!
        }
        let begin = boundary(start), lunch = boundary(lunchStart)
        let resume = boundary(lunchEnd), finish = boundary(end)
        func remaining(_ from: Date, _ to: Date) -> Int {
            max(0, Int(ceil(to.timeIntervalSince(max(date, from)))))
        }
        func progress(_ from: Date, _ to: Date) -> Double {
            min(1, max(0, date.timeIntervalSince(from) / to.timeIntervalSince(from)))
        }
        let phase: String
        let next: Int
        if date < begin { phase = "未上班"; next = Int(ceil(begin.timeIntervalSince(date))) }
        else if date < lunch { phase = "上午工作中"; next = remaining(begin, lunch) }
        else if date < resume { phase = "午休中"; next = remaining(lunch, resume) }
        else if date < finish { phase = "下午工作中"; next = remaining(resume, finish) }
        else { phase = "已下班"; next = 0 }
        return Snapshot(morning: remaining(begin, lunch), afternoon: remaining(resume, finish), phase: phase, next: next,
                        morningProgress: progress(begin, lunch), afternoonProgress: progress(resume, finish))
    }
}

struct Snapshot {
    let morning: Int
    let afternoon: Int
    let phase: String
    let next: Int
    let morningProgress: Double
    let afternoonProgress: Double

    static func duration(_ seconds: Int) -> String {
        String(format: "%02d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60)
    }
}
