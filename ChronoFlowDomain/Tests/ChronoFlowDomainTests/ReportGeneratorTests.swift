import Foundation
import Testing
@testable import ChronoFlowDomain

@Test
func weeklyReportContainsHeadlineAndBreakdown() {
    let generator = ReportGenerator()
    let reference = ISO8601DateFormatter().date(from: "2026-04-06T12:00:00Z")!
    let report = generator.generate(
        period: .weekly,
        referenceDate: reference,
        events: SeedContent.sampleEvents(referenceDate: reference)
    )

    #expect(report.headline.isEmpty == false)
    #expect(report.totalMinutes > 0)
    #expect(report.categoryBreakdown.isEmpty == false)
}
