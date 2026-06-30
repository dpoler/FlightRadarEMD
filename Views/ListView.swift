import SwiftUI

struct ListView: View {
    @EnvironmentObject var state: AppState
    @State private var sortOrder = [KeyPathComparator(\FlightData.distKm)]

    private var visible: [FlightData] {
        state.visibleFlights(elevationFt: state.elevationFt).sorted(using: sortOrder)
    }

    var body: some View {
        Table(visible, selection: $state.selectedID, sortOrder: $sortOrder) {
            TableColumn("Callsign") { f in
                Text(f.callsign)
                    .font(.system(.body, design: .monospaced))
                    .foregroundColor(f.accentColor(elevationFt: state.elevationFt))
            }
            .width(min: 70, ideal: 80)

            TableColumn("Alt", value: \.altM.orZero) { f in
                if f.onGround {
                    Text("GND").foregroundColor(AppColors.ground)
                } else if let ft = f.altFt {
                    Text(state.altitudeLabel(ft)).monospacedDigit()
                } else {
                    Text("—").foregroundColor(AppColors.dim)
                }
            }
            .width(min: 60, ideal: 75)

            TableColumn("Speed", value: \.velMs) { f in
                if f.velMs > 1 {
                    Text(state.speedLabel(f.velKts))
                        .monospacedDigit()
                        .foregroundColor(f.accentColor(elevationFt: state.elevationFt))
                } else {
                    Text("—").foregroundColor(AppColors.dim)
                }
            }
            .width(min: 65, ideal: 80)

            TableColumn("Dist", value: \.distKm) { f in
                Text(state.distanceLabel(f.distKm)).monospacedDigit()
                    .foregroundColor(f.accentColor(elevationFt: state.elevationFt))
            }
            .width(min: 60, ideal: 70)

            TableColumn("Dir") { f in
                Text(compassPoint(f.bearing)).foregroundColor(AppColors.dim)
            }
            .width(ideal: 30)

            TableColumn("Hdg", value: \.track) { f in
                Text(String(format: "%.0f°", f.track)).monospacedDigit()
            }
            .width(ideal: 40)

            TableColumn("V") { f in
                VertTrendView(vertMs: f.vertMs)
            }
            .width(ideal: 20)

            TableColumn("Country") { f in
                Text(f.country).foregroundColor(AppColors.dim)
            }
            .width(min: 80, ideal: 100)
        }
        .onChange(of: sortOrder) { _, new in
            // Table sorts itself; nothing extra needed
            _ = new
        }
        .tableStyle(.inset(alternatesRowBackgrounds: true))
        .background(Color.black)
    }
}

// Vertical trend arrow (↑ ↓ – )
struct VertTrendView: View {
    let vertMs: Double?
    var body: some View {
        if let v = vertMs {
            if v >= 2  { Image(systemName: "arrow.up").foregroundColor(AppColors.climbing) }
            else if v <= -2 { Image(systemName: "arrow.down").foregroundColor(AppColors.descending) }
            else { Text("–").foregroundColor(AppColors.dim) }
        } else {
            Text("–").foregroundColor(AppColors.dim)
        }
    }
}

private extension Optional where Wrapped == Double {
    var orZero: Double { self ?? 0 }
}
