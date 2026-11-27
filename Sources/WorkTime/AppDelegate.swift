import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSTextFieldDelegate {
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
    private let workdayKey = "WorkTime.workdays"
    private let messagesKey = "WorkTime.messages"
    private var workdays = WorkdaySettings()
    private var messages = DisplayMessages()
    private var messageFieldPairs: [(keyPath: WritableKeyPath<DisplayMessages, String>, field: NSTextField)] = []
    private let holidays = HolidayCalendar()
    private var weekdayButtons: [NSButton] = []
    private let calendarToggle = NSButton(checkboxWithTitle: "读取 macOS 日历假期／调休", target: nil, action: nil)
    private let calendarPicker = NSPopUpButton()
    private let calendarMessage = NSTextField(wrappingLabelWithString: "")
    private let calendarDayLabel = NSTextField(labelWithString: "")
    private let todayPicker = NSPopUpButton()
    private var visibleOverrideDay = ""

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let saved = try? JSONDecoder().decode(Schedule.self, from: data), saved.isValid {
            schedule = saved
        }
        if let data = UserDefaults.standard.data(forKey: workdayKey), let saved = try? JSONDecoder().decode(WorkdaySettings.self, from: data) {
            workdays = saved
        }
        if let data = UserDefaults.standard.data(forKey: messagesKey), let saved = try? JSONDecoder().decode(DisplayMessages.self, from: data) {
            messages = saved
        }
        setupMenu()
        setupWindow()
        holidays.onChange = { [weak self] in self?.reloadCalendars(); self?.update() }
        reloadCalendars()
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
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 480, height: 700), styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        window.title = "WorkTime · 工作倒计时"
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.translatesAutoresizingMaskIntoConstraints = false
        window.contentView!.addSubview(scroll)
        NSLayoutConstraint.activate([
            scroll.leadingAnchor.constraint(equalTo: window.contentView!.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: window.contentView!.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: window.contentView!.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: window.contentView!.bottomAnchor)
        ])
        let document = FlippedDocumentView()
        document.translatesAutoresizingMaskIntoConstraints = false
        scroll.documentView = document
        document.widthAnchor.constraint(equalTo: scroll.contentView.widthAnchor).isActive = true
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        document.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: document.leadingAnchor, constant: 28),
            stack.trailingAnchor.constraint(equalTo: document.trailingAnchor, constant: -28),
            stack.topAnchor.constraint(equalTo: document.topAnchor, constant: 28),
            stack.bottomAnchor.constraint(equalTo: document.bottomAnchor, constant: -28)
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
        stack.addArrangedSubview(NSTextField(labelWithString: "工作日（非工作日隐藏 Touch Bar 倒计时）"))
        let weekdaysRow = NSStackView()
        weekdaysRow.spacing = 10
        for (index, title) in ["一", "二", "三", "四", "五", "六", "日"].enumerated() {
            let button = NSButton(checkboxWithTitle: title, target: self, action: #selector(saveWorkdays))
            button.tag = index == 6 ? 1 : index + 2
            button.state = workdays.weekdays.contains(button.tag) ? .on : .off
            weekdayButtons.append(button)
            weekdaysRow.addArrangedSubview(button)
        }
        stack.addArrangedSubview(weekdaysRow)
        calendarToggle.target = self
        calendarToggle.action = #selector(toggleCalendar)
        calendarToggle.state = workdays.usesHolidayCalendar ? .on : .off
        stack.addArrangedSubview(calendarToggle)
        calendarPicker.target = self
        calendarPicker.action = #selector(selectCalendar)
        stack.addArrangedSubview(calendarPicker)
        calendarPicker.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        let refresh = NSButton(title: "授权／刷新日历", target: self, action: #selector(authorizeCalendar))
        stack.addArrangedSubview(refresh)
        calendarMessage.font = .systemFont(ofSize: 12)
        calendarMessage.textColor = .secondaryLabelColor
        stack.addArrangedSubview(calendarMessage)
        calendarMessage.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        calendarDayLabel.font = .systemFont(ofSize: 12)
        stack.addArrangedSubview(calendarDayLabel)
        todayPicker.addItems(withTitles: ["今天：按工作日和假期规则", "今天：补班（强制工作）", "今天：休息（强制隐藏）"])
        todayPicker.target = self
        todayPicker.action = #selector(overrideToday)
        stack.addArrangedSubview(todayPicker)
        stack.addArrangedSubview(NSTextField(labelWithString: "提示语（可自定义；{weekday} 会替换为周一…周日）"))
        let messageRows: [(String, WritableKeyPath<DisplayMessages, String>)] = [
            ("上班前", \.beforeWork),
            ("下班后", \.afterWork),
            ("午休", \.lunch),
            ("周六休息", \.saturdayRest),
            ("周日休息", \.sundayRest),
            ("调休休息", \.holidayRest),
            ("补班上班前", \.makeupBeforeWork),
            ("补班下班后", \.makeupAfterWork)
        ]
        for (title, keyPath) in messageRows {
            let row = NSStackView()
            row.spacing = 12
            let label = NSTextField(labelWithString: title)
            label.widthAnchor.constraint(equalToConstant: 84).isActive = true
            let field = NSTextField(string: messages[keyPath: keyPath])
            field.bezelStyle = .roundedBezel
            field.delegate = self
            field.target = self
            field.action = #selector(saveMessages)
            row.addArrangedSubview(label)
            row.addArrangedSubview(field)
            stack.addArrangedSubview(row)
            messageFieldPairs.append((keyPath, field))
        }
        let resetMessages = NSButton(title: "恢复默认提示语", target: self, action: #selector(resetMessages))
        stack.addArrangedSubview(resetMessages)
        let hint = NSTextField(wrappingLabelWithString: "设置自动保存，每天按此时段计算。午休开始与结束相同表示无午休。Touch Bar 常驻显示，支持与已集成的 quota 同时显示。")
        hint.font = .systemFont(ofSize: 12)
        hint.textColor = .secondaryLabelColor
        stack.addArrangedSubview(hint)
        hint.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true

    }

    private func persistWorkdays() {
        UserDefaults.standard.set(try? JSONEncoder().encode(workdays), forKey: workdayKey)
        update()
    }

    @objc private func saveWorkdays() {
        workdays.weekdays = Set(weekdayButtons.filter { $0.state == .on }.map(\.tag))
        persistWorkdays()
    }

    @objc private func toggleCalendar() {
        workdays.usesHolidayCalendar = calendarToggle.state == .on
        persistWorkdays()
        reloadCalendars()
        if workdays.usesHolidayCalendar && !holidays.hasAccess { authorizeCalendar() }
    }

    @objc private func authorizeCalendar() {
        if holidays.hasAccess { holidays.invalidate(); reloadCalendars(); update(); return }
        holidays.requestAccess { [weak self] _ in self?.reloadCalendars(); self?.update() }
    }

    private func reloadCalendars() {
        calendarPicker.removeAllItems()
        calendarPicker.addItem(withTitle: "选择假期日历（仅全天事件）")
        let calendars = holidays.calendars
        for calendar in calendars {
            calendarPicker.addItem(withTitle: "\(calendar.title) · \(calendar.source.title)")
            calendarPicker.lastItem?.representedObject = calendar.calendarIdentifier
            if calendar.calendarIdentifier == workdays.holidayCalendarID { calendarPicker.select(calendarPicker.lastItem) }
        }
        calendarPicker.isEnabled = workdays.usesHolidayCalendar && holidays.hasAccess
        if !workdays.usesHolidayCalendar {
            calendarMessage.stringValue = "未启用日历：只按勾选的工作日计时。"
        } else if !holidays.hasAccess {
            calendarMessage.stringValue = "尚无日历读取权限，暂按星期规则。可授权，或在系统设置 → 隐私与安全性 → 日历中允许 WorkTime。"
        } else if !calendars.contains(where: { $0.calendarIdentifier == workdays.holidayCalendarID }) {
            calendarMessage.stringValue = "请选择专用假期日历；日历缺失时按星期规则。日历 App 的地区节日不一定是法定休息日，也不保证可被 EventKit 读取。"
        } else {
            calendarMessage.stringValue = "明确的全天放假／休息记录或常见节日标题视为休息，补班记录视为工作。节气、纪念日和未识别事件按星期规则；当天手动设置优先。"
        }
    }

    @objc private func selectCalendar() {
        workdays.holidayCalendarID = calendarPicker.selectedItem?.representedObject as? String
        holidays.invalidate()
        reloadCalendars()
        persistWorkdays()
    }

    @objc private func overrideToday() {
        workdays.overrideDate = WorkdaySettings.dayKey(Date())
        workdays.overrideIsWorking = todayPicker.indexOfSelectedItem == 0 ? nil : todayPicker.indexOfSelectedItem == 1
        persistWorkdays()
    }

    private func persistMessages() {
        UserDefaults.standard.set(try? JSONEncoder().encode(messages), forKey: messagesKey)
        update()
    }

    @objc private func saveMessages() {
        for pair in messageFieldPairs {
            let value = pair.field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            messages[keyPath: pair.keyPath] = value.isEmpty ? "" : value
        }
        persistMessages()
    }

    func controlTextDidChange(_ obj: Notification) {
        saveMessages()
    }

    @objc private func resetMessages() {
        messages = DisplayMessages()
        for pair in messageFieldPairs { pair.field.stringValue = messages[keyPath: pair.keyPath] }
        persistMessages()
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
        let now = Date()
        let day = WorkdaySettings.dayKey(now)
        if visibleOverrideDay != day {
            visibleOverrideDay = day
            let value = workdays.overrideDate == day ? workdays.overrideIsWorking : nil
            todayPicker.selectItem(at: value == nil ? 0 : value == true ? 1 : 2)
            reloadCalendars()
        }
        let calendarRule = workdays.usesHolidayCalendar ? holidays.dayRule(on: now, calendarID: workdays.holidayCalendarID) : nil
        calendarDayLabel.stringValue = calendarRule == .working ? "今天日历：补班／工作日" : calendarRule == .resting ? "今天日历：假期／休息日" : "今天日历：无调休记录，按星期规则"
        let working = workdays.isWorkingDay(now, calendarOverride: calendarRule)
        let state = schedule.snapshot(at: now, isWorkingDay: working)
        if working { persistentTouchBar.update(state) } else { persistentTouchBar.hide() }
        let weekday = Calendar.current.component(.weekday, from: now)
        let kind: DayKind
        if !working {
            kind = weekday == 7 ? .saturdayRest : (weekday == 1 ? .sundayRest : .holidayRest)
        } else {
            let forcedWorking = workdays.overrideDate == day && workdays.overrideIsWorking == true
            kind = (calendarRule == .working || forcedWorking || weekday == 1 || weekday == 7) ? .makeupWorkday : .workday
        }
        let greeting = messages.message(for: state.phase, dayKind: kind, weekday: weekday)
        phaseLabel.stringValue = greeting
        morningLabel.stringValue = "上午剩余  \(Snapshot.duration(state.morning))"
        afternoonLabel.stringValue = "下午剩余  \(Snapshot.duration(state.afternoon))"
        morningProgress.progress = state.morningProgress
        afternoonProgress.progress = state.afternoonProgress
        morningProgress.toolTip = "上午已完成 \(Int(state.morningProgress * 100))%"
        afternoonProgress.toolTip = "下午已完成 \(Int(state.afternoonProgress * 100))%"
        statusItem.button?.title = working ? "◷ \(Snapshot.duration(state.next))" : "◷"
        statusItem.button?.toolTip = "\(greeting) · \(morningLabel.stringValue) · \(afternoonLabel.stringValue)"
    }

    @objc private func showWindow() {
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationWillTerminate(_ notification: Notification) { persistentTouchBar.stop() }
}

private final class FlippedDocumentView: NSView {
    override var isFlipped: Bool { true }
}
