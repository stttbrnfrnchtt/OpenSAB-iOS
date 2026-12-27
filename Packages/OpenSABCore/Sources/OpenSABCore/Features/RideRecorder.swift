import Foundation

public struct RidePoint: Codable, Equatable, Sendable {
    public let latitude: Double
    public let longitude: Double
    public let altitudeMeters: Double
    public let speedMps: Double
    public let timestamp: Date

    public init(
        latitude: Double,
        longitude: Double,
        altitudeMeters: Double = 0,
        speedMps: Double = 0,
        timestamp: Date = Date()
    ) {
        self.latitude = latitude
        self.longitude = longitude
        self.altitudeMeters = altitudeMeters
        self.speedMps = speedMps
        self.timestamp = timestamp
    }

    public var coordinate: GeoCoordinate {
        GeoCoordinate(latitude: latitude, longitude: longitude, elevation: altitudeMeters)
    }
}

public struct RideRecord: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let title: String
    public let startedAt: Date
    public let endedAt: Date
    public let distanceMeters: Double
    public let maxSpeedKmh: Double
    public let elevationGainMeters: Double
    public let points: [RidePoint]

    public init(
        id: UUID = UUID(),
        title: String,
        startedAt: Date,
        endedAt: Date,
        distanceMeters: Double,
        maxSpeedKmh: Double,
        elevationGainMeters: Double,
        points: [RidePoint]
    ) {
        self.id = id
        self.title = title
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.distanceMeters = distanceMeters
        self.maxSpeedKmh = maxSpeedKmh
        self.elevationGainMeters = elevationGainMeters
        self.points = points
    }

    public var durationSeconds: TimeInterval {
        max(0, endedAt.timeIntervalSince(startedAt))
    }

    public var distanceKm: Double {
        distanceMeters / 1000.0
    }
}

public final class RideRecorder {
    public private(set) var isRecording = false
    public private(set) var startedAt: Date?
    public private(set) var points: [RidePoint] = []
    public private(set) var distanceMeters: Double = 0
    public private(set) var maxSpeedKmh: Double = 0
    public private(set) var elevationGainMeters: Double = 0

    public init() {}

    public func start(at date: Date = Date()) {
        isRecording = true
        startedAt = date
        points = []
        distanceMeters = 0
        maxSpeedKmh = 0
        elevationGainMeters = 0
    }

    public func record(point: RidePoint) {
        guard isRecording else { return }
        if let last = points.last {
            distanceMeters += last.coordinate.distanceMeters(to: point.coordinate)
            let altDelta = point.altitudeMeters - last.altitudeMeters
            if altDelta > 0 {
                elevationGainMeters += altDelta
            }
        }
        let speedKmh = max(0, point.speedMps * 3.6)
        if speedKmh > maxSpeedKmh {
            maxSpeedKmh = speedKmh
        }
        points.append(point)
    }

    public func stop(title: String? = nil, at date: Date = Date()) -> RideRecord? {
        guard isRecording, let start = startedAt else { return nil }
        isRecording = false
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        let resolvedTitle = title ?? "Ride \(formatter.string(from: start))"
        return RideRecord(
            title: resolvedTitle,
            startedAt: start,
            endedAt: date,
            distanceMeters: distanceMeters,
            maxSpeedKmh: maxSpeedKmh,
            elevationGainMeters: elevationGainMeters,
            points: points
        )
    }

    public static func exportGpx(for ride: RideRecord) -> String {
        let iso = ISO8601DateFormatter()
        var lines: [String] = [
            "<?xml version=\"1.0\" encoding=\"UTF-8\"?>",
            "<gpx version=\"1.1\" creator=\"OpenSAB-iOS\" xmlns=\"http://www.topografix.com/GPX/1/1\">",
            "  <trk>",
            "    <name>\(escapeXml(ride.title))</name>",
            "    <trkseg>"
        ]
        for pt in ride.points {
            lines.append("      <trkpt lat=\"\(pt.latitude)\" lon=\"\(pt.longitude)\">")
            lines.append("        <ele>\(String(format: "%.1f", pt.altitudeMeters))</ele>")
            lines.append("        <time>\(iso.string(from: pt.timestamp))</time>")
            lines.append("      </trkpt>")
        }
        lines.append("    </trkseg>")
        lines.append("  </trk>")
        lines.append("</gpx>")
        return lines.joined(separator: "\n")
    }

    private static func escapeXml(_ raw: String) -> String {
        raw
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
    }
}
