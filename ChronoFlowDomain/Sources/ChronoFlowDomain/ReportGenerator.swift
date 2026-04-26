import Foundation

public struct ReportGenerator: Sendable {
    public init() {}

    public func generate(
        period: ReportPeriod,
        referenceDate: Date = .now,
        events: [FocusEvent],
        calendar: Calendar = .current
    ) -> GeneratedReport {
        let range = dateRange(for: period, referenceDate: referenceDate, calendar: calendar)
        let filtered = events
            .filter { $0.startedAt >= range.start && $0.startedAt < range.end }
            .sorted { $0.startedAt > $1.startedAt }

        let totalMinutes = filtered.reduce(0) { $0 + $1.durationMinutes }
        let completionAverage = filtered.isEmpty ? 0 : filtered.map(\.completionScore).reduce(0, +) / Double(filtered.count)
        let categoryBreakdown = makeCategoryBreakdown(from: filtered)
        let hourlyActivity = makeHourlyActivity(from: filtered, calendar: calendar)
        let focusScore = makeFocusScore(entryCount: filtered.count, completionAverage: completionAverage)
        let captureConsistency = makeConsistencyScore(entryCount: filtered.count, period: period)
        let peakHourLabel = makePeakHourLabel(from: hourlyActivity)
        let headline = makeHeadline(period: period, breakdown: categoryBreakdown, totalMinutes: totalMinutes)
        let coachSummary = makeCoachSummary(
            period: period,
            totalMinutes: totalMinutes,
            completionAverage: completionAverage,
            peakHourLabel: peakHourLabel
        )
        let insights = makeInsights(
            period: period,
            breakdown: categoryBreakdown,
            hourlyActivity: hourlyActivity,
            completionAverage: completionAverage,
            consistency: captureConsistency
        )

        return GeneratedReport(
            period: period,
            rangeStart: range.start,
            rangeEnd: range.end,
            headline: headline,
            coachSummary: coachSummary,
            totalMinutes: totalMinutes,
            completionAverage: completionAverage,
            focusScore: focusScore,
            captureConsistency: captureConsistency,
            peakHourLabel: peakHourLabel,
            entries: filtered,
            categoryBreakdown: categoryBreakdown,
            hourlyActivity: hourlyActivity,
            insights: insights
        )
    }

    private func makeCategoryBreakdown(from events: [FocusEvent]) -> [CategoryBreakdown] {
        let grouped = Dictionary(grouping: events, by: \.category.id)
        let breakdown = grouped.compactMap { _, items -> CategoryBreakdown? in
            guard let first = items.first else { return nil }
            let total = items.reduce(0) { $0 + $1.durationMinutes }
            let average = items.map(\.completionScore).reduce(0, +) / Double(items.count)
            return CategoryBreakdown(category: first.category, totalMinutes: total, averageCompletion: average)
        }
        return breakdown.sorted { $0.totalMinutes > $1.totalMinutes }
    }

    private func makeHourlyActivity(from events: [FocusEvent], calendar: Calendar) -> [HourlyActivity] {
        let grouped = Dictionary(grouping: events) { calendar.component(.hour, from: $0.startedAt) }
        return grouped.map { hour, items in
            HourlyActivity(
                hour: hour,
                totalMinutes: items.reduce(0) { $0 + $1.durationMinutes },
                averageCompletion: items.map(\.completionScore).reduce(0, +) / Double(items.count)
            )
        }
        .sorted { $0.hour < $1.hour }
    }

    private func makeFocusScore(entryCount: Int, completionAverage: Double) -> Int {
        let densityScore = min(Double(entryCount) * 8, 28)
        let completionScore = completionAverage * 72
        return Int(min(densityScore + completionScore, 100).rounded())
    }

    private func makeConsistencyScore(entryCount: Int, period: ReportPeriod) -> Int {
        let target: Double
        switch period {
        case .daily: target = 8
        case .weekly: target = 30
        case .monthly: target = 120
        }
        return Int(min((Double(entryCount) / target) * 100, 100).rounded())
    }

    private func makePeakHourLabel(from activity: [HourlyActivity]) -> String {
        guard let peak = activity.max(by: { $0.totalMinutes < $1.totalMinutes }) else {
            return "暂无高峰"
        }
        return String(format: "%02d:00 - %02d:00", peak.hour, min(peak.hour + 1, 24))
    }

    private func makeHeadline(
        period: ReportPeriod,
        breakdown: [CategoryBreakdown],
        totalMinutes: Int
    ) -> String {
        let topName = breakdown.first?.category.name ?? "记录"
        switch period {
        case .daily:
            return "今天你的时间主轴落在 \(topName)，总计 \(formattedHours(totalMinutes))。"
        case .weekly:
            return "这周你把最多时间给了 \(topName)，节奏已经开始成形。"
        case .monthly:
            return "这个月最稳定的投入方向是 \(topName)，说明长期重心已经很清晰。"
        }
    }

    private func makeCoachSummary(
        period: ReportPeriod,
        totalMinutes: Int,
        completionAverage: Double,
        peakHourLabel: String
    ) -> String {
        let completion = Int((completionAverage * 100).rounded())
        switch period {
        case .daily:
            return "AI 认为今天完成质量约 \(completion)%，你的最佳输出窗口集中在 \(peakHourLabel)。"
        case .weekly:
            return "这一周累计 \(formattedHours(totalMinutes))，平均完成质量 \(completion)%；建议把难题继续压到 \(peakHourLabel)。"
        case .monthly:
            return "这个月你持续留下了可复盘的小时级记录。平均完成质量 \(completion)% ，高峰时段仍然是 \(peakHourLabel)。"
        }
    }

    private func makeInsights(
        period: ReportPeriod,
        breakdown: [CategoryBreakdown],
        hourlyActivity: [HourlyActivity],
        completionAverage: Double,
        consistency: Int
    ) -> [ProductivityInsight] {
        let topCategory = breakdown.first?.category.name ?? "暂无"
        let peakLabel = makePeakHourLabel(from: hourlyActivity)
        let completion = Int((completionAverage * 100).rounded())
        let cadenceTitle = period == .daily ? "记录密度" : "持续记录"

        return [
            ProductivityInsight(
                title: "最重要的投入",
                body: "当前周期你把最多的时间投向了 \(topCategory)，这已经足够说明当下真正的优先级。"
            ),
            ProductivityInsight(
                title: "能量峰值",
                body: "你的高产窗口落在 \(peakLabel)。把最难、最需要完整上下文的任务留到这里更合适。"
            ),
            ProductivityInsight(
                title: cadenceTitle,
                body: "本周期记录完整度约 \(consistency)% ，平均完成质量 \(completion)% 。保持主动回报，会让 AI 判断越来越准确。"
            )
        ]
    }

    private func dateRange(
        for period: ReportPeriod,
        referenceDate: Date,
        calendar: Calendar
    ) -> (start: Date, end: Date) {
        switch period {
        case .daily:
            let start = calendar.startOfDay(for: referenceDate)
            let end = calendar.date(byAdding: .day, value: 1, to: start) ?? referenceDate
            return (start, end)
        case .weekly:
            let interval = calendar.dateInterval(of: .weekOfYear, for: referenceDate)
            return (interval?.start ?? referenceDate, interval?.end ?? referenceDate)
        case .monthly:
            let interval = calendar.dateInterval(of: .month, for: referenceDate)
            return (interval?.start ?? referenceDate, interval?.end ?? referenceDate)
        }
    }

    private func formattedHours(_ minutes: Int) -> String {
        let hours = Double(minutes) / 60.0
        return String(format: "%.1f 小时", hours)
    }
}
