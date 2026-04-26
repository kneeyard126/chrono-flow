import Foundation
import Testing
@testable import ChronoFlowDomain

@Test
func upcomingCheckInsStayInsideWorkWindow() {
    let planner = ReminderPlanner()
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current

    let reference = ISO8601DateFormatter().date(from: "2026-04-06T08:15:00Z")!
    let reminders = planner.upcomingCheckIns(
        from: reference,
        settings: SeedContent.reminderSettings,
        count: 4,
        calendar: calendar
    )

    #expect(reminders.count == 4)
    #expect(calendar.component(.hour, from: reminders[0]) == 9)
    #expect(reminders.allSatisfy { planner.isInWorkingWindow($0, settings: SeedContent.reminderSettings, calendar: calendar) })
}
