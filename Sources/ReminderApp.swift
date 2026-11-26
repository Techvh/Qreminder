import AppKit
import EventKit

@MainActor
final class ReminderApp: NSObject, NSApplicationDelegate, NSWindowDelegate, NSTextFieldDelegate {
    private let parser = DateParser()
    private let titleField = NSTextField()
    private let datePicker = NSDatePicker()
    private let earlyPicker = NSPopUpButton()
    private let repeatPicker = NSPopUpButton()
    private let urgentToggle = NSButton(checkboxWithTitle: "紧急", target: nil, action: nil)
    private let status = NSTextField(wrappingLabelWithString: "")
    private let saveButton = NSButton(title: "创建提醒", target: nil, action: nil)
    private var window: NSWindow?
    private var dateConfirmed = false
    private var dateEdited = false
    private var saving = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.servicesProvider = self
        // A cold Services invocation can supply the selection during launch.
        DispatchQueue.main.async {
            if self.window == nil { self.show() }
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if !hasVisibleWindows { show() }
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool { !saving }

    @objc(createReminder:userData:error:)
    func createReminder(_ pasteboard: NSPasteboard, userData: String?,
                        error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        guard let text = pasteboard.string(forType: .string),
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            error.pointee = "请先选中日期或时间文字。"
            return
        }
        guard !saving else {
            error.pointee = "当前提醒正在保存，请稍后再试。"
            return
        }
        show(text: text)
    }

    private func show(text: String? = nil) {
        if window == nil { makeWindow() }
        guard let window else { return }
        if let text {
            window.makeFirstResponder(nil)
            dateEdited = false
            earlyPicker.selectItem(withTag: 0)
            repeatPicker.selectItem(withTag: ReminderRepeat.never.rawValue)
            urgentToggle.state = .off
            titleField.stringValue = text.split(whereSeparator: \.isNewline).joined(separator: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            updateDate()
        }
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(text == nil ? titleField : datePicker)
        NSApp.activate()
    }

    private func makeWindow() {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 440, height: 320),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = "Qreminder"
        window.delegate = self
        window.isReleasedWhenClosed = false

        let heading = NSTextField(labelWithString: "新建提醒")
        heading.font = .systemFont(ofSize: 22, weight: .semibold)

        titleField.placeholderString = "例如：明天下午 3 点开会"
        titleField.setAccessibilityLabel("提醒标题或时间描述")
        titleField.delegate = self
        titleField.lineBreakMode = .byClipping

        datePicker.datePickerStyle = .textFieldAndStepper
        datePicker.datePickerElements = [.yearMonthDay, .hourMinute]
        datePicker.calendar = parser.calendar
        datePicker.setAccessibilityLabel("提醒时间")
        datePicker.target = self
        datePicker.action = #selector(selectDate)

        earlyPicker.setAccessibilityLabel("提前提醒")
        for (minutes, label) in [(0, "不提前"), (1, "1 分钟"), (5, "5 分钟"), (10, "10 分钟"),
                                 (15, "15 分钟"), (30, "30 分钟"), (60, "1 小时"), (1440, "24 小时")] {
            earlyPicker.addItem(withTitle: label)
            earlyPicker.lastItem?.tag = minutes
        }
        earlyPicker.target = self
        earlyPicker.action = #selector(updateEarlyReminder)

        repeatPicker.setAccessibilityLabel("重复频率")
        for option in ReminderRepeat.allCases {
            repeatPicker.addItem(withTitle: option.label)
            repeatPicker.lastItem?.tag = option.rawValue
        }
        if #available(macOS 26.2, *) {
            urgentToggle.toolTip = "通过 iCloud 同步，到点由「查找」中作为你位置的 iPhone 或 iPad 响铃。"
        } else {
            urgentToggle.isEnabled = false
            urgentToggle.toolTip = "「紧急」需要 macOS 26.2 或更新版本。"
        }

        status.textColor = .secondaryLabelColor
        status.font = .systemFont(ofSize: 12)
        status.maximumNumberOfLines = 2

        let cancel = NSButton(title: "取消", target: self, action: #selector(cancel))
        cancel.bezelStyle = .rounded
        cancel.keyEquivalent = "\u{1b}"
        saveButton.bezelStyle = .rounded
        saveButton.target = self
        saveButton.action = #selector(save)
        saveButton.keyEquivalent = "\r"

        let dateRow = NSStackView(views: [NSTextField(labelWithString: "提醒时间"), datePicker])
        dateRow.spacing = 12
        let earlyRow = NSStackView(views: [NSTextField(labelWithString: "提前提醒"), earlyPicker])
        earlyRow.spacing = 12
        let optionsRow = NSStackView(views: [NSTextField(labelWithString: "重复频率"), repeatPicker, urgentToggle])
        optionsRow.spacing = 12
        optionsRow.setCustomSpacing(22, after: repeatPicker)
        let buttons = NSStackView(views: [cancel, saveButton])
        buttons.spacing = 8
        let content = NSView()
        let form = NSStackView(views: [heading, titleField, dateRow, earlyRow, optionsRow, status, buttons])
        form.orientation = .vertical
        form.alignment = .leading
        form.spacing = 12
        form.setCustomSpacing(18, after: heading)
        form.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(form)
        window.contentView = content

        NSLayoutConstraint.activate([
            form.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 24),
            form.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -24),
            form.topAnchor.constraint(equalTo: content.topAnchor, constant: 22),
            form.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -20),
            titleField.widthAnchor.constraint(equalTo: form.widthAnchor),
            status.widthAnchor.constraint(equalTo: form.widthAnchor),
            buttons.trailingAnchor.constraint(equalTo: form.trailingAnchor)
        ])
        titleField.nextKeyView = datePicker
        datePicker.nextKeyView = earlyPicker
        earlyPicker.nextKeyView = repeatPicker
        repeatPicker.nextKeyView = urgentToggle
        urgentToggle.nextKeyView = saveButton
        updateDate()
        window.center()
        self.window = window
    }

    func controlTextDidChange(_ notification: Notification) {
        if dateEdited {
            updateButton()
        } else {
            updateDate()
        }
    }

    private func updateDate() {
        let now = Date()
        let text = titleField.stringValue
        if let parsed = parser.parse(text, now: now) {
            datePicker.dateValue = parsed
            dateConfirmed = true
            status.stringValue = datePicker.dateValue > now
                ? "已识别时间，可以在上方调整。"
                : "识别出的时间已过，请调整提醒时间。"
        } else {
            let nextHour = parser.calendar.dateInterval(of: .hour, for: now)?.end ?? now.addingTimeInterval(3600)
            datePicker.dateValue = nextHour
            dateConfirmed = false
            status.stringValue = text.isEmpty
                ? "输入时间描述，例如「明天下午 3 点开会」。"
                : "未识别时间。请手动设置，或使用上方显示的时间。"
        }
        updateButton()
        if earlyPicker.selectedTag() > 0 { updateEarlyReminder() }
    }

    @objc private func selectDate() {
        dateEdited = true
        dateConfirmed = true
        updateButton()
        status.stringValue = datePicker.dateValue > .now ? "已设置提醒时间。" : "请选择未来的时间。"
        if earlyPicker.selectedTag() > 0 { updateEarlyReminder() }
    }

    private var schedule: ReminderSchedule {
        ReminderSchedule(dueDate: datePicker.dateValue, minutesEarly: earlyPicker.selectedTag())
    }

    @objc private func updateEarlyReminder() {
        let schedule = self.schedule
        if let message = schedule.validationMessage() {
            status.stringValue = message
        } else if let earlyDate = schedule.earlyDate {
            let instruction = dateConfirmed ? "" : "请确认上方时间。"
            status.stringValue = "\(instruction)提前通知时间 \(earlyDate.formatted(date: .abbreviated, time: .shortened))"
        } else {
            status.stringValue = dateConfirmed ? "将在提醒时间通知。" : "请确认上方时间。"
        }
    }

    private func updateButton() {
        saveButton.title = dateConfirmed ? "创建提醒" : "使用此时间创建"
        saveButton.isEnabled = !saving && !titleField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    @objc private func cancel() {
        window?.performClose(nil)
    }

    @objc private func save() {
        guard !saving, let window, window.makeFirstResponder(nil) else { return }
        let title = titleField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        let schedule = self.schedule
        let repeatOption = ReminderRepeat(rawValue: repeatPicker.selectedTag()) ?? .never
        let recurrence = repeatOption.rule
        let urgent = urgentToggle.state == .on
        if let message = schedule.validationMessage() {
            status.stringValue = message
            return
        }

        saving = true
        updateFormEnabledState()
        status.stringValue = "正在保存到「提醒事项」…"

        Task {
            do {
                let store = EKEventStore()
                guard try await store.requestFullAccessToReminders() else {
                    finishWithError("请在「系统设置 → 隐私与安全性 → 提醒事项」允许 Qreminder 访问。")
                    return
                }
                if let message = schedule.validationMessage() {
                    finishWithError(message)
                    return
                }
                guard let list = store.defaultCalendarForNewReminders() else {
                    finishWithError("请先在「提醒事项」中创建一个可用的列表。")
                    return
                }
                let due = schedule.dueComponents(calendar: parser.calendar)
                if schedule.minutesEarly > 0 || urgent {
                    var nativeError: NSError?
                    guard QreminderSaveNative(list, title, due, schedule.minutesEarly, recurrence, urgent, &nativeError) else {
                        finishWithError(nativeError?.localizedDescription ?? "无法保存所选的提醒设置。")
                        return
                    }
                } else {
                    let reminder = EKReminder(eventStore: store)
                    reminder.title = title
                    reminder.calendar = list
                    reminder.dueDateComponents = due
                    if let recurrence {
                        reminder.addRecurrenceRule(recurrence)
                        reminder.addAlarm(EKAlarm(relativeOffset: 0))
                    } else {
                        reminder.addAlarm(EKAlarm(absoluteDate: schedule.dueDate))
                    }
                    try store.save(reminder, commit: true)
                }

                let confirmation = NSAlert()
                confirmation.messageText = "提醒已创建"
                let dueTime = schedule.dueDate.formatted(date: .long, time: .shortened)
                var details = ["提醒时间 \(dueTime)"]
                if let earlyDate = schedule.earlyDate {
                    details.append("提前通知 \(earlyDate.formatted(date: .long, time: .shortened))")
                }
                if repeatOption != .never { details.append("重复频率 \(repeatOption.label)") }
                if urgent { details.append("已标记为紧急") }
                confirmation.informativeText = details.joined(separator: "\n")
                confirmation.addButton(withTitle: "完成")
                confirmation.beginSheetModal(for: window) { _ in NSApp.terminate(nil) }
            } catch {
                finishWithError("保存失败。\(error.localizedDescription)")
            }
        }
    }

    private func finishWithError(_ message: String) {
        saving = false
        updateFormEnabledState()
        status.stringValue = message
    }

    private func updateFormEnabledState() {
        titleField.isEnabled = !saving
        datePicker.isEnabled = !saving
        earlyPicker.isEnabled = !saving
        repeatPicker.isEnabled = !saving
        if #available(macOS 26.2, *) { urgentToggle.isEnabled = !saving }
        updateButton()
    }
}

@main
@MainActor
struct Qreminder {
    static func main() {
        let app = NSApplication.shared
        let delegate = ReminderApp()
        app.delegate = delegate

        let mainMenu = NSMenu()
        let applicationItem = NSMenuItem()
        let applicationMenu = NSMenu()
        applicationMenu.addItem(withTitle: "退出 Qreminder", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        applicationItem.submenu = applicationMenu
        mainMenu.addItem(applicationItem)

        let editItem = NSMenuItem(title: "编辑", action: nil, keyEquivalent: "")
        let editMenu = NSMenu(title: "编辑")
        editMenu.addItem(withTitle: "撤销", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "剪切", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "复制", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "粘贴", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "全选", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = editMenu
        mainMenu.addItem(editItem)

        let servicesItem = NSMenuItem(title: "服务", action: nil, keyEquivalent: "")
        servicesItem.submenu = NSMenu(title: "服务")
        applicationMenu.insertItem(servicesItem, at: 0)
        app.servicesMenu = servicesItem.submenu
        app.mainMenu = mainMenu
        app.run()
    }
}
