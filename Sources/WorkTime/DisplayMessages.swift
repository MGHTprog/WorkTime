import Foundation

/// What kind of day today is, used to pick the greeting shown in the window.
enum DayKind {
    case workday
    case makeupWorkday       // 补班：周末或休息日被安排上班
    case saturdayRest
    case sundayRest
    case holidayRest         // 工作日因调休而休息
}

/// User-editable status text. `{weekday}` is replaced with 周一…周日.
struct DisplayMessages: Codable {
    var beforeWork = "准备好开始工作"
    var afterWork = "感谢今天的付出"
    var lunch = "中午了休息一会"
    var saturdayRest = "周六，休息日"
    var sundayRest = "周日，休息日"
    var holidayRest = "{weekday} 调休日"
    var makeupBeforeWork = "补班的一天准备好"
    var makeupAfterWork = "补班调休是真累"

    private static let weekdayNames: [Int: String] = [
        1: "周日", 2: "周一", 3: "周二", 4: "周三", 5: "周四", 6: "周五", 7: "周六"
    ]

    func message(for phase: WorkPhase, dayKind: DayKind, weekday: Int) -> String {
        let text: String
        switch dayKind {
        case .saturdayRest:
            text = saturdayRest
        case .sundayRest:
            text = sundayRest
        case .holidayRest:
            text = holidayRest
        case .workday:
            switch phase {
            case .beforeWork: text = beforeWork
            case .lunch: text = lunch
            case .afterWork: text = afterWork
            case .morningWork: text = "上午工作中"
            case .afternoonWork: text = "下午工作中"
            case .restDay: text = beforeWork
            }
        case .makeupWorkday:
            switch phase {
            case .beforeWork: text = makeupBeforeWork
            case .lunch: text = lunch
            case .afterWork: text = makeupAfterWork
            case .morningWork: text = "上午工作中"
            case .afternoonWork: text = "下午工作中"
            case .restDay: text = makeupBeforeWork
            }
        }
        return text.replacingOccurrences(of: "{weekday}", with: Self.weekdayNames[weekday] ?? "")
    }
}
