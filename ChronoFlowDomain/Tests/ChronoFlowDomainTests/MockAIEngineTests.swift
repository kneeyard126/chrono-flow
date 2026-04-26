import Foundation
import Testing
@testable import ChronoFlowDomain

@Test
func analyzeMapsStudyKeywordsToFocusedLearning() {
    let engine = MockAIEngine()
    let draft = CheckInDraft(
        startedAt: .now.addingTimeInterval(-3600),
        endedAt: .now,
        activity: "刚才主要在写代码和设计 iOS 页面",
        progress: "核心页面完成了 80%",
        transcript: ""
    )

    let result = engine.analyze(draft: draft, categories: SeedContent.categories)

    #expect(result.category.name == "专注学习")
    #expect(result.completionScore > 0.7)
}

@Test
func activityGroupDecodesLegacyWorkAsLearning() throws {
    let data = Data("\"工作\"".utf8)
    let group = try JSONDecoder().decode(ActivityGroup.self, from: data)

    #expect(group == .work)
    #expect(group.rawValue == "学习")
}
