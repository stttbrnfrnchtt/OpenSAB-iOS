import Combine
import CoreLocation
import Foundation
import MapKit
import OpenSABCore

@MainActor
public final class MapKitNavigationEngine: ObservableObject {
    @Published public private(set) var searchResults: [MKMapItem] = []
    @Published public private(set) var activeRoute: MKRoute?
    @Published public private(set) var gpxFollower: GpxRouteFollower?
    @Published public private(set) var guidance = NavigationGuidanceState(isActive: false)

    private var stepIndex = 0

    public init() {}

    public func search(query: String, near coordinate: CLLocationCoordinate2D?) async {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        if let coordinate {
            request.region = MKCoordinateRegion(center: coordinate, latitudinalMeters: 50_000, longitudinalMeters: 50_000)
        }
        let search = MKLocalSearch(request: request)
        if let response = try? await search.start() {
            self.searchResults = response.mapItems
        }
    }

    public func startRoute(to destination: MKMapItem, from currentLocation: CLLocationCoordinate2D?) async {
        let request = MKDirections.Request()
        if let currentLocation {
            request.source = MKMapItem(placemark: MKPlacemark(coordinate: currentLocation))
        } else {
            request.source = MKMapItem.forCurrentLocation()
        }
        request.destination = destination
        request.transportType = .automobile

        let directions = MKDirections(request: request)
        guard let response = try? await directions.calculate(), let route = response.routes.first else { return }
        self.gpxFollower = nil
        self.activeRoute = route
        self.stepIndex = 0
        updateStepGuidance(location: currentLocation.map { CLLocation(latitude: $0.latitude, longitude: $0.longitude) })
    }

    public func startGpxRoute(data: Data) {
        let points = GpxParser.parse(data: data)
        guard !points.isEmpty else { return }
        self.activeRoute = nil
        self.gpxFollower = GpxRouteFollower(waypoints: points)
        self.guidance = NavigationGuidanceState(
            isActive: true,
            maneuver: .depart,
            distanceMeters: 0,
            instruction: "GPX Route Loaded",
            streetName: "\(points.count) waypoints",
            etaText: "GPX"
        )
    }

    public func stopNavigation() {
        activeRoute = nil
        gpxFollower = nil
        stepIndex = 0
        guidance = NavigationGuidanceState(isActive: false)
    }

    public func updateLocation(_ location: CLLocation) {
        if let gpxFollower {
            self.guidance = gpxFollower.update(
                location: GeoCoordinate(
                    latitude: location.coordinate.latitude,
                    longitude: location.coordinate.longitude,
                    elevation: location.altitude
                )
            )
            return
        }
        updateStepGuidance(location: location)
    }

    private func updateStepGuidance(location: CLLocation?) {
        guard let route = activeRoute, !route.steps.isEmpty else { return }
        let steps = route.steps
        if let location, stepIndex + 1 < steps.count {
            let nextStep = steps[stepIndex + 1]
            let target = CLLocation(latitude: nextStep.polyline.coordinate.latitude, longitude: nextStep.polyline.coordinate.longitude)
            if location.distance(from: target) < 35 {
                stepIndex += 1
            }
        }
        let currentStep = steps[min(stepIndex, steps.count - 1)]
        let dist: Double
        if let location {
            let target = CLLocation(latitude: currentStep.polyline.coordinate.latitude, longitude: currentStep.polyline.coordinate.longitude)
            dist = max(currentStep.distance, location.distance(from: target))
        } else {
            dist = currentStep.distance
        }
        let minutes = max(1, Int((route.expectedTravelTime / 60.0).rounded()))
        let instr = currentStep.instructions.isEmpty ? "Continue" : currentStep.instructions
        guidance = NavigationGuidanceState(
            isActive: true,
            maneuver: NavigationManeuver.fromInstruction(instr),
            distanceMeters: dist,
            instruction: instr,
            streetName: instr,
            etaText: "\(minutes) min"
        )
    }
}
