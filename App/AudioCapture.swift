import AVFoundation

/// Microphone to 16 kHz mono float samples. `onSamples` runs on the audio thread.
final class AudioCapture {
    private var engine = AVAudioEngine()
    private let onSamples: ([Float]) -> Void

    init(onSamples: @escaping ([Float]) -> Void) { self.onSamples = onSamples }

    func start() throws {
        let session = AVAudioSession.sharedInstance()
        // Mixing lets music keep playing; it must be playAndRecord to allow that.
        try session.setCategory(.playAndRecord, mode: .default, options: [.mixWithOthers, .defaultToSpeaker])
        try session.setActive(true)
        try startEngine()
    }

    /// Also called when the audio hardware changes. An engine keeps the old hardware
    /// format, and a tap with an outdated format is a fatal error, so start afresh.
    func startEngine() throws {
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        engine = AVAudioEngine()
        let input = engine.inputNode
        guard input.outputFormat(forBus: 0).sampleRate > 0, input.outputFormat(forBus: 0).channelCount > 0 else {
            throw RecognizerError(message: "No microphone available")
        }
        let target = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16000, channels: 1, interleaved: false)!
        var converter: AVAudioConverter?
        let onSamples = onSamples
        // Format nil: always the hardware's current one.
        input.installTap(onBus: 0, bufferSize: 4800, format: nil) { buffer, _ in
            if converter?.inputFormat != buffer.format { converter = AVAudioConverter(from: buffer.format, to: target) }
            let capacity = AVAudioFrameCount(Double(buffer.frameLength) * 16000 / buffer.format.sampleRate) + 32
            guard let converter, let out = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: capacity) else { return }
            var used = false
            converter.convert(to: out, error: nil) { _, status in
                status.pointee = used ? .noDataNow : .haveData
                defer { used = true }
                return used ? nil : buffer
            }
            guard out.frameLength > 0, let data = out.floatChannelData else { return }
            onSamples(Array(UnsafeBufferPointer(start: data[0], count: Int(out.frameLength))))
        }
        engine.prepare()
        try engine.start()
    }

    func owns(_ object: Any?) -> Bool { object as? AVAudioEngine === engine }

    func stop() {
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
