import Foundation

public enum NavigationManeuver: Equatable, Sendable {
    case straight
    case depart
    case arrive
    case arriveLeft
    case arriveRight
    case turnLeft
    case turnRight
    case slightLeft
    case slightRight
    case sharpLeft
    case sharpRight
    case uturn
    case uturnLeft
    case forkLeft
    case forkRight
    case rampLeft
    case rampRight
    case merge
    case roundabout(exit: Int)
    case ferry

    public var iconId: IconId {
        switch self {
        case .straight: return .daTurnStraight
        case .depart: return .daTurnDepart
        case .arrive: return .daTurnArrive
        case .arriveLeft: return .daTurnArriveLeft
        case .arriveRight: return .daTurnArriveRight
        case .turnLeft: return .daTurnLeft
        case .turnRight: return .daTurnRight
        case .slightLeft: return .daTurnSlightLeft
        case .slightRight: return .daTurnSlightRight
        case .sharpLeft: return .daTurnSharpLeft
        case .sharpRight: return .daTurnSharpRight
        case .uturn: return .daTurnUturn
        case .uturnLeft: return .daTurnUturnLeft
        case .forkLeft: return .daTurnForkLeft
        case .forkRight: return .daTurnForkRight
        case .rampLeft: return .daTurnRampLeft
        case .rampRight: return .daTurnRampRight
        case .merge: return .daTurnGenericMerge
        case .roundabout(let exit):
            switch exit {
            case 1: return .daTurnRoundabout1
            case 2: return .daTurnRoundabout2
            case 3: return .daTurnRoundabout3
            case 4: return .daTurnRoundabout4
            case 5: return .daTurnRoundabout5
            case 6: return .daTurnRoundabout6
            case 7: return .daTurnRoundabout7
            case 8: return .daTurnRoundabout8
            default: return .daTurnGenericRoundabout
            }
        case .ferry: return .daTurnFerry
        }
    }

    public static func fromInstruction(_ instruction: String) -> NavigationManeuver {
        let lower = instruction.lowercased()
        if lower.contains("roundabout") || lower.contains("rotonda") {
            for exit in 1...8 where lower.contains("\(exit)") {
                return .roundabout(exit: exit)
            }
            return .roundabout(exit: 0)
        }
        if lower.contains("u-turn") || lower.contains("inversione") { return .uturn }
        if lower.contains("sharp left") || lower.contains("stretto a sinistra") { return .sharpLeft }
        if lower.contains("sharp right") || lower.contains("stretto a destra") { return .sharpRight }
        if lower.contains("slight left") || lower.contains("leggermente a sinistra") { return .slightLeft }
        if lower.contains("slight right") || lower.contains("leggermente a destra") { return .slightRight }
        if lower.contains("left") || lower.contains("sinistra") { return .turnLeft }
        if lower.contains("right") || lower.contains("destra") { return .turnRight }
        if lower.contains("arrive") || lower.contains("destination") || lower.contains("arrivo") { return .arrive }
        if lower.contains("merge") || lower.contains("immettiti") { return .merge }
        if lower.contains("ferry") || lower.contains("traghetto") { return .ferry }
        return .straight
    }
}

public struct NavigationGuidanceState: Equatable, Sendable {
    public let isActive: Bool
    public let maneuver: NavigationManeuver
    public let distanceMeters: Double
    public let instruction: String
    public let streetName: String
    public let etaText: String

    public init(
        isActive: Bool,
        maneuver: NavigationManeuver = .straight,
        distanceMeters: Double = 0,
        instruction: String = "",
        streetName: String = "",
        etaText: String = ""
    ) {
        self.isActive = isActive
        self.maneuver = maneuver
        self.distanceMeters = distanceMeters
        self.instruction = instruction
        self.streetName = streetName
        self.etaText = etaText
    }

    public var formattedDistance: String {
        if distanceMeters >= 1000 {
            return String(format: "%.1f km", distanceMeters / 1000.0)
        }
        let rounded = max(10, Int((distanceMeters / 10.0).rounded() * 10))
        return "\(rounded) m"
    }
}

public struct GeoCoordinate: Equatable, Codable, Sendable {
    public let latitude: Double
    public let longitude: Double
    public let elevation: Double?

    public init(latitude: Double, longitude: Double, elevation: Double? = nil) {
        self.latitude = latitude
        self.longitude = longitude
        self.elevation = elevation
    }

    public func distanceMeters(to other: GeoCoordinate) -> Double {
        let earthRadius = 6_371_000.0
        let dLat = (other.latitude - latitude) * .pi / 180.0
        let dLon = (other.longitude - longitude) * .pi / 180.0
        let lat1 = latitude * .pi / 180.0
        let lat2 = other.latitude * .pi / 180.0
        let a = sin(dLat / 2) * sin(dLat / 2) + cos(lat1) * cos(lat2) * sin(dLon / 2) * sin(dLon / 2)
        let c = 2 * atan2(sqrt(a), sqrt(1 - a))
        return earthRadius * c
    }

    public func bearingDegrees(to other: GeoCoordinate) -> Double {
        let lat1 = latitude * .pi / 180.0
        let lat2 = other.latitude * .pi / 180.0
        let dLon = (other.longitude - longitude) * .pi / 180.0
        let y = sin(dLon) * cos(lat2)
        let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(dLon)
        let deg = atan2(y, x) * 180.0 / .pi
        return (deg + 360.0).truncatingRemainder(dividingBy: 360.0)
    }
}

public enum GpxParser {
    public static func parse(data: Data) -> [GeoCoordinate] {
        let delegate = GpxXmlDelegate()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.parse()
        return delegate.points
    }
}

private final class GpxXmlDelegate: NSObject, XMLParserDelegate {
    var points: [GeoCoordinate] = []
    private var currentLat: Double?
    private var currentLon: Double?
    private var currentEleText = ""
    private var inPoint = false
    private var inEle = false

    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?,
        attributes attributeDict: [String: String]
    ) {
        let tag = elementName.lowercased()
        if tag == "trkpt" || tag == "rtept" || tag == "wpt" {
            if let latStr = attributeDict["lat"], let lonStr = attributeDict["lon"],
               let lat = Double(latStr), let lon = Double(lonStr) {
                currentLat = lat
                currentLon = lon
                currentEleText = ""
                inPoint = true
            }
        } else if tag == "ele", inPoint {
            inEle = true
            currentEleText = ""
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if inEle {
            currentEleText += string
        }
    }

    func parser(
        _ parser: XMLParser,
        didEndElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?
    ) {
        let tag = elementName.lowercased()
        if tag == "ele" {
            inEle = false
        } else if (tag == "trkpt" || tag == "rtept" || tag == "wpt"), inPoint {
            if let lat = currentLat, let lon = currentLon {
                let ele = Double(currentEleText.trimmingCharacters(in: .whitespacesAndNewlines))
                points.append(GeoCoordinate(latitude: lat, longitude: lon, elevation: ele))
            }
            inPoint = false
            currentLat = nil
            currentLon = nil
        }
    }
}

/// Follows a GPX waypoint sequence and emits cluster turn/bearing guidance.
public final class GpxRouteFollower {
    public private(set) var waypoints: [GeoCoordinate]
    public private(set) var currentIndex: Int = 0
    private let arrivalThresholdMeters: Double

    public init(waypoints: [GeoCoordinate], arrivalThresholdMeters: Double = 30.0) {
        self.waypoints = waypoints
        self.arrivalThresholdMeters = arrivalThresholdMeters
    }

    public func update(location: GeoCoordinate) -> NavigationGuidanceState {
        guard !waypoints.isEmpty else {
            return NavigationGuidanceState(isActive: false)
        }
        while currentIndex < waypoints.count - 1 &&
              location.distanceMeters(to: waypoints[currentIndex]) <= arrivalThresholdMeters {
            currentIndex += 1
        }

        let target = waypoints[currentIndex]
        let dist = location.distanceMeters(to: target)
        let isLast = currentIndex == waypoints.count - 1

        if isLast && dist <= arrivalThresholdMeters {
            return NavigationGuidanceState(
                isActive: true,
                maneuver: .arrive,
                distanceMeters: 0,
                instruction: "Arrived at destination",
                streetName: "GPX End",
                etaText: "0 min"
            )
        }

        let maneuver: NavigationManeuver
        if currentIndex + 1 < waypoints.count {
            let b1 = location.bearingDegrees(to: target)
            let b2 = target.bearingDegrees(to: waypoints[currentIndex + 1])
            let delta = ((b2 - b1 + 540).truncatingRemainder(dividingBy: 360)) - 180
            switch delta {
            case -25...25: maneuver = .straight
            case 25..<65: maneuver = .slightRight
            case 65..<135: maneuver = .turnRight
            case 135...: maneuver = .sharpRight
            case -65 ..< -25: maneuver = .slightLeft
            case -135 ..< -65: maneuver = .turnLeft
            default: maneuver = .sharpLeft
            }
        } else {
            maneuver = .straight
        }

        return NavigationGuidanceState(
            isActive: true,
            maneuver: maneuver,
            distanceMeters: dist,
            instruction: "GPX WP \(currentIndex + 1)/\(waypoints.count)",
            streetName: String(format: "%.0f°", location.bearingDegrees(to: target)),
            etaText: "\(waypoints.count - currentIndex) pts"
        )
    }
}
