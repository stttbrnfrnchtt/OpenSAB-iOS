import MapKit
import SwiftUI
import UniformTypeIdentifiers

struct NavigationTabView: View {
    @ObservedObject var app: AppCoordinator
    @State private var searchText = ""
    @State private var showGpxImporter = false
    @State private var region = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 45.4642, longitude: 9.1900),
        span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
    )

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack {
                    TextField("Search destination (MapKit)...", text: $searchText)
                        .textFieldStyle(.roundedBorder)
                        .onSubmit {
                            Task {
                                await app.navigationEngine.search(
                                    query: searchText,
                                    near: app.locationService.currentLocation?.coordinate
                                )
                            }
                        }

                    Button {
                        showGpxImporter = true
                    } label: {
                        Image(systemName: "doc.badge.plus")
                    }
                    .buttonStyle(.bordered)
                }
                .padding()

                if app.navigationEngine.guidance.isActive {
                    HStack {
                        VStack(alignment: .leading) {
                            Text(app.navigationEngine.guidance.formattedDistance)
                                .font(.headline)
                            Text(app.navigationEngine.guidance.instruction)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Stop", role: .destructive) {
                            app.navigationEngine.stopNavigation()
                        }
                        .buttonStyle(.bordered)
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 8)
                }

                if !app.navigationEngine.searchResults.isEmpty {
                    List(app.navigationEngine.searchResults, id: \.self) { item in
                        Button {
                            Task {
                                await app.navigationEngine.startRoute(
                                    to: item,
                                    from: app.locationService.currentLocation?.coordinate
                                )
                            }
                        } label: {
                            VStack(alignment: .leading) {
                                Text(item.name ?? "Destination").font(.headline)
                                Text(item.placemark.title ?? "").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .frame(maxHeight: 220)
                }

                Map(coordinateRegion: $region, showsUserLocation: true)
                    .ignoresSafeArea(edges: .bottom)
            }
            .navigationTitle("Navigate")
            .fileImporter(
                isPresented: $showGpxImporter,
                allowedContentTypes: [UTType(filenameExtension: "gpx") ?? .xml]
            ) { result in
                if case .success(let url) = result,
                   url.startAccessingSecurityScopedResource() {
                    defer { url.stopAccessingSecurityScopedResource() }
                    if let data = try? Data(contentsOf: url) {
                        app.navigationEngine.startGpxRoute(data: data)
                    }
                }
            }
            .onReceive(app.locationService.$currentLocation) { loc in
                if let coord = loc?.coordinate {
                    region.center = coord
                }
            }
        }
    }
}
