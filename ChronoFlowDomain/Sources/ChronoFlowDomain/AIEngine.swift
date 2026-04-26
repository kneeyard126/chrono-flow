import Foundation

public struct MockAIEngine: Sendable {
    public init() {}

    public func analyze(
        draft: CheckInDraft,
        categories: [ActivityCategory]
    ) -> AIAnalysis {
        let text = [
            draft.activity,
            draft.progress,
            draft.transcript
        ]
        .joined(separator: " ")
        .trimmingCharacters(in: .whitespacesAndNewlines)

        let category = bestCategory(for: text, in: categories)
        let completion = completionScore(for: text)
        let variance = seededDouble(for: text)
        let adjustedCompletion = min(max(completion + (variance * 0.06) - 0.03, 0.08), 1.0)
        let rewardTier = rewardTier(for: adjustedCompletion, variance: variance)
        let confidence = min(0.55 + (Double(text.count) / 240.0), 0.96)
        let title = makeTitle(from: draft, category: category)
        let highlights = makeHighlights(from: text, category: category, completion: adjustedCompletion)
        let summary = makeSummary(from: draft, category: category, completion: adjustedCompletion)
        let coachNote = makeCoachNote(completion: adjustedCompletion, category: category)

        return AIAnalysis(
            suggestedTitle: title,
            summary: summary,
            category: category,
            completionScore: adjustedCompletion,
            rewardTier: rewardTier,
            confidence: confidence,
            coachNote: coachNote,
            highlights: highlights
        )
    }

    public func rewardOptions(for analysis: AIAnalysis) -> [RewardOption] {
        let seed = seededIndex(for: analysis.suggestedTitle + analysis.summary)

        let sparkPool = [
            RewardOption(title: "3 分钟呼吸重启", subtitle: "RESET", description: "给自己一个短暂脱离屏幕的缓冲。", symbol: "wind", tier: .spark),
            RewardOption(title: "主题卡片解锁", subtitle: "VISUAL FLOW", description: "解锁一张新的界面氛围卡。", symbol: "swatchpalette.fill", tier: .spark),
            RewardOption(title: "今日贴纸", subtitle: "MOMENTUM", description: "收下一枚当天专注贴纸。", symbol: "seal.fill", tier: .spark),
            RewardOption(title: "小步庆祝", subtitle: "MICRO WIN", description: "记录一次微小但真实的推进。", symbol: "sparkles", tier: .spark)
        ]

        let momentumPool = [
            RewardOption(title: "专注白噪音", subtitle: "AUDIO FOCUS", description: "解锁 25 分钟沉浸式音景。", symbol: "waveform", tier: .momentum),
            RewardOption(title: "咖啡补给券", subtitle: "BOOST", description: "去拿一杯喜欢的饮品，作为本小时回报。", symbol: "cup.and.saucer.fill", tier: .momentum),
            RewardOption(title: "连续记录护盾", subtitle: "STREAK", description: "今天允许自己漏掉一次也不断签。", symbol: "shield.lefthalf.filled", tier: .momentum),
            RewardOption(title: "任务皮肤", subtitle: "FLOW SKIN", description: "为高频任务解锁一款高亮样式。", symbol: "rectangle.inset.filled.and.person.filled", tier: .momentum)
        ]

        let rarePool = [
            RewardOption(title: "稀有徽章", subtitle: "LEGACY STATUS", description: "这是一次值得收藏的高质量小时。", symbol: "medal.fill", tier: .rare),
            RewardOption(title: "黄金专注卡", subtitle: "POWER BLOCK", description: "给自己加一张 90 分钟专注学习卡。", symbol: "bolt.heart.fill", tier: .rare),
            RewardOption(title: "夜间声景", subtitle: "PREMIUM AUDIO", description: "解锁更稀有的收尾氛围音景。", symbol: "moon.stars.fill", tier: .rare),
            RewardOption(title: "隐藏主题", subtitle: "EDITORIAL MODE", description: "获得一套更有仪式感的 UI 主题。", symbol: "paintpalette.fill", tier: .rare)
        ]

        switch analysis.rewardTier {
        case .spark:
            return rotatedSelection(from: sparkPool, seed: seed, count: 3)
        case .momentum:
            return rotatedSelection(from: momentumPool + sparkPool, seed: seed, count: 3)
        case .rare:
            return rotatedSelection(from: rarePool + momentumPool, seed: seed, count: 3)
        }
    }

    private func bestCategory(for text: String, in categories: [ActivityCategory]) -> ActivityCategory {
        let normalized = text.lowercased()
        let scored = categories.map { category in
            let score = category.keywords.reduce(into: 0) { partialResult, keyword in
                if normalized.contains(keyword.lowercased()) {
                    partialResult += 1
                }
            }
            return (category, score)
        }

        if let match = scored.max(by: { $0.1 < $1.1 }), match.1 > 0 {
            return match.0
        }

        return categories.first(where: { $0.group == .work }) ?? categories[0]
    }

    private func completionScore(for text: String) -> Double {
        let lowercased = text.lowercased()

        if let percentage = extractPercentage(from: lowercased) {
            return percentage
        }

        let strongSignals = ["完成", "done", "finished", "shipped", "交付", "提交", "收尾", "closed"]
        let mediumSignals = ["推进", "draft", "review", "整理", "研究", "对齐", "同步", "planning", "设计"]
        let weakSignals = ["卡住", "blocked", "没动", "procrast", "中断", "开会太多", "没做完", "未完成"]

        var score = 0.45

        if strongSignals.contains(where: lowercased.contains) {
            score += 0.35
        }

        if mediumSignals.contains(where: lowercased.contains) {
            score += 0.18
        }

        if weakSignals.contains(where: lowercased.contains) {
            score -= 0.28
        }

        if lowercased.contains("deep work") || lowercased.contains("深度") {
            score += 0.08
        }

        if lowercased.contains("休息") || lowercased.contains("walk") {
            score = max(score, 0.55)
        }

        return min(max(score, 0.08), 1.0)
    }

    private func extractPercentage(from text: String) -> Double? {
        let pattern = #"(\d{1,3})\s*%"#
        guard
            let regex = try? NSRegularExpression(pattern: pattern),
            let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
            let range = Range(match.range(at: 1), in: text),
            let value = Double(text[range])
        else {
            return nil
        }

        return min(max(value / 100.0, 0.0), 1.0)
    }

    private func rewardTier(for completion: Double, variance: Double) -> RewardTier {
        let finalScore = completion + (variance * 0.04)
        switch finalScore {
        case ..<0.42:
            return .spark
        case ..<0.78:
            return .momentum
        default:
            return .rare
        }
    }

    private func makeTitle(from draft: CheckInDraft, category: ActivityCategory) -> String {
        let source = draft.activity.isEmpty ? draft.transcript : draft.activity
        let cleaned = source
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        if cleaned.isEmpty {
            return category.name
        }

        let words = cleaned.split(separator: " ").prefix(5)
        let compact = words.joined(separator: " ")
        if compact.count >= 6 {
            return compact
        }

        return cleaned.count > 22 ? String(cleaned.prefix(22)) : cleaned
    }

    private func makeSummary(from draft: CheckInDraft, category: ActivityCategory, completion: Double) -> String {
        let activity = draft.activity.isEmpty ? "本小时以\(category.name)为主" : draft.activity
        let progress = draft.progress.isEmpty ? "有了清晰推进" : draft.progress
        let percent = Int(completion * 100)
        return "\(activity)。\(progress)。AI 估计这一小时完成度约 \(percent)% 。"
    }

    private func makeCoachNote(completion: Double, category: ActivityCategory) -> String {
        switch completion {
        case ..<0.35:
            return "这一小时更像是铺路阶段。下个整点可以把目标压缩成一个更可完成的输出。"
        case ..<0.72:
            return "节奏稳定，已经形成连续推进。下一个小时适合继续留在\(category.name)上下文里。"
        default:
            return "这是一个高质量记录，建议把最难的任务继续安排在当前能量窗口。"
        }
    }

    private func makeHighlights(from text: String, category: ActivityCategory, completion: Double) -> [String] {
        var highlights = [String]()
        highlights.append(category.group.rawValue)

        if completion > 0.8 {
            highlights.append("高完成度")
        } else if completion > 0.45 {
            highlights.append("稳定推进")
        } else {
            highlights.append("探索/铺垫")
        }

        let keywordMatches = category.keywords.filter { text.lowercased().contains($0.lowercased()) }
        highlights.append(contentsOf: keywordMatches.prefix(2))

        return Array(NSOrderedSet(array: highlights)) as? [String] ?? highlights
    }

    private func rotatedSelection(
        from options: [RewardOption],
        seed: Int,
        count: Int
    ) -> [RewardOption] {
        guard !options.isEmpty else { return [] }

        var selected: [RewardOption] = []
        for offset in 0..<options.count where selected.count < count {
            let index = (seed + offset) % options.count
            let candidate = options[index]
            if selected.contains(candidate) == false {
                selected.append(candidate)
            }
        }
        return selected
    }

    private func seededDouble(for text: String) -> Double {
        Double(seededIndex(for: text) % 1000) / 1000.0
    }

    private func seededIndex(for text: String) -> Int {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash &*= 0x100000001b3
        }
        return Int(hash % 10_000)
    }
}
