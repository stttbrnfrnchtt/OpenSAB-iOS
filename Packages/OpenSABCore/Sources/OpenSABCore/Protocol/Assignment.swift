import Foundation

/// Handlebar functions, numbered as the FunctionNotification byte carries them.
public enum FunctionId: UInt8, CaseIterable, Sendable {
    case previous = 1
    case next = 2
    case back = 3
    case select = 4
    case volumeUp = 5
    case volumeDown = 6
    case volumeMute = 7
    case menu = 8
    case modeSab = 9
    case modeHu = 10
}

/// The 19 canonical colours. 17 are registered as reassignable palette slots;
/// `pureWhite` (0) and `pureBlack` (1) are fixed cluster colours and are not registered.
public enum ColorId: UInt8, CaseIterable, Sendable {
    case pureWhite = 0
    case pureBlack = 1
    case negative = 2
    case positive = 3
    case greenLight = 4
    case green = 5
    case greenDark = 6
    case purpleLight = 7
    case purple = 8
    case purpleDark = 9
    case blueLight = 10
    case blue = 11
    case blueDark = 12
    case orangeLight = 13
    case orange = 14
    case orangeDark = 15
    case greyLight = 16
    case grey = 17
    case greyDark = 18

    public var defaultRgb: (r: UInt8, g: UInt8, b: UInt8) {
        switch self {
        case .pureWhite: return (0xFF, 0xFF, 0xFF)
        case .pureBlack: return (0x00, 0x00, 0x00)
        case .negative: return (0xD6, 0x47, 0x47)
        case .positive: return (0x38, 0xA8, 0x43)
        case .greenLight: return (0x30, 0x9A, 0x87)
        case .green: return (0x24, 0x73, 0x65)
        case .greenDark: return (0x0B, 0x27, 0x22)
        case .purpleLight: return (0x78, 0x46, 0xA3)
        case .purple: return (0x57, 0x32, 0x7A)
        case .purpleDark: return (0x27, 0x16, 0x37)
        case .blueLight: return (0x45, 0x7A, 0xB1)
        case .blue: return (0x34, 0x5C, 0x86)
        case .blueDark: return (0x12, 0x1F, 0x2C)
        case .orangeLight: return (0xD8, 0x84, 0x2B)
        case .orange: return (0xAA, 0x69, 0x27)
        case .orangeDark: return (0x4C, 0x28, 0x0A)
        case .greyLight: return (0x71, 0x71, 0x71)
        case .grey: return (0x4B, 0x4B, 0x4B)
        case .greyDark: return (0x27, 0x27, 0x27)
        }
    }
}

/// 16-bit request id of an assignment record, big-endian on the wire.
public struct RequestId16: Hashable, Sendable {
    public let lo: UInt8
    public let hi: UInt8

    public init(lo: UInt8, hi: UInt8) {
        self.lo = lo
        self.hi = hi
    }

    public init(_ id: Int) {
        self.lo = UInt8(id & 0xFF)
        self.hi = UInt8((id >> 8) & 0xFF)
    }

    public var intValue: Int {
        (Int(hi) << 8) | Int(lo)
    }
}

public enum AssignmentRecord: Equatable, Sendable {
    public static let recordFunction: UInt8 = 0x01
    public static let recordColor: UInt8 = 0x02
    public static let recordEnd: UInt8 = 0x03
    public static let modeDefault: UInt8 = 0x02
    public static let modeHid: UInt8 = 0x01
    public static let hidPageKeyboard: UInt8 = 0x07
    public static let hidUsageVolumeUp: UInt8 = 0x80
    public static let hidUsageVolumeDown: UInt8 = 0x81

    case function(requestId: RequestId16, functionId: FunctionId, mode: UInt8 = AssignmentRecord.modeDefault)
    case functionHid(
        requestId: RequestId16,
        functionId: FunctionId,
        usagePage: UInt8 = AssignmentRecord.hidPageKeyboard,
        usage: UInt8,
        trailer: UInt8 = 0x00
    )
    case color(requestId: RequestId16, colorId: UInt8, r: UInt8, g: UInt8, b: UInt8)
    case endAssignment

    public var requestId: RequestId16? {
        switch self {
        case .function(let id, _, _),
             .functionHid(let id, _, _, _, _),
             .color(let id, _, _, _, _):
            return id
        case .endAssignment:
            return nil
        }
    }

    public func encode() -> Data {
        switch self {
        case .function(let req, let fn, let mode):
            return Data([Self.recordFunction, req.hi, req.lo, fn.rawValue, mode])
        case .functionHid(let req, let fn, let usagePage, let usage, let trailer):
            return Data([Self.recordFunction, req.hi, req.lo, fn.rawValue, Self.modeHid, usagePage, usage, trailer])
        case .color(let req, let colorId, let r, let g, let b):
            return Data([Self.recordColor, req.hi, req.lo, colorId, r, g, b])
        case .endAssignment:
            return Data([Self.recordEnd])
        }
    }
}

public enum AssignmentBuilder {
    /// Builds the 27-record standard assignment sequence (2 HID + 8 standard functions + 17 colors).
    public static func buildStandardSequence(colorRegistrationNeeded: Bool = true) -> [AssignmentRecord] {
        var records: [AssignmentRecord] = []
        var counter = 1

        records.append(.functionHid(
            requestId: RequestId16(counter),
            functionId: .volumeUp,
            usagePage: AssignmentRecord.hidPageKeyboard,
            usage: AssignmentRecord.hidUsageVolumeUp
        ))
        counter += 1

        records.append(.functionHid(
            requestId: RequestId16(counter),
            functionId: .volumeDown,
            usagePage: AssignmentRecord.hidPageKeyboard,
            usage: AssignmentRecord.hidUsageVolumeDown
        ))
        counter += 1

        let standardFunctions: [FunctionId] = [
            .previous, .next, .back, .select, .volumeMute, .menu, .modeSab, .modeHu
        ]
        for fn in standardFunctions {
            records.append(.function(requestId: RequestId16(counter), functionId: fn))
            counter += 1
        }

        if colorRegistrationNeeded {
            for color in ColorId.allCases where color != .pureWhite && color != .pureBlack {
                let rgb = color.defaultRgb
                records.append(.color(
                    requestId: RequestId16(counter),
                    colorId: color.rawValue,
                    r: rgb.r,
                    g: rgb.g,
                    b: rgb.b
                ))
                counter += 1
            }
        }

        return records
    }
}

public enum AssignmentStatus: UInt8, Sendable {
    case success = 0x01
    case invalidId = 0x0B
    case invalidParameters = 0x0C
    case alreadyRegistered = 0x0D
    case unknown = 0xFF

    public var isAccepted: Bool {
        self == .success || self == .alreadyRegistered
    }

    public static func from(code: UInt8) -> AssignmentStatus {
        AssignmentStatus(rawValue: code) ?? .unknown
    }
}

public struct AssignmentResult: Sendable {
    public let recordType: UInt8
    public let requestId: Int
    public let status: AssignmentStatus
    public let errorPosition: Int?

    public init(recordType: UInt8, requestId: Int, status: AssignmentStatus, errorPosition: Int? = nil) {
        self.recordType = recordType
        self.requestId = requestId
        self.status = status
        self.errorPosition = errorPosition
    }
}

public enum AssignmentResultParseError: Error, Equatable {
    case tooSmall(Int)
    case tooBig(Int)
    case invalidRecordType(UInt8)
}

public enum AssignmentResultParser {
    public static func parse(_ payload: Data) throws -> AssignmentResult {
        guard payload.count >= 4 else {
            throw AssignmentResultParseError.tooSmall(payload.count)
        }
        guard payload.count <= 5 else {
            throw AssignmentResultParseError.tooBig(payload.count)
        }
        let recordType = payload[0]
        guard recordType == AssignmentRecord.recordFunction || recordType == AssignmentRecord.recordColor else {
            throw AssignmentResultParseError.invalidRecordType(recordType)
        }
        let requestId = (Int(payload[1]) << 8) | Int(payload[2])
        let status = AssignmentStatus.from(code: payload[3])
        let errorPosition = payload.count == 5 ? Int(payload[4]) : nil
        return AssignmentResult(recordType: recordType, requestId: requestId, status: status, errorPosition: errorPosition)
    }
}

public struct AssignmentReport: Equatable, Sendable {
    public let written: Int
    public let accepted: Int
    public let rejected: [Int]
    public let timedOut: [Int]

    public var isClean: Bool {
        rejected.isEmpty && timedOut.isEmpty && accepted == written
    }

    public init(written: Int, accepted: Int, rejected: [Int] = [], timedOut: [Int] = []) {
        self.written = written
        self.accepted = accepted
        self.rejected = rejected
        self.timedOut = timedOut
    }
}
