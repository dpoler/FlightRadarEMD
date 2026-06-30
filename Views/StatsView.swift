import SwiftUI
import Charts

struct StatsView: View {
    @EnvironmentObject var state: AppState

    var stats: StatsModel { state.stats }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                countsSection
                hourlyChart
                Divider().background(AppColors.grid)
                recordsSection
            }
            .padding()
        }
        .background(Color.black)
        .toolbar {
            ToolbarItem(placement: .destructiveAction) {
                Button("Reset Stats") { stats.reset() }
                    .foregroundColor(.red)
            }
        }
    }

    // MARK: – Counts

    private var countsSection: some View {
        HStack(spacing: 20) {
            statCard("Current", value: "\(state.flights.count)")
            statCard("Peak",    value: "\(stats.peakCount)")
            statCard("Unique",  value: "\(stats.uniqueCount)")
            statCard("Fetches", value: "\(stats.fetchCount)")
            if stats.failCount > 0 {
                statCard("Errors", value: "\(stats.failCount)").foregroundColor(.red)
            }
        }
    }

    private func statCard(_ label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption).foregroundColor(AppColors.dim)
            Text(value).font(.title2.monospacedDigit().bold()).foregroundColor(AppColors.title)
        }
        .padding(10)
        .background(Color(white: 0.05))
        .cornerRadius(6)
    }

    // MARK: – Hourly chart

    private var hourlyChart: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Unique aircraft / hour").font(.caption).foregroundColor(AppColors.dim)
            Chart {
                ForEach(Array(stats.hourlyUnique.enumerated()), id: \.offset) { hour, count in
                    if count > 0 {
                        BarMark(
                            x: .value("Hour", hour),
                            y: .value("Count", count)
                        )
                        .foregroundStyle(barGradient(count: count, max: stats.hourlyUnique.max() ?? 1))
                    }
                }
            }
            .frame(height: 100)
            .chartXAxis {
                AxisMarks(values: [0, 6, 12, 18, 23]) { value in
                    AxisGridLine().foregroundStyle(AppColors.grid)
                    AxisValueLabel {
                        if let h = value.as(Int.self) {
                            Text(hourLabel(h)).font(.caption2).foregroundColor(AppColors.dim)
                        }
                    }
                }
            }
            .chartYAxis {
                AxisMarks { _ in
                    AxisGridLine().foregroundStyle(AppColors.grid)
                    AxisValueLabel().foregroundStyle(AppColors.dim)
                }
            }
        }
        .padding(10)
        .background(Color(white: 0.05))
        .cornerRadius(6)
    }

    private func barGradient(count: Int, max: Int) -> Color {
        guard max > 0 else { return AppColors.accent }
        let t = Double(count) / Double(max)
        return Color(
            red:   1.0 - t,
            green: 0.5 + t * 0.5,
            blue:  t * 0.5
        )
    }

    private func hourLabel(_ h: Int) -> String {
        return String(format: "%02d:00", h)
    }

    // MARK: – Records

    private var recordsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Records").font(.headline).foregroundColor(AppColors.accent)

            if stats.closest.callsign.isEmpty == false {
                recordRow("Closest",
                          cs: stats.closest.callsign,
                          value: "\(state.distanceLabel(stats.closestDistKm)) \(compassPoint(stats.closest.bearing))",
                          time: stats.closest.time)
            } else { recordRow("Closest", cs: nil, value: nil, time: nil) }

            if stats.highest.callsign.isEmpty == false {
                recordRow("Highest",
                          cs: stats.highest.callsign,
                          value: "\(Int(stats.highestAltFt)) ft \(compassPoint(stats.highest.bearing))",
                          time: stats.highest.time)
            } else { recordRow("Highest", cs: nil, value: nil, time: nil) }

            if stats.fastest.callsign.isEmpty == false {
                recordRow("Fastest",
                          cs: stats.fastest.callsign,
                          value: "\(state.speedLabel(stats.fastestKts)) \(compassPoint(stats.fastest.bearing))",
                          time: stats.fastest.time)
            } else { recordRow("Fastest", cs: nil, value: nil, time: nil) }

            if stats.fastestClimb.callsign.isEmpty == false {
                recordRow("Fastest climb",
                          cs: stats.fastestClimb.callsign,
                          value: "\(Int(stats.fastestClimbFpm)) fpm \(compassPoint(stats.fastestClimb.bearing))",
                          time: stats.fastestClimb.time)
            }

            if stats.fastestDesc.callsign.isEmpty == false {
                recordRow("Fastest desc",
                          cs: stats.fastestDesc.callsign,
                          value: "\(Int(-stats.fastestDescFpm)) fpm \(compassPoint(stats.fastestDesc.bearing))",
                          time: stats.fastestDesc.time)
            }
        }
        .padding(10)
        .background(Color(white: 0.05))
        .cornerRadius(6)
    }

    private func recordRow(_ label: String, cs: String?, value: String?, time: Date?) -> some View {
        HStack(spacing: 0) {
            Text(label).foregroundColor(AppColors.dim).frame(width: 100, alignment: .leading)
            if let cs {
                Text(cs).font(.system(.body, design: .monospaced)).foregroundColor(AppColors.highAlt)
                    .frame(width: 90, alignment: .leading)
                Text(value ?? "").foregroundColor(AppColors.title).frame(width: 160, alignment: .leading)
                if let t = time {
                    Text(t, format: .dateTime.hour().minute())
                        .font(.caption).foregroundColor(AppColors.dim)
                }
            } else {
                Text("—").foregroundColor(AppColors.dim)
            }
        }
        .font(.system(size: 12))
    }
}
