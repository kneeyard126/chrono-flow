import Foundation

public struct CheckInWindowPlanner: Sendable {
    public init() {}

    public func draft(
        referenceDate: Date,
        settings: ReminderSettings,
        events: [FocusEvent],
        calendar: Calendar = .current
    ) -> CheckInDraft {
        let workStart = min(settings.workStart.onDay(referenceDate, calendar: calendar), referenceDate)
        let lastEndedAt = events
            .filter { $0.endedAt <= referenceDate && $0.endedAt >= workStart }
            .map(\.endedAt)
            .max()

        let startedAt = min(lastEndedAt ?? workStart, referenceDate)
        return CheckInDraft(
            startedAt: startedAt,
            endedAt: referenceDate,
            activity: "",
            progress: "",
            transcript: ""
        )
    }
}
