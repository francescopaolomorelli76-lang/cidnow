import AVFoundation
import Observation
import os

/// Stato condiviso con il thread audio (render in tempo reale).
final class MasterRenderContext: @unchecked Sendable {
    struct Update {
        var settings: MasterSettings
        var inputLUFS: Double
        var makeupDB: Double
    }

    let audio: StereoAudio
    let processor: MasterProcessor
    let pending = OSAllocatedUnfairLock<Update?>(initialState: nil)
    var position = 0
    var playing = false
    var bypass = false
    var bypassGain: Float = 1
    var loopStart = 0
    var loopEnd = 0
    // misure in uscita (scritte dal thread audio, lette dall'interfaccia)
    var meterPower = 0.0
    var meterPeak = 0.0
    var reduction = 0.0
    private var k1: Biquad, k2: Biquad
    private let meterCoef: Double

    init(audio: StereoAudio) {
        self.audio = audio
        processor = MasterProcessor(sampleRate: audio.sampleRate)
        k1 = .highShelf(1_500, gainDB: 4, sr: audio.sampleRate)
        k2 = .highPass(38, q: 0.5, sr: audio.sampleRate)
        meterCoef = exp(-1 / (0.4 * audio.sampleRate))
    }

    func render(frames: Int, left: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>) {
        if let update = pending.withLockIfAvailable({ state -> Update? in
            let u = state
            state = nil
            return u
        }) ?? nil {
            processor.configure(update.settings, inputLUFS: update.inputLUFS, makeupDB: update.makeupDB)
        }
        var peak = meterPeak * 0.9995
        for i in 0..<frames {
            var l: Float = 0, r: Float = 0
            if playing && position < audio.count {
                l = audio.left[position]
                r = audio.right[position]
                position += 1
                if loopEnd > loopStart && position >= loopEnd { position = loopStart }
            }
            // il processore gira sempre, così il confronto A/B è istantaneo e senza salti
            var ml = l, mr = r
            processor.process(&ml, &mr)
            if bypass {
                l *= bypassGain
                r *= bypassGain
            } else {
                l = ml
                r = mr
            }
            left[i] = l
            right[i] = r
            let fl = k2.left(k1.left(Double(l))), fr = k2.right(k1.right(Double(r)))
            meterPower = meterCoef * meterPower + (1 - meterCoef) * (fl * fl + fr * fr)
            peak = max(peak, Double(max(abs(l), abs(r))))
        }
        meterPeak = peak
        reduction = processor.gainReductionDB
        if playing && position >= audio.count { playing = false }
    }
}

/// Lettore per il mastering: suona il brano attraverso la catena di mastering in tempo reale.
@MainActor
@Observable
final class MasterPlayer {
    let context: MasterRenderContext
    let duration: Double
    private(set) var isPlaying = false
    private(set) var position: Double = 0
    private(set) var momentaryLUFS: Double = -70
    private(set) var peakDB: Double = -70
    private(set) var reductionDB: Double = 0
    var bypass = false { didSet { context.bypass = bypass } }

    private let engine = AVAudioEngine()
    @ObservationIgnored private var source: AVAudioSourceNode?
    @ObservationIgnored private var timer: Timer?

    init(audio: StereoAudio) {
        context = MasterRenderContext(audio: audio)
        duration = audio.duration
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
        #endif
        let fmt = AVAudioFormat(standardFormatWithSampleRate: audio.sampleRate, channels: 2)!
        let node = Self.makeSource(format: fmt, context: context)
        source = node
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: fmt)
        engine.prepare()
        try? engine.start()
        let t = Timer(timeInterval: 1.0 / 20, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    /// Il blocco di render gira sul thread audio: lo si crea fuori dal MainActor.
    nonisolated private static func makeSource(format: AVAudioFormat, context ctx: MasterRenderContext) -> AVAudioSourceNode {
        AVAudioSourceNode(format: format) { _, _, frameCount, abl -> OSStatus in
            let buffers = UnsafeMutableAudioBufferListPointer(abl)
            guard buffers.count >= 2,
                  let l = buffers[0].mData?.assumingMemoryBound(to: Float.self),
                  let r = buffers[1].mData?.assumingMemoryBound(to: Float.self) else { return noErr }
            ctx.render(frames: Int(frameCount), left: l, right: r)
            return noErr
        }
    }

    func shutdown() {
        context.playing = false
        timer?.invalidate()
        timer = nil
        engine.stop()
    }

    func apply(_ settings: MasterSettings, inputLUFS: Double, makeupDB: Double) {
        let update = MasterRenderContext.Update(settings: settings, inputLUFS: inputLUFS, makeupDB: makeupDB)
        context.pending.withLock { $0 = update }
    }

    /// Per il confronto "a pari volume": l'originale viene portato alla loudness del master.
    func setBypassGain(dB: Double) { context.bypassGain = Float(dbToGain(dB)) }

    func togglePlay() {
        if !engine.isRunning { try? engine.start() }
        if context.position >= context.audio.count { context.position = 0 }
        context.playing.toggle()
        isPlaying = context.playing
    }

    func seek(to seconds: Double) {
        context.position = max(0, min(context.audio.count - 1, Int(seconds * context.audio.sampleRate)))
        position = seconds
    }

    private func tick() {
        isPlaying = context.playing
        position = Double(context.position) / context.audio.sampleRate
        momentaryLUFS = LoudnessMeter.lufs(context.meterPower)
        peakDB = gainToDB(context.meterPeak)
        reductionDB = context.reduction
    }
}
