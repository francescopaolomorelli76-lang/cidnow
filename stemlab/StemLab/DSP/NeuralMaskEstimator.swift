import CoreML
import Foundation

/// Separazione con reti neurali Core ML (es. Open-Unmix convertito con `tools/convert_openunmix.py`).
///
/// Contratto dei modelli (uno per stem: `umx_vocals`, `umx_drums`, `umx_bass`, `umx_other`):
/// - input  `spec`: magnitudo dello spettrogramma, forma [1, 2, 2049, T] (nfft 4096, hop 1024, Hann)
/// - output `est` : magnitudo stimata dello stem, stessa forma.
/// Le stime diventano maschere "di Wiener" (est² / Σ est²), quindi gli stem sommano al brano originale.
final class NeuralMaskEstimator: MaskEstimator {
    static let targets: [StemKind] = [.vocals, .drums, .bass, .other]

    let mode: SeparationSettings.Mode
    private let models: [StemKind: MLModel]

    /// Cartella in cui l'app salva i modelli importati dall'utente.
    static var userModelsFolder: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let url = base.appendingPathComponent("StemLab/Models", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static func modelURL(for kind: StemKind) -> URL? {
        let name = "umx_\(kind.rawValue)"
        let user = userModelsFolder.appendingPathComponent("\(name).mlmodelc")
        if FileManager.default.fileExists(atPath: user.path) { return user }
        return Bundle.main.url(forResource: name, withExtension: "mlmodelc")
    }

    static var isAvailable: Bool { targets.allSatisfy { modelURL(for: $0) != nil } }

    static var installedTargets: [StemKind] { targets.filter { modelURL(for: $0) != nil } }

    init(mode: SeparationSettings.Mode) throws {
        self.mode = mode
        let config = MLModelConfiguration()
        config.computeUnits = .all
        var loaded: [StemKind: MLModel] = [:]
        for kind in Self.targets {
            guard let url = Self.modelURL(for: kind) else {
                throw NSError(domain: "StemLab", code: 1, userInfo: [NSLocalizedDescriptionKey:
                    "Manca il modello neurale per \(kind.title). Importalo dalle Impostazioni."])
            }
            loaded[kind] = try MLModel(contentsOf: url, configuration: config)
        }
        models = loaded
    }

    var stems: [StemKind] {
        mode == .four ? [.vocals, .drums, .bass, .other] : [.vocals, .instrumental]
    }

    func estimateMasks(_ s: StereoSpectrogram) throws -> StemMasks {
        let F = s.frames, B = s.bins
        let shape: [NSNumber] = [1, 2, NSNumber(value: B), NSNumber(value: F)]
        let input = try MLMultiArray(shape: shape, dataType: .float32)
        // vDSP restituisce valori ×2 rispetto a torch.stft: si divide per 2.
        let p = input.dataPointer.bindMemory(to: Float.self, capacity: 2 * B * F)
        let st = input.strides.map { $0.intValue }
        for f in 0..<F {
            for k in 0..<B {
                let i = f * B + k
                let l = (s.lRe[i] * s.lRe[i] + s.lIm[i] * s.lIm[i]).squareRoot() * 0.5
                let r = (s.rRe[i] * s.rRe[i] + s.rIm[i] * s.rIm[i]).squareRoot() * 0.5
                p[0 * st[1] + k * st[2] + f * st[3]] = l
                p[1 * st[1] + k * st[2] + f * st[3]] = r
            }
        }

        var powL: [[Float]] = []
        var powR: [[Float]] = []
        for kind in Self.targets {
            try Task.checkCancellation()
            guard let model = models[kind] else { continue }
            let inputName = model.modelDescription.inputDescriptionsByName.keys.first ?? "spec"
            let provider = try MLDictionaryFeatureProvider(dictionary: [inputName: MLFeatureValue(multiArray: input)])
            let result = try model.prediction(from: provider)
            let outputName = model.modelDescription.outputDescriptionsByName.keys.first ?? "est"
            guard let est = result.featureValue(for: outputName)?.multiArrayValue else {
                throw NSError(domain: "StemLab", code: 2, userInfo: [NSLocalizedDescriptionKey: "Uscita del modello non valida"])
            }
            var pl = [Float](repeating: 0, count: F * B)
            var pr = [Float](repeating: 0, count: F * B)
            let os = est.strides.map { $0.intValue }
            if est.dataType == .float32 {
                let ep = est.dataPointer.bindMemory(to: Float.self, capacity: est.count)
                for f in 0..<F {
                    for k in 0..<B {
                        let a = ep[0 * os[1] + k * os[2] + f * os[3]]
                        let b = ep[1 * os[1] + k * os[2] + f * os[3]]
                        pl[f * B + k] = a * a
                        pr[f * B + k] = b * b
                    }
                }
            } else {
                for f in 0..<F {
                    for k in 0..<B {
                        let a = est[[0, 0, NSNumber(value: k), NSNumber(value: f)]].floatValue
                        let b = est[[0, 1, NSNumber(value: k), NSNumber(value: f)]].floatValue
                        pl[f * B + k] = a * a
                        pr[f * B + k] = b * b
                    }
                }
            }
            powL.append(pl)
            powR.append(pr)
        }

        let n = F * B
        func wiener(_ pw: [[Float]]) -> [[Float]] {
            var masks = Array(repeating: [Float](repeating: 0, count: n), count: pw.count)
            for i in 0..<n {
                var sum: Float = 1e-10
                for s in pw.indices { sum += pw[s][i] }
                for s in pw.indices { masks[s][i] = pw[s][i] / sum }
            }
            return masks
        }
        // ordine: vocals, drums, bass, other
        var left = wiener(powL)
        var right = wiener(powR)
        if mode == .two {
            left = [left[0], left[0].map { 1 - $0 }]
            right = [right[0], right[0].map { 1 - $0 }]
        }
        return StemMasks(left: left, right: right)
    }
}
