import AVFoundation
import Foundation

public final class HelmetSpeechService {
    private let synthesizer = AVSpeechSynthesizer()
    public var isEnabled = true

    public init() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers, .allowBluetoothA2DP])
    }

    public func speak(_ text: String) {
        guard isEnabled, !text.isEmpty else { return }
        try? AVAudioSession.sharedInstance().setActive(true)
        let utterance = AVSpeechUtterance(string: text)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        synthesizer.speak(utterance)
    }
}
