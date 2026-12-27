import Foundation

public enum ClusterMenuCategory: Int, CaseIterable, Sendable {
    case navigation = 0
    case music = 1
    case weather = 2
    case garage = 3
    case ride = 4

    public var title: String {
        switch self {
        case .navigation: return "Navigation"
        case .music: return "Music"
        case .weather: return "Weather"
        case .garage: return "Garage"
        case .ride: return "Ride Log"
        }
    }

    public var iconId: IconId {
        switch self {
        case .navigation: return .navigation
        case .music: return .music
        case .weather: return .weatherSunAndCloud
        case .garage: return .favoritePlace
        case .ride: return .review
        }
    }
}

public struct MusicNowPlayingState: Equatable, Sendable {
    public let title: String
    public let artist: String
    public let isPlaying: Bool

    public init(title: String = "No Track", artist: String = "Apple Music", isPlaying: Bool = false) {
        self.title = title
        self.artist = artist
        self.isPlaying = isPlaying
    }
}

public struct ClusterMirrorState: Equatable, Sendable {
    public let header: String
    public let line1: String
    public let line2: String
    public let iconId: IconId
    public let isPopup: Bool
    public let activeCategory: ClusterMenuCategory

    public init(
        header: String,
        line1: String,
        line2: String,
        iconId: IconId,
        isPopup: Bool = false,
        activeCategory: ClusterMenuCategory = .navigation
    ) {
        self.header = header
        self.line1 = line1
        self.line2 = line2
        self.iconId = iconId
        self.isPopup = isPopup
        self.activeCategory = activeCategory
    }
}

public enum ClusterSideEffect: Equatable, Sendable {
    case musicPlayPause
    case musicNext
    case musicPrevious
    case triggerGarageWebhook(UUID)
    case cancelSosCountdown
    case speakCue(String)
}

/// Drives both the Honda cluster display frames and the iPhone mirror UI from handlebar/touch events.
public final class ClusterMenuEngine {
    public enum ScreenMode: Equatable, Sendable {
        case mainMenu
        case navigationLive
        case musicLive
        case weatherLive
        case garageMenu
        case rideSummary
        case sosCountdown(secondsLeft: Int)
    }

    public private(set) var screenMode: ScreenMode = .mainMenu
    public private(set) var selectedCategory: ClusterMenuCategory = .navigation
    public private(set) var selectedGarageIndex: Int = 0

    public var navigationState = NavigationGuidanceState(isActive: false)
    public var musicState = MusicNowPlayingState()
    public var weatherState: WeatherSnapshot?
    public var garageWebhooks: [GarageWebhook] = []
    public var currentRideDistanceKm: Double = 0
    public var currentRideDurationSeconds: TimeInterval = 0

    public init() {}

    public func handle(functionId: FunctionId) -> [ClusterSideEffect] {
        var effects: [ClusterSideEffect] = []

        if case .sosCountdown = screenMode {
            if functionId == .back || functionId == .select {
                screenMode = .mainMenu
                effects.append(.cancelSosCountdown)
                effects.append(.speakCue("SOS cancelled"))
            }
            return effects
        }

        switch screenMode {
        case .mainMenu:
            switch functionId {
            case .previous:
                let all = ClusterMenuCategory.allCases
                let prev = (selectedCategory.rawValue - 1 + all.count) % all.count
                selectedCategory = all[prev]
                effects.append(.speakCue(selectedCategory.title))
            case .next:
                let all = ClusterMenuCategory.allCases
                let nxt = (selectedCategory.rawValue + 1) % all.count
                selectedCategory = all[nxt]
                effects.append(.speakCue(selectedCategory.title))
            case .select:
                switch selectedCategory {
                case .navigation: screenMode = .navigationLive
                case .music: screenMode = .musicLive
                case .weather: screenMode = .weatherLive
                case .garage: screenMode = .garageMenu
                case .ride: screenMode = .rideSummary
                }
            case .menu, .back:
                break
            case .volumeUp, .volumeDown, .volumeMute, .modeSab, .modeHu:
                break
            }

        case .navigationLive:
            if functionId == .back || functionId == .menu {
                screenMode = .mainMenu
            }

        case .musicLive:
            switch functionId {
            case .select:
                effects.append(.musicPlayPause)
            case .next:
                effects.append(.musicNext)
            case .previous:
                effects.append(.musicPrevious)
            case .back, .menu:
                screenMode = .mainMenu
            default:
                break
            }

        case .weatherLive, .rideSummary:
            if functionId == .back || functionId == .menu {
                screenMode = .mainMenu
            }

        case .garageMenu:
            switch functionId {
            case .previous where !garageWebhooks.isEmpty:
                selectedGarageIndex = (selectedGarageIndex - 1 + garageWebhooks.count) % garageWebhooks.count
            case .next where !garageWebhooks.isEmpty:
                selectedGarageIndex = (selectedGarageIndex + 1) % garageWebhooks.count
            case .select where !garageWebhooks.isEmpty:
                let hook = garageWebhooks[selectedGarageIndex]
                effects.append(.triggerGarageWebhook(hook.id))
                effects.append(.speakCue("Opening \(hook.name)"))
            case .back, .menu:
                screenMode = .mainMenu
            default:
                break
            }

        case .sosCountdown:
            break
        }

        return effects
    }

    public func triggerSosCountdown(secondsLeft: Int) {
        screenMode = .sosCountdown(secondsLeft: secondsLeft)
    }

    public func buildMirrorState() -> ClusterMirrorState {
        switch screenMode {
        case .mainMenu:
            return ClusterMirrorState(
                header: "OpenSAB",
                line1: selectedCategory.title,
                line2: mainMenuSubtitle(for: selectedCategory),
                iconId: selectedCategory.iconId,
                activeCategory: selectedCategory
            )
        case .navigationLive:
            if navigationState.isActive {
                return ClusterMirrorState(
                    header: navigationState.etaText.isEmpty ? "Navigation" : navigationState.etaText,
                    line1: navigationState.formattedDistance,
                    line2: navigationState.streetName.isEmpty ? navigationState.instruction : navigationState.streetName,
                    iconId: navigationState.maneuver.iconId,
                    activeCategory: .navigation
                )
            }
            return ClusterMirrorState(
                header: "Navigation",
                line1: "No Active Route",
                line2: "Start on iPhone",
                iconId: .navigation,
                activeCategory: .navigation
            )
        case .musicLive:
            return ClusterMirrorState(
                header: musicState.isPlaying ? "Playing" : "Paused",
                line1: musicState.title,
                line2: musicState.artist,
                iconId: .activeMusic,
                activeCategory: .music
            )
        case .weatherLive:
            if let w = weatherState {
                return ClusterMirrorState(
                    header: "Weather",
                    line1: "\(w.formattedTemp) \(w.summary)",
                    line2: String(format: "Wind %.0f km/h", w.windSpeedKmh),
                    iconId: w.iconId,
                    activeCategory: .weather
                )
            }
            return ClusterMirrorState(
                header: "Weather",
                line1: "Unavailable",
                line2: "Waiting GPS",
                iconId: .noWeather,
                activeCategory: .weather
            )
        case .garageMenu:
            if garageWebhooks.isEmpty {
                return ClusterMirrorState(
                    header: "Garage",
                    line1: "No Webhooks",
                    line2: "Add in iPhone App",
                    iconId: .noResults,
                    activeCategory: .garage
                )
            }
            let hook = garageWebhooks[selectedGarageIndex % garageWebhooks.count]
            return ClusterMirrorState(
                header: "Garage",
                line1: hook.name,
                line2: "Press Select",
                iconId: .favoritePlace,
                activeCategory: .garage
            )
        case .rideSummary:
            let mins = Int(currentRideDurationSeconds / 60)
            return ClusterMirrorState(
                header: "Ride Log",
                line1: String(format: "%.1f km", currentRideDistanceKm),
                line2: "\(mins) min",
                iconId: .review,
                activeCategory: .ride
            )
        case .sosCountdown(let secondsLeft):
            return ClusterMirrorState(
                header: "CRASH SOS",
                line1: "SOS in \(secondsLeft)s",
                line2: "Back to Cancel",
                iconId: .cancel,
                isPopup: true,
                activeCategory: selectedCategory
            )
        }
    }

    public func buildFrame(requestId: Int) -> ProjectionFrame {
        let mirror = buildMirrorState()
        switch screenMode {
        case .sosCountdown:
            return .popUp(ProjectionFrame.PopUp(
                requestId: requestId,
                bgColorId: .negative,
                iconId: .cancel,
                iconTintColorId: .pureWhite,
                text: "\(mirror.line1) - \(mirror.line2)",
                textColorId: .pureWhite,
                leftActionIconId: .popupCancel,
                leftActionIconTintColorId: .pureWhite,
                leftActionContentIconId: .icNone,
                leftActionContentIconTintColorId: .pureWhite,
                leftActionBgColorId: .greyDark
            ))

        case .mainMenu, .garageMenu:
            return .menuScreen(ProjectionFrame.MenuScreen(
                requestId: requestId,
                headerBgColorId: .blueDark,
                headerText: mirror.header,
                headerTextColorId: .pureWhite,
                bodyBgColorId: .pureBlack,
                upActionIconId: .menuArrowUp,
                upActionIconTintColorId: .greyLight,
                downActionIconId: .menuArrowDown,
                downActionIconTintColorId: .greyLight,
                leftActionIconId: .menuArrowLeft,
                leftActionIconTintColorId: .greyLight,
                rightActionIconId: .menuArrowRightBig,
                rightActionIconTintColorId: .pureWhite,
                contentIconId: mirror.iconId,
                contentIconTintColorId: .pureWhite,
                contentTextLine1: mirror.line1,
                contentTextColorIdLine1: .pureWhite,
                contentTextLine2: mirror.line2,
                contentTextColorIdLine2: .greyLight
            ))

        case .navigationLive, .musicLive, .weatherLive, .rideSummary:
            let hasMusicControls = (screenMode == .musicLive)
            return .liveScreen(ProjectionFrame.LiveScreen(
                requestId: requestId,
                headerBgColorId: .blueDark,
                headerText: mirror.header,
                headerTextColorId: .pureWhite,
                bodyBgColorId: .pureBlack,
                leftActionIconId: .liveArrowLeft,
                leftActionIconTintColorId: .pureWhite,
                leftActionContentIconId: .liveCancelOneButton,
                leftActionContentIconTintColorId: .pureWhite,
                leftActionBgColorId: .greyDark,
                rightActionIconId: hasMusicControls ? .liveArrowRight : .icNone,
                rightActionIconTintColorId: hasMusicControls ? .pureWhite : nil,
                rightActionContentIconId: hasMusicControls ? (musicState.isPlaying ? .livePause : .livePlay) : nil,
                rightActionContentIconTintColorId: hasMusicControls ? .pureWhite : nil,
                rightActionBgColorId: hasMusicControls ? .blue : nil,
                contentBgColorId: .pureBlack,
                contentIconId: mirror.iconId,
                contentIconTintColorId: .pureWhite,
                contentTextLine1: mirror.line1,
                contentTextColorIdLine1: .pureWhite,
                contentTextLine2: mirror.line2,
                contentTextColorIdLine2: .greyLight
            ))
        }
    }

    private func mainMenuSubtitle(for category: ClusterMenuCategory) -> String {
        switch category {
        case .navigation: return navigationState.isActive ? navigationState.formattedDistance : "Route & GPX"
        case .music: return musicState.title
        case .weather: return weatherState?.formattedTemp ?? "Forecast"
        case .garage: return "\(garageWebhooks.count) doors"
        case .ride: return String(format: "%.1f km", currentRideDistanceKm)
        }
    }
}
