import Foundation

public struct CheckInSegmentIntervalAllocator: Sendable {
    public var defaultRecentDuration: TimeInterval
    public var vagueSegmentDuration: TimeInterval

    public init(
        defaultRecentDuration: TimeInterval = 60 * 60,
        vagueSegmentDuration: TimeInterval = 20 * 60
    ) {
        self.defaultRecentDuration = defaultRecentDuration
        self.vagueSegmentDuration = vagueSegmentDuration
    }

    public func intervals(
        for segments: [CheckInSegmentAnalysis],
        within draft: CheckInDraft
    ) -> [DateInterval] {
        guard segments.isEmpty == false else { return [] }

        let windowDuration = max(draft.endedAt.timeIntervalSince(draft.startedAt), Double(segments.count))
        let durations = allocatedDurations(for: segments, windowDuration: windowDuration)
        let totalDuration = min(durations.reduce(0, +), windowDuration)
        var cursor = max(draft.startedAt, draft.endedAt.addingTimeInterval(-totalDuration))

        return zip(segments, durations).map { _, duration in
            let start = cursor
            let end = min(start.addingTimeInterval(duration), draft.endedAt)
            cursor = end
            return DateInterval(start: start, end: max(end, start))
        }
    }

    private func allocatedDurations(
        for segments: [CheckInSegmentAnalysis],
        windowDuration: TimeInterval
    ) -> [TimeInterval] {
        let explicitDurations = segments.map { segment -> TimeInterval? in
            guard let minutes = segment.durationMinutes, minutes > 0 else { return nil }
            return TimeInterval(minutes * 60)
        }

        if explicitDurations.contains(where: { $0 != nil }) {
            return durationsFromExplicitEstimates(
                explicitDurations,
                segments: segments,
                windowDuration: windowDuration
            )
        }

        let recentDuration = min(windowDuration, defaultRecentDuration)
        return proportionalDurations(
            for: segments,
            totalDuration: recentDuration
        )
    }

    private func durationsFromExplicitEstimates(
        _ explicitDurations: [TimeInterval?],
        segments: [CheckInSegmentAnalysis],
        windowDuration: TimeInterval
    ) -> [TimeInterval] {
        let explicitTotal = explicitDurations.compactMap { $0 }.reduce(0, +)
        let missingIndexes = explicitDurations.indices.filter { explicitDurations[$0] == nil }
        let missingBudget = min(
            max(windowDuration - explicitTotal, 0),
            vagueSegmentDuration * Double(missingIndexes.count)
        )
        let fallbackDurations = proportionalDurations(
            for: missingIndexes.map { segments[$0] },
            totalDuration: missingBudget
        )

        var fallbackCursor = 0
        var durations = explicitDurations.map { value -> TimeInterval in
            if let value {
                return value
            }
            defer { fallbackCursor += 1 }
            return fallbackDurations.indices.contains(fallbackCursor) ? fallbackDurations[fallbackCursor] : 0
        }

        let total = durations.reduce(0, +)
        if total > windowDuration, total > 0 {
            let scale = windowDuration / total
            durations = durations.map { $0 * scale }
        }

        return durations
    }

    private func proportionalDurations(
        for segments: [CheckInSegmentAnalysis],
        totalDuration: TimeInterval
    ) -> [TimeInterval] {
        guard segments.isEmpty == false else { return [] }
        guard totalDuration > 0 else { return Array(repeating: 0, count: segments.count) }

        let totalWeight = max(segments.map(\.weight).reduce(0, +), 0.001)
        return segments.map { segment in
            (segment.weight / totalWeight) * totalDuration
        }
    }
}
