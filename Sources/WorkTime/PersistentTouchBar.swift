import AppKit

/// Quota hosts both widgets while it acknowledges updates; otherwise WorkTime presents its own bar.
final class PersistentTouchBar: NSObject {
    private let view = CompactWorkTimeView(frame: NSRect(x: 0, y: 0, width: 156, height: 26))
    private let bar = NSTouchBar()
    private var lastHost = Date.distantPast
    private var presented = false
    private var suspended = false
    private let center = DistributedNotificationCenter.default()

    override init() {
        super.init()
        let identifier = NSTouchBarItem.Identifier("local.worktime.compact")
        let item = NSCustomTouchBarItem(identifier: identifier)
        item.view = view
        bar.defaultItemIdentifiers = [identifier]
        bar.templateItems = [item]
        center.addObserver(self, selector: #selector(hostAlive), name: .init("local.worktime.quotaHost"), object: nil)
    }

    @objc private func hostAlive() {
        guard !suspended else { return }
        lastHost = Date()
        dismiss()
    }

    func update(_ state: Snapshot) {
        suspended = false
        let morning = Snapshot.duration(state.morning), afternoon = Snapshot.duration(state.afternoon)
        view.update(morning: morning, afternoon: afternoon, morningProgress: state.morningProgress, afternoonProgress: state.afternoonProgress)
        center.postNotificationName(.init("local.worktime.state"), object: nil, userInfo: [
            "morning": morning, "afternoon": afternoon,
            "morningProgress": state.morningProgress, "afternoonProgress": state.afternoonProgress
        ], deliverImmediately: true)
        if Date().timeIntervalSince(lastHost) > 4 {
            let selector = NSSelectorFromString("presentSystemModalTouchBar:systemTrayItemIdentifier:")
            if !presented, NSTouchBar.responds(to: selector) {
                let type: AnyObject = NSTouchBar.self
                _ = type.perform(selector, with: bar, with: "local.worktime.tray" as NSString)
                presented = true
            }
        }
    }

    private func dismiss() {
        let selector = NSSelectorFromString("dismissSystemModalTouchBar:")
        if presented, NSTouchBar.responds(to: selector) {
            let type: AnyObject = NSTouchBar.self
            _ = type.perform(selector, with: bar)
        }
        presented = false
    }

    func stop() {
        hide()
        center.removeObserver(self)
    }

    func hide() {
        dismiss()
        if suspended { return }
        suspended = true
        lastHost = .distantPast
        center.postNotificationName(.init("local.worktime.stopped"), object: nil, userInfo: nil, deliverImmediately: true)
    }
}
