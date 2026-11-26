import EventKit

enum ReminderRepeat: Int, CaseIterable {
    case never, daily, weekly, monthly, yearly

    var label: String {
        switch self {
        case .never: "永不"
        case .daily: "每天"
        case .weekly: "每周"
        case .monthly: "每月"
        case .yearly: "每年"
        }
    }

    var rule: EKRecurrenceRule? {
        let frequency: EKRecurrenceFrequency
        switch self {
        case .never: return nil
        case .daily: frequency = .daily
        case .weekly: frequency = .weekly
        case .monthly: frequency = .monthly
        case .yearly: frequency = .yearly
        }
        return EKRecurrenceRule(recurrenceWith: frequency, interval: 1, end: nil)
    }
}

struct ReminderSchedule {
    let dueDate: Date
    let minutesEarly: Int

    var earlyDate: Date? {
        guard minutesEarly > 0 else { return nil }
        return dueDate.addingTimeInterval(-TimeInterval(minutesEarly) * 60)
    }

    func validationMessage(now: Date = .now) -> String? {
        guard dueDate > now else { return "提醒时间已过，请选择未来的时间。" }
        if let earlyDate, earlyDate <= now {
            return "提前通知的时间已过，请缩短提前量或调整提醒时间。"
        }
        return nil
    }

    func dueComponents(calendar: Calendar) -> DateComponents {
        calendar.dateComponents(
            [.calendar, .timeZone, .year, .month, .day, .hour, .minute, .second], from: dueDate
        )
    }
}
