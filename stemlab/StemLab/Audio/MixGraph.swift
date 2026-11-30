import AVFoundation
import AudioToolbox
import Observation

/// Grafo audio del mixaggio. Per traccia: lettore → EQ (passa-alto, passa-basso, bassi, medi, presenza, aria)
/// → compressore/gate → carattere analogico → canale (pan, mute) → bus + mandate a riverbero e delay.
/// Bus → limiter → uscita. Usato sia per l'ascolto sia per il rendering offline.
final class MixGraph {
    struct Strip {
        let id: UUID
        let file: AVAudioFile
        let player = AVAudioPlayerNode()
        let eq = AVAudioUnitEQ(numberOfBands: 6)
        let dyn = AVAudioUnitEffect(audioComponentDescription: MixGraph.desc(kAudioUnitSubType_DynamicsProcessor))
        let sat = AVAudioUnitDistortion()
        let fx: AVAudioUnitEffect
        let kernel: StripKernel
        let out = AVAudioMixerNode()
        var toBus: AVAudioMixingDestination?
        var toReverb: AVAudioMixingDestination?
        var toDelay: AVAudioMixingDestination?
    }

    let engine: AVAudioEngine
    private(set) var strips: [Strip] = []
    let bus = AVAudioMixerNode()
    let reverbIn = AVAudioMixerNode()
    let reverb = AVAudioUnitReverb()
    let delayIn = AVAudioMixerNode()
    let delay = AVAudioUnitDelay()
    let limiter = AVAudioUnitEffect(audioComponentDescription: MixGraph.desc(kAudioUnitSubType_PeakLimiter))
    let hub: SidechainHub
    private let reverbDuck: (AVAudioUnitEffect, StripKernel)
    private let delayDuck: (AVAudioUnitEffect, StripKernel)
    private let monoNode: (AVAudioUnitEffect, StripKernel)
    let totalFrames: AVAudioFramePosition
    private var reverbStyle: ReverbStyle?

    static func desc(_ sub: OSType) -> AudioComponentDescription {
        AudioComponentDescription(componentType: kAudioUnitType_Effect, componentSubType: sub,
                                  componentManufacturer: kAudioUnitManufacturer_Apple, componentFlags: 0, componentFlagsMask: 0)
    }

    init(engine: AVAudioEngine, files: [(UUID, URL)]) throws {
        self.engine = engine
        let fmt = AudioIO.workingFormat
        let hub = SidechainHub()
        self.hub = hub
        reverbDuck = StripFXUnit.makeNode()
        delayDuck = StripFXUnit.makeNode()
        monoNode = StripFXUnit.makeNode()
        for k in [reverbDuck.1, delayDuck.1, monoNode.1] { k.hub = hub }
        var total: AVAudioFramePosition = 0
        for (id, url) in files {
            let f = try AVAudioFile(forReading: url)
            total = max(total, f.length)
            let (fxNode, kernel) = StripFXUnit.makeNode()
            kernel.hub = hub
            strips.append(Strip(id: id, file: f, fx: fxNode, kernel: kernel))
        }
        totalFrames = total

        for n in [bus, reverbIn, delayIn] as [AVAudioNode] { engine.attach(n) }
        engine.attach(reverb)
        engine.attach(delay)
        engine.attach(limiter)
        for n in [reverbDuck.0, delayDuck.0, monoNode.0] { engine.attach(n) }
        engine.connect(reverbIn, to: reverb, format: fmt)
        engine.connect(delayIn, to: delay, format: fmt)
        // riverbero e delay passano da un inserto che li abbassa mentre canta la voce principale
        engine.connect(reverb, to: reverbDuck.0, format: fmt)
        engine.connect(delay, to: delayDuck.0, format: fmt)
        engine.connect(reverbDuck.0, to: bus, format: fmt)
        engine.connect(delayDuck.0, to: bus, format: fmt)
        engine.connect(bus, to: limiter, format: fmt)
        // controllo mono a valle del limiter
        engine.connect(limiter, to: monoNode.0, format: fmt)
        engine.connect(monoNode.0, to: engine.mainMixerNode, format: fmt)
        reverb.wetDryMix = 100
        delay.wetDryMix = 100
        delay.lowPassCutoff = 7_000

        for i in strips.indices {
            let s = strips[i]
            for n in [s.player, s.eq, s.dyn, s.sat, s.fx, s.out] as [AVAudioNode] { engine.attach(n) }
            engine.connect(s.player, to: s.eq, format: fmt)
            engine.connect(s.eq, to: s.dyn, format: fmt)
            engine.connect(s.dyn, to: s.sat, format: fmt)
            engine.connect(s.sat, to: s.fx, format: fmt)
            engine.connect(s.fx, to: s.out, format: fmt)
            let bBus = bus.nextAvailableInputBus
            let bRev = reverbIn.nextAvailableInputBus
            let bDel = delayIn.nextAvailableInputBus
            engine.connect(s.out, to: [
                AVAudioConnectionPoint(node: bus, bus: bBus),
                AVAudioConnectionPoint(node: reverbIn, bus: bRev),
                AVAudioConnectionPoint(node: delayIn, bus: bDel),
            ], fromBus: 0, format: fmt)
            strips[i].toBus = s.out.destination(forMixer: bus, bus: bBus)
            strips[i].toReverb = s.out.destination(forMixer: reverbIn, bus: bRev)
            strips[i].toDelay = s.out.destination(forMixer: delayIn, bus: bDel)
            s.sat.loadFactoryPreset(.multiDistortedCubed)
            let types: [AVAudioUnitEQFilterType] = [.highPass, .lowPass, .lowShelf, .parametric, .parametric, .highShelf]
            for (b, type) in zip(s.eq.bands, types) { b.filterType = type }
            s.eq.bands[2].frequency = 120
            s.eq.bands[3].frequency = 500
            s.eq.bands[3].bandwidth = 1.2
            s.eq.bands[4].frequency = 3_000
            s.eq.bands[4].bandwidth = 1.4
            s.eq.bands[5].frequency = 11_000
        }
        set(limiter, kLimiterParam_AttackTime, 0.002)
        set(limiter, kLimiterParam_DecayTime, 0.05)
    }

    private func set(_ unit: AVAudioUnitEffect, _ param: AudioUnitParameterID, _ value: Double) {
        AudioUnitSetParameter(unit.audioUnit, param, kAudioUnitScope_Global, 0, AudioUnitParameterValue(value), 0)
    }

    func apply(_ state: MixState) {
        let byID = Dictionary(uniqueKeysWithValues: state.tracks.map { ($0.id, $0) })
        let sources = MixResolver.sidechainSources(state)
        for s in strips {
            guard let t = byID[s.id] else { continue }
            let r = MixResolver.resolve(t, in: state)
            let b = s.eq.bands
            b[0].frequency = Float(max(20, r.highPassHz)); b[0].bypass = r.highPassHz < 20
            b[1].frequency = Float(min(20_000, r.lowPassHz)); b[1].bypass = r.lowPassHz >= 19_500
            b[2].gain = Float(r.lowDB); b[2].bypass = r.lowDB == 0
            b[3].gain = Float(r.midDB); b[3].bypass = r.midDB == 0
            b[4].gain = Float(r.presenceDB); b[4].bypass = r.presenceDB == 0
            b[5].gain = Float(r.airDB); b[5].bypass = r.airDB == 0
            s.eq.globalGain = Float(max(-96, min(24, r.gainDB)))

            s.dyn.bypass = r.compBypass && !r.gate
            set(s.dyn, kDynamicsProcessorParam_Threshold, r.compBypass ? 0 : r.threshold)
            set(s.dyn, kDynamicsProcessorParam_HeadRoom, r.compBypass ? 40 : r.headroom)
            set(s.dyn, kDynamicsProcessorParam_AttackTime, r.attack)
            set(s.dyn, kDynamicsProcessorParam_ReleaseTime, r.release)
            set(s.dyn, kDynamicsProcessorParam_OverallGain, r.compBypass ? 0 : r.makeup)
            set(s.dyn, kDynamicsProcessorParam_ExpansionRatio, r.gate ? 8 : 1)
            set(s.dyn, kDynamicsProcessorParam_ExpansionThreshold, max(-80, r.threshold - 30))

            var fx = r.fx
            if s.id == sources.kick { fx.publishKey = .kick }
            if s.id == sources.vocal { fx.publishKey = .vocal }
            s.kernel.params = fx

            s.sat.bypass = r.saturation < 0.01
            s.sat.wetDryMix = Float(r.saturation * 35)

            s.out.outputVolume = r.audible ? 1 : 0
            s.toBus?.pan = Float(r.pan)
            s.toReverb?.volume = Float(r.reverbSend)
            s.toDelay?.volume = Float(r.delaySend)
        }
        var duck = StripFXParams()
        duck.duckKey = state.duckReturns && sources.vocal != nil ? .vocal : .none
        duck.duckDB = state.duckReturns ? 6 : 0
        reverbDuck.1.params = duck
        delayDuck.1.params = duck
        var mono = StripFXParams()
        mono.width = state.monoCheck ? 0 : 1
        monoNode.1.params = mono
        let busSettings = MixResolver.bus(state)
        if reverbStyle != busSettings.reverbStyle {
            reverbStyle = busSettings.reverbStyle
            switch busSettings.reverbStyle {
            case .room, .auto: reverb.loadFactoryPreset(.mediumRoom)
            case .plate: reverb.loadFactoryPreset(.plate)
            case .hall: reverb.loadFactoryPreset(.largeHall)
            case .cathedral: reverb.loadFactoryPreset(.cathedral)
            }
            reverb.wetDryMix = 100
        }
        delay.delayTime = busSettings.delayTime
        delay.feedback = Float(busSettings.delayFeedback)
        bus.outputVolume = Float(min(1, dbToGain(busSettings.masterDB)))
        set(limiter, kLimiterParam_PreGain, max(0, busSettings.masterDB))
    }

    /// Rendering offline di tutto il mix.
    static func render(state: MixState, files: [(UUID, URL)], to dst: URL, settings: [String: Any],
                       limiter: Bool = true, progress: ((Double) -> Void)? = nil) throws {
        let engine = AVAudioEngine()
        let graph = try MixGraph(engine: engine, files: files)
        graph.apply(state)
        graph.limiter.bypass = !limiter
        try engine.enableManualRenderingMode(.offline, format: AudioIO.workingFormat, maximumFrameCount: 4096)
        try engine.start()
        for s in graph.strips {
            s.player.scheduleFile(s.file, at: nil)
            s.player.play()
        }
        let out = try AudioIO.makeWriter(dst, settings: settings)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: engine.manualRenderingFormat,
                                            frameCapacity: engine.manualRenderingMaximumFrameCount) else {
            throw AudioIOError.cannotCreateBuffer
        }
        // un secondo e mezzo in più per le code di riverbero e delay
        let total = graph.totalFrames + AVAudioFramePosition(1.5 * AudioIO.sampleRate)
        var step = 0
        while engine.manualRenderingSampleTime < total {
            try Task.checkCancellation()
            let left = total - engine.manualRenderingSampleTime
            let n = AVAudioFrameCount(min(Int64(buffer.frameCapacity), left))
            switch try engine.renderOffline(n, to: buffer) {
            case .success:
                if limiter { Exporter.clip(buffer) }
                try out.write(from: buffer)
            case .insufficientDataFromInputNode, .cannotDoInCurrentContext:
                continue
            case .error:
                throw AudioIOError.cannotRead("errore di rendering")
            @unknown default:
                throw AudioIOError.cannotRead("errore di rendering")
            }
            step += 1
            if step % 50 == 0 { progress?(Double(engine.manualRenderingSampleTime) / Double(total)) }
        }
        engine.stop()
    }
}

/// Lettore del mixaggio in tempo reale (con loop di una sezione).
@MainActor
@Observable
final class MixPlayer {
    private(set) var isPlaying = false
    private(set) var position: Double = 0
    let duration: Double
    var loopEnabled = false
    var loopStart: Double?
    var loopEnd: Double?

    private let engine = AVAudioEngine()
    private let graph: MixGraph
    @ObservationIgnored private var startFrame: AVAudioFramePosition = 0
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var generation = 0
    private let sr = AudioIO.sampleRate

    init(state: MixState, files: [(UUID, URL)]) throws {
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
        #endif
        graph = try MixGraph(engine: engine, files: files)
        duration = Double(graph.totalFrames) / AudioIO.sampleRate
        graph.apply(state)
        engine.prepare()
    }

    func apply(_ state: MixState) { graph.apply(state) }

    func togglePlay() { isPlaying ? pause() : play() }

    func play() {
        guard !isPlaying, !graph.strips.isEmpty else { return }
        if !engine.isRunning { do { try engine.start() } catch { return } }
        if startFrame >= graph.totalFrames - 1024 { startFrame = 0 }
        if loopEnabled, let a = loopStart, let b = loopEnd, b > a {
            let p = Double(startFrame) / sr
            if p < a || p >= b { startFrame = AVAudioFramePosition(a * sr) }
        }
        generation += 1
        let gen = generation
        var first = true
        for s in graph.strips {
            s.player.stop()
            let remaining = s.file.length - startFrame
            guard remaining > 0 else { continue }
            if first {
                s.player.scheduleSegment(s.file, startingFrame: startFrame, frameCount: AVAudioFrameCount(remaining), at: nil,
                                         completionCallbackType: .dataPlayedBack) { [weak self] _ in
                    Task { @MainActor in self?.finished(gen) }
                }
                first = false
            } else {
                s.player.scheduleSegment(s.file, startingFrame: startFrame, frameCount: AVAudioFrameCount(remaining), at: nil)
            }
        }
        let when = AVAudioTime(hostTime: mach_absolute_time() + AVAudioTime.hostTime(forSeconds: 0.05))
        for s in graph.strips { s.player.play(at: when) }
        isPlaying = true
        let t = Timer(timeInterval: 1.0 / 20, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func pause() {
        guard isPlaying else { return }
        startFrame = currentFrame()
        stopNodes()
    }

    func seek(to seconds: Double) {
        let was = isPlaying
        if was { stopNodes() }
        startFrame = AVAudioFramePosition(max(0, min(duration, seconds)) * sr)
        position = Double(startFrame) / sr
        if was { play() }
    }

    func setLoopStart() {
        loopStart = position
        if let b = loopEnd, b <= position { loopEnd = nil }
        if loopEnd != nil { loopEnabled = true }
    }

    func setLoopEnd() {
        if let a = loopStart, position <= a { return }
        loopEnd = position
        if loopStart == nil { loopStart = 0 }
        loopEnabled = true
    }

    func clearLoop() { loopStart = nil; loopEnd = nil; loopEnabled = false }

    func shutdown() {
        if isPlaying { stopNodes() }
        engine.stop()
    }

    private func stopNodes() {
        generation += 1
        for s in graph.strips { s.player.stop() }
        isPlaying = false
        timer?.invalidate()
        timer = nil
        position = Double(startFrame) / sr
    }

    private func finished(_ gen: Int) {
        guard gen == generation else { return }
        if loopEnabled, let a = loopStart { seek(to: a); return }
        startFrame = 0
        stopNodes()
    }

    private func currentFrame() -> AVAudioFramePosition {
        guard isPlaying, let node = graph.strips.first?.player,
              let nt = node.lastRenderTime, let pt = node.playerTime(forNodeTime: nt) else { return startFrame }
        return min(graph.totalFrames, startFrame + max(0, pt.sampleTime))
    }

    private func tick() {
        position = Double(currentFrame()) / sr
        if loopEnabled, let a = loopStart, let b = loopEnd, b > a + 0.05, position >= b { seek(to: a) }
    }
}
