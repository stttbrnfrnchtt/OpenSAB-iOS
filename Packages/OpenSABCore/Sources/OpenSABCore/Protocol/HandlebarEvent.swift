import Foundation

public enum DashboardMode: Equatable, Sendable {
    case huMode
    case sabMode
}

public enum InputSource: Equatable, Sendable {
    case handlebar
    case mirror
}

public enum HandlebarEvent: Equatable, Sendable {
    case buttonPressed(functionId: FunctionId, source: InputSource, timestamp: Date)
    case modeChanged(mode: DashboardMode, timestamp: Date)
}

public enum FunctionNotificationParser {
    public static func parse(_ payload: Data?, timestamp: Date = Date()) -> HandlebarEvent? {
        guard let payload, let code = payload.first else { return nil }
        switch code {
        case 1...8:
            guard let fn = FunctionId(rawValue: code) else { return nil }
            return .buttonPressed(functionId: fn, source: .handlebar, timestamp: timestamp)
        case 9:
            return .modeChanged(mode: .sabMode, timestamp: timestamp)
        case 10:
            return .modeChanged(mode: .huMode, timestamp: timestamp)
        default:
            return nil
        }
    }
}
