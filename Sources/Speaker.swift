import AVFoundation
import MediaPlayer

/// Reads the keys aloud while the person types them in Settings.
/// The clips come with the app, because iPhones can't always turn speech into a recording.
/// They are joined into one recording first, because iOS can suspend an app that goes quiet in the background.
@MainActor
final class Speaker: NSObject, AVAudioPlayerDelegate {
    enum Part {
        /// The name of a clip made by Tools/voice.sh.
        case say(String)
        case pause(Double)
    }

    struct Failure: Error { let reason: String }

    private var player: AVAudioPlayer?
    private var onFinish: (() -> Void)?

    static func script(for code: [Int]) -> [Part] {
        let keys = { Typing.keys(for: code).flatMap { [Part.say($0.clip), .pause(1.3)] } }
        return [
            .say("intro"), .pause(20),
            .say("twenty"), .pause(9),
            .say("ten"), .pause(8),
            .say("start"), .pause(1),
        ] + keys() + [
            .pause(1.5), .say("again"), .pause(1.5),
        ] + keys() + [
            .pause(1), .say("finished"),
        ]
    }

    func play(_ parts: [Part], onFinish: @escaping () -> Void) throws {
        stop()
        let recording = try Self.record(parts)
        try AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
        try AVAudioSession.sharedInstance().setActive(true)
        let player = try AVAudioPlayer(data: recording)
        player.delegate = self
        guard player.play() else { throw Failure(reason: "playback didn't start") }
        self.player = player
        self.onFinish = onFinish
        showControls()
    }

    func stop() {
        player?.stop()
        player = nil
        onFinish = nil
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            let finished = onFinish
            stop()
            finished?()
        }
    }

    /// Lets Control Center and headphones pause the reading.
    private func showControls() {
        let commands = MPRemoteCommandCenter.shared()
        for (command, playing) in [(commands.playCommand, true), (commands.pauseCommand, false)] {
            command.removeTarget(nil)
            command.addTarget { @Sendable [weak self] _ in
                Task { @MainActor in
                    if playing { self?.player?.play() } else { self?.player?.pause() }
                }
                return .success
            }
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [MPMediaItemPropertyTitle: "Hidden passcode"]
    }

    // MARK: Recording

    /// Every clip is recorded at this rate by Tools/voice.sh.
    private static let rate = 22050.0

    private static func record(_ parts: [Part]) throws -> Data {
        var clips: [String: [Float]] = [:]
        var samples: [Float] = []
        for part in parts {
            switch part {
            case .say(let name):
                let clip = try clips[name] ?? load(name)
                clips[name] = clip
                samples += clip
            case .pause(let seconds):
                samples += [Float](repeating: 0, count: Int(seconds * rate))
            }
        }
        return wav(samples, rate: Int(rate))
    }

    private static func load(_ name: String) throws -> [Float] {
        guard let url = Bundle.main.url(forResource: "voice-\(name)", withExtension: "wav") else {
            throw Failure(reason: "\(name) is missing")
        }
        let file = try AVAudioFile(forReading: url)
        guard file.processingFormat.sampleRate == rate,
              let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)) else {
            throw Failure(reason: "\(name) has the wrong format")
        }
        try file.read(into: buffer)
        guard let data = buffer.floatChannelData, buffer.frameLength > 0 else { throw Failure(reason: "\(name) is empty") }
        return Array(UnsafeBufferPointer(start: data[0], count: Int(buffer.frameLength)))
    }

    /// A 16-bit mono WAV, kept in memory so the digits are never written to a file.
    private static func wav(_ samples: [Float], rate: Int) -> Data {
        var data = Data()
        func add<T: FixedWidthInteger>(_ value: T) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
        let size = samples.count * 2
        data.append(contentsOf: "RIFF".utf8); add(UInt32(36 + size)); data.append(contentsOf: "WAVEfmt ".utf8)
        add(UInt32(16)); add(UInt16(1)); add(UInt16(1)); add(UInt32(rate)); add(UInt32(rate * 2)); add(UInt16(2)); add(UInt16(16))
        data.append(contentsOf: "data".utf8); add(UInt32(size))
        for sample in samples { add(Int16(max(-1, min(1, sample)) * 32767)) }
        return data
    }
}
