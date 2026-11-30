import AVFoundation
import Accelerate

enum ExportFormat: String, CaseIterable, Identifiable, Codable {
    case wav24, wav16, wav32f, alac, aac

    var id: String { rawValue }

    var title: String {
        switch self {
        case .wav24: return "WAV 24 bit"
        case .wav16: return "WAV 16 bit"
        case .wav32f: return "WAV 32 bit float"
        case .alac: return "Apple Lossless"
        case .aac: return "AAC 256 kbps"
        }
    }

    var detail: String {
        switch self {
        case .wav24: return "Qualità da studio, per la DAW"
        case .wav16: return "Qualità CD, compatibile ovunque"
        case .wav32f: return "Risoluzione piena, niente viene arrotondato"
        case .alac: return "Senza perdita, metà dello spazio"
        case .aac: return "Leggero, per ascolto e condivisione"
        }
    }

    var fileExtension: String {
        switch self {
        case .wav24, .wav16, .wav32f: return "wav"
        case .alac, .aac: return "m4a"
        }
    }

    var settings: [String: Any] {
        let sr = AudioIO.sampleRate
        switch self {
        case .wav32f:
            return [
                AVFormatIDKey: kAudioFormatLinearPCM,
                AVSampleRateKey: sr,
                AVNumberOfChannelsKey: 2,
                AVLinearPCMBitDepthKey: 32,
                AVLinearPCMIsFloatKey: true,
                AVLinearPCMIsBigEndianKey: false,
                AVLinearPCMIsNonInterleaved: false,
            ]
        case .wav24, .wav16:
            return [
                AVFormatIDKey: kAudioFormatLinearPCM,
                AVSampleRateKey: sr,
                AVNumberOfChannelsKey: 2,
                AVLinearPCMBitDepthKey: self == .wav24 ? 24 : 16,
                AVLinearPCMIsFloatKey: false,
                AVLinearPCMIsBigEndianKey: false,
                AVLinearPCMIsNonInterleaved: false,
            ]
        case .alac:
            return [
                AVFormatIDKey: kAudioFormatAppleLossless,
                AVSampleRateKey: sr,
                AVNumberOfChannelsKey: 2,
                AVEncoderBitDepthHintKey: 24,
            ]
        case .aac:
            return [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: sr,
                AVNumberOfChannelsKey: 2,
                AVEncoderBitRateKey: 256_000,
            ]
        }
    }
}

struct ExportRequest {
    var format: ExportFormat = .wav24
    var stems: Set<StemKind> = []
    var includeMix = false
    var mixName = "Mix"
    var includeClick = false
    var includeMIDI = false
    var zip = true
}

enum Exporter {
    /// Cartella di destinazione visibile all'utente:
    /// iPhone → app File › StemLab › Esportazioni; Mac → Download/StemLab.
    static func exportsRoot() -> URL {
        #if os(macOS)
        let base = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("StemLab", isDirectory: true)
        #else
        let base = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Esportazioni", isDirectory: true)
        #endif
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base
    }

    static func safeName(_ s: String) -> String {
        let bad = CharacterSet(charactersIn: "/\\:?%*|\"<>")
        let cleaned = s.components(separatedBy: bad).joined(separator: "-").trimmingCharacters(in: .whitespaces)
        return cleaned.isEmpty ? "Brano" : String(cleaned.prefix(80))
    }

    /// Esegue l'esportazione. Restituisce i file creati (o il solo ZIP).
    static func run(project: Project, folder: URL, mix: [StemKind: StemMix], request: ExportRequest,
                    progress: @escaping (Double, String) -> Void) throws -> [URL] {
        let title = safeName(project.title)
        let stamp = DateFormatter.localizedString(from: Date(), dateStyle: .short, timeStyle: .short)
            .replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: ".")
        let outDir = exportsRoot().appendingPathComponent("\(title) (\(stamp))", isDirectory: true)
        try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

        let stemsDir = folder.appendingPathComponent("stems", isDirectory: true)
        let ext = request.format.fileExtension
        var outputs: [URL] = []
        let stems = project.stems.filter { request.stems.contains($0) }
        let steps = Double(stems.count + (request.includeMix ? 1 : 0) + (request.includeClick ? 1 : 0)
                           + (request.includeMIDI ? 1 : 0) + (request.zip ? 1 : 0))
        var done = 0.0

        for kind in stems {
            try Task.checkCancellation()
            progress(done / steps, "Stem \(kind.title)…")
            let dst = outDir.appendingPathComponent("\(title) - \(kind.title).\(ext)")
            try transcode(stemsDir.appendingPathComponent("\(kind.rawValue).caf"), to: dst, settings: request.format.settings)
            outputs.append(dst)
            done += 1
        }

        if request.includeMix {
            progress(done / steps, "Mix…")
            let dst = outDir.appendingPathComponent("\(title) - \(safeName(request.mixName)).\(ext)")
            try mixdown(project: project, stemsDir: stemsDir, mix: mix, to: dst, settings: request.format.settings)
            outputs.append(dst)
            done += 1
        }

        if request.includeClick, project.hasClick {
            progress(done / steps, "Traccia clic…")
            let dst = outDir.appendingPathComponent("\(title) - Clic \(Int((project.bpm ?? 120).rounded())) BPM.\(ext)")
            try transcode(folder.appendingPathComponent("click.caf"), to: dst, settings: request.format.settings)
            outputs.append(dst)
            done += 1
        }

        if request.includeMIDI {
            progress(done / steps, "Trascrizione MIDI…")
            let bpm = project.bpm ?? 120
            for kind in project.stems where kind.supportsMIDI {
                try Task.checkCancellation()
                let src = stemsDir.appendingPathComponent("\(kind.rawValue).caf")
                let notes: [MIDINote]
                let channel: UInt8
                switch kind {
                case .drums:
                    notes = try Transcriber.drums(src); channel = 9
                case .bass:
                    notes = try Transcriber.monophonic(src, minHz: 35, maxHz: 400); channel = 0
                default:
                    notes = try Transcriber.monophonic(src, minHz: 80, maxHz: 1_000); channel = 0
                }
                guard !notes.isEmpty else { continue }
                let dst = outDir.appendingPathComponent("\(title) - \(kind.title).mid")
                try MIDIFileWriter.write(notes: notes, bpm: bpm, channel: channel, name: kind.title, to: dst)
                outputs.append(dst)
            }
            done += 1
        }

        if request.zip && outputs.count > 1 {
            progress(done / steps, "Creo lo ZIP…")
            let zipURL = outDir.deletingLastPathComponent().appendingPathComponent("\(outDir.lastPathComponent).zip")
            try zipFolder(outDir, to: zipURL)
            try? FileManager.default.removeItem(at: outDir)
            progress(1, "Fatto")
            return [zipURL]
        }
        progress(1, "Fatto")
        return outputs
    }

    /// Converte un file audio nel formato richiesto, a blocchi.
    static func transcode(_ src: URL, to dst: URL, settings: [String: Any]) throws {
        let input = try AVAudioFile(forReading: src)
        let output = try AudioIO.makeWriter(dst, settings: settings)
        let chunk: AVAudioFrameCount = 1 << 16
        guard let buffer = AVAudioPCMBuffer(pcmFormat: input.processingFormat, frameCapacity: chunk) else {
            throw AudioIOError.cannotCreateBuffer
        }
        while input.framePosition < input.length {
            try input.read(into: buffer, frameCount: chunk)
            if buffer.frameLength == 0 { break }
            clip(buffer)
            try output.write(from: buffer)
        }
    }

    /// Mixdown degli stem con volume, pan, solo e mute correnti.
    static func mixdown(project: Project, stemsDir: URL, mix: [StemKind: StemMix], to dst: URL, settings: [String: Any]) throws {
        let anySolo = project.stems.contains { mix[$0]?.solo == true }
        var sources: [(AVAudioFile, Float, Float)] = [] // file, gainL, gainR
        for kind in project.stems {
            let m = mix[kind] ?? StemMix()
            let audible = anySolo ? m.solo : !m.muted
            guard audible, m.volume > 0 else { continue }
            let gl = m.volume * min(1, 1 - m.pan)
            let gr = m.volume * min(1, 1 + m.pan)
            sources.append((try AVAudioFile(forReading: stemsDir.appendingPathComponent("\(kind.rawValue).caf")), gl, gr))
        }
        let output = try AudioIO.makeWriter(dst, settings: settings)
        let total = AVAudioFramePosition(project.frameCount)
        let chunk: AVAudioFrameCount = 1 << 16
        guard let acc = AVAudioPCMBuffer(pcmFormat: AudioIO.workingFormat, frameCapacity: chunk),
              let tmp = AVAudioPCMBuffer(pcmFormat: AudioIO.workingFormat, frameCapacity: chunk) else {
            throw AudioIOError.cannotCreateBuffer
        }
        var pos: AVAudioFramePosition = 0
        while pos < total {
            try Task.checkCancellation()
            let n = AVAudioFrameCount(min(AVAudioFramePosition(chunk), total - pos))
            acc.frameLength = n
            let al = acc.floatChannelData![0], ar = acc.floatChannelData![1]
            vDSP_vclr(al, 1, vDSP_Length(n))
            vDSP_vclr(ar, 1, vDSP_Length(n))
            for (file, gl, gr) in sources {
                file.framePosition = pos
                try file.read(into: tmp, frameCount: n)
                let got = vDSP_Length(tmp.frameLength)
                var g1 = gl, g2 = gr
                vDSP_vsma(tmp.floatChannelData![0], 1, &g1, al, 1, al, 1, got)
                vDSP_vsma(tmp.floatChannelData![1], 1, &g2, ar, 1, ar, 1, got)
            }
            clip(acc)
            try output.write(from: acc)
            pos += AVAudioFramePosition(n)
        }
    }

    static func clip(_ buffer: AVAudioPCMBuffer) {
        guard let data = buffer.floatChannelData else { return }
        var lo: Float = -1, hi: Float = 1
        for ch in 0..<Int(buffer.format.channelCount) {
            vDSP_vclip(data[ch], 1, &lo, &hi, data[ch], 1, vDSP_Length(buffer.frameLength))
        }
    }

    /// ZIP nativo (NSFileCoordinator crea un archivio della cartella), senza librerie esterne.
    static func zipFolder(_ folder: URL, to dst: URL) throws {
        var coordError: NSError?
        var copyError: Error?
        NSFileCoordinator().coordinate(readingItemAt: folder, options: [.forUploading], error: &coordError) { zipURL in
            do {
                try? FileManager.default.removeItem(at: dst)
                try FileManager.default.copyItem(at: zipURL, to: dst)
            } catch {
                copyError = error
            }
        }
        if let e = coordError ?? copyError { throw e }
    }
}
