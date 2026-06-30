import SwiftUI
import AppKit
import CoreLocation
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject var state: AppState
    @Environment(\.dismiss) var dismiss

    @State private var credentialError: String?

    var body: some View {
        Form {
            locationSection
            radarSection
            displaySection
            filterSection
            credentialsSection
        }
        .formStyle(.grouped)
        .frame(minWidth: 420, minHeight: 480)
        .navigationTitle("Settings")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") {
                    state.applySettingsChange()
                    dismiss()
                }
                .keyboardShortcut(.return)
            }
        }
        .alert("Credentials Error",
               isPresented: Binding(get: { credentialError != nil },
                                    set: { if !$0 { credentialError = nil } })) {
            Button("OK") { credentialError = nil }
        } message: {
            Text(credentialError ?? "")
        }
    }

    // MARK: – Location

    private var locationSection: some View {
        Section("Location") {
            Toggle("Use Current Location", isOn: $state.useAutoLoc)
                .onChange(of: state.useAutoLoc) { _, on in
                    if on {
                        state.locationManager.requestWhenInUse()
                        state.locationManager.startUpdating()
                    } else {
                        state.locationManager.stopUpdating()
                    }
                }

            if state.useAutoLoc {
                if let coord = state.locationManager.coordinate {
                    LabeledContent("Current Position") {
                        Text(String(format: "%.4f, %.4f", coord.latitude, coord.longitude))
                            .font(.system(.body, design: .monospaced))
                            .foregroundColor(.secondary)
                    }
                } else {
                    LabeledContent("Status") {
                        Text(authStatusLabel).foregroundColor(.secondary)
                    }
                }
            } else {
                labeledField("Latitude") {
                    TextField("e.g. 37.3382", value: $state.savedLat, format: .number)
                }
                labeledField("Longitude") {
                    TextField("e.g. -121.8863", value: $state.savedLon, format: .number)
                }
            }
        }
    }

    private var authStatusLabel: String {
        switch state.locationManager.authStatus {
        case .notDetermined:     return "Not requested yet"
        case .restricted:        return "Restricted"
        case .denied:            return "Denied in Privacy settings"
        case .authorized, .authorizedAlways: return "Authorised (waiting…)"
        @unknown default:        return "Unknown"
        }
    }

    // MARK: – Radar

    private var radarSection: some View {
        Section("Radar") {
            Picker("Radius", selection: $state.radiusKm) {
                Text("25 km").tag(25.0)
                Text("50 km").tag(50.0)
                Text("100 km").tag(100.0)
                Text("200 km").tag(200.0)
            }
            .pickerStyle(.segmented)

            labeledField("Elevation") {
                HStack(spacing: 4) {
                    TextField("0", value: $state.elevationFt, format: .number)
                    Text("ft").foregroundColor(.secondary)
                }
            }
        }
    }

    // MARK: – Display

    private var displaySection: some View {
        Section("Display") {
            Toggle("Show Callsign Labels", isOn: $state.showLabels)
            Toggle("Imperial Units (ft, mi, kts)", isOn: $state.useImperial)
        }
    }

    // MARK: – Filter

    private var filterSection: some View {
        Section("Show Aircraft") {
            FilterToggle("Ground",        category: .ground,      icon: "airplane.arrival")
            FilterToggle("Climbing",      category: .climbing,    icon: "arrow.up.right")
            FilterToggle("Descending",    category: .descending,  icon: "arrow.down.right")
            FilterToggle("High Altitude", category: .highAlt,     icon: "cloud")
            FilterToggle("Low Altitude",  category: .lowAlt,      icon: "building.2")
        }
    }

    // MARK: – Credentials

    private var credentialsSection: some View {
        Section("OpenSky Account (optional — enables 30s refresh)") {
            LabeledContent("Status") {
                Text(state.username.isEmpty ? "Anonymous (4 min interval)" : "Authenticated (30s interval)")
                    .foregroundColor(state.username.isEmpty ? .secondary : .green)
            }

            Button("Load credentials.json…") {
                pickCredentialsFile()
            }

            if !state.username.isEmpty {
                Button("Clear Credentials", role: .destructive) {
                    state.username = ""
                    state.password = ""
                }
            }
        }
    }

    // MARK: – Helpers

    @ViewBuilder
    private func labeledField<F: View>(_ label: String, @ViewBuilder field: () -> F) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.caption).foregroundColor(.secondary)
            field()
                .textFieldStyle(.roundedBorder)
        }
    }

    private func pickCredentialsFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.message = "Select your OpenSky credentials.json"
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            loadCredentials(url: url)
        }
    }

    private func loadCredentials(url: URL) {
        do {
            let data = try Data(contentsOf: url)
            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let id  = json["clientId"]     as? String, !id.isEmpty,
                  let sec = json["clientSecret"]  as? String, !sec.isEmpty
            else {
                credentialError = "credentials.json must contain \"clientId\" and \"clientSecret\" string fields."
                return
            }
            state.username = id
            state.password = sec
        } catch {
            credentialError = error.localizedDescription
        }
    }
}

private struct FilterToggle: View {
    let label: String
    let category: FilterSet
    let icon: String
    @EnvironmentObject var state: AppState

    init(_ label: String, category: FilterSet, icon: String) {
        self.label = label
        self.category = category
        self.icon = icon
    }

    var body: some View {
        let isOn = Binding(
            get: { state.filterSet.contains(category) },
            set: { on in
                if on { state.filterRaw |= category.rawValue }
                else  { state.filterRaw &= ~category.rawValue }
            }
        )
        Toggle(isOn: isOn) {
            Label(label, systemImage: icon)
        }
    }
}
