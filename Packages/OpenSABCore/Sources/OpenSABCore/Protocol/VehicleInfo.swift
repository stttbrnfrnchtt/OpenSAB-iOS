import Foundation

public enum SwitchType: UInt8, Sendable {
    case reserved = 0x00
    case typeA = 0x01
    case typeB = 0x02
    case unknown = 0xFF

    public static func from(code: UInt8) -> SwitchType {
        SwitchType(rawValue: code) ?? .unknown
    }
}

public enum DestinationId: UInt8, Sendable {
    case `default` = 0
    case eu = 1
    case germany = 2
    case france = 3
    case america = 4
    case california = 5
    case japan = 6
    case australia = 7
    case brazil = 8
    case mexico = 9
    case southKorea = 10
    case canada = 11
    case switzerland = 12
    case thailand = 13
    case china = 14
    case indonesia = 15
    case india = 16
    case vietnam = 17
    case euType2 = 18
    case franceType2 = 19
    case germanyType2 = 20
    case japanType2 = 21
    case latinAmerica = 22
    case cambodia = 23
    case malaysia = 24
    case myanmar = 25
    case singapore = 26
    case russia = 27
    case taiwan = 28
    case hongKong = 29
    case gulfCountries = 30
    case philippines = 31
    case laos = 32
    case turkey = 33
    case peru = 34
    case unknown = 0xFF

    public var regionCode: String {
        switch self {
        case .default: return "DEFAULT"
        case .eu: return "ED"
        case .germany: return "G"
        case .france: return "F"
        case .america: return "A"
        case .california: return "AC"
        case .japan: return "J"
        case .australia: return "U"
        case .brazil: return "BR"
        case .mexico: return "MX"
        case .southKorea: return "KO"
        case .canada: return "CM"
        case .switzerland: return "SW"
        case .thailand: return "TH"
        case .china: return "CH"
        case .indonesia: return "IN"
        case .india: return "ID"
        case .vietnam: return "V"
        case .euType2: return "ED2"
        case .franceType2: return "F2"
        case .germanyType2: return "G2"
        case .japanType2: return "J2"
        case .latinAmerica: return "3LS"
        case .cambodia: return "CA"
        case .malaysia: return "MA"
        case .myanmar: return "MM"
        case .singapore: return "SI"
        case .russia: return "RU"
        case .taiwan: return "FO"
        case .hongKong: return "HK"
        case .gulfCountries: return "GS"
        case .philippines: return "PH"
        case .laos: return "LO"
        case .turkey: return "TU"
        case .peru: return "PE"
        case .unknown: return "UNKNOWN"
        }
    }

    public static func from(code: UInt8) -> DestinationId {
        DestinationId(rawValue: code) ?? .unknown
    }
}

public struct FirmwareVersion: Equatable, Sendable {
    public let major: String
    public let minor: String

    public var versionString: String { "\(major).\(minor)" }

    public init(major: String, minor: String) {
        self.major = major
        self.minor = minor
    }
}

public enum FirmwareVersionParser {
    public static func parse(_ bytes: Data?) -> FirmwareVersion? {
        guard let bytes, bytes.count >= 2 else { return nil }
        let majorStr = String(format: "%02d", bytes[0])
        let minorStr = String(format: "%02d", bytes[1])
        return FirmwareVersion(major: majorStr, minor: minorStr)
    }
}

public enum VehicleInfoParsers {
    public static func parseSingleByte(_ bytes: Data?) -> Int {
        guard let bytes, let first = bytes.first else { return 0 }
        return Int(first)
    }

    /// Series code is a little-endian 16-bit value: `[0x36, 0x05]` -> `"0536"`.
    public static func parseSeriesCode(_ bytes: Data?) -> String {
        guard let bytes, bytes.count == 2 else { return "" }
        let value = UInt16(bytes[0]) | (UInt16(bytes[1]) << 8)
        return String(format: "%04X", value)
    }
}

public struct VehicleInformation: Equatable, Sendable {
    public let vehicleType: Int
    public let displayCapability: Data
    public let switchType: SwitchType
    public let categoryId: Int
    public let seriesCode: String
    public let destinationId: DestinationId

    public init(
        vehicleType: Int,
        displayCapability: Data,
        switchType: SwitchType,
        categoryId: Int,
        seriesCode: String,
        destinationId: DestinationId
    ) {
        self.vehicleType = vehicleType
        self.displayCapability = displayCapability
        self.switchType = switchType
        self.categoryId = categoryId
        self.seriesCode = seriesCode
        self.destinationId = destinationId
    }
}

public enum ClusterDisplay: String, Codable, CaseIterable, Sendable {
    case color
    case monochrome
}

public struct VehicleCapabilities: Equatable, Sendable {
    public let clusterDisplay: ClusterDisplay

    public var supportsColor: Bool { clusterDisplay == .color }
    public var segmentDisplay: Bool { clusterDisplay == .monochrome }

    public init(clusterDisplay: ClusterDisplay = .color) {
        self.clusterDisplay = clusterDisplay
    }
}

public struct KnownVehicle: Equatable, Sendable {
    public let deviceId: String
    public let displayName: String
    public let vehicleInfo: VehicleInformation
    public let firmwareVersion: FirmwareVersion?
    public let clusterDisplay: ClusterDisplay
    public let connectedAt: Date

    public init(
        deviceId: String,
        displayName: String,
        vehicleInfo: VehicleInformation,
        firmwareVersion: FirmwareVersion?,
        clusterDisplay: ClusterDisplay = .color,
        connectedAt: Date = Date()
    ) {
        self.deviceId = deviceId
        self.displayName = displayName
        self.vehicleInfo = vehicleInfo
        self.firmwareVersion = firmwareVersion
        self.clusterDisplay = clusterDisplay
        self.connectedAt = connectedAt
    }

    public static func defaultVehicleName(seriesCode: String) -> String {
        let trimmed = seriesCode.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Honda Motorcycle" : "Honda \(trimmed)"
    }
}
