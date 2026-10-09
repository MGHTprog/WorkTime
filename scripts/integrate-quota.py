from pathlib import Path
import sys

root = Path(sys.argv[1])
destination = root / 'Sources/Quota/TouchBar'
source = Path(__file__).resolve().parent.parent / 'Sources/WorkTime/CompactWorkTimeView.swift'
(destination / 'CompactWorkTimeView.swift').write_text(source.read_text())
controller = destination / 'TouchBarController.swift'
s = controller.read_text()
if 'private let workTimeView' in s:
    raise SystemExit('Quota integration is already present')
s = s.replace('    private var activeApplicationObserver', '''    private let workTimeView = CompactWorkTimeView(frame: NSRect(x: 0, y: 0, width: 156, height: 26))
    private var lastWorkTime = Date.distantPast
    private var bridgeTimer: Timer?
    private var hasWorkTime: Bool { Date().timeIntervalSince(lastWorkTime) < 4 }
    private var activeApplicationObserver''')
s = s.replace('        observeActiveApplication()', '''        workTimeView.isHidden = true
        let center = DistributedNotificationCenter.default()
        center.addObserver(self, selector: #selector(workTimeUpdated(_:)), name: .init("local.worktime.state"), object: nil)
        center.addObserver(self, selector: #selector(workTimeStopped), name: .init("local.worktime.stopped"), object: nil)
        bridgeTimer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.workTimeView.isHidden = !self.hasWorkTime
                self.updatePresentation(for: self.currentActiveApplication())
            }
        }
        RunLoop.main.add(bridgeTimer!, forMode: .common)
        observeActiveApplication()''', 1)
s = s.replace('        item.view = contentView', '''        let group = NSStackView(views: [contentView, workTimeView])
        group.orientation = .horizontal
        group.spacing = 8
        group.alignment = .centerY
        group.detachesHiddenViews = true
        item.view = group''')
s = s.replace('alwaysVisible: alwaysVisible)', 'alwaysVisible: alwaysVisible || hasWorkTime)')
marker = '    private func observeActiveApplication() {'
methods = '''    @objc private func workTimeUpdated(_ notification: Notification) {
        guard let info = notification.userInfo,
              let morning = info["morning"] as? String,
              let afternoon = info["afternoon"] as? String,
              let morningProgress = info["morningProgress"] as? Double,
              let afternoonProgress = info["afternoonProgress"] as? Double,
              morning.count <= 8, afternoon.count <= 8,
              morningProgress.isFinite, afternoonProgress.isFinite else { return }
        lastWorkTime = Date()
        workTimeView.isHidden = false
        workTimeView.update(morning: morning, afternoon: afternoon,
                            morningProgress: morningProgress, afternoonProgress: afternoonProgress)
        DistributedNotificationCenter.default().postNotificationName(
            .init("local.worktime.quotaHost"), object: nil, userInfo: nil, deliverImmediately: true)
        updatePresentation(for: currentActiveApplication())
    }

    @objc private func workTimeStopped() {
        lastWorkTime = .distantPast
        workTimeView.isHidden = true
        updatePresentation(for: currentActiveApplication())
    }

'''
assert marker in s
s = s.replace(marker, methods + marker)
controller.write_text(s)
print('Quota Touch Bar integration applied')
