import OpenSABCore
import SwiftUI
import UIKit

struct BikeDashboardView: View {
    @ObservedObject var app: AppCoordinator
    @State private var showLogs = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    connectionBanner
                    clusterMirrorCard
                    handlebarControlPad
                    if showLogs {
                        logPanel
                    }
                }
                .padding()
            }
            .navigationTitle("OpenSAB")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(showLogs ? "Hide Logs" : "Logs") {
                        showLogs.toggle()
                    }
                }
            }
        }
    }

    private var connectionBanner: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(app.sessionState.vehicle?.displayName ?? "No Scooter Connected")
                    .font(.headline)
                Text(app.sessionState.step.rawValue)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if app.sessionState.step == .connected {
                Button("Disconnect", role: .destructive) {
                    Task { await app.disconnect() }
                }
                .buttonStyle(.bordered)
            } else {
                Button("Scan BLE") {
                    app.isScannerPresented = true
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding()
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
    }

    private var clusterMirrorCard: some View {
        VStack(spacing: 12) {
            HStack {
                Text(app.mirrorState.header)
                    .font(.caption.bold())
                    .textCase(.uppercase)
                    .foregroundStyle(.white.opacity(0.8))
                Spacer()
                Text(app.sessionState.dashboardMode == .sabMode ? "SAB" : "HU")
                    .font(.caption2.bold())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(.white.opacity(0.15), in: Capsule())
                    .foregroundStyle(.white)
            }

            Image(systemName: sfSymbol(for: app.mirrorState.activeCategory))
                .font(.system(size: 44))
                .foregroundStyle(.white)
                .padding(.top, 4)

            Text(app.mirrorState.line1)
                .font(.title2.bold())
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)

            Text(app.mirrorState.line2)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.75))
                .multilineTextAlignment(.center)
                .padding(.bottom, 6)
        }
        .frame(maxWidth: .infinity)
        .padding(20)
        .background(
            app.mirrorState.isPopup ? Color.red.gradient : Color.black.gradient,
            in: RoundedRectangle(cornerRadius: 20)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .strokeBorder(.white.opacity(0.15), lineWidth: 1)
        )
    }

    private var handlebarControlPad: some View {
        VStack(spacing: 12) {
            Text("Handlebar Mirror Controls")
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack(spacing: 16) {
                controlButton(title: "Back", systemImage: "arrow.uturn.backward", fn: .back)
                controlButton(title: "Prev", systemImage: "chevron.up", fn: .previous)
                controlButton(title: "Next", systemImage: "chevron.down", fn: .next)
                controlButton(title: "Select", systemImage: "checkmark.circle", fn: .select)
            }

            if app.sessionState.step == .connected {
                Button("Request SAB Mode") {
                    Task { await app.requestSabMode() }
                }
                .buttonStyle(.bordered)
                .font(.footnote)
            }
        }
        .padding()
        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    private func controlButton(title: String, systemImage: String, fn: FunctionId) -> some View {
        Button {
            Task { await app.sendButtonFromMirror(fn) }
        } label: {
            VStack(spacing: 6) {
                Image(systemName: systemImage)
                    .font(.title3)
                Text(title)
                    .font(.caption2)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
        }
        .buttonStyle(.bordered)
    }

    private var logPanel: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("BLE & Protocol Log")
                .font(.caption.bold())
            ForEach(app.logs.prefix(30), id: \.self) { line in
                Text(line)
                    .font(.system(.caption2, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
    }

    private func sfSymbol(for category: ClusterMenuCategory) -> String {
        switch category {
        case .navigation: return "arrow.triangle.turn.up.right.diamond.fill"
        case .music: return "music.note"
        case .weather: return "cloud.sun.fill"
        case .garage: return "door.garage.closed"
        case .ride: return "speedometer"
        }
    }
}
