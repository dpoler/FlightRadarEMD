import Foundation
import SwiftUI

struct StatRecord {
    var callsign: String = ""
    var icao: String = ""
    var bearing: Double = 0
    var time: Date?
}

@MainActor
class StatsModel: ObservableObject {
    // Current-window counts
    @Published var peakCount: Int = 0
    @Published var fetchCount: Int = 0
    @Published var failCount: Int = 0
    @Published var uniqueCount: Int = 0

    // Records
    @Published var closest: StatRecord = StatRecord()
    @Published var closestDistKm: Double = .infinity
    @Published var highest: StatRecord = StatRecord()
    @Published var highestAltFt: Double = 0
    @Published var fastest: StatRecord = StatRecord()
    @Published var fastestKts: Double = 0
    @Published var fastestClimb: StatRecord = StatRecord()
    @Published var fastestClimbFpm: Double = 0
    @Published var fastestDesc: StatRecord = StatRecord()
    @Published var fastestDescFpm: Double = 0

    // Hourly bar chart: index = hour of day, value = unique ICAO count that hour
    @Published var hourlyUnique: [Int] = Array(repeating: 0, count: 24)

    private var seenICAOs = Set<String>()
    private var seenICAOsByHour: [Int: Set<String>] = [:]

    func recordFetch(flights: [FlightData], ok: Bool) {
        fetchCount += 1
        if !ok { failCount += 1; return }

        peakCount = max(peakCount, flights.count)

        let cal = Calendar.current
        let hour = cal.component(.hour, from: Date())

        for f in flights {
            seenICAOs.insert(f.id)
            seenICAOsByHour[hour, default: []].insert(f.id)
        }
        uniqueCount = seenICAOs.count

        for h in 0..<24 {
            hourlyUnique[h] = seenICAOsByHour[h]?.count ?? 0
        }

        for f in flights {
            if f.distKm < closestDistKm && !f.onGround {
                closestDistKm = f.distKm
                closest = StatRecord(callsign: f.callsign, icao: f.id, bearing: f.bearing, time: Date())
            }
            if let alt = f.altFt, alt > highestAltFt {
                highestAltFt = alt
                highest = StatRecord(callsign: f.callsign, icao: f.id, bearing: f.bearing, time: Date())
            }
            if f.velKts > fastestKts {
                fastestKts = f.velKts
                fastest = StatRecord(callsign: f.callsign, icao: f.id, bearing: f.bearing, time: Date())
            }
            if let v = f.vertMs {
                let fpm = v * 196.85
                if fpm > fastestClimbFpm {
                    fastestClimbFpm = fpm
                    fastestClimb = StatRecord(callsign: f.callsign, icao: f.id, bearing: f.bearing, time: Date())
                }
                if fpm < fastestDescFpm {
                    fastestDescFpm = fpm
                    fastestDesc = StatRecord(callsign: f.callsign, icao: f.id, bearing: f.bearing, time: Date())
                }
            }
        }
    }

    func reset() {
        peakCount = 0
        fetchCount = 0
        failCount = 0
        uniqueCount = 0
        seenICAOs = []
        seenICAOsByHour = [:]
        hourlyUnique = Array(repeating: 0, count: 24)
        closest = StatRecord()
        closestDistKm = .infinity
        highest = StatRecord()
        highestAltFt = 0
        fastest = StatRecord()
        fastestKts = 0
        fastestClimb = StatRecord()
        fastestClimbFpm = 0
        fastestDesc = StatRecord()
        fastestDescFpm = 0
    }
}
