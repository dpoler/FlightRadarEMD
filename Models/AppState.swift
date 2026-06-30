import SwiftUI
import Combine

private let authInterval: TimeInterval = 30
private let anonInterval: TimeInterval = 240

enum AppMode: String, CaseIterable {
    case radar = "Radar"
    case list  = "List"
    case stats = "Stats"
}

struct FilterSet: OptionSet {
    let rawValue: Int
    static let ground     = FilterSet(rawValue: 1 << 0)
    static let climbing   = FilterSet(rawValue: 1 << 1)
    static let descending = FilterSet(rawValue: 1 << 2)
    static let highAlt    = FilterSet(rawValue: 1 << 3)
    static let lowAlt     = FilterSet(rawValue: 1 << 4)
    static let all: FilterSet = [.ground, .climbing, .descending, .highAlt, .lowAlt]
}

private let ud = UserDefaults.standard

@MainActor
class AppState: ObservableObject {
    // ── View state ──
    @Published var mode: AppMode = .radar
    @Published var selectedID: String? = nil

    // ── Flight data ──
    @Published var flights: [FlightData] = []

    // ── Fetch state ──
    @Published var isFetching = false
    @Published var lastFetchDate: Date?
    @Published var fetchError: String?

    // ── Settings (UserDefaults-backed via didSet) ──
    @Published var radiusKm: Double {
        didSet { ud.set(radiusKm, forKey: "radiusKm") }
    }
    @Published var useImperial: Bool {
        didSet { ud.set(useImperial, forKey: "useImperial") }
    }
    @Published var showLabels: Bool {
        didSet { ud.set(showLabels, forKey: "showLabels") }
    }
    @Published var elevationFt: Double {
        didSet { ud.set(elevationFt, forKey: "elevationFt") }
    }
    @Published var filterRaw: Int {
        didSet { ud.set(filterRaw, forKey: "filterRaw") }
    }
    @Published var savedLat: Double {
        didSet { ud.set(savedLat, forKey: "savedLat") }
    }
    @Published var savedLon: Double {
        didSet { ud.set(savedLon, forKey: "savedLon") }
    }
    @Published var useAutoLoc: Bool {
        didSet { ud.set(useAutoLoc, forKey: "useAutoLoc") }
    }
    @Published var username: String {
        didSet { ud.set(username, forKey: "username") }
    }
    @Published var password: String {
        didSet { ud.set(password, forKey: "password") }
    }

    var filterSet: FilterSet {
        get { FilterSet(rawValue: filterRaw) }
        set { filterRaw = newValue.rawValue }
    }

    // ── Sub-objects ──
    let locationManager = LocationManager()
    let stats = StatsModel()

    var userLat: Double { useAutoLoc ? (locationManager.coordinate?.latitude  ?? savedLat) : savedLat }
    var userLon: Double { useAutoLoc ? (locationManager.coordinate?.longitude ?? savedLon) : savedLon }

    private var fetchTimer: Timer?
    private var fetchTask: Task<Void, Never>?

    init() {
        let defFilter = ud.object(forKey: "filterRaw") == nil ? FilterSet.all.rawValue : ud.integer(forKey: "filterRaw")
        radiusKm    = ud.object(forKey: "radiusKm")    == nil ? 50    : ud.double(forKey: "radiusKm")
        useImperial = ud.bool(forKey: "useImperial")
        showLabels  = ud.object(forKey: "showLabels")  == nil ? true  : ud.bool(forKey: "showLabels")
        elevationFt = ud.double(forKey: "elevationFt")
        filterRaw   = defFilter
        savedLat    = ud.object(forKey: "savedLat")    == nil ? 37.3382   : ud.double(forKey: "savedLat")
        savedLon    = ud.object(forKey: "savedLon")    == nil ? -121.8863 : ud.double(forKey: "savedLon")
        useAutoLoc  = ud.object(forKey: "useAutoLoc")  == nil ? true  : ud.bool(forKey: "useAutoLoc")
        username     = ud.string(forKey: "username")     ?? ""
        password     = ud.string(forKey: "password")     ?? ""

        if useAutoLoc { locationManager.requestWhenInUse() }
    }

    // MARK: – Lifecycle

    func start() {
        scheduleFetch()
        if useAutoLoc { locationManager.startUpdating() }
        triggerFetch()
    }

    func stop() {
        fetchTimer?.invalidate()
        fetchTask?.cancel()
        locationManager.stopUpdating()
    }

    // MARK: – Fetch

    private func scheduleFetch() {
        fetchTimer?.invalidate()
        let interval = username.isEmpty ? anonInterval : authInterval
        fetchTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in self?.triggerFetch() }
        }
    }

    func triggerFetch() {
        fetchTask?.cancel()
        fetchTask = Task { await runFetch() }
    }

    private func runFetch() async {
        guard !isFetching else { return }
        isFetching = true
        fetchError = nil
        do {
            let result = try await OpenSkyService.shared.fetch(
                userLat: userLat, userLon: userLon,
                radiusKm: radiusKm,
                username: username.isEmpty ? nil : username,
                password: password.isEmpty ? nil : password,
                hideGround: !filterSet.contains(.ground)
            )
            // Only replace flights when the API returns data; an empty response
            // often indicates a transient rate-limit or API hiccup, not a real sky clear.
            if !result.isEmpty { flights = result }
            lastFetchDate = Date()
            stats.recordFetch(flights: result, ok: true)
        } catch {
            fetchError = error.localizedDescription
            stats.recordFetch(flights: [], ok: false)
        }
        isFetching = false
    }

    // MARK: – Helpers

    var selectedFlight: FlightData? {
        guard let id = selectedID else { return nil }
        return flights.first { $0.id == id }
    }

    func visibleFlights(elevationFt: Double = 0) -> [FlightData] {
        flights.filter { f in
            switch f.category(elevationFt: elevationFt) {
            case .ground:     return filterSet.contains(.ground)
            case .climbing:   return filterSet.contains(.climbing)
            case .descending: return filterSet.contains(.descending)
            case .highAlt:    return filterSet.contains(.highAlt)
            case .lowAlt:     return filterSet.contains(.lowAlt)
            }
        }
    }

    func applySettingsChange() {
        Task { await OpenSkyService.shared.invalidateToken() }
        scheduleFetch()
        triggerFetch()
    }

    // MARK: – Unit formatting

    func distanceLabel(_ km: Double) -> String {
        useImperial ? String(format: "%.0f mi", km * 0.621371) : String(format: "%.0f km", km)
    }

    func altitudeLabel(_ ft: Double) -> String {
        useImperial ? String(format: "%.0f ft", ft) : String(format: "%.0f m", ft / 3.28084)
    }

    func speedLabel(_ kts: Double) -> String {
        useImperial ? String(format: "%.0f kts", kts) : String(format: "%.0f km/h", kts * 1.852)
    }
}
