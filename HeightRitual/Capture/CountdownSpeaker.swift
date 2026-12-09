import AVFoundation

/// What is heard around filming: "three, two, one" and a start sound before, an end sound after.
@MainActor
protocol CountdownSounding: AnyObject {
    /// Called when the film screen is ready, so the first word is not late.
    func prepare()
    func say(_ number: Int)
    func playStart()
    /// After the clip is closed, so it is not in the clip.
    func playEnd()
    func stop()
}

/// The system's English voice, a two-tone bell and a short falling pair of tones, both made for
/// this app (Resources/Sounds).
/// Plays through the app's own audio session (`AudioRoute`): the phone speaker.
@MainActor
final class CountdownSpeaker: CountdownSounding {
    private static let words = [1: "One", 2: "Two", 3: "Three"]

    private let voice = AVSpeechSynthesisVoice(language: "en-US")
    private lazy var synthesizer = AVSpeechSynthesizer()
    private lazy var bell = Bundle.main.url(forResource: "film-start", withExtension: "wav")
        .flatMap { try? AVAudioPlayer(contentsOf: $0) }
    private lazy var endTone = Bundle.main.url(forResource: "film-stop", withExtension: "wav")
        .flatMap { try? AVAudioPlayer(contentsOf: $0) }
    private var warm = false

    func prepare() {
        bell?.prepareToPlay()
        endTone?.prepareToPlay()
        // The first utterance loads the voice, which takes a moment; say something silent first.
        guard !warm else { return }
        warm = true
        speak("One", volume: 0)
    }

    func say(_ number: Int) {
        guard let word = Self.words[number] else { return }
        synthesizer.stopSpeaking(at: .immediate)
        speak(word, volume: 1)
    }

    func playStart() {
        bell?.currentTime = 0
        bell?.play()
    }

    func playEnd() {
        endTone?.currentTime = 0
        endTone?.play()
    }

    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
        bell?.stop()
    }

    private func speak(_ text: String, volume: Float) {
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = voice
        utterance.volume = volume
        synthesizer.speak(utterance)
    }
}
