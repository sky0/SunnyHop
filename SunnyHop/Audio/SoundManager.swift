import AVFoundation
import Foundation

/// Retro 8-bit sound effects generated purely in memory via `AVAudioEngine`.
/// Requires zero bundled audio files and gracefully no-ops if audio hardware is unavailable.
final class SoundManager {
    static let shared = SoundManager()

    enum Effect: CaseIterable {
        case jump
        case coin
        case bump
        case breakBlock
        case powerUp
        case stomp
        case kick
        case hurt
        case oneUp
        case stageClear
        case gameOver
        case pause
    }

    enum Waveform {
        case square
        case triangle
        case noise
    }

    struct Note {
        let startFreq: Double
        let endFreq: Double
        let duration: Double
        let volume: Float
        let waveform: Waveform
    }

    var isMuted: Bool = UserDefaults.standard.bool(forKey: GameState.mutedKey)

    private let engine = AVAudioEngine()
    private let sampleRate: Double = 44_100
    private var players: [AVAudioPlayerNode] = []
    private var buffers: [Effect: AVAudioPCMBuffer] = [:]
    private var nextPlayerIndex = 0
    private var isEngineReady = false

    private init() {
        configureSessionAndEngine()
        prebuildBuffers()
    }

    private func configureSessionAndEngine() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            // Keep going; some environments or simulators can still play or quietly ignore.
        }

        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else {
            return
        }

        // Pool of 6 player nodes so overlapping coins/stomps/jumps never cut each other off.
        for _ in 0..<6 {
            let node = AVAudioPlayerNode()
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: format)
            players.append(node)
        }
        engine.mainMixerNode.outputVolume = 0.35

        do {
            try engine.start()
            isEngineReady = true
        } catch {
            isEngineReady = false
        }
    }

    func play(_ effect: Effect) {
        guard !isMuted, isEngineReady, let buffer = buffers[effect], !players.isEmpty else { return }

        if !engine.isRunning {
            do {
                try engine.start()
            } catch {
                return
            }
        }

        let player = players[nextPlayerIndex]
        nextPlayerIndex = (nextPlayerIndex + 1) % players.count
        player.stop()
        player.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        player.play()
    }

    private func prebuildBuffers() {
        for effect in Effect.allCases {
            buffers[effect] = buildBuffer(for: sequence(for: effect))
        }
    }

    private func sequence(for effect: Effect) -> [Note] {
        switch effect {
        case .jump:
            return [Note(startFreq: 260, endFreq: 680, duration: 0.14, volume: 0.32, waveform: .square)]
        case .coin:
            return [
                Note(startFreq: 988, endFreq: 988, duration: 0.065, volume: 0.30, waveform: .square),
                Note(startFreq: 1319, endFreq: 1319, duration: 0.18, volume: 0.28, waveform: .square)
            ]
        case .bump:
            return [Note(startFreq: 180, endFreq: 80, duration: 0.09, volume: 0.36, waveform: .triangle)]
        case .breakBlock:
            return [
                Note(startFreq: 240, endFreq: 90, duration: 0.06, volume: 0.32, waveform: .noise),
                Note(startFreq: 180, endFreq: 65, duration: 0.09, volume: 0.24, waveform: .noise)
            ]
        case .powerUp:
            return [
                Note(startFreq: 392, endFreq: 392, duration: 0.07, volume: 0.28, waveform: .square),
                Note(startFreq: 523, endFreq: 523, duration: 0.07, volume: 0.28, waveform: .square),
                Note(startFreq: 659, endFreq: 659, duration: 0.07, volume: 0.28, waveform: .square),
                Note(startFreq: 784, endFreq: 784, duration: 0.07, volume: 0.28, waveform: .square),
                Note(startFreq: 1046, endFreq: 1046, duration: 0.18, volume: 0.30, waveform: .square)
            ]
        case .stomp:
            return [
                Note(startFreq: 380, endFreq: 150, duration: 0.08, volume: 0.34, waveform: .square),
                Note(startFreq: 520, endFreq: 700, duration: 0.06, volume: 0.20, waveform: .triangle)
            ]
        case .kick:
            return [Note(startFreq: 320, endFreq: 110, duration: 0.09, volume: 0.38, waveform: .square)]
        case .hurt:
            return [
                Note(startFreq: 420, endFreq: 240, duration: 0.10, volume: 0.32, waveform: .square),
                Note(startFreq: 240, endFreq: 110, duration: 0.18, volume: 0.28, waveform: .square)
            ]
        case .oneUp:
            return [
                Note(startFreq: 659, endFreq: 659, duration: 0.07, volume: 0.26, waveform: .square),
                Note(startFreq: 784, endFreq: 784, duration: 0.07, volume: 0.26, waveform: .square),
                Note(startFreq: 1319, endFreq: 1319, duration: 0.07, volume: 0.26, waveform: .square),
                Note(startFreq: 1046, endFreq: 1046, duration: 0.07, volume: 0.26, waveform: .square),
                Note(startFreq: 1175, endFreq: 1175, duration: 0.07, volume: 0.26, waveform: .square),
                Note(startFreq: 1568, endFreq: 1568, duration: 0.16, volume: 0.28, waveform: .square)
            ]
        case .stageClear:
            return [
                Note(startFreq: 523, endFreq: 523, duration: 0.09, volume: 0.28, waveform: .square),
                Note(startFreq: 659, endFreq: 659, duration: 0.09, volume: 0.28, waveform: .square),
                Note(startFreq: 784, endFreq: 784, duration: 0.09, volume: 0.28, waveform: .square),
                Note(startFreq: 1046, endFreq: 1046, duration: 0.12, volume: 0.30, waveform: .square),
                Note(startFreq: 784, endFreq: 784, duration: 0.09, volume: 0.28, waveform: .square),
                Note(startFreq: 1046, endFreq: 1046, duration: 0.34, volume: 0.30, waveform: .square)
            ]
        case .gameOver:
            return [
                Note(startFreq: 523, endFreq: 523, duration: 0.14, volume: 0.28, waveform: .triangle),
                Note(startFreq: 392, endFreq: 392, duration: 0.14, volume: 0.28, waveform: .triangle),
                Note(startFreq: 330, endFreq: 330, duration: 0.18, volume: 0.28, waveform: .triangle),
                Note(startFreq: 262, endFreq: 220, duration: 0.36, volume: 0.30, waveform: .triangle)
            ]
        case .pause:
            return [
                Note(startFreq: 659, endFreq: 659, duration: 0.06, volume: 0.22, waveform: .square),
                Note(startFreq: 523, endFreq: 523, duration: 0.06, volume: 0.22, waveform: .square)
            ]
        }
    }

    private func buildBuffer(for notes: [Note]) -> AVAudioPCMBuffer? {
        let totalSamples = notes.reduce(0) { $0 + Int($1.duration * sampleRate) }
        guard totalSamples > 0,
              let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(totalSamples)),
              let channel = buffer.floatChannelData?[0] else {
            return nil
        }

        buffer.frameLength = AVAudioFrameCount(totalSamples)
        var offset = 0
        var phase: Double = 0

        for note in notes {
            let count = Int(note.duration * sampleRate)
            for i in 0..<count {
                let t = Double(i) / Double(max(1, count))
                let freq = note.startFreq + (note.endFreq - note.startFreq) * t
                phase += freq / sampleRate
                if phase >= 1.0 { phase -= 1.0 }

                let rawSample: Float
                switch note.waveform {
                case .square:
                    rawSample = phase < 0.5 ? 1.0 : -1.0
                case .triangle:
                    rawSample = Float(1.0 - 4.0 * abs(phase - 0.5))
                case .noise:
                    rawSample = Float.random(in: -1.0...1.0)
                }

                // Short attack/release envelope prevents audio clicks.
                let env: Float
                if t < 0.06 {
                    env = Float(t / 0.06)
                } else {
                    env = Float(1.0 - pow(t, 1.8) * 0.7)
                }

                channel[offset + i] = rawSample * note.volume * env
            }
            offset += count
        }

        return buffer
    }
}
