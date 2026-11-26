import EventKit

@main
struct ReminderScheduleTests {
    static func main() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let due = now.addingTimeInterval(3600)
        let schedule = ReminderSchedule(dueDate: due, minutesEarly: 15)
        let early = due.addingTimeInterval(-900)
        precondition(schedule.earlyDate == early)
        precondition(schedule.validationMessage(now: now) == nil)
        precondition(schedule.validationMessage(now: early) != nil)
        precondition(schedule.validationMessage(now: due) != nil)

        let calendar = Calendar(identifier: .gregorian)
        precondition(schedule.dueComponents(calendar: calendar).date == due)

        let atDueTime = ReminderSchedule(dueDate: due, minutesEarly: 0)
        precondition(atDueTime.earlyDate == nil)
        precondition(atDueTime.dueComponents(calendar: calendar) == schedule.dueComponents(calendar: calendar))
        precondition(ReminderRepeat.never.rule == nil)
        let frequencies: [EKRecurrenceFrequency] = [.daily, .weekly, .monthly, .yearly]
        for (option, frequency) in zip(ReminderRepeat.allCases.dropFirst(), frequencies) {
            let rule = option.rule
            precondition(rule?.frequency == frequency && rule?.interval == 1 && rule?.recurrenceEnd == nil)
        }
        print("Reminder schedule tests passed")
    }
}
