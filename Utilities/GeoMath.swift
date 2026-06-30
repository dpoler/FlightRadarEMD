import Foundation

// Haversine great-circle distance in kilometres.
func haversineKm(_ lat1: Double, _ lon1: Double, _ lat2: Double, _ lon2: Double) -> Double {
    let R = 6371.0
    let dLat = (lat2 - lat1) * .pi / 180
    let dLon = (lon2 - lon1) * .pi / 180
    let a = sin(dLat / 2) * sin(dLat / 2)
            + cos(lat1 * .pi / 180) * cos(lat2 * .pi / 180)
            * sin(dLon / 2) * sin(dLon / 2)
    return R * 2 * atan2(sqrt(a), sqrt(1 - a))
}

// Initial bearing from point 1 to point 2, in degrees (0–360).
func bearingDeg(_ lat1: Double, _ lon1: Double, _ lat2: Double, _ lon2: Double) -> Double {
    let l1 = lat1 * .pi / 180
    let l2 = lat2 * .pi / 180
    let dl = (lon2 - lon1) * .pi / 180
    let x  = sin(dl) * cos(l2)
    let y  = cos(l1) * sin(l2) - sin(l1) * cos(l2) * cos(dl)
    return (atan2(x, y) * 180 / .pi + 360).truncatingRemainder(dividingBy: 360)
}

// 8-point compass rose string for a bearing in degrees.
func compassPoint(_ bearing: Double) -> String {
    let points = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
    let idx = Int((bearing + 22.5) / 45) % 8
    return points[idx]
}
