import Foundation

public enum AudioChannel: String, Codable, Sendable, CaseIterable, Identifiable {
    case cabinHum
    case rainOnFuselage
    case highAltitudeWind
    case cockpitStatic

    public var id: String { rawValue }
    public var titleKey: String { "audio.channel.\(rawValue)" }

    public var defaultLevel: Double {
        switch self {
        case .cabinHum: return 0.55
        case .rainOnFuselage: return 0.0
        case .highAltitudeWind: return 0.35
        case .cockpitStatic: return 0.10
        }
    }

    public var centerFrequency: Double {
        switch self {
        case .cabinHum: return 92.5
        case .rainOnFuselage: return 1_400.0
        case .highAltitudeWind: return 320.0
        case .cockpitStatic: return 2_100.0
        }
    }

    public var modulationFrequency: Double {
        switch self {
        case .cabinHum: return 0.35
        case .rainOnFuselage: return 0.9
        case .highAltitudeWind: return 0.12
        case .cockpitStatic: return 6.5
        }
    }

    public var noiseAmount: Double {
        switch self {
        case .cabinHum: return 0.05
        case .rainOnFuselage: return 0.85
        case .highAltitudeWind: return 0.65
        case .cockpitStatic: return 0.30
        }
    }

    public var harmonicAmount: Double {
        switch self {
        case .cabinHum: return 0.9
        case .highAltitudeWind: return 0.35
        case .rainOnFuselage: return 0.1
        case .cockpitStatic: return 0.2
        }
    }
}

public struct ProceduralSynth: Sendable {
    public static let sampleRate: Double = 44_100
    public static let masterGain: Double = 0.35

    public struct NoiseSource: Sendable {
        private var state: UInt32

        public init(seed: UInt32) {
            state = seed == 0 ? 0x9E37_79B9 : seed
        }

        public mutating func next() -> Double {
            state = state &* 1_664_525 &+ 1_013_904_223
            let value = Double((state >> 8) & 0x00FF_FFFF) / Double(0x00FF_FFFF)
            return value * 2.0 - 1.0
        }
    }

    public init() {}

    public static func sample(
        channel: AudioChannel,
        time: Double,
        noise: Double
    ) -> Double {
        let angular = 2.0 * Double.pi * channel.centerFrequency * time
        let modulation = sin(2.0 * Double.pi * channel.modulationFrequency * time)
        let harmonic = sin(angular) * 0.65 + sin(angular * 2.0) * 0.25 + sin(angular * 3.0) * 0.1
        let modulated = harmonic * channel.harmonicAmount * (0.75 + 0.25 * modulation)
        let noisy = noise * channel.noiseAmount * (0.8 + 0.2 * modulation)
        return (modulated + noisy) * masterGain
    }

    public static func render(
        channels: [AudioChannel: Double],
        seconds: Double,
        sampleRate: Double = sampleRate,
        seed: UInt32 = 0x4A45_5442
    ) -> [Float] {
        guard seconds > 0, sampleRate > 0 else { return [] }
        let frameCount = Int(seconds * sampleRate)
        var noise = NoiseSource(seed: seed)
        var output: [Float] = []
        output.reserveCapacity(frameCount)
        for frame in 0..<frameCount {
            let time = Double(frame) / sampleRate
            let noiseValue = noise.next()
            var mixed = 0.0
            for channel in AudioChannel.allCases {
                let level = channels[channel] ?? 0
                guard level > 0 else { continue }
                mixed += sample(channel: channel, time: time, noise: noiseValue) * level
            }
            output.append(Float(max(-1.0, min(1.0, mixed))))
        }
        return output
    }

    public static func peak(of samples: [Float]) -> Float {
        samples.reduce(Float(0)) { max($0, abs($1)) }
    }

    public static func rootMeanSquare(of samples: [Float]) -> Double {
        guard !samples.isEmpty else { return 0 }
        let sum = samples.reduce(0.0) { $0 + Double($1) * Double($1) }
        return (sum / Double(samples.count)).squareRoot()
    }
}

public struct CabinChime: Sendable {
    public static let frequencies: [Double] = [880.0, 1_174.66]
    public static let duration: Double = 1.4
    public static let gain: Double = 0.28

    public init() {}

    public static func sample(time: Double) -> Double {
        guard time >= 0, time <= duration else { return 0 }
        let firstTone = tone(frequency: frequencies[0], time: time, windowStart: 0.0, windowEnd: 0.55)
        let secondTone = tone(frequency: frequencies[1], time: time, windowStart: 0.45, windowEnd: duration)
        return (firstTone + secondTone) * gain
    }

    private static func tone(frequency: Double, time: Double, windowStart: Double, windowEnd: Double) -> Double {
        guard time >= windowStart, time <= windowEnd else { return 0 }
        let localTime = time - windowStart
        let length = windowEnd - windowStart
        let attack = min(1.0, localTime / 0.05)
        let release = min(1.0, max(0.0, (length - localTime) / 0.25))
        let envelope = attack * release
        return sin(2.0 * Double.pi * frequency * localTime) * envelope
    }

    public static func samples(sampleRate: Double = ProceduralSynth.sampleRate) -> [Float] {
        let frameCount = Int(duration * sampleRate)
        var output: [Float] = []
        output.reserveCapacity(frameCount)
        for frame in 0..<frameCount {
            output.append(Float(max(-1.0, min(1.0, sample(time: Double(frame) / sampleRate)))))
        }
        return output
    }
}

public struct AudioMixerConfiguration: Equatable, Sendable {
    public var isEnabled: Bool
    public var levels: [AudioChannel: Double]
    public var allowsMixingWithOtherAudio: Bool

    public init(
        isEnabled: Bool = true,
        levels: [AudioChannel: Double] = AudioMixerConfiguration.defaultLevels,
        allowsMixingWithOtherAudio: Bool = true
    ) {
        self.isEnabled = isEnabled
        self.levels = levels
        self.allowsMixingWithOtherAudio = allowsMixingWithOtherAudio
    }

    public static let defaultLevels: [AudioChannel: Double] = Dictionary(
        uniqueKeysWithValues: AudioChannel.allCases.map { ($0, $0.defaultLevel) }
    )

    public var sessionCategory: String {
        "playback"
    }

    public var sessionOptions: [String] {
        allowsMixingWithOtherAudio ? ["mixWithOthers"] : []
    }

    public var backgroundModeEntry: String {
        "audio"
    }

    public func clampedLevel(for channel: AudioChannel) -> Double {
        min(max((levels[channel] ?? 0), 0), 1)
    }

    public mutating func setLevel(_ level: Double, for channel: AudioChannel) {
        levels[channel] = min(max(level, 0), 1)
    }

    public var enabledChannels: [AudioChannel] {
        AudioChannel.allCases.filter { clampedLevel(for: $0) > 0 }
    }
}

public enum HapticEvent: String, Codable, Sendable, CaseIterable, Identifiable {
    case boardingPassTorn
    case focusMilestone
    case landingTouchdown
    case stampPressed

    public var id: String { rawValue }
    public var titleKey: String { "haptic.\(rawValue)" }

    public var intensity: Double {
        switch self {
        case .boardingPassTorn: return 0.45
        case .focusMilestone: return 0.30
        case .landingTouchdown: return 0.75
        case .stampPressed: return 0.55
        }
    }

    public var sharpness: Double {
        switch self {
        case .boardingPassTorn: return 0.55
        case .focusMilestone: return 0.25
        case .landingTouchdown: return 0.40
        case .stampPressed: return 0.70
        }
    }
}
