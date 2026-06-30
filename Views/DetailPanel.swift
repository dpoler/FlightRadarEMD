import SwiftUI

struct DetailPanel: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        if let flight = state.selectedFlight {
            detail(flight)
        } else {
            VStack {
                Image(systemName: "airplane")
                    .font(.largeTitle)
                    .foregroundColor(AppColors.dim)
                Text("Select an aircraft")
                    .foregroundColor(AppColors.dim)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(white: 0.06))
        }
    }

    @ViewBuilder
    private func detail(_ f: FlightData) -> some View {
        let color = f.accentColor(elevationFt: state.elevationFt)
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                // Header
                VStack(alignment: .leading, spacing: 2) {
                    Text(f.callsign)
                        .font(.title.bold().monospaced())
                        .foregroundColor(color)
                    Text(f.id.uppercased())
                        .font(.caption.monospaced())
                        .foregroundColor(AppColors.dim)
                    Text(f.country)
                        .font(.caption)
                        .foregroundColor(AppColors.dim)
                }
                .padding(.bottom, 4)

                Divider().background(color.opacity(0.4))

                // Position
                detailGroup("Position") {
                    detailRow("Lat", value: String(format: "%.4f°", f.lat))
                    detailRow("Lon", value: String(format: "%.4f°", f.lon))
                    detailRow("Distance", value: state.distanceLabel(f.distKm), color: color)
                    detailRow("Bearing",  value: "\(Int(f.bearing))° \(compassPoint(f.bearing))")
                }

                Divider().background(AppColors.grid)

                // Flight dynamics
                detailGroup("Flight") {
                    if f.onGround {
                        detailRow("Status", value: "On Ground", color: AppColors.ground)
                    } else {
                        if let ft = f.altFt {
                            detailRow("Altitude", value: state.altitudeLabel(ft), color: color)
                        }
                        detailRow("Speed",   value: state.speedLabel(f.velKts), color: AppColors.climbing)
                        detailRow("Heading", value: String(format: "%.0f°  %@", f.track, compassPoint(f.track)))
                        if let v = f.vertMs {
                            let fpm = v * 196.85
                            let sign = fpm > 0 ? "+" : ""
                            detailRow("Vert rate",
                                      value: "\(sign)\(Int(fpm)) fpm",
                                      color: fpm > 100 ? AppColors.climbing : fpm < -100 ? AppColors.descending : AppColors.dim)
                        }
                    }
                }

                Divider().background(AppColors.grid)

                detailRow("Last seen", value: f.fetchedAt, format: .dateTime.hour().minute().second())

                Spacer()

                Button("Deselect") { state.selectedID = nil }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.top, 8)
            }
            .padding()
        }
        .background(Color(white: 0.06))
    }

    @ViewBuilder
    private func detailGroup<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption.weight(.semibold)).foregroundColor(AppColors.accent)
            content()
        }
    }

    private func detailRow(_ label: String, value: String, color: Color = .primary) -> some View {
        HStack {
            Text(label).font(.caption).foregroundColor(AppColors.dim).frame(width: 70, alignment: .leading)
            Text(value).font(.system(.caption, design: .monospaced)).foregroundColor(color)
        }
    }

    private func detailRow(_ label: String, value: Date, format: Date.FormatStyle) -> some View {
        HStack {
            Text(label).font(.caption).foregroundColor(AppColors.dim).frame(width: 70, alignment: .leading)
            Text(value, format: format).font(.system(.caption, design: .monospaced)).foregroundColor(AppColors.dim)
        }
    }
}
