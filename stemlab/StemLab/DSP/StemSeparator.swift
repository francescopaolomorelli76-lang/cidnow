import AVFoundation

/// Spettrogramma stereo di un segmento (STFT, layout frame-major: indice = frame * bins + bin).
struct StereoSpectrogram {
    let frames: Int
    let bins: Int
    let nfft: Int
    let sampleRate: Double
    var lRe: [Float]
    var lIm: [Float]
    var rRe: [Float]
    var rIm: [Float]

    func frequency(ofBin k: Int) -> Float { Float(k) * Float(sampleRate) / Float(nfft) }
}

/// Maschere tempo-frequenza per ogni stem. Per ogni bin la somma delle maschere vale 1,
/// quindi la somma degli stem ricostruisce esattamente il brano originale.
struct StemMasks {
    var left: [[Float]]
    /// `nil` = stessa maschera del canale sinistro.
    var right: [[Float]]?
}

protocol MaskEstimator {
    var stems: [StemKind] { get }
    func estimateMasks(_ spec: StereoSpectrogram) throws -> StemMasks
}

/// Motore di separazione a segmenti: STFT → maschere → ISTFT, con contesto ai bordi
/// per evitare giunture udibili. Lavora a pezzi, quindi la memoria resta contenuta anche per brani lunghi.
final class StemSeparator {
    static let nfft = 4096
    static let hop = 1024

    let estimator: MaskEstimator
    let peakCount: Int

    init(estimator: MaskEstimator, peakCount: Int = 800) {
        self.estimator = estimator
        self.peakCount = peakCount
    }

    /// Separa `input` scrivendo `<stem>.caf` in `folder`. Restituisce i picchi per le forme d'onda.
    func run(input: URL, folder: URL, progress: (Double) -> Void) throws -> [StemKind: [Float]] {
        let inFile = try AVAudioFile(forReading: input)
        let sr = inFile.processingFormat.sampleRate
        let total = Int(inFile.length)
        let stems = estimator.stems
        let N = Self.nfft, H = Self.hop, bins = N / 2 + 1

        var writers: [AVAudioFile] = []
        for kind in stems {
            writers.append(try AudioIO.makeWriter(folder.appendingPathComponent("\(kind.rawValue).caf"),
                                                  settings: AudioIO.storageSettings))
        }
        var peaks = Array(repeating: [Float](repeating: 0, count: peakCount), count: stems.count)

        let fft = RealFFT(n: N)
        let window = RealFFT.hann(N)
        let olaNorm: Float = 1.5 // somma di w² per Hann al 75% di sovrapposizione

        let core = Int(15 * sr)
        let context = Int(2 * sr)
        var segStart = 0
        var frameBuf = [Float](repeating: 0, count: N)
        var outFrame = [Float](repeating: 0, count: N)
        var tmpRe = [Float](repeating: 0, count: bins)
        var tmpIm = [Float](repeating: 0, count: bins)

        while segStart < total {
            try Task.checkCancellation()
            let readStart = max(0, segStart - context)
            let readEnd = min(total, segStart + core + context)
            let len = readEnd - readStart
            let (l, r) = try AudioIO.readStereo(inFile, start: readStart, count: len)

            // Padding: N zeri davanti e dietro, lunghezza allineata all'hop.
            var padded = N + len + N
            padded += (H - (padded - N) % H) % H
            let frames = (padded - N) / H + 1
            var pl = [Float](repeating: 0, count: padded)
            var pr = [Float](repeating: 0, count: padded)
            for i in 0..<len {
                pl[N + i] = l[i]
                pr[N + i] = r[i]
            }

            // STFT
            var spec = StereoSpectrogram(
                frames: frames, bins: bins, nfft: N, sampleRate: sr,
                lRe: [Float](repeating: 0, count: frames * bins), lIm: [Float](repeating: 0, count: frames * bins),
                rRe: [Float](repeating: 0, count: frames * bins), rIm: [Float](repeating: 0, count: frames * bins))
            for (src, isLeft) in [(pl, true), (pr, false)] {
                for f in 0..<frames {
                    let off = f * H
                    for i in 0..<N { frameBuf[i] = src[off + i] * window[i] }
                    frameBuf.withUnsafeBufferPointer { fb in
                        tmpRe.withUnsafeMutableBufferPointer { re in
                            tmpIm.withUnsafeMutableBufferPointer { im in
                                fft.forward(fb.baseAddress!, re: re.baseAddress!, im: im.baseAddress!)
                            }
                        }
                    }
                    let base = f * bins
                    if isLeft {
                        for k in 0..<bins { spec.lRe[base + k] = tmpRe[k]; spec.lIm[base + k] = tmpIm[k] }
                    } else {
                        for k in 0..<bins { spec.rRe[base + k] = tmpRe[k]; spec.rIm[base + k] = tmpIm[k] }
                    }
                }
            }
            progress((Double(segStart) + 0.2 * Double(min(core, total - segStart))) / Double(total))

            let masks = try estimator.estimateMasks(spec)
            try Task.checkCancellation()

            // ISTFT per ogni stem, solo la parte centrale del segmento.
            let keepFrom = N + (segStart - readStart)
            let keepCount = min(core, total - segStart)
            for s in stems.indices {
                guard let buffer = AVAudioPCMBuffer(pcmFormat: AudioIO.workingFormat, frameCapacity: AVAudioFrameCount(keepCount)) else {
                    throw AudioIOError.cannotCreateBuffer
                }
                buffer.frameLength = AVAudioFrameCount(keepCount)
                for ch in 0..<2 {
                    let mask = ch == 0 ? masks.left[s] : (masks.right?[s] ?? masks.left[s])
                    let sRe = ch == 0 ? spec.lRe : spec.rRe
                    let sIm = ch == 0 ? spec.lIm : spec.rIm
                    var y = [Float](repeating: 0, count: padded)
                    // Servono solo i frame che toccano la zona da conservare.
                    let firstFrame = max(0, (keepFrom - N) / H)
                    let lastFrame = min(frames - 1, (keepFrom + keepCount) / H + 1)
                    if firstFrame <= lastFrame {
                        for f in firstFrame...lastFrame {
                            let base = f * bins
                            for k in 0..<bins {
                                let m = mask[base + k]
                                tmpRe[k] = sRe[base + k] * m
                                tmpIm[k] = sIm[base + k] * m
                            }
                            tmpRe.withUnsafeBufferPointer { re in
                                tmpIm.withUnsafeBufferPointer { im in
                                    outFrame.withUnsafeMutableBufferPointer { o in
                                        fft.inverse(re: re.baseAddress!, im: im.baseAddress!, output: o.baseAddress!)
                                    }
                                }
                            }
                            let off = f * H
                            for i in 0..<N { y[off + i] += outFrame[i] * window[i] }
                        }
                    }
                    let dst = buffer.floatChannelData![ch]
                    for i in 0..<keepCount {
                        let v = y[keepFrom + i] / olaNorm
                        dst[i] = v
                        let p = (segStart + i) * peakCount / max(1, total)
                        let a = abs(v)
                        if a > peaks[s][p] { peaks[s][p] = a }
                    }
                }
                try writers[s].write(from: buffer)
            }

            segStart += core
            progress(min(1, Double(segStart) / Double(total)))
        }
        var result: [StemKind: [Float]] = [:]
        for (i, kind) in stems.enumerated() { result[kind] = peaks[i] }
        return result
    }
}
