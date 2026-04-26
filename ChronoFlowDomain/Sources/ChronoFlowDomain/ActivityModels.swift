import Foundation

public enum ActivityPalette: String, Codable, CaseIterable, Identifiable, Sendable {
    case primary
    case secondary
    case tertiary
    case neutral

    public var id: String { rawValue }
}

public enum ActivityGroup: String, Codable, CaseIterable, Identifiable, Sendable {
    case work = "学习"
    case health = "健康"
    case personal = "个人"
    case entertainment = "娱乐"
    case admin = "杂务"

    public var id: String { rawValue }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let rawValue = try container.decode(String.self)

        switch rawValue {
        case "学习", "工作":
            self = .work
        case "健康":
            self = .health
        case "个人":
            self = .personal
        case "娱乐":
            self = .entertainment
        case "杂务":
            self = .admin
        default:
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Unknown activity group: \(rawValue)"
            )
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }

    public var symbol: String {
        switch self {
        case .work: "book.closed.fill"
        case .health: "leaf.fill"
        case .personal: "sparkles"
        case .entertainment: "gamecontroller.fill"
        case .admin: "tray.full.fill"
        }
    }
}

public enum WorkingDay: Int, Codable, CaseIterable, Identifiable, Sendable {
    case sunday = 1
    case monday = 2
    case tuesday = 3
    case wednesday = 4
    case thursday = 5
    case friday = 6
    case saturday = 7

    public var id: Int { rawValue }

    public var shortLabel: String {
        switch self {
        case .sunday: "日"
        case .monday: "一"
        case .tuesday: "二"
        case .wednesday: "三"
        case .thursday: "四"
        case .friday: "五"
        case .saturday: "六"
        }
    }
}

public enum RewardTier: String, Codable, CaseIterable, Identifiable, Sendable {
    case spark
    case momentum
    case rare

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .spark: "微奖励"
        case .momentum: "进阶奖励"
        case .rare: "高光奖励"
        }
    }
}

public enum ReportPeriod: String, Codable, CaseIterable, Identifiable, Sendable {
    case daily
    case weekly
    case monthly

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .daily: "日报"
        case .weekly: "周报"
        case .monthly: "月报"
        }
    }
}

public struct TimeOfDay: Codable, Hashable, Sendable {
    public var hour: Int
    public var minute: Int

    public init(hour: Int, minute: Int) {
        self.hour = hour
        self.minute = minute
    }

    public init(date: Date, calendar: Calendar = .current) {
        self.hour = calendar.component(.hour, from: date)
        self.minute = calendar.component(.minute, from: date)
    }

    public func onDay(_ date: Date, calendar: Calendar = .current) -> Date {
        calendar.date(
            bySettingHour: hour,
            minute: minute,
            second: 0,
            of: date
        ) ?? date
    }

    public var formatted: String {
        String(format: "%02d:%02d", hour, minute)
    }
}

public struct ActivityCategory: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var group: ActivityGroup
    public var symbol: String
    public var palette: ActivityPalette
    public var keywords: [String]

    public init(
        id: UUID = UUID(),
        name: String,
        group: ActivityGroup,
        symbol: String,
        palette: ActivityPalette,
        keywords: [String]
    ) {
        self.id = id
        self.name = name
        self.group = group
        self.symbol = symbol
        self.palette = palette
        self.keywords = keywords
    }
}

public struct ReminderSettings: Codable, Hashable, Sendable {
    public var voiceAlertsEnabled: Bool
    public var pushNotificationsEnabled: Bool
    public var intervalMinutes: Int
    public var soundTheme: String
    public var workStart: TimeOfDay
    public var workEnd: TimeOfDay
    public var workingDays: [WorkingDay]

    public init(
        voiceAlertsEnabled: Bool,
        pushNotificationsEnabled: Bool,
        intervalMinutes: Int,
        soundTheme: String,
        workStart: TimeOfDay,
        workEnd: TimeOfDay,
        workingDays: [WorkingDay]
    ) {
        self.voiceAlertsEnabled = voiceAlertsEnabled
        self.pushNotificationsEnabled = pushNotificationsEnabled
        self.intervalMinutes = intervalMinutes
        self.soundTheme = soundTheme
        self.workStart = workStart
        self.workEnd = workEnd
        self.workingDays = workingDays
    }
}

public struct CheckInDraft: Codable, Hashable, Sendable {
    public var startedAt: Date
    public var endedAt: Date
    public var activity: String
    public var progress: String
    public var transcript: String

    public init(
        startedAt: Date,
        endedAt: Date,
        activity: String,
        progress: String,
        transcript: String
    ) {
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.activity = activity
        self.progress = progress
        self.transcript = transcript
    }

    public static func blank(referenceDate: Date, calendar: Calendar = .current) -> CheckInDraft {
        let hourStart = calendar.dateInterval(of: .hour, for: referenceDate)?.start ?? referenceDate
        return CheckInDraft(
            startedAt: hourStart,
            endedAt: referenceDate,
            activity: "",
            progress: "",
            transcript: ""
        )
    }
}

public struct AIAnalysis: Codable, Hashable, Sendable {
    public var suggestedTitle: String
    public var summary: String
    public var category: ActivityCategory
    public var completionScore: Double
    public var rewardTier: RewardTier
    public var confidence: Double
    public var coachNote: String
    public var highlights: [String]

    public init(
        suggestedTitle: String,
        summary: String,
        category: ActivityCategory,
        completionScore: Double,
        rewardTier: RewardTier,
        confidence: Double,
        coachNote: String,
        highlights: [String]
    ) {
        self.suggestedTitle = suggestedTitle
        self.summary = summary
        self.category = category
        self.completionScore = completionScore
        self.rewardTier = rewardTier
        self.confidence = confidence
        self.coachNote = coachNote
        self.highlights = highlights
    }
}

public struct CheckInSegmentAnalysis: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var suggestedTitle: String
    public var summary: String
    public var category: ActivityCategory
    public var completionScore: Double
    public var confidence: Double
    public var highlights: [String]
    public var activity: String
    public var progress: String
    public var weight: Double
    public var durationMinutes: Int?

    public init(
        id: UUID = UUID(),
        suggestedTitle: String,
        summary: String,
        category: ActivityCategory,
        completionScore: Double,
        confidence: Double,
        highlights: [String],
        activity: String,
        progress: String,
        weight: Double,
        durationMinutes: Int? = nil
    ) {
        self.id = id
        self.suggestedTitle = suggestedTitle
        self.summary = summary
        self.category = category
        self.completionScore = completionScore
        self.confidence = confidence
        self.highlights = highlights
        self.activity = activity
        self.progress = progress
        self.weight = weight
        self.durationMinutes = durationMinutes
    }
}

public struct RewardOption: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var title: String
    public var subtitle: String
    public var description: String
    public var symbol: String
    public var tier: RewardTier

    public init(
        id: UUID = UUID(),
        title: String,
        subtitle: String,
        description: String,
        symbol: String,
        tier: RewardTier
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.description = description
        self.symbol = symbol
        self.tier = tier
    }
}

public struct RewardClaim: Codable, Hashable, Sendable {
    public var option: RewardOption
    public var grantedAt: Date

    public init(option: RewardOption, grantedAt: Date) {
        self.option = option
        self.grantedAt = grantedAt
    }
}

public struct FocusEvent: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var captureGroupID: UUID?
    public var startedAt: Date
    public var endedAt: Date
    public var capturedAt: Date
    public var rawActivity: String
    public var rawProgress: String
    public var transcript: String
    public var title: String
    public var summary: String
    public var category: ActivityCategory
    public var completionScore: Double
    public var highlights: [String]
    public var rewardClaim: RewardClaim?

    public init(
        id: UUID = UUID(),
        captureGroupID: UUID? = nil,
        startedAt: Date,
        endedAt: Date,
        capturedAt: Date,
        rawActivity: String,
        rawProgress: String,
        transcript: String,
        title: String,
        summary: String,
        category: ActivityCategory,
        completionScore: Double,
        highlights: [String],
        rewardClaim: RewardClaim? = nil
    ) {
        self.id = id
        self.captureGroupID = captureGroupID
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.capturedAt = capturedAt
        self.rawActivity = rawActivity
        self.rawProgress = rawProgress
        self.transcript = transcript
        self.title = title
        self.summary = summary
        self.category = category
        self.completionScore = completionScore
        self.highlights = highlights
        self.rewardClaim = rewardClaim
    }

    public var durationMinutes: Int {
        max(Int(endedAt.timeIntervalSince(startedAt) / 60), 1)
    }
}

public struct CategoryBreakdown: Identifiable, Codable, Hashable, Sendable {
    public var category: ActivityCategory
    public var totalMinutes: Int
    public var averageCompletion: Double

    public init(category: ActivityCategory, totalMinutes: Int, averageCompletion: Double) {
        self.category = category
        self.totalMinutes = totalMinutes
        self.averageCompletion = averageCompletion
    }

    public var id: String { category.id.uuidString }
}

public struct HourlyActivity: Identifiable, Codable, Hashable, Sendable {
    public var hour: Int
    public var totalMinutes: Int
    public var averageCompletion: Double

    public init(hour: Int, totalMinutes: Int, averageCompletion: Double) {
        self.hour = hour
        self.totalMinutes = totalMinutes
        self.averageCompletion = averageCompletion
    }

    public var id: Int { hour }
}

public struct ProductivityInsight: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var title: String
    public var body: String

    public init(id: UUID = UUID(), title: String, body: String) {
        self.id = id
        self.title = title
        self.body = body
    }
}

public struct GeneratedReport: Codable, Hashable, Sendable {
    public var period: ReportPeriod
    public var rangeStart: Date
    public var rangeEnd: Date
    public var headline: String
    public var coachSummary: String
    public var totalMinutes: Int
    public var completionAverage: Double
    public var focusScore: Int
    public var captureConsistency: Int
    public var peakHourLabel: String
    public var entries: [FocusEvent]
    public var categoryBreakdown: [CategoryBreakdown]
    public var hourlyActivity: [HourlyActivity]
    public var insights: [ProductivityInsight]

    public init(
        period: ReportPeriod,
        rangeStart: Date,
        rangeEnd: Date,
        headline: String,
        coachSummary: String,
        totalMinutes: Int,
        completionAverage: Double,
        focusScore: Int,
        captureConsistency: Int,
        peakHourLabel: String,
        entries: [FocusEvent],
        categoryBreakdown: [CategoryBreakdown],
        hourlyActivity: [HourlyActivity],
        insights: [ProductivityInsight]
    ) {
        self.period = period
        self.rangeStart = rangeStart
        self.rangeEnd = rangeEnd
        self.headline = headline
        self.coachSummary = coachSummary
        self.totalMinutes = totalMinutes
        self.completionAverage = completionAverage
        self.focusScore = focusScore
        self.captureConsistency = captureConsistency
        self.peakHourLabel = peakHourLabel
        self.entries = entries
        self.categoryBreakdown = categoryBreakdown
        self.hourlyActivity = hourlyActivity
        self.insights = insights
    }
}
