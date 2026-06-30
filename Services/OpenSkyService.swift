import Foundation

// OpenSky Network API client — anonymous or OAuth2 client-credentials.
// Field index map for the "states" array (matches OpenSky docs):
//   0=icao24  1=callsign  2=country  3=time_pos  4=time_contact
//   5=lon  6=lat  7=baro_alt  8=on_ground  9=velocity
//   10=true_track  11=vert_rate  12=sensors  13=geo_alt  14=squawk  15=spi  16=pos_src

enum OpenSkyError: Error {
    case badURL, httpError(Int), noData, parseError
}

actor OpenSkyService {
    static let shared = OpenSkyService()

    private var accessToken: String?
    private var tokenExpiry: Date = .distantPast

    private let session: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest  = 20
        cfg.timeoutIntervalForResource = 30
        return URLSession(configuration: cfg)
    }()

    // Fetch aircraft within a bounding box, returning only those within radiusKm of the centre.
    func fetch(userLat: Double, userLon: Double, radiusKm: Double,
               username: String?, password: String?,
               hideGround: Bool) async throws -> [FlightData] {

        let degLat = radiusKm / 111.0
        let degLon = radiusKm / (111.0 * cos(userLat * .pi / 180))

        var comps = URLComponents(string: "https://opensky-network.org/api/states/all")!
        comps.queryItems = [
            URLQueryItem(name: "lamin", value: String(format: "%.4f", userLat - degLat)),
            URLQueryItem(name: "lomin", value: String(format: "%.4f", userLon - degLon)),
            URLQueryItem(name: "lamax", value: String(format: "%.4f", userLat + degLat)),
            URLQueryItem(name: "lomax", value: String(format: "%.4f", userLon + degLon)),
        ]
        guard let url = comps.url else { throw OpenSkyError.badURL }

        var req = URLRequest(url: url)
        if let id = username, !id.isEmpty, let secret = password, !secret.isEmpty {
            let token = try await validToken(clientId: id, clientSecret: secret)
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        let (data, resp) = try await session.data(for: req)
        if let http = resp as? HTTPURLResponse, http.statusCode != 200 {
            throw OpenSkyError.httpError(http.statusCode)
        }

        return try parseStates(data: data, userLat: userLat, userLon: userLon,
                               radiusKm: radiusKm, hideGround: hideGround)
    }

    // MARK: – Token

    private func validToken(clientId: String, clientSecret: String) async throws -> String {
        if let t = accessToken, Date() < tokenExpiry { return t }
        return try await fetchToken(clientId: clientId, clientSecret: clientSecret)
    }

    private func fetchToken(clientId: String, clientSecret: String) async throws -> String {
        let url = URL(string: "https://auth.opensky-network.org/auth/realms/opensky-network/protocol/openid-connect/token")!
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let body = "grant_type=client_credentials&client_id=\(clientId)&client_secret=\(clientSecret)"
        req.httpBody = body.data(using: .utf8)

        let (data, _) = try await session.data(for: req)
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let token = json["access_token"] as? String,
              let expiresIn = json["expires_in"] as? Int
        else { throw OpenSkyError.parseError }

        accessToken = token
        tokenExpiry = Date().addingTimeInterval(Double(expiresIn) - 60)
        return token
    }

    func invalidateToken() {
        accessToken = nil
        tokenExpiry = .distantPast
    }

    // MARK: – Parse

    private func parseStates(data: Data, userLat: Double, userLon: Double,
                             radiusKm: Double, hideGround: Bool) throws -> [FlightData] {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw OpenSkyError.parseError
        }
        guard let states = json["states"] as? [[Any?]] else {
            return []   // "states": null means no aircraft in bbox
        }

        var results: [FlightData] = []
        let fetchTime = Date()

        for state in states {
            guard state.count >= 11 else { continue }
            guard let lon = state[5] as? Double, let lat = state[6] as? Double else { continue }

            let icao = (state[0] as? String) ?? ""
            var callsign = (state[1] as? String)?.trimmingCharacters(in: .whitespaces) ?? ""
            if callsign.isEmpty { callsign = icao.uppercased() }

            let onGround = (state[8] as? Bool) ?? false
            if hideGround && onGround { continue }

            let dist = haversineKm(userLat, userLon, lat, lon)
            guard dist <= radiusKm else { continue }

            let altM    = state[7]  as? Double
            let velMs   = (state[9]  as? Double) ?? 0
            let track   = (state[10] as? Double) ?? 0
            let vertMs  = state[11] as? Double
            let country = (state[2]  as? String) ?? ""

            let flight = FlightData(
                id: icao.lowercased(),
                callsign: callsign,
                country: country,
                lat: lat, lon: lon,
                altM: altM,
                onGround: onGround,
                velMs: velMs, track: track, vertMs: vertMs,
                distKm: dist,
                bearing: bearingDeg(userLat, userLon, lat, lon),
                fetchedAt: fetchTime
            )
            results.append(flight)
        }

        results.sort { $0.distKm < $1.distKm }
        return results
    }

}
