import OpenSABCore
import SwiftUI

struct RidesGarageView: View {
    @ObservedObject var app: AppCoordinator
    @State private var showAddWebhook = false
    @State private var newHookName = ""
    @State private var newHookUrl = ""

    var body: some View {
        NavigationStack {
            List {
                Section("Weather (Open-Meteo)") {
                    if let w = app.weather {
                        HStack {
                            Text("\(w.formattedTemp) • \(w.summary)")
                            Spacer()
                            Text(String(format: "%.0f km/h", w.windSpeedKmh))
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        Button("Fetch Local Weather") {
                            Task { await app.refreshWeather(force: true) }
                        }
                    }
                }

                Section("Garage Webhooks") {
                    if app.garageWebhooks.isEmpty {
                        Text("No webhooks configured").foregroundStyle(.secondary)
                    } else {
                        ForEach(app.garageWebhooks) { hook in
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(hook.name).font(.headline)
                                    Text(hook.urlString).font(.caption2).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button("Open") {
                                    Task { await app.triggerWebhook(hook) }
                                }
                                .buttonStyle(.borderedProminent)
                            }
                        }
                        .onDelete { idx in
                            app.garageWebhooks.remove(atOffsets: idx)
                        }
                    }
                    Button("Add Garage Webhook") {
                        showAddWebhook = true
                    }
                }

                Section("Ride Log") {
                    HStack {
                        Text(app.locationService.isRecording ? "Recording Ride..." : "Recorder Idle")
                        Spacer()
                        Button(app.locationService.isRecording ? "Stop" : "Start") {
                            if app.locationService.isRecording {
                                app.locationService.stopRecording()
                            } else {
                                app.locationService.startRecording()
                            }
                        }
                        .buttonStyle(.bordered)
                    }

                    ForEach(app.locationService.savedRides) { ride in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(ride.title).font(.headline)
                                Text(String(format: "%.2f km • %.0f km/h max", ride.distanceKm, ride.maxSpeedKmh))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            ShareLink(
                                item: RideRecorder.exportGpx(for: ride),
                                preview: SharePreview("\(ride.title).gpx")
                            ) {
                                Image(systemName: "square.and.arrow.up")
                            }
                        }
                    }
                }
            }
            .navigationTitle("Rides & Garage")
            .alert("New Garage Webhook", isPresented: $showAddWebhook) {
                TextField("Name (e.g. Box Casa)", text: $newHookName)
                TextField("https://...", text: $newHookUrl)
                Button("Add") {
                    guard !newHookName.isEmpty, !newHookUrl.isEmpty else { return }
                    app.garageWebhooks.append(GarageWebhook(name: newHookName, urlString: newHookUrl))
                    newHookName = ""
                    newHookUrl = ""
                }
                Button("Cancel", role: .cancel) {}
            }
        }
    }
}
