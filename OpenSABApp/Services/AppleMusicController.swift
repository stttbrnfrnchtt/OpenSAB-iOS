import Combine
import Foundation
import MediaPlayer
import OpenSABCore

@MainActor
public final class AppleMusicController: ObservableObject {
    @Published public private(set) var nowPlaying = MusicNowPlayingState()

    private let player = MPMusicPlayerController.systemMusicPlayer

    public init() {
        NotificationCenter.default.addObserver(
            forName: .MPMusicPlayerControllerNowPlayingItemDidChange,
            object: player,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
        NotificationCenter.default.addObserver(
            forName: .MPMusicPlayerControllerPlaybackStateDidChange,
            object: player,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
        player.beginGeneratingPlaybackNotifications()
        refresh()
    }

    public func refresh() {
        let item = player.nowPlayingItem
        nowPlaying = MusicNowPlayingState(
            title: item?.title ?? "No Track",
            artist: item?.artist ?? "Apple Music",
            isPlaying: player.playbackState == .playing
        )
    }

    public func togglePlayPause() {
        if player.playbackState == .playing {
            player.pause()
        } else {
            player.play()
        }
        refresh()
    }

    public func nextTrack() {
        player.skipToNextItem()
        refresh()
    }

    public func previousTrack() {
        player.skipToPreviousItem()
        refresh()
    }
}
