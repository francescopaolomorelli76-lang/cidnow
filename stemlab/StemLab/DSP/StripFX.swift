import AVFoundation
import AudioToolbox

/// Inviluppi condivisi tra le tracce (sidechain): la cassa fa abbassare il basso,
/// la voce principale fa abbassare riverbero e delay.
final class SidechainHub: @unchecked Sendable {
    enum Key: Int { case none = -1, kick = 0, vocal = 1 }
    /// 0…1, aggiornati dal thread audio
    var values = [Double](repeating: 0, count: 2)

    func value(_ key: Key) -> Double { key == .none ? 0 : values[key.rawValue] }
    func set(_ key: Key, _ v: Double) { if key != .none { values[key.rawValue] = v } }
}

enum ModulationType: String, Codable, CaseIterable, Identifiable {
    case none, chorus, flanger, phaser, tremolo
    var id: String { rawValue }
    var title: String {
        switch self {
        case .none: return "Nessuna"
        case .chorus: return "Chorus"
        case .flanger: return "Flanger"
        case .phaser: return "Phaser"
        case .tremolo: return "Tremolo"
        }
    }
}

/// Parametri dell'inserto (scritti dal thread principale, letti dal thread audio).
struct StripFXParams {
    var invertPhase = false
    var width = 1.0
    var deEss = 0.0
    var modulation: ModulationType = .none
    var modMix = 0.0
    var modRate = 1.0          // moltiplicatore della velocità tipica
    var duckKey: SidechainHub.Key = .none
    var duckDB = 0.0
    var publishKey: SidechainHub.Key = .none
}

/// Elaborazione campione per campione dell'inserto di traccia.
final class StripKernel: @unchecked Sendable {
    var params = StripFXParams()
    var hub: SidechainHub?
    private var sr = 44_100.0

    // ampiezza
    private var sideLP = Biquad()
    // de-esser
    private var dsLP1 = Biquad(), dsLP2 = Biquad()
    private var hiEnv = 0.0, fullEnv = 0.0, dsGain = 1.0
    // modulazione
    private let maxDelay = 4_096
    private var bufL = [Float](repeating: 0, count: 4_096), bufR = [Float](repeating: 0, count: 4_096)
    private var wPos = 0
    private var lfo = 0.0
    private var apL = [Double](repeating: 0, count: 4), apR = [Double](repeating: 0, count: 4)
    private var fbL = 0.0, fbR = 0.0
    // sidechain
    private var duckGain = 1.0
    private var pubEnv = 0.0, pubPeak = 1e-4

    func reset(sampleRate: Double) {
        sr = sampleRate
        sideLP = .lowPass(120, sr: sr)
        dsLP1 = .lowPass(5_500, sr: sr); dsLP2 = .lowPass(5_500, sr: sr)
        hiEnv = 0; fullEnv = 0; dsGain = 1
        for i in 0..<maxDelay { bufL[i] = 0; bufR[i] = 0 }
        wPos = 0; lfo = 0; fbL = 0; fbR = 0
        for i in 0..<4 { apL[i] = 0; apR[i] = 0 }
        duckGain = 1; pubEnv = 0; pubPeak = 1e-4
    }

    @inline(__always) private func readDelay(_ buf: [Float], _ delaySamples: Double) -> Double {
        var p = Double(wPos) - delaySamples
        while p < 0 { p += Double(maxDelay) }
        let i0 = Int(p) % maxDelay
        let i1 = (i0 + 1) % maxDelay
        let f = p - Double(Int(p))
        return Double(buf[i0]) * (1 - f) + Double(buf[i1]) * f
    }

    func process(left: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>, frames: Int) {
        let p = params
        let hub = self.hub
        let fast = exp(-1 / (0.001 * sr)), slow = exp(-1 / (0.06 * sr))
        let gAtt = exp(-1 / (0.002 * sr)), gRel = exp(-1 / (0.08 * sr))
        let duckAtt = exp(-1 / (0.005 * sr)), duckRel = exp(-1 / (0.15 * sr))
        let pubAtt = exp(-1 / (0.002 * sr)), pubRel = exp(-1 / (0.08 * sr))
        let dsThreshold = 0.45 - 0.3 * p.deEss
        let baseRate: Double
        switch p.modulation {
        case .chorus: baseRate = 0.8
        case .flanger: baseRate = 0.25
        case .phaser: baseRate = 0.4
        case .tremolo: baseRate = 5
        case .none: baseRate = 0
        }
        let lfoInc = 2 * Double.pi * baseRate * p.modRate / sr
        let duckTarget = p.duckKey != .none && p.duckDB > 0 ? hub?.value(p.duckKey) ?? 0 : 0
        let duckFloor = dbToGain(-p.duckDB)

        for i in 0..<frames {
            var x = Double(left[i]), y = Double(right[i])
            if p.invertPhase { x = -x; y = -y }

            // De-esser
            if p.deEss > 0.01 {
                let lx = dsLP2.left(dsLP1.left(x)), ly = dsLP2.right(dsLP1.right(y))
                let hx = x - lx, hy = y - ly
                let hp = (hx * hx + hy * hy) * 0.5, fp = (x * x + y * y) * 0.5
                hiEnv = hp > hiEnv ? fast * hiEnv + (1 - fast) * hp : slow * hiEnv + (1 - slow) * hp
                fullEnv = fp > fullEnv ? fast * fullEnv + (1 - fast) * fp : slow * fullEnv + (1 - slow) * fp
                let ratio = hiEnv / (fullEnv + 1e-12)
                let target = ratio > dsThreshold && fullEnv > 1e-7 ? max(0.1, pow(dsThreshold / ratio, 0.5 + p.deEss)) : 1
                let c = target < dsGain ? gAtt : gRel
                dsGain = c * dsGain + (1 - c) * target
                x = lx + hx * dsGain
                y = ly + hy * dsGain
            }

            // Ampiezza: i bassi (< 120 Hz) restano al centro quando si allarga
            if p.width != 1 {
                let m = (x + y) * 0.5, s = (x - y) * 0.5
                let sLow = sideLP.left(s)
                let side = p.width >= 1 ? sLow + (s - sLow) * p.width : s * p.width
                x = m + side; y = m - side
            }

            // Modulazione
            if p.modulation != .none && p.modMix > 0.001 {
                lfo += lfoInc
                if lfo > 2 * .pi { lfo -= 2 * .pi }
                let sL = sin(lfo), sR = sin(lfo + .pi / 2)
                var wetL = x, wetR = y
                switch p.modulation {
                case .chorus:
                    bufL[wPos] = Float(x); bufR[wPos] = Float(y)
                    wetL = readDelay(bufL, (0.020 + 0.004 * sL) * sr)
                    wetR = readDelay(bufR, (0.020 + 0.004 * sR) * sr)
                case .flanger:
                    bufL[wPos] = Float(x + 0.5 * fbL); bufR[wPos] = Float(y + 0.5 * fbR)
                    wetL = readDelay(bufL, (0.0035 + 0.0025 * sL) * sr)
                    wetR = readDelay(bufR, (0.0035 + 0.0025 * sR) * sr)
                    fbL = wetL; fbR = wetR
                case .phaser:
                    let f = 300 * pow(2, 2.7 * (0.5 + 0.5 * sL))
                    let t = tan(.pi * f / sr)
                    let a = (t - 1) / (t + 1)
                    var vL = x + 0.4 * fbL, vR = y + 0.4 * fbR
                    for k in 0..<4 {
                        let oL = a * vL + apL[k]; apL[k] = vL - a * oL; vL = oL
                        let oR = a * vR + apR[k]; apR[k] = vR - a * oR; vR = oR
                    }
                    fbL = vL; fbR = vR
                    wetL = vL; wetR = vR
                case .tremolo:
                    let g = 1 - 0.8 * (0.5 + 0.5 * sL)
                    wetL = x * g; wetR = y * g
                case .none:
                    break
                }
                if p.modulation == .chorus || p.modulation == .flanger { wPos = (wPos + 1) % maxDelay }
                let mix = p.modulation == .tremolo ? p.modMix : p.modMix * 0.5
                x = x * (1 - mix) + wetL * mix
                y = y * (1 - mix) + wetR * mix
            }

            // Sidechain: si abbassa quando suona la sorgente (cassa o voce)
            if p.duckDB > 0 {
                let target = 1 - (1 - duckFloor) * min(1, duckTarget)
                let c = target < duckGain ? duckAtt : duckRel
                duckGain = c * duckGain + (1 - c) * target
                x *= duckGain; y *= duckGain
            }

            // Pubblica l'inviluppo (normalizzato sul picco recente) per le altre tracce
            if p.publishKey != .none {
                let a = max(abs(x), abs(y))
                pubEnv = a > pubEnv ? pubAtt * pubEnv + (1 - pubAtt) * a : pubRel * pubEnv + (1 - pubRel) * a
                pubPeak = max(pubEnv, pubPeak * 0.99999)
            }

            left[i] = Float(x)
            right[i] = Float(y)
        }
        if p.publishKey != .none {
            hub?.set(p.publishKey, min(1, max(0, (pubEnv / pubPeak - 0.15) / 0.6)))
        }
    }
}

/// Audio Unit v3 interna all'app che ospita `StripKernel` nel grafo di AVAudioEngine
/// (funziona sia in tempo reale sia nel rendering offline).
final class StripFXUnit: AUAudioUnit {
    static let componentDescription = AudioComponentDescription(
        componentType: kAudioUnitType_Effect,
        componentSubType: 0x736C_6678, // "slfx"
        componentManufacturer: 0x5374_4C62, // "StLb"
        componentFlags: 0, componentFlagsMask: 0)

    private static let registration: Void = {
        AUAudioUnit.registerSubclass(StripFXUnit.self, as: componentDescription, name: "StemLab: StripFX", version: 1)
    }()

    /// Crea un nodo pronto da collegare al grafo.
    static func makeNode() -> (AVAudioUnitEffect, StripKernel) {
        _ = registration
        let node = AVAudioUnitEffect(audioComponentDescription: componentDescription)
        let kernel = (node.auAudioUnit as? StripFXUnit)?.kernel ?? StripKernel()
        return (node, kernel)
    }

    let kernel = StripKernel()
    private let inBus: AUAudioUnitBus
    private let outBus: AUAudioUnitBus
    private var inputArray: AUAudioUnitBusArray!
    private var outputArray: AUAudioUnitBusArray!

    override init(componentDescription: AudioComponentDescription, options: AudioComponentInstantiationOptions = []) throws {
        let fmt = AudioIO.workingFormat
        inBus = try AUAudioUnitBus(format: fmt)
        outBus = try AUAudioUnitBus(format: fmt)
        try super.init(componentDescription: componentDescription, options: options)
        inputArray = AUAudioUnitBusArray(audioUnit: self, busType: .input, busses: [inBus])
        outputArray = AUAudioUnitBusArray(audioUnit: self, busType: .output, busses: [outBus])
        maximumFramesToRender = 4_096
    }

    override var inputBusses: AUAudioUnitBusArray { inputArray }
    override var outputBusses: AUAudioUnitBusArray { outputArray }
    override var canProcessInPlace: Bool { true }

    override func allocateRenderResources() throws {
        try super.allocateRenderResources()
        kernel.reset(sampleRate: outBus.format.sampleRate)
    }

    override var internalRenderBlock: AUInternalRenderBlock {
        let kernel = self.kernel
        return { _, timestamp, frameCount, _, outputData, _, pullInputBlock in
            guard let pull = pullInputBlock else { return kAudioUnitErr_NoConnection }
            var flags = AudioUnitRenderActionFlags()
            let status = pull(&flags, timestamp, frameCount, 0, outputData)
            guard status == noErr else { return status }
            let buffers = UnsafeMutableAudioBufferListPointer(outputData)
            guard buffers.count >= 1, let l = buffers[0].mData?.assumingMemoryBound(to: Float.self) else { return noErr }
            let r = buffers.count >= 2 ? (buffers[1].mData?.assumingMemoryBound(to: Float.self) ?? l) : l
            kernel.process(left: l, right: r, frames: Int(frameCount))
            return noErr
        }
    }
}
