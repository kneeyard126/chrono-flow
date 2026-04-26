import Foundation
import Testing
@testable import ChronoFlowDomain

@Test
func explicitDurationsAreAnchoredToCurrentReportEnd() {
    let allocator = CheckInSegmentIntervalAllocator()
    let end = ISO8601DateFormatter().date(from: "2026-04-06T18:00:00Z")!
    let draft = CheckInDraft(
        startedAt: end.addingTimeInterval(-3 * 60 * 60),
        endedAt: end,
        activity: "",
        progress: "",
        transcript: "写了一个小时作业，休息了会儿，又写了半小时作业"
    )
    let segments = [
        segment(activity: "写作业", durationMinutes: 60, weight: 0.55),
        segment(activity: "休息", durationMinutes: 15, weight: 0.15),
        segment(activity: "写作业", durationMinutes: 30, weight: 0.30)
    ]

    let intervals = allocator.intervals(for: segments, within: draft)

    #expect(intervals.count == 3)
    #expect(intervals.first?.start == end.addingTimeInterval(-105 * 60))
    #expect(intervals.last?.end == end)
}

@Test
func missingDurationsUseRecentWindowInsteadOfFillingLongGap() {
    let allocator = CheckInSegmentIntervalAllocator()
    let end = ISO8601DateFormatter().date(from: "2026-04-06T18:00:00Z")!
    let draft = CheckInDraft(
        startedAt: end.addingTimeInterval(-3 * 60 * 60),
        endedAt: end,
        activity: "",
        progress: "",
        transcript: "刚才主要在写作业"
    )

    let intervals = allocator.intervals(
        for: [segment(activity: "写作业", durationMinutes: nil)],
        within: draft
    )

    #expect(intervals.count == 1)
    #expect(intervals[0].start == end.addingTimeInterval(-60 * 60))
    #expect(intervals[0].end == end)
}

private func segment(
    activity: String,
    durationMinutes: Int?,
    weight: Double = 1
) -> CheckInSegmentAnalysis {
    CheckInSegmentAnalysis(
        suggestedTitle: activity,
        summary: activity,
        category: SeedContent.categories[0],
        completionScore: 0.5,
        confidence: 0.8,
        highlights: ["学习"],
        activity: activity,
        progress: "",
        weight: weight,
        durationMinutes: durationMinutes
    )
}
