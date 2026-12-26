import AVFoundation

final class SoundBox {
    private let engine = AVAudioEngine()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
    private var players: [AVAudioPlayerNode] = []
    private var squeaks: [AVAudioPCMBuffer] = []
    private var drips: [AVAudioPCMBuffer] = []
    private var breath: AVAudioPCMBuffer?
    private var next = 0
    private var lastSqueak = Date.distantPast

    func start() {
        guard players.isEmpty else { return }
        try? AVAudioSession.sharedInstance().setCategory(.playback, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        squeaks = [900.0, 1250, 1600, 2050, 2500].compactMap { noise(frequency: $0, q: 12, seconds: 0.09, gain: 3.2) }
        drips = (0..<3).compactMap { _ in sweep(from: Double.random(in: 900...1500), to: 420, seconds: 0.12, gain: 0.12) }
        breath = noise(frequency: 520, q: 0.7, seconds: 1.3, gain: 0.55)
        for _ in 0..<6 {
            let player = AVAudioPlayerNode()
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: format)
            players.append(player)
        }
        do {
            try engine.start()
            players.forEach { $0.play() }
        } catch {
            players = []
        }
    }

    func squeak(speed: Double) {
        let now = Date()
        guard speed > 0.04, !squeaks.isEmpty, now.timeIntervalSince(lastSqueak) > 0.075 else { return }
        lastSqueak = now
        play(squeaks[min(squeaks.count - 1, max(0, Int(speed * 3)))], volume: Float(min(1, 0.3 + speed * 0.5)))
    }

    func plink() { play(drips.randomElement(), volume: 0.8) }

    func puff() { play(breath, volume: 1) }

    private func play(_ buffer: AVAudioPCMBuffer?, volume: Float) {
        guard let buffer, !players.isEmpty, engine.isRunning else { return }
        next = (next + 1) % players.count
        players[next].volume = volume
        players[next].scheduleBuffer(buffer, at: nil, options: .interrupts)
    }

    private func buffer(seconds: Double) -> AVAudioPCMBuffer? {
        let frames = AVAudioFrameCount(seconds * format.sampleRate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) else { return nil }
        buffer.frameLength = frames
        return buffer
    }

    private func noise(frequency: Double, q: Double, seconds: Double, gain: Double) -> AVAudioPCMBuffer? {
        guard let out = buffer(seconds: seconds), let data = out.floatChannelData?[0] else { return nil }
        let w = 2 * Double.pi * frequency / format.sampleRate
        let alpha = sin(w) / (2 * q)
        let a0 = 1 + alpha, a1 = -2 * cos(w), a2 = 1 - alpha
        var x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0
        let total = Int(out.frameLength)
        for i in 0..<total {
            let x = Double.random(in: -1...1)
            let y = (alpha * x - alpha * x2 - a1 * y1 - a2 * y2) / a0
            x2 = x1
            x1 = x
            y2 = y1
            y1 = y
            let shaped = y * gain * sin(Double.pi * Double(i) / Double(total))
            data[i] = Float(max(-1, min(1, shaped)))
        }
        return out
    }

    private func sweep(from: Double, to: Double, seconds: Double, gain: Double) -> AVAudioPCMBuffer? {
        guard let out = buffer(seconds: seconds), let data = out.floatChannelData?[0] else { return nil }
        var phase = 0.0
        let total = Int(out.frameLength)
        for i in 0..<total {
            let t = Double(i) / Double(total)
            phase += 2 * Double.pi * (from * pow(to / from, t)) / format.sampleRate
            data[i] = Float(sin(phase) * exp(-4 * t) * gain)
        }
        return out
    }
}
