import Foundation
import SwiftUI

struct FlightData: Identifiable, Hashable {
    let id: String          // icao24 — stable identity
    var callsign: String
    var country: String
    var lat: Double
    var lon: Double
    var altM: Double?       // baro altitude metres, nil = unknown
    var onGround: Bool
    var velMs: Double       // speed m/s
    var track: Double       // true track degrees
    var vertMs: Double?     // vertical rate m/s, nil = unknown
    var distKm: Double      // computed from user position
    var bearing: Double     // computed from user position
    var fetchedAt: Date     // timestamp of the API response that provided this state

    var altFt: Double?  { altM.map { $0 * 3.28084 } }
    var velKts: Double  { velMs * 1.94384 }
    var vertFpm: Double { (vertMs ?? 0) * 196.85 }

    func hash(into hasher: inout Hasher) { hasher.combine(id) }
    static func == (lhs: FlightData, rhs: FlightData) -> Bool { lhs.id == rhs.id }
}

// The altitude/climb category used for colour-coding and filtering.
enum AircraftCategory: String, CaseIterable {
    case ground = "GND"
    case climbing = "CLB"
    case descending = "DSC"
    case highAlt = "HI"
    case lowAlt = "LO"
}

extension FlightData {
    func category(elevationFt: Double = 0) -> AircraftCategory {
        if onGround { return .ground }
        let thresholdM = 3048.0 + elevationFt * 0.3048   // 10 000 ft AGL
        if let alt = altM, alt > thresholdM { return .highAlt }
        if let v = vertMs {
            if v >= 2  { return .climbing }
            if v <= -2 { return .descending }
        }
        return .lowAlt
    }

    func accentColor(elevationFt: Double = 0) -> Color {
        switch category(elevationFt: elevationFt) {
        case .ground:     return AppColors.ground
        case .climbing:   return AppColors.climbing
        case .descending: return AppColors.descending
        case .highAlt:    return AppColors.highAlt
        case .lowAlt:     return AppColors.lowAlt
        }
    }
}

// Centralised colour palette, echoing the ESP32 radar.
enum AppColors {
    static let radarBg     = Color(red: 0,    green: 0.016, blue: 0.016)
    static let ring        = Color(red: 0,    green: 0.75,  blue: 0)
    static let ringDim     = Color(red: 0,    green: 0.22,  blue: 0)
    static let grid        = Color(red: 0,    green: 0.18,  blue: 0)
    static let userMarker  = Color.white
    static let highAlt     = Color.cyan
    static let lowAlt      = Color.yellow
    static let ground      = Color(white: 0.45)
    static let climbing    = Color(red: 0,    green: 0.85,  blue: 0)
    static let descending  = Color(red: 1.0,  green: 0.50,  blue: 0)
    static let title       = Color.cyan
    static let dim         = Color(white: 0.45)
    static let accent      = Color(red: 1.0,  green: 0.50,  blue: 0)
    static let selected    = Color(red: 0.1,  green: 0.3,   blue: 0.7)
}
