import SwiftUI

struct ContentView: View {
    @ObservedObject var app: AppCoordinator

    var body: some View {
        TabView {
            BikeDashboardView(app: app)
                .tabItem {
                    Label("Bike", systemImage: "scooter")
                }

            NavigationTabView(app: app)
                .tabItem {
                    Label("Navigate", systemImage: "map")
                }

            RidesGarageView(app: app)
                .tabItem {
                    Label("Rides & Garage", systemImage: "road.lanes")
                }

            SettingsView(app: app)
                .tabItem {
                    Label("Settings", systemImage: "gearshape")
                }
        }
        .sheet(isPresented: $app.isScannerPresented) {
            ScannerSheetView(app: app)
        }
    }
}
