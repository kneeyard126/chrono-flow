import Foundation
import Testing
@testable import ChronoFlowDomain

@Test
func firstCheckInStartsFromWorkStartInsteadOfHourBoundary() {
    let planner = CheckInWindowPlanner()
    let calendar = Calendar(identifier: .gregorian)
    let reference = ISO8601DateFormatter().date(from: "2026-04-06T14:25:00Z")!
    let settings = ReminderSettings(
        voiceAlertsEnabled: true,
        pushNotificationsEnabled: true,
        intervalMinutes: 60,
        soundTheme: "Deep Oak",
        workStart: TimeOfDay(hour: 9, minute: 0),
        workEnd: TimeOfDay(hour: 18, minute: 0),
        workingDays: [.monday, .tuesday, .wednesday, .thursday, .friday]
    )

    let draft = planner.draft(
        referenceDate: reference,
        settings: settings,
        events: [],
        calendar: calendar
    )

    #expect(draft.startedAt == calendar.date(bySettingHour: 9, minute: 0, second: 0, of: reference))
    #expect(draft.endedAt == reference)
}

@Test
func laterCheckInStartsFromPreviousEventEnd() {
    let planner = CheckInWindowPlanner()
    let reference = ISO8601DateFormatter().date(from: "2026-04-06T15:25:00Z")!
    let lastEventEnd = ISO8601DateFormatter().date(from: "2026-04-06T14:10:00Z")!
    let settings = SeedContent.reminderSettings
    let event = FocusEvent(
        startedAt: lastEventEnd.addingTimeInterval(-1800),
        endedAt: lastEventEnd,
        capturedAt: lastEventEnd.addingTimeInterval(60),
        rawActivity: "整理需求",
        rawProgress: "推进了一半",
        transcript: "整理需求推进了一半",
        title: "需求整理",
        summary: "推进需求梳理",
        category: SeedContent.categories[0],
        completionScore: 0.5,
        highlights: ["学习"]
    )

    let draft = planner.draft(
        referenceDate: reference,
        settings: settings,
        events: [event]
    )

    #expect(draft.startedAt == lastEventEnd)
    #expect(draft.endedAt == reference)
}
