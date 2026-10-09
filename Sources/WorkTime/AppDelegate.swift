import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var window: NSWindow!
    private var statusItem: NSStatusItem!
    private var timer: Timer?
    private var schedule = Schedule()
    private let persistentTouchBar = PersistentTouchBar()
    private var pickers: [NSDatePicker] = []
    private let phaseLabel = NSTextField(labelWithString: "")
    private let morningLabel = NSTextField(labelWithString: "")
    private let afternoonLabel = NSTextField(labelWithString: "")
    private let errorLabel = NSTextField(labelWithString: "")
    private let morningProgress = ProgressBar(color: .systemBlue, label: "上午已完成")
    private let afternoonProgress = ProgressBar(color: .systemTeal, label: "下午已完成")
    private let storageKey = "WorkTime.schedule"

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let saved = try? JSONDecoder().decode(Schedule.self, from: data), saved.isValid {
            schedule = saved
        }
        setupMenu()
        setupWindow()
        update()
        timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.update() }
        RunLoop.main.add(timer!, forMode: .common)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(update), name: NSWorkspace.didWakeNotification, object: nil)
        showWindow()
    }

    private func setupMenu() {
        let main = NSMenu()
        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "设置…", action: #selector(showWindow), keyEquivalent: ",").target = self
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "退出 WorkTime", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        main.addItem(appItem)
        NSApp.mainMenu = main
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let menu = NSMenu()
        menu.addItem(withTitle: "打开倒计时与设置…", action: #selector(showWindow), keyEquivalent: "").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "退出", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
        statusItem.menu = menu
    }

    private func setupWindow() {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 480, height: 490), styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        window.title = "WorkTime · 工作倒计时"
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        window.contentView!.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: window.contentView!.leadingAnchor, constant: 28),
            stack.trailingAnchor.constraint(equalTo: window.contentView!.trailingAnchor, constant: -28),
            stack.topAnchor.constraint(equalTo: window.contentView!.topAnchor, constant: 28)
        ])
        phaseLabel.font = .systemFont(ofSize: 22, weight: .semibold)
        stack.addArrangedSubview(phaseLabel)
        for (label, progress) in zip([morningLabel, afternoonLabel], [morningProgress, afternoonProgress]) {
            label.font = .monospacedDigitSystemFont(ofSize: 24, weight: .medium)
            stack.addArrangedSubview(label)
            stack.addArrangedSubview(progress)
            progress.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }
        let divider = NSBox(); divider.boxType = .separator
        stack.addArrangedSubview(divider)
        divider.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        for (index, title) in ["上班时间", "午休开始", "午休结束", "下班时间"].enumerated() {
            let row = NSStackView()
            row.spacing = 24
            let label = NSTextField(labelWithString: title)
            label.widthAnchor.constraint(equalToConstant: 100).isActive = true
            let picker = NSDatePicker()
            picker.datePickerStyle = .textFieldAndStepper
            picker.datePickerElements = [.hourMinute]
            picker.locale = Locale(identifier: "en_GB")
            picker.dateValue = date(for: [schedule.start, schedule.lunchStart, schedule.lunchEnd, schedule.end][index])
            picker.target = self
            picker.action = #selector(saveSettings)
            pickers.append(picker)
            row.addArrangedSubview(label); row.addArrangedSubview(picker)
            stack.addArrangedSubview(row)
        }
        errorLabel.textColor = .systemRed
        errorLabel.font = .systemFont(ofSize: 12)
        stack.addArrangedSubview(errorLabel)
        let hint = NSTextField(wrappingLabelWithString: "设置自动保存，每天按此时段计算。午休开始与结束相同表示无午休。Touch Bar 常驻显示，支持与已集成的 quota 同时显示。")
        hint.font = .systemFont(ofSize: 12)
        hint.textColor = .secondaryLabelColor
        stack.addArrangedSubview(hint)
        hint.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true

    }

    private func date(for minute: Int) -> Date {
        Calendar.current.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: Date())!
    }

    @objc private func saveSettings() {
        let minutes = pickers.map { picker -> Int in
            let parts = Calendar.current.dateComponents([.hour, .minute], from: picker.dateValue)
            return parts.hour! * 60 + parts.minute!
        }
        let candidate = Schedule(start: minutes[0], lunchStart: minutes[1], lunchEnd: minutes[2], end: minutes[3])
        guard candidate.isValid else {
            errorLabel.stringValue = "需满足：上班 < 午休开始 ≤ 午休结束 < 下班（同一天）"
            return
        }
        schedule = candidate
        UserDefaults.standard.set(try? JSONEncoder().encode(schedule), forKey: storageKey)
        errorLabel.stringValue = ""
        update()
    }

    @objc private func update() {
        let state = schedule.snapshot(at: Date())
        persistentTouchBar.update(state)
        phaseLabel.stringValue = state.phase
        morningLabel.stringValue = "上午剩余  \(Snapshot.duration(state.morning))"
        afternoonLabel.stringValue = "下午剩余  \(Snapshot.duration(state.afternoon))"
        morningProgress.progress = state.morningProgress
        afternoonProgress.progress = state.afternoonProgress
        morningProgress.toolTip = "上午已完成 \(Int(state.morningProgress * 100))%"
        afternoonProgress.toolTip = "下午已完成 \(Int(state.afternoonProgress * 100))%"
        statusItem.button?.title = "◷ \(Snapshot.duration(state.next))"
        statusItem.button?.toolTip = "\(state.phase) · \(morningLabel.stringValue) · \(afternoonLabel.stringValue)"
    }

    @objc private func showWindow() {
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationWillTerminate(_ notification: Notification) { persistentTouchBar.stop() }
}
