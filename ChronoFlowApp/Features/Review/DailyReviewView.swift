import SwiftUI
import Charts
import ChronoFlowDomain

struct DailyReviewView: View {
    @EnvironmentObject private var store: ChronoFlowStore

    private var report: GeneratedReport {
        store.report(for: .daily)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                SectionLabel(eyebrow: "Today", title: "AI 今日复盘", action: nil)

                FlowCard(background: FlowTheme.surfaceLow) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            TagChip(text: "AI PERFORMANCE COACH", foreground: FlowTheme.primary, background: FlowTheme.primary.opacity(0.1))
                            Spacer()
                            Text("LIVE")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(FlowTheme.primary)
                        }

                        Text(report.headline)
                            .font(.title3.weight(.heavy))
                            .foregroundStyle(FlowTheme.text)

                        Text(report.coachSummary)
                            .font(.body)
                            .foregroundStyle(FlowTheme.secondaryText)

                        if let firstInsight = report.insights.first {
                            FlowCard(background: FlowTheme.surface) {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(firstInsight.title)
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(FlowTheme.text)
                                    Text(firstInsight.body)
                                        .font(.footnote)
                                        .foregroundStyle(FlowTheme.secondaryText)
                                }
                            }
                            .shadow(color: .clear, radius: 0)
                        }
                    }
                }

                HStack(spacing: 14) {
                    MetricTile(
                        title: "总专注时长",
                        value: String(format: "%.1f", Double(report.totalMinutes) / 60.0),
                        subtitle: "小时",
                        accent: FlowTheme.primary
                    )
                    MetricTile(
                        title: "专注评分",
                        value: "\(report.focusScore)",
                        subtitle: "AI 综合判断",
                        accent: FlowTheme.secondary
                    )
                }

                FlowCard {
                    VStack(alignment: .leading, spacing: 18) {
                        Text("时间分布")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(FlowTheme.text)

                        Chart(report.hourlyActivity) { item in
                            BarMark(
                                x: .value("Hour", String(format: "%02d", item.hour)),
                                y: .value("Minutes", item.totalMinutes)
                            )
                            .foregroundStyle(FlowTheme.primary.gradient)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                        .chartYAxis(.hidden)
                        .frame(height: 180)

                        HStack(spacing: 10) {
                            ForEach(report.categoryBreakdown.prefix(3)) { item in
                                TagChip(
                                    text: "\(item.category.name) \(item.totalMinutes)m",
                                    foreground: item.category.palette.color,
                                    background: item.category.palette.background
                                )
                            }
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 14) {
                    SectionLabel(eyebrow: "Timeline", title: "今日轨迹", action: nil)

                    ForEach(report.entries.prefix(6)) { entry in
                        FlowCard {
                            HStack(alignment: .top, spacing: 14) {
                                Circle()
                                    .fill(entry.category.palette.background)
                                    .frame(width: 44, height: 44)
                                    .overlay(
                                        Image(systemName: entry.category.symbol)
                                            .foregroundStyle(entry.category.palette.color)
                                    )

                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Text(entry.title)
                                            .font(.headline.weight(.bold))
                                            .foregroundStyle(FlowTheme.text)
                                        Spacer()
                                        Text("\(entry.durationMinutes)m")
                                            .font(.subheadline.weight(.bold))
                                            .foregroundStyle(entry.category.palette.color)
                                    }

                                    Text("\(entry.startedAt.flowTimeString()) - \(entry.endedAt.flowTimeString())")
                                        .font(.caption)
                                        .foregroundStyle(FlowTheme.secondaryText)

                                    Text(entry.summary)
                                        .font(.subheadline)
                                        .foregroundStyle(FlowTheme.secondaryText)

                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
            .padding(.bottom, 120)
        }
        .background(FlowTheme.background.ignoresSafeArea())
        .navigationBarHidden(true)
    }
}
