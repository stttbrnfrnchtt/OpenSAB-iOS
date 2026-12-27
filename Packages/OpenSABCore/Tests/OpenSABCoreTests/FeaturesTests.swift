import Foundation
import Testing
@testable import OpenSABCore

@Suite("OpenSAB Features")
struct FeaturesTests {
    @Test func clusterMenuNavigationAndSosCancel() {
        let engine = ClusterMenuEngine()
        engine.garageWebhooks = [GarageWebhook(name: "Box Home", urlString: "https://example.com/open")]

        #expect(engine.selectedCategory == .navigation)
        _ = engine.handle(functionId: .next)
        #expect(engine.selectedCategory == .music)

        _ = engine.handle(functionId: .select)
        #expect(engine.screenMode == .musicLive)
        #expect(engine.handle(functionId: .select) == [.musicPlayPause])

        _ = engine.handle(functionId: .back)
        #expect(engine.screenMode == .mainMenu)

        engine.triggerSosCountdown(secondsLeft: 25)
        #expect(engine.buildMirrorState().isPopup == true)
        let sosEffects = engine.handle(functionId: .back)
        #expect(sosEffects.contains(.cancelSosCountdown))
        #expect(engine.screenMode == .mainMenu)
    }

    @Test func gpxParsingAndRouteFollower() {
        let gpx = """
        <?xml version="1.0" encoding="UTF-8"?>
        <gpx version="1.1">
          <trk><trkseg>
            <trkpt lat="45.4642" lon="9.1900"><ele>120.0</ele></trkpt>
            <trkpt lat="45.4652" lon="9.1900"><ele>125.0</ele></trkpt>
            <trkpt lat="45.4652" lon="9.1915"><ele>130.0</ele></trkpt>
          </trkseg></trk>
        </gpx>
        """
        let points = GpxParser.parse(data: Data(gpx.utf8))
        #expect(points.count == 3)
        #expect(points[0].elevation == 120.0)

        let follower = GpxRouteFollower(waypoints: points, arrivalThresholdMeters: 25.0)
        let state = follower.update(location: GeoCoordinate(latitude: 45.4642, longitude: 9.1900))
        #expect(state.isActive)
        #expect(follower.currentIndex == 1)
    }

    @Test func rideRecorderAndWeatherDecoding() throws {
        let recorder = RideRecorder()
        let t0 = Date(timeIntervalSince1970: 1_000_000)
        recorder.start(at: t0)
        recorder.record(point: RidePoint(latitude: 45.4642, longitude: 9.1900, altitudeMeters: 100, speedMps: 10, timestamp: t0))
        recorder.record(point: RidePoint(latitude: 45.4742, longitude: 9.1900, altitudeMeters: 135, speedMps: 20, timestamp: t0.addingTimeInterval(60)))
        let ride = try #require(recorder.stop(title: "Test Ride", at: t0.addingTimeInterval(60)))

        #expect(ride.distanceKm > 1.0)
        #expect(abs(ride.maxSpeedKmh - 72.0) < 0.1)
        #expect(abs(ride.elevationGainMeters - 35.0) < 0.1)
        let gpx = RideRecorder.exportGpx(for: ride)
        #expect(gpx.contains("<name>Test Ride</name>"))
        #expect(gpx.contains("<trkpt lat=\"45.4642\" lon=\"9.19\">"))

        let json = """
        {"current":{"temperature_2m":22.4,"weather_code":95,"wind_speed_10m":14.2}}
        """
        let weather = try WeatherService.decode(openMeteoData: Data(json.utf8))
        #expect(weather.formattedTemp == "22°C")
        #expect(weather.iconId == .weatherStorm)
    }
}
