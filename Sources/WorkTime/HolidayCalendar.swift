import EventKit

final class HolidayCalendar {
    private let store = EKEventStore()
    private var observer: NSObjectProtocol?
    private var cachedKey = ""
    private var cachedHoliday = false
    private var refreshedAt = Date.distantPast
    var onChange: (() -> Void)?

    init() {
        observer = NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: store, queue: .main) { [weak self] _ in
            self?.invalidate()
            self?.onChange?()
        }
    }
    deinit { if let observer { NotificationCenter.default.removeObserver(observer) } }

    var hasAccess: Bool {
        let status = EKEventStore.authorizationStatus(for: .event)
        if #available(macOS 14.0, *) { return status == .fullAccess }
        return status == .authorized
    }
    var calendars: [EKCalendar] {
        hasAccess ? store.calendars(for: .event).sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending } : []
    }

    func requestAccess(completion: @escaping (Bool) -> Void) {
        let handler: (Bool, Error?) -> Void = { [weak self] granted, _ in
            DispatchQueue.main.async {
                self?.store.reset()
                self?.invalidate()
                completion(granted)
            }
        }
        if #available(macOS 14.0, *) { store.requestFullAccessToEvents(completion: handler) }
        else { store.requestAccess(to: .event, completion: handler) }
    }

    func invalidate() { cachedKey = "" }

    func isHoliday(on date: Date, calendarID: String?) -> Bool {
        guard hasAccess, let calendarID, let selected = store.calendar(withIdentifier: calendarID) else { return false }
        let cal = Calendar.current
        let key = "\(WorkdaySettings.dayKey(date))|\(calendarID)|\(cal.timeZone.identifier)"
        if key == cachedKey, date.timeIntervalSince(refreshedAt) >= 0, date.timeIntervalSince(refreshedAt) < 60 { return cachedHoliday }
        let start = cal.startOfDay(for: date)
        let end = cal.date(byAdding: .day, value: 1, to: start)!
        let predicate = store.predicateForEvents(withStart: start, end: end, calendars: [selected])
        cachedHoliday = store.events(matching: predicate).contains { $0.isAllDay && $0.startDate < end && $0.endDate > start }
        cachedKey = key
        refreshedAt = date
        return cachedHoliday
    }
}
