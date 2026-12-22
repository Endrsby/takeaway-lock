import AVFoundation
import MediaPlayer

/// Reads the keys aloud while the person types them in Settings.
/// Everything is made into one recording first, because iOS can suspend an app that goes quiet in the background.
@MainActor
final class Speaker: NSObject, AVAudioPlayerDelegate {
    enum Part {
        case say(String)
        case pause(Double)
    }

    struct Failure: Error {}

    private var player: AVAudioPlayer?
    private var onFinish: (() -> Void)?

    static func script(for code: [Int]) -> [Part] {
        let keys = { Typing.keys(for: code).flatMap { [Part.say($0.spoken), .pause(1.3)] } }
        return [
            .say("Go to Settings, Screen Time, and stop at the new passcode screen. I'll start in 40 seconds."), .pause(20),
            .say("20 seconds."), .pause(9),
            .say("10 seconds."), .pause(8),
            .say("Type what I say. Starting now."), .pause(1),
        ] + keys() + [
            .pause(1.5), .say("Now type it again. The wrong digits are different this time."), .pause(1.5),
        ] + keys() + [
            .pause(1), .say("Finished. Go back to Takeaway Lock."),
        ]
    }

    func play(_ parts: [Part], onFinish: @escaping () -> Void) async throws {
        stop()
        let recording = try await Self.record(parts)
        try AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
        try AVAudioSession.sharedInstance().setActive(true)
        let player = try AVAudioPlayer(data: recording)
        player.delegate = self
        guard player.play() else { throw Failure() }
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

    private struct Clip: Sendable {
        var samples: [Float] = []
        var rate = 22050.0
    }

    private static func record(_ parts: [Part]) async throws -> Data {
        var clips: [String: Clip] = [:]
        var rate = 22050.0
        for case .say(let text) in parts where clips[text] == nil {
            let clip = try await speak(text)
            clips[text] = clip
            rate = clip.rate
        }
        var samples: [Float] = []
        for part in parts {
            switch part {
            case .say(let text): samples += clips[text]?.samples ?? []
            case .pause(let seconds): samples += [Float](repeating: 0, count: Int(seconds * rate))
            }
        }
        return wav(samples, rate: Int(rate))
    }

    /// Outside the main actor because the speech engine calls back on its own thread.
    private nonisolated static func speak(_ text: String) async throws -> Clip {
        let synthesizer = AVSpeechSynthesizer()
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-GB")
        let (stream, continuation) = AsyncStream.makeStream(of: Clip?.self)
        synthesizer.write(utterance) { @Sendable buffer in
            guard let buffer = buffer as? AVAudioPCMBuffer, buffer.frameLength > 0 else {
                continuation.yield(nil)
                return
            }
            continuation.yield(Clip(samples: samples(in: buffer), rate: buffer.format.sampleRate))
        }
        let timeout = Task {
            try await Task.sleep(for: .seconds(15))
            continuation.finish()
        }
        defer { timeout.cancel() }
        var whole = Clip()
        for await piece in stream {
            guard let piece else {
                // An empty buffer marks the end.
                withExtendedLifetime(synthesizer) {}
                if whole.samples.isEmpty { break }
                return whole
            }
            whole.samples += piece.samples
            whole.rate = piece.rate
        }
        throw Failure()
    }

    private nonisolated static func samples(in buffer: AVAudioPCMBuffer) -> [Float] {
        let count = Int(buffer.frameLength), step = buffer.stride
        if let data = buffer.floatChannelData { return (0..<count).map { data[0][$0 * step] } }
        if let data = buffer.int16ChannelData { return (0..<count).map { Float(data[0][$0 * step]) / 32768 } }
        if let data = buffer.int32ChannelData { return (0..<count).map { Float(data[0][$0 * step]) / 2_147_483_648 } }
        return []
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
