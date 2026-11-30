import AVFoundation

enum AudioIOError: LocalizedError {
    case noAudioTrack
    case cannotRead(String)
    case cannotCreateBuffer

    var errorDescription: String? {
        switch self {
        case .noAudioTrack: return "Il file non contiene una traccia audio."
        case .cannotRead(let why): return "Impossibile leggere il file: \(why)"
        case .cannotCreateBuffer: return "Memoria insufficiente per l'audio."
        }
    }
}

struct DecodedInfo {
    var title: String
    var artist: String?
    var frames: Int64
    var sampleRate: Double
    var isMono: Bool
}

enum AudioIO {
    static let sampleRate: Double = 44_100

    /// Formato di lavoro: float32 stereo non interleaved, 44,1 kHz.
    static var workingFormat: AVAudioFormat {
        AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2)!
    }

    /// Impostazioni per salvare gli stem nel progetto (Apple Lossless 24 bit: senza perdita, ~metà spazio).
    static var storageSettings: [String: Any] {
        [
            AVFormatIDKey: kAudioFormatAppleLossless,
            AVSampleRateKey: sampleRate,
            AVNumberOfChannelsKey: 2,
            AVEncoderBitDepthHintKey: 24,
        ]
    }

    static func makeWriter(_ url: URL, settings: [String: Any]) throws -> AVAudioFile {
        try? FileManager.default.removeItem(at: url)
        return try AVAudioFile(forWriting: url, settings: settings, commonFormat: .pcmFormatFloat32, interleaved: false)
    }

    /// Decodifica qualunque file audio o video (MP3, WAV, AIFF, FLAC, M4A, ALAC, MP4, MOV…)
    /// in un CAF float stereo a 44,1 kHz.
    static func decode(_ source: URL, to destination: URL, progress: (Double) -> Void) async throws -> DecodedInfo {
        let asset = AVURLAsset(url: source)
        guard let track = try await asset.loadTracks(withMediaType: .audio).first else {
            throw AudioIOError.noAudioTrack
        }
        let assetDuration = try await asset.load(.duration).seconds

        var title = source.deletingPathExtension().lastPathComponent
        var artist: String?
        if let metadata = try? await asset.load(.commonMetadata) {
            if let item = AVMetadataItem.metadataItems(from: metadata, filteredByIdentifier: .commonIdentifierTitle).first,
               let value = try? await item.load(.stringValue), !value.isEmpty {
                title = value
            }
            if let item = AVMetadataItem.metadataItems(from: metadata, filteredByIdentifier: .commonIdentifierArtist).first,
               let value = try? await item.load(.stringValue), !value.isEmpty {
                artist = value
            }
        }

        var layout = AudioChannelLayout()
        layout.mChannelLayoutTag = kAudioChannelLayoutTag_Stereo
        let layoutData = Data(bytes: &layout, count: MemoryLayout<AudioChannelLayout>.size)

        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: sampleRate,
            AVNumberOfChannelsKey: 2,
            AVChannelLayoutKey: layoutData,
            AVLinearPCMBitDepthKey: 32,
            AVLinearPCMIsFloatKey: true,
            AVLinearPCMIsNonInterleaved: false,
            AVLinearPCMIsBigEndianKey: false,
        ])
        output.alwaysCopiesSampleData = false
        guard reader.canAdd(output) else { throw AudioIOError.cannotRead("formato non supportato") }
        reader.add(output)
        guard reader.startReading() else {
            throw AudioIOError.cannotRead(reader.error?.localizedDescription ?? "errore sconosciuto")
        }

        let writer = try makeWriter(destination, settings: workingFormat.settings)
        var frames: Int64 = 0
        var midEnergy: Double = 0
        var sideEnergy: Double = 0
        var interleaved = [Float]()

        while let sample = output.copyNextSampleBuffer() {
            try Task.checkCancellation()
            guard let block = CMSampleBufferGetDataBuffer(sample) else { continue }
            let byteCount = CMBlockBufferGetDataLength(block)
            let count = byteCount / MemoryLayout<Float>.size
            let frameCount = count / 2
            if frameCount == 0 { continue }
            if interleaved.count < count { interleaved = [Float](repeating: 0, count: count) }
            let status = interleaved.withUnsafeMutableBytes { raw in
                CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: byteCount, destination: raw.baseAddress!)
            }
            guard status == kCMBlockBufferNoErr else { continue }
            guard let buffer = AVAudioPCMBuffer(pcmFormat: workingFormat, frameCapacity: AVAudioFrameCount(frameCount)) else {
                throw AudioIOError.cannotCreateBuffer
            }
            buffer.frameLength = AVAudioFrameCount(frameCount)
            let l = buffer.floatChannelData![0]
            let r = buffer.floatChannelData![1]
            for i in 0..<frameCount {
                let a = interleaved[2 * i], b = interleaved[2 * i + 1]
                l[i] = a
                r[i] = b
                let m = Double(a + b), s = Double(a - b)
                midEnergy += m * m
                sideEnergy += s * s
            }
            try writer.write(from: buffer)
            frames += Int64(frameCount)
            if assetDuration > 0 {
                progress(min(1, Double(frames) / sampleRate / assetDuration))
            }
        }
        if reader.status == .failed {
            throw AudioIOError.cannotRead(reader.error?.localizedDescription ?? "lettura interrotta")
        }
        if frames == 0 { throw AudioIOError.noAudioTrack }
        let mono = midEnergy > 0 && sideEnergy / midEnergy < 1e-4
        return DecodedInfo(title: title, artist: artist, frames: frames, sampleRate: sampleRate, isMono: mono)
    }

    /// Legge `count` frame stereo a partire da `start`.
    static func readStereo(_ file: AVAudioFile, start: Int, count: Int) throws -> (left: [Float], right: [Float]) {
        var left = [Float](repeating: 0, count: count)
        var right = [Float](repeating: 0, count: count)
        guard count > 0 else { return (left, right) }
        let chunk = 1 << 16
        guard let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(chunk)) else {
            throw AudioIOError.cannotCreateBuffer
        }
        file.framePosition = AVAudioFramePosition(start)
        var done = 0
        let channels = Int(file.processingFormat.channelCount)
        while done < count {
            let want = min(chunk, count - done)
            try file.read(into: buffer, frameCount: AVAudioFrameCount(want))
            let got = Int(buffer.frameLength)
            if got == 0 { break }
            let l = buffer.floatChannelData![0]
            let r = buffer.floatChannelData![channels > 1 ? 1 : 0]
            for i in 0..<got {
                left[done + i] = l[i]
                right[done + i] = r[i]
            }
            done += got
        }
        return (left, right)
    }

    /// Legge un file come mono, ricampionato per decimazione (fattore intero) — per le analisi.
    static func readMono(_ url: URL, decimation: Int, maxSeconds: Double? = nil) throws -> (samples: [Float], rate: Double) {
        let file = try AVAudioFile(forReading: url)
        let sr = file.processingFormat.sampleRate
        var total = Int(file.length)
        if let maxSeconds { total = min(total, Int(maxSeconds * sr)) }
        var out = [Float]()
        out.reserveCapacity(total / decimation + 1)
        let chunk = decimation * 16_384
        guard let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(chunk)) else {
            throw AudioIOError.cannotCreateBuffer
        }
        let channels = Int(file.processingFormat.channelCount)
        var done = 0
        while done < total {
            try file.read(into: buffer, frameCount: AVAudioFrameCount(min(chunk, total - done)))
            let got = Int(buffer.frameLength)
            if got == 0 { break }
            let l = buffer.floatChannelData![0]
            let r = buffer.floatChannelData![channels > 1 ? 1 : 0]
            var i = 0
            while i + decimation <= got {
                var acc: Float = 0
                for j in 0..<decimation { acc += l[i + j] + r[i + j] }
                out.append(acc / Float(2 * decimation))
                i += decimation
            }
            done += got
        }
        return (out, sr / Double(decimation))
    }
}
