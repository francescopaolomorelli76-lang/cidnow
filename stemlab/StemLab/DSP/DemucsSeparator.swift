import Accelerate
import AVFoundation
import CoreML

/// Separazione neurale con HTDemucs (Meta, licenza MIT) convertito in Core ML.
///
/// Il modello riceve un segmento di 7,8 s (forma d'onda + spettrogramma "complex as channels") e restituisce,
/// per ogni sorgente, uno spettrogramma e una forma d'onda; lo stem è ISTFT(spettrogramma) + forma d'onda.
/// STFT e ISTFT sono calcolate qui esattamente come in HTDemucs (`_spec` / `_ispec`), vedi tools/htdemucs_core.py.
/// I segmenti si sovrappongono del 25 % e si uniscono con una dissolvenza triangolare, come `demucs.apply_model`.
final class DemucsSeparator {
    static let segment = 343_980          // int(7.8 s × 44 100)
    static let nfft = 4096
    static let hop = 1024
    static let bins = 2048
    static let frames = 336               // ceil(segment / hop)
    /// Ordine delle sorgenti di htdemucs.
    static let sources: [StemKind] = [.drums, .bass, .other, .vocals]

    static var modelURL: URL? { Bundle.main.url(forResource: "htdemucs", withExtension: "mlmodelc") }
    static var isAvailable: Bool { modelURL != nil }

    private let model: MLModel
    private let fft = RealFFT(n: nfft)
    private let window = RealFFT.hann(nfft)
    private let envelope: [Float]

    init() throws {
        guard let url = Self.modelURL else {
            throw NSError(domain: "StemLab", code: 10, userInfo: [NSLocalizedDescriptionKey: "Modello HTDemucs non incluso nell'app."])
        }
        let config = MLModelConfiguration()
        // Modello a 32 bit (verificato contro PyTorch: SNR 100 dB). CPU e GPU; il Neural Engine lavorerebbe a 16 bit.
        config.computeUnits = .cpuAndGPU
        model = try MLModel(contentsOf: url, configuration: config)

        // Inviluppo della finestra per la ISTFT (somma di w² su tutti i frame, compresi i due vuoti per lato).
        let totalFrames = Self.frames + 4
        let total = Self.nfft + Self.hop * (totalFrames - 1)
        var env = [Float](repeating: 0, count: total)
        let w = RealFFT.hann(Self.nfft)
        for f in 0..<totalFrames {
            for n in 0..<Self.nfft { env[f * Self.hop + n] += w[n] * w[n] }
        }
        envelope = env
    }

    // MARK: STFT / ISTFT (identiche a HTDemucs)

    /// Riflessione come F.pad(mode: "reflect"): il campione di bordo non si ripete.
    private static func reflectPad(_ x: [Float], left: Int, right: Int) -> [Float] {
        var out = [Float](repeating: 0, count: x.count + left + right)
        for j in 0..<left { out[j] = x[left - j] }
        for j in 0..<x.count { out[left + j] = x[j] }
        for j in 0..<right { out[left + x.count + j] = x[x.count - 2 - j] }
        return out
    }

    /// Spettrogramma di un canale: scrive reale e immaginario in `re`/`im` (layout [bin * frames + frame]).
    private func spectrogram(_ x: [Float], re: inout [Float], im: inout [Float]) {
        let L = x.count
        let pad = Self.hop / 2 * 3
        let le = Self.frames
        let p1 = Self.reflectPad(x, left: pad, right: pad + le * Self.hop - L)
        let p2 = Self.reflectPad(p1, left: Self.nfft / 2, right: Self.nfft / 2)
        var buf = [Float](repeating: 0, count: Self.nfft)
        var fr = [Float](repeating: 0, count: Self.nfft / 2 + 1)
        var fi = [Float](repeating: 0, count: Self.nfft / 2 + 1)
        let scale: Float = 1.0 / 128 // vDSP (×2) e normalized=True (1/√4096)
        for f in 0..<le {
            let off = (f + 2) * Self.hop
            for n in 0..<Self.nfft { buf[n] = p2[off + n] * window[n] }
            buf.withUnsafeBufferPointer { b in
                fr.withUnsafeMutableBufferPointer { r in
                    fi.withUnsafeMutableBufferPointer { i in fft.forward(b.baseAddress!, re: r.baseAddress!, im: i.baseAddress!) }
                }
            }
            for k in 0..<Self.bins {
                re[k * le + f] = fr[k] * scale
                im[k * le + f] = fi[k] * scale
            }
        }
    }

    /// ISTFT di un canale (spettro [bin * frames + frame]) → `length` campioni, sommati con peso in `out`.
    private func inverse(re: UnsafePointer<Float>, im: UnsafePointer<Float>, binStride: Int, frameStride: Int,
                         length: Int) -> [Float] {
        let totalFrames = Self.frames + 4
        let total = Self.nfft + Self.hop * (totalFrames - 1)
        var y = [Float](repeating: 0, count: total)
        var fr = [Float](repeating: 0, count: Self.nfft / 2 + 1)
        var fi = [Float](repeating: 0, count: Self.nfft / 2 + 1)
        var frame = [Float](repeating: 0, count: Self.nfft)
        let scale: Float = 128 // inverso della scala della STFT
        for f in 0..<Self.frames {
            for k in 0..<Self.bins {
                fr[k] = re[k * binStride + f * frameStride] * scale
                fi[k] = im[k * binStride + f * frameStride] * scale
            }
            fr[Self.bins] = 0 // bin di Nyquist (aggiunto a zero da HTDemucs)
            fi[Self.bins] = 0
            fi[0] = 0
            fr.withUnsafeBufferPointer { r in
                fi.withUnsafeBufferPointer { i in
                    frame.withUnsafeMutableBufferPointer { o in fft.inverse(re: r.baseAddress!, im: i.baseAddress!, output: o.baseAddress!) }
                }
            }
            let off = (f + 2) * Self.hop
            for n in 0..<Self.nfft { y[off + n] += frame[n] * window[n] }
        }
        let start = Self.nfft / 2 + Self.hop / 2 * 3
        var out = [Float](repeating: 0, count: length)
        for j in 0..<length {
            let e = envelope[start + j]
            out[j] = e > 1e-11 ? y[start + j] / e : 0
        }
        return out
    }

    // MARK: Separazione

    /// Separa `input` e scrive gli stem in `folder`. Restituisce i picchi per le forme d'onda.
    func run(input: URL, folder: URL, mode: SeparationSettings.Mode, peakCount: Int = 800,
             progress: (Double) -> Void) throws -> (stems: [StemKind], peaks: [StemKind: [Float]]) {
        let file = try AVAudioFile(forReading: input)
        let total = Int(file.length)
        let seg = Self.segment
        let stride = seg * 3 / 4

        // Normalizzazione globale come demucs.separate: riferimento = media dei canali.
        var sum = 0.0, sumSq = 0.0
        var pos = 0
        while pos < total {
            let n = min(1 << 18, total - pos)
            let (l, r) = try AudioIO.readStereo(file, start: pos, count: n)
            for i in 0..<n { let m = Double(l[i] + r[i]) * 0.5; sum += m; sumSq += m * m }
            pos += n
        }
        let mean = sum / Double(max(1, total))
        let std = max(1e-8, ((sumSq - Double(total) * mean * mean) / Double(max(1, total - 1))).squareRoot())
        let fMean = Float(mean), fStd = Float(std)

        // Peso triangolare dei segmenti.
        var weight = [Float](repeating: 0, count: seg)
        for i in 0..<(seg / 2) { weight[i] = Float(i + 1) }
        for i in 0..<(seg - seg / 2) { weight[seg / 2 + i] = Float(seg - seg / 2 - i) }
        let wmax = weight.max() ?? 1
        for i in 0..<seg { weight[i] /= wmax }

        // Uscite: 4 sorgenti del modello, scritte come 4 stem oppure voce + strumentale.
        let outKinds: [StemKind] = mode == .four ? Self.sources : [.vocals, .instrumental]
        var writers: [AVAudioFile] = []
        for k in outKinds {
            writers.append(try AudioIO.makeWriter(folder.appendingPathComponent("\(k.rawValue).caf"), settings: AudioIO.storageSettings))
        }
        var peaks = Array(repeating: [Float](repeating: 0, count: peakCount), count: outKinds.count)

        // Accumulatori a finestra mobile [bufStart, bufStart + seg + stride).
        let cap = seg + stride
        let S = Self.sources.count
        var acc = Array(repeating: [Float](repeating: 0, count: cap), count: S * 2)
        var accW = [Float](repeating: 0, count: cap)
        var bufStart = 0

        let mixArray = try MLMultiArray(shape: [1, 2, NSNumber(value: seg)], dataType: .float32)
        let magArray = try MLMultiArray(shape: [1, 4, NSNumber(value: Self.bins), NSNumber(value: Self.frames)], dataType: .float32)
        let inName = model.modelDescription.inputDescriptionsByName
        let mixName = inName.keys.first { $0.contains("mix") } ?? "mix"
        let magName = inName.keys.first { $0 != mixName } ?? "mag"
        var re = [Float](repeating: 0, count: Self.bins * Self.frames)
        var im = [Float](repeating: 0, count: Self.bins * Self.frames)

        var offsets: [Int] = []
        var o = 0
        while o < total { offsets.append(o); o += stride }
        if offsets.isEmpty { offsets = [0] }

        for (ci, off) in offsets.enumerated() {
            try Task.checkCancellation()
            let chunkLen = min(seg, total - off)
            let (l, r) = try AudioIO.readStereo(file, start: off, count: chunkLen)
            var chans = [[Float](repeating: 0, count: seg), [Float](repeating: 0, count: seg)]
            for i in 0..<chunkLen {
                chans[0][i] = (l[i] - fMean) / fStd
                chans[1][i] = (r[i] - fMean) / fStd
            }

            // Ingressi del modello
            let mp = mixArray.dataPointer.bindMemory(to: Float.self, capacity: mixArray.count)
            let ms = mixArray.strides.map { $0.intValue }
            for c in 0..<2 { for i in 0..<seg { mp[c * ms[1] + i * ms[2]] = chans[c][i] } }
            let gp = magArray.dataPointer.bindMemory(to: Float.self, capacity: magArray.count)
            let gs = magArray.strides.map { $0.intValue }
            for c in 0..<2 {
                spectrogram(chans[c], re: &re, im: &im)
                for k in 0..<Self.bins {
                    for f in 0..<Self.frames {
                        gp[(2 * c) * gs[1] + k * gs[2] + f * gs[3]] = re[k * Self.frames + f]
                        gp[(2 * c + 1) * gs[1] + k * gs[2] + f * gs[3]] = im[k * Self.frames + f]
                    }
                }
            }
            let provider = try MLDictionaryFeatureProvider(dictionary: [
                mixName: MLFeatureValue(multiArray: mixArray),
                magName: MLFeatureValue(multiArray: magArray),
            ])
            let result = try model.prediction(from: provider)
            try Task.checkCancellation()
            var specOut: MLMultiArray?, waveOut: MLMultiArray?
            for name in result.featureNames {
                guard let a = result.featureValue(for: name)?.multiArrayValue else { continue }
                if a.shape.count == 5 { specOut = a } else if a.shape.count == 4 { waveOut = a }
            }
            guard let specOut, let waveOut, specOut.dataType == .float32, waveOut.dataType == .float32 else {
                throw NSError(domain: "StemLab", code: 11, userInfo: [NSLocalizedDescriptionKey: "Uscita del modello HTDemucs non valida."])
            }
            let sp = specOut.dataPointer.bindMemory(to: Float.self, capacity: specOut.count)
            let ss = specOut.strides.map { $0.intValue }
            let wp = waveOut.dataPointer.bindMemory(to: Float.self, capacity: waveOut.count)
            let ws = waveOut.strides.map { $0.intValue }

            // Stem = ISTFT(spettro) + forma d'onda, pesati e sommati agli accumulatori.
            let base = off - bufStart
            for s in 0..<S {
                for c in 0..<2 {
                    let reP = sp + s * ss[1] + (2 * c) * ss[2]
                    let imP = sp + s * ss[1] + (2 * c + 1) * ss[2]
                    let spec = inverse(re: reP, im: imP, binStride: ss[3], frameStride: ss[4], length: chunkLen)
                    let wv = wp + s * ws[1] + c * ws[2]
                    var a = acc[s * 2 + c]
                    for i in 0..<chunkLen {
                        a[base + i] += weight[i] * (spec[i] + wv[i * ws[3]])
                    }
                    acc[s * 2 + c] = a
                }
            }
            for i in 0..<chunkLen { accW[base + i] += weight[i] }

            // Parte definitiva: fino all'inizio del segmento successivo (o alla fine del brano).
            let finalEnd = ci + 1 < offsets.count ? offsets[ci + 1] : total
            let n = finalEnd - bufStart
            if n > 0 {
                var sourcesOut = Array(repeating: [Float](repeating: 0, count: n), count: S * 2)
                for j in 0..<(S * 2) {
                    for i in 0..<n {
                        let w = accW[i]
                        sourcesOut[j][i] = (w > 0 ? acc[j][i] / w : 0) * fStd + fMean
                    }
                }
                for (oi, kind) in outKinds.enumerated() {
                    guard let buffer = AVAudioPCMBuffer(pcmFormat: AudioIO.workingFormat, frameCapacity: AVAudioFrameCount(n)) else {
                        throw AudioIOError.cannotCreateBuffer
                    }
                    buffer.frameLength = AVAudioFrameCount(n)
                    for c in 0..<2 {
                        let dst = buffer.floatChannelData![c]
                        for i in 0..<n {
                            var v: Float
                            if kind == .instrumental {
                                v = 0
                                for s in 0..<S where Self.sources[s] != .vocals { v += sourcesOut[s * 2 + c][i] }
                                v -= 2 * fMean // tre sorgenti sommate: una sola volta la media
                            } else {
                                let s = Self.sources.firstIndex(of: kind)!
                                v = sourcesOut[s * 2 + c][i]
                            }
                            dst[i] = v
                            let p = (bufStart + i) * peakCount / max(1, total)
                            let a = abs(v)
                            if a > peaks[oi][p] { peaks[oi][p] = a }
                        }
                    }
                    try writers[oi].write(from: buffer)
                }
                // Scorre la finestra degli accumulatori.
                for j in 0..<(S * 2) {
                    var a = acc[j]
                    a.replaceSubrange(0..<n, with: [])
                    a.append(contentsOf: [Float](repeating: 0, count: n))
                    acc[j] = a
                }
                accW.replaceSubrange(0..<n, with: [])
                accW.append(contentsOf: [Float](repeating: 0, count: n))
                bufStart = finalEnd
            }
            progress(Double(ci + 1) / Double(offsets.count))
        }
        var peakMap: [StemKind: [Float]] = [:]
        for (i, k) in outKinds.enumerated() { peakMap[k] = peaks[i] }
        return (outKinds, peakMap)
    }
}
