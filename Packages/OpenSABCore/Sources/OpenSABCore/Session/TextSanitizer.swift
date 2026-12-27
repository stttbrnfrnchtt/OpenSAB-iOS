import Foundation

public protocol TextSanitizer: Sendable {
    func sanitize(_ text: String, segmentDisplay: Bool) -> String
}

/// Strips diacritics and maps non-ASCII characters to ASCII equivalents for monochrome/segment LCDs.
public struct AsciiFoldingTextSanitizer: TextSanitizer {
    private static let directReplacements: [Character: String] = [
        "—": "-", "–": "-", "―": "-",
        "«": "\"", "»": "\"", "“": "\"", "”": "\"",
        "‘": "'", "’": "'",
        "°": "", "¿": "", "¡": "",
        "º": "o", "ª": "a", "№": "No", "…": "..."
    ]

    public init() {}

    public func sanitize(_ text: String, segmentDisplay: Bool) -> String {
        guard segmentDisplay, !text.isEmpty else { return text }
        return toAscii(text)
    }

    public func toAscii(_ text: String, fallbackChar: Character = "?") -> String {
        guard !text.isEmpty else { return text }

        var replaced = ""
        replaced.reserveCapacity(text.count)
        for ch in text {
            if let rep = Self.directReplacements[ch] {
                replaced.append(rep)
            } else {
                replaced.append(ch)
            }
        }

        let normalized = replaced.decomposedStringWithCanonicalMapping
        var ascii = ""
        ascii.reserveCapacity(normalized.count)
        for scalar in normalized.unicodeScalars {
            if scalar.properties.isDiacritic {
                continue
            }
            let v = scalar.value
            if (32...126).contains(v) || v == 10 || v == 13 || v == 9 {
                ascii.unicodeScalars.append(scalar)
            } else {
                ascii.append(fallbackChar)
            }
        }

        return ascii.isEmpty ? String(fallbackChar) : ascii
    }
}

/// Adapts rich color frames to monochrome/segment displays and enforces cluster TLV invariants.
public struct VehicleFramePolicy: Sendable {
    private let sanitizer: TextSanitizer

    public init(sanitizer: TextSanitizer = AsciiFoldingTextSanitizer()) {
        self.sanitizer = sanitizer
    }

    public func adapt(_ frame: ProjectionFrame, capabilities: VehicleCapabilities) -> ProjectionFrame {
        switch frame {
        case .liveScreen(let f):
            let header = sanitizeOptional(f.headerText, capabilities)
            let line1Raw = sanitizeOptional(f.contentTextLine1, capabilities)
            let line2Raw = sanitizeOptional(f.contentTextLine2, capabilities)
            let lines = promoteLine2IfLine1Empty(
                line1: line1Raw, color1: f.contentTextColorIdLine1,
                line2: line2Raw, color2: f.contentTextColorIdLine2
            )
            return .liveScreen(ProjectionFrame.LiveScreen(
                requestId: f.requestId,
                headerBgColorId: background(f.headerBgColorId, capabilities),
                headerText: header,
                headerTextColorId: pair(f.headerTextColorId, text: header, capabilities: capabilities),
                bodyBgColorId: background(f.bodyBgColorId, capabilities),
                leftActionIconId: f.leftActionIconId,
                leftActionIconTintColorId: foreground(f.leftActionIconTintColorId, capabilities),
                leftActionContentIconId: f.leftActionContentIconId,
                leftActionContentIconTintColorId: foreground(f.leftActionContentIconTintColorId, capabilities),
                leftActionBgColorId: background(f.leftActionBgColorId, capabilities),
                rightActionIconId: f.rightActionIconId,
                rightActionIconTintColorId: foreground(f.rightActionIconTintColorId, capabilities),
                rightActionContentIconId: f.rightActionContentIconId,
                rightActionContentIconTintColorId: foreground(f.rightActionContentIconTintColorId, capabilities),
                rightActionBgColorId: background(f.rightActionBgColorId, capabilities),
                contentBgColorId: background(f.contentBgColorId, capabilities),
                contentIconId: f.contentIconId,
                contentIconTintColorId: foreground(f.contentIconTintColorId, capabilities),
                contentTextLine1: lines.first,
                contentTextColorIdLine1: pair(lines.firstColor, text: lines.first, capabilities: capabilities),
                contentTextLine2: lines.second,
                contentTextColorIdLine2: pair(lines.secondColor, text: lines.second, capabilities: capabilities)
            ))

        case .menuScreen(let f):
            let header = sanitizeOptional(f.headerText, capabilities)
            let line1Raw = sanitizeOptional(f.contentTextLine1, capabilities)
            let line2Raw = sanitizeOptional(f.contentTextLine2, capabilities)
            let lines = promoteLine2IfLine1Empty(
                line1: line1Raw, color1: f.contentTextColorIdLine1,
                line2: line2Raw, color2: f.contentTextColorIdLine2
            )
            return .menuScreen(ProjectionFrame.MenuScreen(
                requestId: f.requestId,
                headerBgColorId: background(f.headerBgColorId, capabilities),
                headerText: header,
                headerTextColorId: pair(f.headerTextColorId, text: header, capabilities: capabilities),
                bodyBgColorId: background(f.bodyBgColorId, capabilities),
                upActionIconId: f.upActionIconId,
                upActionIconTintColorId: foreground(f.upActionIconTintColorId, capabilities),
                downActionIconId: f.downActionIconId,
                downActionIconTintColorId: foreground(f.downActionIconTintColorId, capabilities),
                leftActionIconId: f.leftActionIconId,
                leftActionIconTintColorId: foreground(f.leftActionIconTintColorId, capabilities),
                rightActionIconId: f.rightActionIconId,
                rightActionIconTintColorId: foreground(f.rightActionIconTintColorId, capabilities),
                contentIconId: f.contentIconId,
                contentIconTintColorId: foreground(f.contentIconTintColorId, capabilities),
                contentTextLine1: lines.first,
                contentTextColorIdLine1: pair(lines.firstColor, text: lines.first, capabilities: capabilities),
                contentTextLine2: lines.second,
                contentTextColorIdLine2: pair(lines.secondColor, text: lines.second, capabilities: capabilities)
            ))

        case .popUp(let f):
            let text = sanitizeOptional(f.text, capabilities)
            return .popUp(ProjectionFrame.PopUp(
                requestId: f.requestId,
                bgColorId: background(f.bgColorId, capabilities),
                iconId: f.iconId,
                iconTintColorId: foreground(f.iconTintColorId, capabilities),
                text: text,
                textColorId: pair(f.textColorId, text: text, capabilities: capabilities),
                leftActionIconId: f.leftActionIconId,
                leftActionIconTintColorId: foreground(f.leftActionIconTintColorId, capabilities),
                leftActionContentIconId: f.leftActionContentIconId,
                leftActionContentIconTintColorId: foreground(f.leftActionContentIconTintColorId, capabilities),
                leftActionBgColorId: background(f.leftActionBgColorId, capabilities),
                rightActionIconId: f.rightActionIconId,
                rightActionIconTintColorId: foreground(f.rightActionIconTintColorId, capabilities),
                rightActionContentIconId: f.rightActionContentIconId,
                rightActionContentIconTintColorId: foreground(f.rightActionContentIconTintColorId, capabilities),
                rightActionBgColorId: background(f.rightActionBgColorId, capabilities)
            ))

        case .activeIndicators, .dismissModal, .requestSabMode:
            return frame
        }
    }

    private func sanitizeOptional(_ text: String?, _ caps: VehicleCapabilities) -> String? {
        text.map { sanitizer.sanitize($0, segmentDisplay: caps.segmentDisplay) }
    }

    private func promoteLine2IfLine1Empty(
        line1: String?, color1: ColorId?,
        line2: String?, color2: ColorId?
    ) -> (first: String?, firstColor: ColorId?, second: String?, secondColor: ColorId?) {
        if (line1 == nil || line1?.isEmpty == true), let l2 = line2, !l2.isEmpty {
            return (l2, color2, nil, nil)
        }
        return (line1, color1, line2, color2)
    }

    private func background(_ color: ColorId, _ caps: VehicleCapabilities) -> ColorId {
        caps.supportsColor ? color : .pureBlack
    }

    private func background(_ color: ColorId?, _ caps: VehicleCapabilities) -> ColorId? {
        color.map { background($0, caps) }
    }

    private func foreground(_ color: ColorId?, _ caps: VehicleCapabilities) -> ColorId? {
        guard let color else { return nil }
        return caps.supportsColor ? color : .pureWhite
    }

    private func pair(_ color: ColorId?, text: String?, capabilities: VehicleCapabilities) -> ColorId? {
        guard let text, !text.isEmpty else { return nil }
        return foreground(color, capabilities)
    }
}
