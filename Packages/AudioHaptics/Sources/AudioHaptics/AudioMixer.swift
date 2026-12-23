import AVFoundation
import Foundation
#if os(iOS)
import CoreHaptics
import UIKit
#endif

final class SynthRenderState: @unchecked Sendable {
    private let levels: UnsafeMutablePointer<Float>
    private let channelCount = AudioChannel.allCases.count
    private var noise = ProceduralSynth.NoiseSource(seed: 0x4A45_5442)
    private var frame: UInt64 = 0
    private let sampleRate: Double

    init(sampleRate: Double = ProceduralSynth.sampleRate, initialLevels: [AudioChannel: Double]) {
        self.sampleRate = sampleRate
        levels = UnsafeMutablePointer<Float>.allocate(capacity: channelCount)
        levels.initialize(repeating: 0, count: channelCount)
        for (index, channel) in AudioChannel.allCases.enumerated() {
            levels[index] = Float(initialLevels[channel] ?? channel.defaultLevel)
        }
    }

    deinit {
        levels.deinitialize(count: channelCount)
        levels.deallocate()
    }

    func setLevel(_ level: Float, at index: Int) {
        guard index >= 0, index < channelCount else { return }
        levels[index] = max(0, min(1, level))
    }

    func level(at index: Int) -> Double {
        guard index >= 0, index < channelCount else { return 0 }
        return Double(levels[index])
    }

    func nextSample() -> Float {
        let time = Double(frame) / sampleRate
        frame &+= 1
        let noiseValue = noise.next()
        var mixed = 0.0
        for (index, channel) in AudioChannel.allCases.enumerated() {
            let level = Double(levels[index])
            guard level > 0 else { continue }
            mixed += ProceduralSynth.sample(channel: channel, time: time, noise: noiseValue) * level
        }
        return Float(max(-1.0, min(1.0, mixed)))
    }
}

@MainActor
public final class AudioMixer: ObservableObject {
    public static let channelCount = AudioChannel.allCases.count
    public static let backgroundModeEntry = "audio"

    @Published public private(set) var isRunning = false
    @Published public private(set) var configuration: AudioMixerConfiguration
    @Published public private(set) var lastErrorDescription: String?

    private let renderState: SynthRenderState
    private var engine: AVAudioEngine?
    private var sourceNode: AVAudioSourceNode?
    private var chimePlayer: AVAudioPlayerNode?

    public init(configuration: AudioMixerConfiguration = AudioMixerConfiguration()) {
        self.configuration = configuration
        self.renderState = SynthRenderState(initialLevels: configuration.levels)
    }

    public func start() {
        guard !isRunning, configuration.isEnabled else { return }
        configureSession()
        let engine = AVAudioEngine()
        guard let format = AVAudioFormat(standardFormatWithSampleRate: ProceduralSynth.sampleRate, channels: 1) else {
            lastErrorDescription = "audio format unavailable"
            return
        }
        let state = renderState
        let node = AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList -> OSStatus in
            let buffers = UnsafeMutableAudioBufferListPointer(audioBufferList)
            for frame in 0..<Int(frameCount) {
                let value = state.nextSample()
                for buffer in buffers {
                    guard let data = buffer.mData else { continue }
                    data.assumingMemoryBound(to: Float.self)[frame] = value
                }
            }
            return noErr
        }
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)

        let player = AVAudioPlayerNode()
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)

        engine.prepare()
        do {
            try engine.start()
            isRunning = true
            lastErrorDescription = nil
        } catch {
            lastErrorDescription = error.localizedDescription
            return
        }
        self.engine = engine
        self.sourceNode = node
        self.chimePlayer = player
    }

    public func stop() {
        chimePlayer?.stop()
        engine?.stop()
        engine = nil
        sourceNode = nil
        chimePlayer = nil
        isRunning = false
    }

    public func setLevel(_ level: Double, for channel: AudioChannel) {
        configuration.setLevel(level, for: channel)
        if let index = AudioChannel.allCases.firstIndex(of: channel) {
            renderState.setLevel(Float(configuration.clampedLevel(for: channel)), at: index)
        }
    }

    public func level(for channel: AudioChannel) -> Double {
        configuration.clampedLevel(for: channel)
    }

    public func playChime() {
        guard let chimePlayer else { return }
        guard let format = AVAudioFormat(standardFormatWithSampleRate: ProceduralSynth.sampleRate, channels: 1) else {
            return
        }
        let samples = CabinChime.samples()
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)) else {
            return
        }
        buffer.frameLength = AVAudioFrameCount(samples.count)
        if let destination = buffer.floatChannelData?[0] {
            for index in samples.indices {
                destination[index] = samples[index]
            }
        }
        chimePlayer.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        if !chimePlayer.isPlaying {
            chimePlayer.play()
        }
    }

    private func configureSession() {
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, options: [.mixWithOthers])
        try? session.setActive(true)
        #endif
    }
}

public final class HapticsEngine {
    public private(set) var isSupported: Bool
    public static let noOpFallbackReason = "haptics unavailable on this device"

    #if os(iOS)
    private var engine: CHHapticEngine?
    #endif

    public static var isPlatformSupported: Bool {
        #if os(iOS)
        return CHHapticEngine.capabilitiesForHardware().supportsHaptics
        #else
        return false
        #endif
    }

    public init(isSupported: Bool? = nil) {
        self.isSupported = isSupported ?? HapticsEngine.isPlatformSupported
    }

    public func prepare() {
        guard isSupported else { return }
        #if os(iOS)
        guard engine == nil else { return }
        let created = try? CHHapticEngine()
        created?.isAutoShutdownEnabled = true
        try? created?.start()
        engine = created
        if created == nil { isSupported = false }
        #endif
    }

    public func play(_ event: HapticEvent) {
        guard isSupported else { return }
        #if os(iOS)
        prepare()
        guard let engine else { return }
        let intensity = CHHapticEventParameter(parameterID: .hapticIntensity, value: Float(event.intensity))
        let sharpness = CHHapticEventParameter(parameterID: .hapticSharpness, value: Float(event.sharpness))
        let haptic = CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [intensity, sharpness],
            relativeTime: 0
        )
        guard let pattern = try? CHHapticPattern(events: [haptic], parameters: []) else { return }
        guard let player = try? engine.makePlayer(with: pattern) else { return }
        try? player.start(atTime: 0)
        #endif
    }

    public func stop() {
        #if os(iOS)
        engine?.stop(completionHandler: nil)
        engine = nil
        #endif
    }
}

public struct FocusGuardConfig: Equatable, Sendable {
    public var graceSeconds: TimeInterval
    public var isStrictModeEnabled: Bool

    public init(graceSeconds: TimeInterval = 20, isStrictModeEnabled: Bool = false) {
        self.graceSeconds = graceSeconds
        self.isStrictModeEnabled = isStrictModeEnabled
    }

    public func registersDiversion(backgroundedSeconds: TimeInterval) -> Bool {
        guard isStrictModeEnabled else { return false }
        return backgroundedSeconds > max(0, graceSeconds)
    }
}
