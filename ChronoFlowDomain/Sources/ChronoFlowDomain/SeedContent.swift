import Foundation

public enum SeedContent {
    public static let categories: [ActivityCategory] = [
        ActivityCategory(
            name: "专注学习",
            group: .work,
            symbol: "book.closed.fill",
            palette: .primary,
            keywords: ["学习", "课程", "研究", "阅读", "代码", "写作", "study", "learn", "research"]
        ),
        ActivityCategory(
            name: "讨论协作",
            group: .work,
            symbol: "person.2.fill",
            palette: .primary,
            keywords: ["讨论", "同步", "对齐", "复盘", "call", "meeting", "review"]
        ),
        ActivityCategory(
            name: "运动恢复",
            group: .health,
            symbol: "figure.run",
            palette: .secondary,
            keywords: ["运动", "散步", "walk", "run", "恢复", "健身"]
        ),
        ActivityCategory(
            name: "阅读学习",
            group: .work,
            symbol: "book.fill",
            palette: .primary,
            keywords: ["阅读", "学习", "read", "study", "课程", "文章"]
        ),
        ActivityCategory(
            name: "娱乐放松",
            group: .entertainment,
            symbol: "gamecontroller.fill",
            palette: .tertiary,
            keywords: ["娱乐", "游戏", "视频", "电影", "音乐", "放松", "game", "movie", "music"]
        ),
        ActivityCategory(
            name: "日常杂务",
            group: .admin,
            symbol: "tray.full.fill",
            palette: .neutral,
            keywords: ["报销", "回复", "整理", "admin", "email", "安排"]
        )
    ]

    public static let reminderSettings = ReminderSettings(
        voiceAlertsEnabled: true,
        pushNotificationsEnabled: true,
        intervalMinutes: 60,
        soundTheme: "Deep Oak",
        workStart: TimeOfDay(hour: 9, minute: 0),
        workEnd: TimeOfDay(hour: 18, minute: 0),
        workingDays: [.monday, .tuesday, .wednesday, .thursday, .friday]
    )

    public static func sampleEvents(
        referenceDate: Date = .now,
        calendar: Calendar = .current
    ) -> [FocusEvent] {
        let today = calendar.startOfDay(for: referenceDate)

        func date(_ dayOffset: Int, _ hour: Int, _ minute: Int) -> Date {
            let day = calendar.date(byAdding: .day, value: dayOffset, to: today) ?? today
            return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
        }

        return [
            FocusEvent(
                startedAt: date(0, 9, 0),
                endedAt: date(0, 9, 50),
                capturedAt: date(0, 9, 55),
                rawActivity: "完成 iOS 主界面的信息层级和首页卡片",
                rawProgress: "主路径已经跑通了 80%",
                transcript: "刚才在做 iOS 主界面的搭建，首页结构和状态流基本完成，进度大约百分之八十。",
                title: "iOS 首页搭建",
                summary: "把记录页和状态流串了起来，核心结构已成型。",
                category: categories[0],
                completionScore: 0.82,
                highlights: ["学习", "高完成度"]
            ),
            FocusEvent(
                startedAt: date(0, 11, 0),
                endedAt: date(0, 11, 40),
                capturedAt: date(0, 11, 45),
                rawActivity: "和设计确认奖励弹窗与报告风格",
                rawProgress: "方向已经对齐，输出了交互稿",
                transcript: "这一小时主要在和设计讨论奖励卡片和报告视图，方案已经对齐。",
                title: "奖励与报告对齐",
                summary: "奖励卡片和报告页的视觉原则已经明确。",
                category: categories[1],
                completionScore: 0.68,
                highlights: ["会议协作", "稳定推进"]
            ),
            FocusEvent(
                startedAt: date(-1, 15, 0),
                endedAt: date(-1, 15, 30),
                capturedAt: date(-1, 15, 34),
                rawActivity: "午后散步恢复注意力",
                rawProgress: "状态恢复不错",
                transcript: "出去走了半小时，回来后注意力好了很多。",
                title: "午后恢复",
                summary: "通过散步做了一次短恢复，重新拉回注意力。",
                category: categories[2],
                completionScore: 0.63,
                highlights: ["健康", "恢复"]
            ),
            FocusEvent(
                startedAt: date(-2, 20, 0),
                endedAt: date(-2, 20, 45),
                capturedAt: date(-2, 20, 50),
                rawActivity: "阅读一篇关于奖励机制的产品分析",
                rawProgress: "提炼出 3 条可用思路",
                transcript: "晚上读了一篇关于习惯养成和即时奖励的文章，摘出了三条可用策略。",
                title: "阅读奖励机制案例",
                summary: "提炼出可迁移到产品中的奖励机制策略。",
                category: categories[3],
                completionScore: 0.74,
                highlights: ["学习", "阅读"]
            ),
            FocusEvent(
                startedAt: date(-5, 10, 0),
                endedAt: date(-5, 10, 25),
                capturedAt: date(-5, 10, 30),
                rawActivity: "清理邮箱和安排本周会议",
                rawProgress: "把积压事务处理了一半",
                transcript: "处理了一些邮件和排期，行政杂事清掉了一半。",
                title: "行政清理",
                summary: "完成了一轮杂务清理，为下午腾出了带宽。",
                category: categories[5],
                completionScore: 0.48,
                highlights: ["杂务", "稳定推进"]
            )
        ]
    }
}
