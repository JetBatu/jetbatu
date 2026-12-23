import XCTest

@testable import AudioHaptics

final class ProceduralSynthTests: XCTestCase {
    func testFourChannelsExistWithStableIdentities() {
        XCTAssertEqual(AudioChannel.allCases.count, 4)
        XCTAssertEqual(
            Set(AudioChannel.allCases.map(\.rawValue)),
            ["cabinHum", "rainOnFuselage", "highAltitudeWind", "cockpitStatic"]
        )
        for channel in AudioChannel.allCases {
            XCTAssertTrue((0...1).contains(channel.defaultLevel), channel.rawValue)
            XCTAssertGreaterThan(channel.centerFrequency, 0)
            XCTAssertTrue((0...1).contains(channel.noiseAmount))
            XCTAssertEqual(channel.titleKey, "audio.channel.\(channel.rawValue)")
        }
    }

    func testRenderingIsDeterministic() {
        let levels = AudioMixerConfiguration.defaultLevels
        let first = ProceduralSynth.render(channels: levels, seconds: 0.1)
        let second = ProceduralSynth.render(channels: levels, seconds: 0.1)
        XCTAssertEqual(first.count, 4_410)
        XCTAssertEqual(first, second)
    }

    func testRenderingStaysInsideTheUnitRange() {
        let samples = ProceduralSynth.render(channels: AudioMixerConfiguration.defaultLevels, seconds: 0.25)
        XCTAssertLessThanOrEqual(ProceduralSynth.peak(of: samples), 1.0)
        XCTAssertGreaterThan(ProceduralSynth.rootMeanSquare(of: samples), 0.0001)
    }

    func testSilenceWhenEveryChannelIsMuted() {
        let muted = Dictionary(uniqueKeysWithValues: AudioChannel.allCases.map { ($0, 0.0) })
        let samples = ProceduralSynth.render(channels: muted, seconds: 0.05)
        XCTAssertEqual(ProceduralSynth.peak(of: samples), 0)
    }

    func testChannelsSoundDifferentFromEachOther() {
        let samples = AudioChannel.allCases.map { channel in
            ProceduralSynth.render(channels: [channel: 1.0], seconds: 0.05, seed: 7)
        }
        for index in samples.indices {
            for other in samples.indices where other > index {
                XCTAssertNotEqual(samples[index], samples[other], "channels must not share a waveform")
            }
        }
    }

    func testEmptyRequestProducesNoSamples() {
        XCTAssertTrue(ProceduralSynth.render(channels: AudioMixerConfiguration.defaultLevels, seconds: 0).isEmpty)
        XCTAssertEqual(ProceduralSynth.peak(of: ProceduralSynth.render(channels: [:], seconds: 0.01)), 0)
    }

    func testCabinChimeIsTwoToneAndFinite() {
        XCTAssertEqual(CabinChime.frequencies.count, 2)
        XCTAssertEqual(CabinChime.duration, 1.4, accuracy: 1e-9)
        let samples = CabinChime.samples()
        XCTAssertEqual(samples.count, Int(1.4 * ProceduralSynth.sampleRate))
        XCTAssertLessThanOrEqual(ProceduralSynth.peak(of: samples), 1.0)
        XCTAssertEqual(CabinChime.sample(time: -1), 0)
        XCTAssertEqual(CabinChime.sample(time: 2.0), 0)
    }

    func testCabinChimeEnvelopeStartsAndEndsSilent() {
        XCTAssertEqual(CabinChime.sample(time: 0), 0, accuracy: 1e-9)
        XCTAssertEqual(CabinChime.sample(time: CabinChime.duration), 0, accuracy: 1e-9)
        XCTAssertGreaterThan(peak(from: 0.10, to: 0.30), 0.01)
        XCTAssertGreaterThan(peak(from: 0.80, to: 1.00), 0.01)
    }

    private func peak(from start: Double, to end: Double) -> Double {
        stride(from: start, through: end, by: 1.0 / 8_000.0)
            .map { abs(CabinChime.sample(time: $0)) }
            .max() ?? 0
    }

    func testConfigurationClampsLevelsAndListsEnabledChannels() {
        var configuration = AudioMixerConfiguration()
        configuration.setLevel(9.0, for: .cabinHum)
        XCTAssertEqual(configuration.clampedLevel(for: .cabinHum), 1.0)
        configuration.setLevel(-4, for: .rainOnFuselage)
        XCTAssertEqual(configuration.clampedLevel(for: .rainOnFuselage), 0.0)
        XCTAssertFalse(configuration.enabledChannels.contains(.rainOnFuselage))
        XCTAssertTrue(configuration.enabledChannels.contains(.cabinHum))
    }

    func testConfigurationDeclaresPlaybackSessionAndBackgroundAudio() {
        let configuration = AudioMixerConfiguration()
        XCTAssertEqual(configuration.sessionCategory, "playback")
        XCTAssertEqual(configuration.sessionOptions, ["mixWithOthers"])
        XCTAssertEqual(configuration.backgroundModeEntry, "audio")
        XCTAssertEqual(AudioMixer.channelCount, 4)
        XCTAssertEqual(AudioMixer.backgroundModeEntry, "audio")
        XCTAssertTrue(AudioMixerConfiguration(allowsMixingWithOtherAudio: false).sessionOptions.isEmpty)
    }

    func testHapticEventsAreBoundedAndNamed() {
        XCTAssertEqual(HapticEvent.allCases.count, 4)
        for event in HapticEvent.allCases {
            XCTAssertTrue((0...1).contains(event.intensity), event.rawValue)
            XCTAssertTrue((0...1).contains(event.sharpness), event.rawValue)
            XCTAssertEqual(event.titleKey, "haptic.\(event.rawValue)")
        }
    }

    func testHapticsFallBackToANoOpWhenUnsupported() {
        let engine = HapticsEngine(isSupported: false)
        XCTAssertFalse(engine.isSupported)
        engine.prepare()
        engine.play(.landingTouchdown)
        engine.stop()
        XCTAssertFalse(engine.isSupported)
        XCTAssertEqual(HapticsEngine.noOpFallbackReason, "haptics unavailable on this device")
    }

    func testFocusGuardOnlyRegistersDiversionsInStrictMode() {
        let off = FocusGuardConfig(graceSeconds: 20, isStrictModeEnabled: false)
        XCTAssertFalse(off.registersDiversion(backgroundedSeconds: 999))
        let on = FocusGuardConfig(graceSeconds: 20, isStrictModeEnabled: true)
        XCTAssertFalse(on.registersDiversion(backgroundedSeconds: 19))
        XCTAssertTrue(on.registersDiversion(backgroundedSeconds: 21))
        XCTAssertTrue(on.registersDiversion(backgroundedSeconds: 60))
    }

    func testRenderStateClampsAndReportsLevels() {
        let state = SynthRenderState(initialLevels: [.cabinHum: 2.0, .cockpitStatic: -1.0])
        state.setLevel(5, at: 0)
        XCTAssertEqual(state.level(at: 0), 1.0, accuracy: 1e-6)
        state.setLevel(-5, at: 0)
        XCTAssertEqual(state.level(at: 0), 0, accuracy: 1e-6)
        XCTAssertEqual(state.level(at: 99), 0)
        state.setLevel(0.5, at: 99)
    }

    func testRenderStateProducesAudibleSilenceWhenMuted() {
        let state = SynthRenderState(initialLevels: Dictionary(uniqueKeysWithValues: AudioChannel.allCases.map { ($0, 0.0) }))
        var peak: Float = 0
        for _ in 0..<512 {
            peak = max(peak, abs(state.nextSample()))
        }
        XCTAssertEqual(peak, 0)
    }
}
