import Foundation

public struct ReminderPlanner: Sendable {
    public init() {}

    public func isInWorkingWindow(
        _ date: Date,
        settings: ReminderSettings,
        calendar: Calendar = .current
    ) -> Bool {
        let weekday = calendar.component(.weekday, from: date)
        guard settings.workingDays.map(\.rawValue).contains(weekday) else {
            return false
        }

        let start = settings.workStart.onDay(date, calendar: calendar)
        let end = settings.workEnd.onDay(date, calendar: calendar)
        return date >= start && date <= end
    }

    public func upcomingCheckIns(
        from referenceDate: Date,
        settings: ReminderSettings,
        count: Int = 12,
        calendar: Calendar = .current
    ) -> [Date] {
        guard count > 0 else { return [] }

        let interval = max(settings.intervalMinutes, 15)
        var results: [Date] = []
        var dayOffset = 0

        while results.count < count && dayOffset < 21 {
            guard let day = calendar.date(byAdding: .day, value: dayOffset, to: referenceDate) else {
                dayOffset += 1
                continue
            }

            let weekday = calendar.component(.weekday, from: day)
            if settings.workingDays.map(\.rawValue).contains(weekday) {
                let dayStart = settings.workStart.onDay(day, calendar: calendar)
                let dayEnd = settings.workEnd.onDay(day, calendar: calendar)
                var current = dayStart

                while current <= dayEnd && results.count < count {
                    if current > referenceDate {
                        results.append(current)
                    }
                    current = calendar.date(byAdding: .minute, value: interval, to: current) ?? dayEnd.addingTimeInterval(1)
                }
            }

            dayOffset += 1
        }

        return results
    }
}
