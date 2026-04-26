import SwiftUI
import Charts
import ChronoFlowDomain

struct ReportsView: View {
    @EnvironmentObject private var store: ChronoFlowStore
    @State private var selectedPeriod: ReportPeriod = .weekly

    private var report: GeneratedReport {
        store.report(for: selectedPeriod)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                SectionLabel(eyebrow: "Analytics", title: "AI 报告", action: nil)

                FlowCard(background: FlowTheme.primary.opacity(0.09)) {
                    VStack(alignment: .leading, spacing: 12) {
                        TagChip(text: "AI Insight", foreground: FlowTheme.primary, background: FlowTheme.primary.opacity(0.12))
                        Text(report.headline)
                            .font(.title2.weight(.heavy))
                            .foregroundStyle(FlowTheme.text)
                        Text(report.coachSummary)
                            .font(.body)
                            .foregroundStyle(FlowTheme.secondaryText)
                    }
                }

                Picker("周期", selection: $selectedPeriod) {
                    ForEach([ReportPeriod.weekly, ReportPeriod.monthly], id: \.id) { period in
                        Text(period.title).tag(period)
                    }
                }
                .pickerStyle(.segmented)

                FlowCard {
                    VStack(alignment: .leading, spacing: 16) {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("活动趋势")
                                    .font(.headline.weight(.bold))
                                    .foregroundStyle(FlowTheme.text)
                                Text("高峰窗口：\(report.peakHourLabel)")
                                    .font(.footnote)
                                    .foregroundStyle(FlowTheme.secondaryText)
                            }

                            Spacer()

                            Text(String(format: "%.1f h", Double(report.totalMinutes) / 60.0))
                                .font(.system(size: 28, weight: .black, design: .rounded))
                                .foregroundStyle(FlowTheme.text)
                        }

                        Chart(report.hourlyActivity) { point in
                            AreaMark(
                                x: .value("Hour", point.hour),
                                y: .value("Minutes", point.totalMinutes)
                            )
                            .foregroundStyle(FlowTheme.primary.opacity(0.12))

                            LineMark(
                                x: .value("Hour", point.hour),
                                y: .value("Minutes", point.totalMinutes)
                            )
                            .foregroundStyle(FlowTheme.primary)
                            .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))

                            PointMark(
                                x: .value("Hour", point.hour),
                                y: .value("Minutes", point.totalMinutes)
                            )
                            .foregroundStyle(FlowTheme.primary)
                        }
                        .chartXAxis {
                            AxisMarks(values: .automatic(desiredCount: 6))
                        }
                        .chartYAxis(.hidden)
                        .frame(height: 220)
                    }
                }

                HStack(spacing: 14) {
                    MetricTile(
                        title: "完成质量",
                        value: "\(Int(report.completionAverage * 100))%",
                        subtitle: "AI 估算平均完成度",
                        accent: FlowTheme.primary
                    )
                    MetricTile(
                        title: "记录密度",
                        value: "\(report.captureConsistency)",
                        subtitle: "相对工作窗口完整度",
                        accent: FlowTheme.secondary
                    )
                }

                FlowCard(background: FlowTheme.surfaceLow) {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Top Activities")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(FlowTheme.text)

                        ForEach(report.categoryBreakdown.prefix(4)) { item in
                            HStack {
                                HStack(spacing: 12) {
                                    Circle()
                                        .fill(item.category.palette.background)
                                        .frame(width: 38, height: 38)
                                        .overlay(
                                            Image(systemName: item.category.symbol)
                                                .foregroundStyle(item.category.palette.color)
                                        )
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(item.category.name)
                                            .font(.subheadline.weight(.bold))
                                            .foregroundStyle(FlowTheme.text)
                                        Text(item.category.group.rawValue)
                                            .font(.caption)
                                            .foregroundStyle(FlowTheme.secondaryText)
                                    }
                                }

                                Spacer()

                                VStack(alignment: .trailing, spacing: 4) {
                                    Text("\(item.totalMinutes)m")
                                        .font(.headline.weight(.bold))
                                        .foregroundStyle(item.category.palette.color)
                                    Text("完成 \(Int(item.averageCompletion * 100))%")
                                        .font(.caption)
                                        .foregroundStyle(FlowTheme.secondaryText)
                                }
                            }
                        }
                    }
                }

                FlowCard(background: FlowTheme.text) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Peak Flow")
                            .font(.caption.weight(.bold))
                            .tracking(1.1)
                            .foregroundStyle(.white.opacity(0.72))
                        Text(report.peakHourLabel)
                            .font(.system(size: 36, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                        Text("把需要完整上下文、难度最高的任务继续放在这个窗口，你的整体专注成本会更低。")
                            .font(.footnote)
                            .foregroundStyle(.white.opacity(0.72))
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
