import Foundation

public enum CommandId: UInt8, Sendable {
    case mysteryBox = 0x01
    case popUp = 0x02
    case activeIndicatorsControl = 0x03
    case requestSabMode = 0x0A
    case firmwareUpdate = 0x0B
}

public enum BodyType: UInt8, Sendable {
    case menu = 0x01
    case liveScreen = 0x02
}

public enum ActiveIndicator: UInt8, CaseIterable, Sendable {
    case phone = 0x01
    case navigation = 0x02
    case music = 0x04
    case message = 0x08
    case mute = 0x10
    case noNetwork = 0x20

    public static func mask(of indicators: [ActiveIndicator]) -> UInt8 {
        indicators.reduce(0) { $0 | $1.rawValue }
    }
}

/// Slot-scoped icon IDs rendered by the Honda cluster.
/// Uses a struct rather than an enum because Honda intentionally reuses numeric IDs across slots.
public struct IconId: RawRepresentable, Hashable, Sendable {
    public let rawValue: UInt8

    public init(rawValue: UInt8) {
        self.rawValue = rawValue
    }

    public static let icNone = IconId(rawValue: 0)

    // System & Navigation Arrows
    public static let menuArrowLeft = IconId(rawValue: 1)
    public static let menuArrowRight = IconId(rawValue: 2)
    public static let menuArrowUp = IconId(rawValue: 3)
    public static let menuArrowDown = IconId(rawValue: 4)
    public static let menuArrowRightBig = IconId(rawValue: 5)
    public static let liveArrowLeft = IconId(rawValue: 1)
    public static let liveArrowRight = IconId(rawValue: 2)
    public static let liveArrowUp = IconId(rawValue: 3)
    public static let liveArrowDown = IconId(rawValue: 4)
    public static let popupArrowLeft = IconId(rawValue: 1)
    public static let popupArrowRight = IconId(rawValue: 2)
    public static let popupArrowUp = IconId(rawValue: 3)
    public static let popupArrowDown = IconId(rawValue: 4)

    // Live Screen & Popup Action Buttons
    public static let liveCancelOneButton = IconId(rawValue: 1)
    public static let liveHangUpOneButton = IconId(rawValue: 2)
    public static let livePlay = IconId(rawValue: 3)
    public static let livePause = IconId(rawValue: 4)
    public static let liveNext = IconId(rawValue: 5)
    public static let liveRetry = IconId(rawValue: 6)
    public static let liveSend = IconId(rawValue: 7)
    public static let liveCancelTwoButtons = IconId(rawValue: 8)
    public static let liveAccept = IconId(rawValue: 9)
    public static let liveVolumeDown = IconId(rawValue: 10)
    public static let liveVolumeUp = IconId(rawValue: 11)
    public static let liveHangUpTwoButtons = IconId(rawValue: 12)
    public static let liveCall = IconId(rawValue: 13)
    public static let liveReply = IconId(rawValue: 14)
    public static let liveNegative = IconId(rawValue: 15)

    public static let popupCancel = IconId(rawValue: 1)
    public static let popupHangup = IconId(rawValue: 2)
    public static let popupCall = IconId(rawValue: 3)
    public static let popupPlay = IconId(rawValue: 4)
    public static let popupPause = IconId(rawValue: 5)
    public static let popupNext = IconId(rawValue: 6)
    public static let popupRetry = IconId(rawValue: 7)
    public static let popupSend = IconId(rawValue: 8)
    public static let popupAccept = IconId(rawValue: 9)
    public static let popupVolumeDown = IconId(rawValue: 10)
    public static let popupVolumeUp = IconId(rawValue: 11)
    public static let popupReply = IconId(rawValue: 12)

    // Main Menu Categories
    public static let call = IconId(rawValue: 1)
    public static let navigation = IconId(rawValue: 2)
    public static let music = IconId(rawValue: 3)
    public static let message = IconId(rawValue: 4)
    public static let volume = IconId(rawValue: 5)
    public static let search = IconId(rawValue: 6)
    public static let mic = IconId(rawValue: 7)
    public static let review = IconId(rawValue: 8)
    public static let send = IconId(rawValue: 9)

    // Weather
    public static let weatherSunny = IconId(rawValue: 10)
    public static let weatherClear = IconId(rawValue: 11)
    public static let weatherSunAndCloud = IconId(rawValue: 12)
    public static let weatherCloudy = IconId(rawValue: 13)
    public static let weatherRain = IconId(rawValue: 14)
    public static let weatherStorm = IconId(rawValue: 15)
    public static let weatherSnow = IconId(rawValue: 16)
    public static let weatherFog = IconId(rawValue: 17)
    public static let forecast = IconId(rawValue: 90)
    public static let noWeather = IconId(rawValue: 91)

    // Turn-by-Turn Drive Assist Maneuvers
    public static let daTurnStraight = IconId(rawValue: 39)
    public static let daTurnArrive = IconId(rawValue: 40)
    public static let daTurnDepart = IconId(rawValue: 41)
    public static let daTurnGenericMerge = IconId(rawValue: 42)
    public static let daTurnMyLocation = IconId(rawValue: 43)
    public static let daTurnRight = IconId(rawValue: 44)
    public static let daTurnSharpRight = IconId(rawValue: 45)
    public static let daTurnSlightRight = IconId(rawValue: 46)
    public static let daTurnUturn = IconId(rawValue: 47)
    public static let daTurnForkRight = IconId(rawValue: 48)
    public static let daTurnGenericRoundabout = IconId(rawValue: 49)
    public static let daTurnRampRight = IconId(rawValue: 50)
    public static let daTurnRoundaboutExit = IconId(rawValue: 51)
    public static let daTurnArriveRight = IconId(rawValue: 52)
    public static let daTurnLeft = IconId(rawValue: 53)
    public static let daTurnSharpLeft = IconId(rawValue: 54)
    public static let daTurnSlightLeft = IconId(rawValue: 55)
    public static let daTurnUturnLeft = IconId(rawValue: 56)
    public static let daTurnForkLeft = IconId(rawValue: 57)
    public static let daTurnGenericRoundaboutLeft = IconId(rawValue: 58)
    public static let daTurnRampLeft = IconId(rawValue: 59)
    public static let daTurnRoundaboutExitLeft = IconId(rawValue: 60)
    public static let daTurnArriveLeft = IconId(rawValue: 61)

    // Roundabouts Right (1..8)
    public static let daTurnRoundabout1 = IconId(rawValue: 62)
    public static let daTurnRoundabout2 = IconId(rawValue: 63)
    public static let daTurnRoundabout3 = IconId(rawValue: 64)
    public static let daTurnRoundabout4 = IconId(rawValue: 65)
    public static let daTurnRoundabout5 = IconId(rawValue: 66)
    public static let daTurnRoundabout6 = IconId(rawValue: 67)
    public static let daTurnRoundabout7 = IconId(rawValue: 68)
    public static let daTurnRoundabout8 = IconId(rawValue: 69)

    // Special & Status
    public static let daTurnFerry = IconId(rawValue: 78)
    public static let daFlagEnd = IconId(rawValue: 83)
    public static let loading = IconId(rawValue: 89)
    public static let activeNavigation = IconId(rawValue: 92)
    public static let activeCall = IconId(rawValue: 93)
    public static let activeMusic = IconId(rawValue: 94)
    public static let nearbyPlaces = IconId(rawValue: 95)
    public static let favoritePlace = IconId(rawValue: 96)
    public static let noResults = IconId(rawValue: 99)
    public static let noNetwork = IconId(rawValue: 100)
    public static let cancel = IconId(rawValue: 101)
    public static let navigationEnded = IconId(rawValue: 102)
    public static let musicPlayer = IconId(rawValue: 111)
    public static let volumeStatic = IconId(rawValue: 117)
    public static let volumeLevel0 = IconId(rawValue: 118)
    public static let volumeLevel1 = IconId(rawValue: 119)
    public static let volumeLevel2 = IconId(rawValue: 120)
    public static let volumeLevel3 = IconId(rawValue: 121)
    public static let volumeLevel4 = IconId(rawValue: 122)
    public static let volumeLevel5 = IconId(rawValue: 123)
}

public enum FrameEncodeError: Error, LocalizedError, Equatable {
    case inconsistentTint(String)
    case missingActionAttributes(String)
    case unexpectedActionAttributes(String)
    case rightActionRequiresLeftAction
    case tlvColorConsistency(String)

    public var errorDescription: String? {
        switch self {
        case .inconsistentTint(let slot): return "\(slot) iconId and tintColorId must both be present or nil"
        case .missingActionAttributes(let slot): return "\(slot) action requires all 4 attributes when icon != IC_NONE"
        case .unexpectedActionAttributes(let slot): return "\(slot) action attributes must be nil when icon == IC_NONE"
        case .rightActionRequiresLeftAction: return "Right popup action requires left popup action"
        case .tlvColorConsistency(let msg): return "TLV color consistency error: \(msg)"
        }
    }
}

public enum ProjectionBuffer {
    public static let maxTextBytes = 30
    public static let maxPopUpTextBytes = 90

    /// Truncates UTF-8 by Unicode scalar boundaries so no multi-byte sequence is split.
    public static func truncateUtf8(_ text: String, maxBytes: Int) -> Data {
        var byteCount = 0
        var endIndex = text.unicodeScalars.startIndex
        while endIndex < text.unicodeScalars.endIndex {
            let scalar = text.unicodeScalars[endIndex]
            let len = scalar.utf8.count
            if byteCount + len > maxBytes {
                break
            }
            byteCount += len
            endIndex = text.unicodeScalars.index(after: endIndex)
        }
        return Data(String(text.unicodeScalars[..<endIndex]).utf8)
    }

    public static func appendTlvText(
        to data: inout Data,
        text: String?,
        colorId: ColorId?,
        maxBytes: Int
    ) throws {
        guard let text, !text.isEmpty else {
            if colorId != nil {
                throw FrameEncodeError.tlvColorConsistency("ColorId must be nil when text is empty")
            }
            data.append(0x00)
            return
        }
        guard let colorId else {
            throw FrameEncodeError.tlvColorConsistency("ColorId must not be nil when text is present")
        }
        let truncated = truncateUtf8(text, maxBytes: maxBytes)
        data.append(UInt8(truncated.count & 0xFF))
        data.append(truncated)
        data.append(colorId.rawValue)
    }

    public static func appendIdOrOmit(to data: inout Data, _ id: UInt8?) {
        if let id {
            data.append(id)
        }
    }

    public static func appendIdOrZero(to data: inout Data, _ id: UInt8?) {
        data.append(id ?? 0x00)
    }

    public static func isPresent(_ iconId: IconId?) -> Bool {
        guard let iconId else { return false }
        return iconId != .icNone
    }
}

public enum ProjectionFrame: Equatable, Sendable {
    public struct LiveScreen: Equatable, Sendable {
        public let requestId: Int
        public let headerBgColorId: ColorId
        public let headerText: String?
        public let headerTextColorId: ColorId?
        public let bodyBgColorId: ColorId
        public let leftActionIconId: IconId
        public let leftActionIconTintColorId: ColorId?
        public let leftActionContentIconId: IconId?
        public let leftActionContentIconTintColorId: ColorId?
        public let leftActionBgColorId: ColorId?
        public let rightActionIconId: IconId
        public let rightActionIconTintColorId: ColorId?
        public let rightActionContentIconId: IconId?
        public let rightActionContentIconTintColorId: ColorId?
        public let rightActionBgColorId: ColorId?
        public let contentBgColorId: ColorId
        public let contentIconId: IconId
        public let contentIconTintColorId: ColorId?
        public let contentTextLine1: String?
        public let contentTextColorIdLine1: ColorId?
        public let contentTextLine2: String?
        public let contentTextColorIdLine2: ColorId?

        public init(
            requestId: Int,
            headerBgColorId: ColorId,
            headerText: String?,
            headerTextColorId: ColorId?,
            bodyBgColorId: ColorId,
            leftActionIconId: IconId = .icNone,
            leftActionIconTintColorId: ColorId? = nil,
            leftActionContentIconId: IconId? = nil,
            leftActionContentIconTintColorId: ColorId? = nil,
            leftActionBgColorId: ColorId? = nil,
            rightActionIconId: IconId = .icNone,
            rightActionIconTintColorId: ColorId? = nil,
            rightActionContentIconId: IconId? = nil,
            rightActionContentIconTintColorId: ColorId? = nil,
            rightActionBgColorId: ColorId? = nil,
            contentBgColorId: ColorId,
            contentIconId: IconId,
            contentIconTintColorId: ColorId?,
            contentTextLine1: String?,
            contentTextColorIdLine1: ColorId?,
            contentTextLine2: String? = nil,
            contentTextColorIdLine2: ColorId? = nil
        ) {
            self.requestId = requestId
            self.headerBgColorId = headerBgColorId
            self.headerText = headerText
            self.headerTextColorId = headerTextColorId
            self.bodyBgColorId = bodyBgColorId
            self.leftActionIconId = leftActionIconId
            self.leftActionIconTintColorId = leftActionIconTintColorId
            self.leftActionContentIconId = leftActionContentIconId
            self.leftActionContentIconTintColorId = leftActionContentIconTintColorId
            self.leftActionBgColorId = leftActionBgColorId
            self.rightActionIconId = rightActionIconId
            self.rightActionIconTintColorId = rightActionIconTintColorId
            self.rightActionContentIconId = rightActionContentIconId
            self.rightActionContentIconTintColorId = rightActionContentIconTintColorId
            self.rightActionBgColorId = rightActionBgColorId
            self.contentBgColorId = contentBgColorId
            self.contentIconId = contentIconId
            self.contentIconTintColorId = contentIconTintColorId
            self.contentTextLine1 = contentTextLine1
            self.contentTextColorIdLine1 = contentTextColorIdLine1
            self.contentTextLine2 = contentTextLine2
            self.contentTextColorIdLine2 = contentTextColorIdLine2
        }
    }

    public struct MenuScreen: Equatable, Sendable {
        public let requestId: Int
        public let headerBgColorId: ColorId
        public let headerText: String?
        public let headerTextColorId: ColorId?
        public let bodyBgColorId: ColorId
        public let upActionIconId: IconId
        public let upActionIconTintColorId: ColorId?
        public let downActionIconId: IconId
        public let downActionIconTintColorId: ColorId?
        public let leftActionIconId: IconId
        public let leftActionIconTintColorId: ColorId?
        public let rightActionIconId: IconId
        public let rightActionIconTintColorId: ColorId?
        public let contentIconId: IconId
        public let contentIconTintColorId: ColorId?
        public let contentTextLine1: String?
        public let contentTextColorIdLine1: ColorId?
        public let contentTextLine2: String?
        public let contentTextColorIdLine2: ColorId?

        public init(
            requestId: Int,
            headerBgColorId: ColorId,
            headerText: String?,
            headerTextColorId: ColorId?,
            bodyBgColorId: ColorId,
            upActionIconId: IconId = .icNone,
            upActionIconTintColorId: ColorId? = nil,
            downActionIconId: IconId = .icNone,
            downActionIconTintColorId: ColorId? = nil,
            leftActionIconId: IconId = .icNone,
            leftActionIconTintColorId: ColorId? = nil,
            rightActionIconId: IconId = .icNone,
            rightActionIconTintColorId: ColorId? = nil,
            contentIconId: IconId,
            contentIconTintColorId: ColorId?,
            contentTextLine1: String?,
            contentTextColorIdLine1: ColorId?,
            contentTextLine2: String? = nil,
            contentTextColorIdLine2: ColorId? = nil
        ) {
            self.requestId = requestId
            self.headerBgColorId = headerBgColorId
            self.headerText = headerText
            self.headerTextColorId = headerTextColorId
            self.bodyBgColorId = bodyBgColorId
            self.upActionIconId = upActionIconId
            self.upActionIconTintColorId = upActionIconTintColorId
            self.downActionIconId = downActionIconId
            self.downActionIconTintColorId = downActionIconTintColorId
            self.leftActionIconId = leftActionIconId
            self.leftActionIconTintColorId = leftActionIconTintColorId
            self.rightActionIconId = rightActionIconId
            self.rightActionIconTintColorId = rightActionIconTintColorId
            self.contentIconId = contentIconId
            self.contentIconTintColorId = contentIconTintColorId
            self.contentTextLine1 = contentTextLine1
            self.contentTextColorIdLine1 = contentTextColorIdLine1
            self.contentTextLine2 = contentTextLine2
            self.contentTextColorIdLine2 = contentTextColorIdLine2
        }
    }

    public struct PopUp: Equatable, Sendable {
        public let requestId: Int
        public let bgColorId: ColorId
        public let iconId: IconId
        public let iconTintColorId: ColorId?
        public let text: String?
        public let textColorId: ColorId?
        public let leftActionIconId: IconId
        public let leftActionIconTintColorId: ColorId?
        public let leftActionContentIconId: IconId?
        public let leftActionContentIconTintColorId: ColorId?
        public let leftActionBgColorId: ColorId?
        public let rightActionIconId: IconId
        public let rightActionIconTintColorId: ColorId?
        public let rightActionContentIconId: IconId?
        public let rightActionContentIconTintColorId: ColorId?
        public let rightActionBgColorId: ColorId?

        public init(
            requestId: Int,
            bgColorId: ColorId,
            iconId: IconId,
            iconTintColorId: ColorId?,
            text: String?,
            textColorId: ColorId?,
            leftActionIconId: IconId = .icNone,
            leftActionIconTintColorId: ColorId? = nil,
            leftActionContentIconId: IconId? = nil,
            leftActionContentIconTintColorId: ColorId? = nil,
            leftActionBgColorId: ColorId? = nil,
            rightActionIconId: IconId = .icNone,
            rightActionIconTintColorId: ColorId? = nil,
            rightActionContentIconId: IconId? = nil,
            rightActionContentIconTintColorId: ColorId? = nil,
            rightActionBgColorId: ColorId? = nil
        ) {
            self.requestId = requestId
            self.bgColorId = bgColorId
            self.iconId = iconId
            self.iconTintColorId = iconTintColorId
            self.text = text
            self.textColorId = textColorId
            self.leftActionIconId = leftActionIconId
            self.leftActionIconTintColorId = leftActionIconTintColorId
            self.leftActionContentIconId = leftActionContentIconId
            self.leftActionContentIconTintColorId = leftActionContentIconTintColorId
            self.leftActionBgColorId = leftActionBgColorId
            self.rightActionIconId = rightActionIconId
            self.rightActionIconTintColorId = rightActionIconTintColorId
            self.rightActionContentIconId = rightActionContentIconId
            self.rightActionContentIconTintColorId = rightActionContentIconTintColorId
            self.rightActionBgColorId = rightActionBgColorId
        }
    }

    case liveScreen(LiveScreen)
    case menuScreen(MenuScreen)
    case popUp(PopUp)
    case dismissModal(requestId: Int)
    case activeIndicators(requestId: Int, indicatorMask: UInt8)
    case requestSabMode(requestId: Int)

    public var commandId: CommandId {
        switch self {
        case .liveScreen, .menuScreen: return .mysteryBox
        case .popUp, .dismissModal: return .popUp
        case .activeIndicators: return .activeIndicatorsControl
        case .requestSabMode: return .requestSabMode
        }
    }

    public var requestId: Int {
        switch self {
        case .liveScreen(let f): return f.requestId
        case .menuScreen(let f): return f.requestId
        case .popUp(let f): return f.requestId
        case .dismissModal(let id), .activeIndicators(let id, _), .requestSabMode(let id): return id
        }
    }

    public func encode() throws -> Data {
        try FrameEncoder.encode(self)
    }
}

public enum FrameEncoder {
    private static func requireConsistentTint(_ slot: String, iconId: IconId, tintColorId: ColorId?) throws {
        if (iconId != .icNone) != (tintColorId != nil) {
            throw FrameEncodeError.inconsistentTint(slot)
        }
    }

    public static func encode(_ frame: ProjectionFrame) throws -> Data {
        switch frame {
        case .liveScreen(let f): return try encodeLiveScreen(f)
        case .menuScreen(let f): return try encodeMenuScreen(f)
        case .popUp(let f): return try encodePopUp(f)
        case .dismissModal(let reqId):
            return Data([CommandId.popUp.rawValue, UInt8(reqId & 0xFF), 0x00, 0x00, 0x00])
        case .activeIndicators(let reqId, let mask):
            return Data([CommandId.activeIndicatorsControl.rawValue, UInt8(reqId & 0xFF), 0x00, mask])
        case .requestSabMode(let reqId):
            return Data([CommandId.requestSabMode.rawValue, UInt8(reqId & 0xFF)])
        }
    }

    public static func encodeLiveScreen(_ frame: ProjectionFrame.LiveScreen) throws -> Data {
        if frame.leftActionIconId != .icNone {
            guard frame.leftActionIconTintColorId != nil,
                  frame.leftActionContentIconId != nil,
                  frame.leftActionContentIconTintColorId != nil,
                  frame.leftActionBgColorId != nil else {
                throw FrameEncodeError.missingActionAttributes("Left")
            }
        } else {
            guard frame.leftActionIconTintColorId == nil,
                  frame.leftActionContentIconId == nil,
                  frame.leftActionContentIconTintColorId == nil,
                  frame.leftActionBgColorId == nil else {
                throw FrameEncodeError.unexpectedActionAttributes("Left")
            }
        }

        if frame.rightActionIconId != .icNone {
            guard frame.rightActionIconTintColorId != nil,
                  frame.rightActionContentIconId != nil,
                  frame.rightActionContentIconTintColorId != nil,
                  frame.rightActionBgColorId != nil else {
                throw FrameEncodeError.missingActionAttributes("Right")
            }
        } else {
            guard frame.rightActionIconTintColorId == nil,
                  frame.rightActionContentIconId == nil,
                  frame.rightActionContentIconTintColorId == nil,
                  frame.rightActionBgColorId == nil else {
                throw FrameEncodeError.unexpectedActionAttributes("Right")
            }
        }

        try requireConsistentTint("Content icon", iconId: frame.contentIconId, tintColorId: frame.contentIconTintColorId)

        var out = Data()
        out.append(CommandId.mysteryBox.rawValue)
        out.append(UInt8(frame.requestId & 0xFF))
        out.append(frame.headerBgColorId.rawValue)
        try ProjectionBuffer.appendTlvText(
            to: &out,
            text: frame.headerText,
            colorId: frame.headerTextColorId,
            maxBytes: ProjectionBuffer.maxTextBytes
        )
        out.append(BodyType.liveScreen.rawValue)
        out.append(frame.bodyBgColorId.rawValue)

        out.append(frame.leftActionIconId.rawValue)
        ProjectionBuffer.appendIdOrOmit(to: &out, frame.leftActionIconTintColorId?.rawValue)
        ProjectionBuffer.appendIdOrOmit(to: &out, frame.leftActionContentIconId?.rawValue)
        ProjectionBuffer.appendIdOrOmit(to: &out, frame.leftActionContentIconTintColorId?.rawValue)
        ProjectionBuffer.appendIdOrOmit(to: &out, frame.leftActionBgColorId?.rawValue)

        out.append(frame.rightActionIconId.rawValue)
        ProjectionBuffer.appendIdOrOmit(to: &out, frame.rightActionIconTintColorId?.rawValue)
        ProjectionBuffer.appendIdOrOmit(to: &out, frame.rightActionContentIconId?.rawValue)
        ProjectionBuffer.appendIdOrOmit(to: &out, frame.rightActionContentIconTintColorId?.rawValue)
        ProjectionBuffer.appendIdOrOmit(to: &out, frame.rightActionBgColorId?.rawValue)

        out.append(frame.contentBgColorId.rawValue)
        out.append(frame.contentIconId.rawValue)
        ProjectionBuffer.appendIdOrOmit(to: &out, frame.contentIconTintColorId?.rawValue)
        try ProjectionBuffer.appendTlvText(
            to: &out,
            text: frame.contentTextLine1,
            colorId: frame.contentTextColorIdLine1,
            maxBytes: ProjectionBuffer.maxTextBytes
        )
        try ProjectionBuffer.appendTlvText(
            to: &out,
            text: frame.contentTextLine2,
            colorId: frame.contentTextColorIdLine2,
            maxBytes: ProjectionBuffer.maxTextBytes
        )
        return out
    }

    public static func encodeMenuScreen(_ frame: ProjectionFrame.MenuScreen) throws -> Data {
        try requireConsistentTint("Up action", iconId: frame.upActionIconId, tintColorId: frame.upActionIconTintColorId)
        try requireConsistentTint("Down action", iconId: frame.downActionIconId, tintColorId: frame.downActionIconTintColorId)
        try requireConsistentTint("Left action", iconId: frame.leftActionIconId, tintColorId: frame.leftActionIconTintColorId)
        try requireConsistentTint("Right action", iconId: frame.rightActionIconId, tintColorId: frame.rightActionIconTintColorId)
        try requireConsistentTint("Content icon", iconId: frame.contentIconId, tintColorId: frame.contentIconTintColorId)

        var out = Data()
        out.append(CommandId.mysteryBox.rawValue)
        out.append(UInt8(frame.requestId & 0xFF))
        out.append(frame.headerBgColorId.rawValue)
        try ProjectionBuffer.appendTlvText(
            to: &out,
            text: frame.headerText,
            colorId: frame.headerTextColorId,
            maxBytes: ProjectionBuffer.maxTextBytes
        )
        out.append(BodyType.menu.rawValue)
        out.append(frame.bodyBgColorId.rawValue)

        out.append(frame.upActionIconId.rawValue)
        ProjectionBuffer.appendIdOrOmit(to: &out, frame.upActionIconTintColorId?.rawValue)
        out.append(frame.downActionIconId.rawValue)
        ProjectionBuffer.appendIdOrOmit(to: &out, frame.downActionIconTintColorId?.rawValue)
        out.append(frame.leftActionIconId.rawValue)
        ProjectionBuffer.appendIdOrOmit(to: &out, frame.leftActionIconTintColorId?.rawValue)
        out.append(frame.rightActionIconId.rawValue)
        ProjectionBuffer.appendIdOrOmit(to: &out, frame.rightActionIconTintColorId?.rawValue)
        out.append(frame.contentIconId.rawValue)
        ProjectionBuffer.appendIdOrOmit(to: &out, frame.contentIconTintColorId?.rawValue)

        try ProjectionBuffer.appendTlvText(
            to: &out,
            text: frame.contentTextLine1,
            colorId: frame.contentTextColorIdLine1,
            maxBytes: ProjectionBuffer.maxTextBytes
        )
        try ProjectionBuffer.appendTlvText(
            to: &out,
            text: frame.contentTextLine2,
            colorId: frame.contentTextColorIdLine2,
            maxBytes: ProjectionBuffer.maxTextBytes
        )
        return out
    }

    public static func encodePopUp(_ frame: ProjectionFrame.PopUp) throws -> Data {
        let hasLeft = ProjectionBuffer.isPresent(frame.leftActionIconId)
        let hasRight = ProjectionBuffer.isPresent(frame.rightActionIconId)
        if hasRight && !hasLeft {
            throw FrameEncodeError.rightActionRequiresLeftAction
        }

        var out = Data()
        out.append(CommandId.popUp.rawValue)
        out.append(UInt8(frame.requestId & 0xFF))
        out.append(frame.bgColorId.rawValue)
        out.append(frame.iconId.rawValue)
        ProjectionBuffer.appendIdOrOmit(to: &out, frame.iconTintColorId?.rawValue)
        try ProjectionBuffer.appendTlvText(
            to: &out,
            text: frame.text,
            colorId: frame.textColorId,
            maxBytes: ProjectionBuffer.maxPopUpTextBytes
        )

        if hasLeft {
            ProjectionBuffer.appendIdOrZero(to: &out, frame.leftActionIconId.rawValue)
            ProjectionBuffer.appendIdOrZero(to: &out, frame.leftActionIconTintColorId?.rawValue)
            ProjectionBuffer.appendIdOrZero(to: &out, frame.leftActionContentIconId?.rawValue)
            ProjectionBuffer.appendIdOrZero(to: &out, frame.leftActionContentIconTintColorId?.rawValue)
            ProjectionBuffer.appendIdOrZero(to: &out, frame.leftActionBgColorId?.rawValue)
            ProjectionBuffer.appendIdOrZero(to: &out, frame.rightActionIconId.rawValue)

            if hasRight {
                ProjectionBuffer.appendIdOrZero(to: &out, frame.rightActionIconTintColorId?.rawValue)
                ProjectionBuffer.appendIdOrZero(to: &out, frame.rightActionContentIconId?.rawValue)
                ProjectionBuffer.appendIdOrZero(to: &out, frame.rightActionContentIconTintColorId?.rawValue)
                ProjectionBuffer.appendIdOrZero(to: &out, frame.rightActionBgColorId?.rawValue)
            }
        }
        return out
    }
}

public enum ReceiptStatus: UInt8, Sendable {
    case success = 0x01
    case successAlt = 0x00
    case invalidCommand = 0x0B
    case invalidParameters = 0x0C
    case alreadyRegistered = 0x0D
    case unknown = 0xFF

    public var isSuccess: Bool {
        self == .success || self == .successAlt
    }

    public static func from(code: UInt8) -> ReceiptStatus {
        ReceiptStatus(rawValue: code) ?? .unknown
    }
}

public struct Receipt: Equatable, Sendable {
    public let commandId: CommandId
    public let requestId: Int
    public let status: ReceiptStatus
    public let errorPosition: Int?

    public var isSuccess: Bool {
        status.isSuccess
    }

    public init(commandId: CommandId, requestId: Int, status: ReceiptStatus, errorPosition: Int? = nil) {
        self.commandId = commandId
        self.requestId = requestId
        self.status = status
        self.errorPosition = errorPosition
    }
}

public enum ReceiptParseError: Error, Equatable {
    case tooSmall(Int)
    case tooBig(Int)
    case invalidCommandId(UInt8)
}

public enum ReceiptParser {
    public static func parse(_ payload: Data) throws -> Receipt {
        guard payload.count >= 3 else {
            throw ReceiptParseError.tooSmall(payload.count)
        }
        guard payload.count <= 4 else {
            throw ReceiptParseError.tooBig(payload.count)
        }
        guard let cmdId = CommandId(rawValue: payload[0]) else {
            throw ReceiptParseError.invalidCommandId(payload[0])
        }
        let requestId = Int(payload[1])
        let status = ReceiptStatus.from(code: payload[2])
        let errorPosition = payload.count == 4 ? Int(payload[3]) : nil
        return Receipt(commandId: cmdId, requestId: requestId, status: status, errorPosition: errorPosition)
    }
}

/// Monotonic 1..255 RequestId generator.
public final class RequestIdGenerator {
    private var current: Int
    private let lock = NSLock()

    public init(initialValue: Int = 1) {
        self.current = max(1, min(255, initialValue))
    }

    public func nextId() -> Int {
        lock.lock()
        defer { lock.unlock() }
        let value = current
        current = current >= 255 ? 1 : current + 1
        return value
    }

    public func reset() {
        lock.lock()
        defer { lock.unlock() }
        current = 1
    }
}
