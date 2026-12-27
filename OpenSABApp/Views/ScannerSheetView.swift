import OpenSABCore
import SwiftUI

struct ScannerSheetView: View {
    @ObservedObject var app: AppCoordinator
    @Environment(\.dismiss) private var dismiss
    @State private var showAllDevices = false

    var body: some View {
        NavigationStack {
            List {
                Toggle("Show all BLE devices (debug)", isOn: $showAllDevices)
                    .onChange(of: showAllDevices) { newValue in
                        app.scanner.includeUnfilteredResults = newValue
                        app.scanner.stopScan()
                        app.scanner.startScan()
                    }

                Section("Nearby Peripherals") {
                    if app.scanner.discoveredDevices.isEmpty {
                        Text("Scanning for Honda SAB Bluetooth...")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(app.scanner.discoveredDevices) { device in
                            Button {
                                dismiss()
                                Task { await app.connect(to: device) }
                            } label: {
                                HStack {
                                    VStack(alignment: .leading) {
                                        Text(device.name)
                                            .font(.headline)
                                        Text(device.id)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if device.isSabCompatible {
                                        Text("SAB")
                                            .font(.caption2.bold())
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(.blue.opacity(0.15), in: Capsule())
                                    }
                                    Text("\(device.rssi) dBm")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Select Honda Scooter")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Close") {
                        app.scanner.stopScan()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(app.scanner.isScanning ? "Stop" : "Scan") {
                        if app.scanner.isScanning {
                            app.scanner.stopScan()
                        } else {
                            app.scanner.startScan()
                        }
                    }
                }
            }
            .onAppear { app.scanner.startScan() }
            .onDisappear { app.scanner.stopScan() }
        }
    }
}
