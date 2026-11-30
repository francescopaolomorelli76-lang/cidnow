import AVFoundation
import Observation

struct MixTrack: Codable, Identifiable, Hashable {
    enum Role: String, Codable, CaseIterable, Identifiable {
        case vocals, backing, kick, snare, drums, bass, guitar, keys, synth, fx, other
        var id: String { rawValue }

        var title: String {
            switch self {
            case .vocals: return "Voce principale"
            case .backing: return "Cori"
            case .kick: return "Cassa"
            case .snare: return "Rullante"
            case .drums: return "Batteria"
            case .bass: return "Basso"
            case .guitar: return "Chitarra"
            case .keys: return "Tastiere"
            case .synth: return "Synth"
            case .fx: return "Effetti"
            case .other: return "Altro"
            }
        }

        var symbol: String {
            switch self {
            case .vocals: return "music.mic"
            case .backing: return "person.2"
            case .kick, .snare, .drums: return "burst.fill"
            case .bass: return "guitars"
            case .guitar: return "guitars.fill"
            case .keys: return "pianokeys"
            case .synth: return "waveform.path"
            case .fx: return "sparkles"
            case .other: return "waveform"
            }
        }

        /// Loudness di riferimento della traccia nel mix (prima del bus master).
        var target: Double {
            switch self {
            case .vocals: return -18
            case .backing: return -24
            case .kick, .drums, .bass: return -21
            case .snare: return -23
            case .guitar: return -24
            case .keys, .synth, .other: return -25
            case .fx: return -30
            }
        }

        var highPass: Double {
            switch self {
            case .kick, .bass: return 0
            case .drums: return 30
            case .vocals, .backing: return 100
            case .snare, .guitar, .keys, .synth: return 80
            case .fx, .other: return 60
            }
        }

        var presence: Double {
            switch self {
            case .vocals: return 2
            case .backing: return 0.5
            case .snare: return 1
            default: return 0
            }
        }

        static func guess(_ name: String) -> Role {
            let n = name.lowercased()
            func has(_ words: [String]) -> Bool { words.contains { n.contains($0) } }
            if has(["cori", "coro", "backing", "bvox", "bv", "harmony", "armoni"]) { return .backing }
            if has(["vox", "voce", "vocal", "voc", "lead", "canto"]) { return .vocals }
            if has(["kick", "cassa", "bd"]) { return .kick }
            if has(["snare", "rullante", "sn"]) { return .snare }
            if has(["drum", "batteria", "perc", "hat", "tom", "overhead", "oh", "room", "piatti", "cymbal"]) { return .drums }
            if has(["bass", "basso", "sub", "808"]) { return .bass }
            if has(["gtr", "guitar", "chitarr"]) { return .guitar }
            if has(["piano", "keys", "tastier", "organ", "organo", "rhodes"]) { return .keys }
            if has(["synth", "pad", "lead synth", "arp"]) { return .synth }
            if has(["fx", "riser", "sweep", "effett"]) { return .fx }
            return .other
        }
    }

    var id = UUID()
    var name: String
    var file: String
    var role: Role
    var gainDB: Double = 0
    var pan: Double = 0
    var muted = false
    var solo = false
    var highPassHz: Double = 0
    var lowDB: Double = 0
    var presenceDB: Double = 0
    var loudness: Double?
}

/// Sessione di mixaggio (una per volta, salvata sul dispositivo).
@MainActor
@Observable
final class MixSession {
    var name = "Mix di stem" { didSet { save() } }
    var tracks: [MixTrack] = [] { didSet { save(); engine?.apply(tracks: tracks, masterDB: masterDB) } }
    var masterDB: Double = 0 { didSet { save(); engine?.apply(tracks: tracks, masterDB: masterDB) } }
    private(set) var engine: MultitrackEngine?
    private(set) var busy: String?
    var lastMessage: String?
    var error: String?
    private(set) var exportedURL: URL?

    let folder: URL

    private struct Stored: Codable {
        var name: String
        var tracks: [MixTrack]
        var masterDB: Double
    }

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        folder = base.appendingPathComponent("StemLab/Mix", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if let data = try? Data(contentsOf: folder.appendingPathComponent("session.json")),
           let s = try? JSONDecoder().decode(Stored.self, from: data) {
            name = s.name
            masterDB = s.masterDB
            tracks = s.tracks.filter { FileManager.default.fileExists(atPath: folder.appendingPathComponent($0.file).path) }
        }
        rebuildEngine()
    }

    private func save() {
        let s = Stored(name: name, tracks: tracks, masterDB: masterDB)
        if let data = try? JSONEncoder().encode(s) {
            try? data.write(to: folder.appendingPathComponent("session.json"), options: .atomic)
        }
    }

    func url(for track: MixTrack) -> URL { folder.appendingPathComponent(track.file) }

    private func rebuildEngine() {
        engine?.shutdown()
        engine = nil
        guard !tracks.isEmpty else { return }
        do {
            engine = try MultitrackEngine(tracks: tracks.map { ($0, url(for: $0)) }, masterDB: masterDB)
        } catch {
            self.error = error.localizedDescription
        }
    }

    func reset() {
        engine?.shutdown()
        engine = nil
        for t in tracks { try? FileManager.default.removeItem(at: url(for: t)) }
        tracks = []
        masterDB = 0
        name = "Mix di stem"
        exportedURL = nil
        lastMessage = nil
    }

    func remove(_ id: UUID) {
        guard let t = tracks.first(where: { $0.id == id }) else { return }
        engine?.shutdown()
        engine = nil
        tracks.removeAll { $0.id == id }
        try? FileManager.default.removeItem(at: url(for: t))
        rebuildEngine()
    }

    /// Aggiunge file (qualsiasi formato audio/video), convertiti in CAF 44,1 kHz.
    func add(_ urls: [URL], autoMix: Bool = false) {
        busy = "Importazione…"
        let folder = self.folder
        Task {
            var added: [MixTrack] = []
            for url in urls {
                do {
                    let track = try await Task.detached(priority: .userInitiated) { () -> MixTrack in
                        let scoped = url.startAccessingSecurityScopedResource()
                        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                        let file = "\(UUID().uuidString).caf"
                        let dst = folder.appendingPathComponent(file)
                        _ = try await AudioIO.decode(url, to: dst) { _ in }
                        let name = url.deletingPathExtension().lastPathComponent
                        let loud = try? LoudnessMeter.measure(dst, truePeak: false).integrated
                        let role = MixTrack.Role.guess(name)
                        return MixTrack(name: name, file: file, role: role, highPassHz: 0, loudness: loud)
                    }.value
                    added.append(track)
                } catch {
                    self.error = "«\(url.lastPathComponent)»: \(error.localizedDescription)"
                }
            }
            engine?.shutdown()
            engine = nil
            tracks += added
            rebuildEngine()
            busy = nil
            if autoMix { self.autoMix() }
        }
    }

    // MARK: Mix automatico

    func autoMix() {
        var result = tracks
        var guitarSide = -1.0, backingSide = -1.0
        for i in result.indices {
            var t = result[i]
            let loud = t.loudness ?? -70
            t.gainDB = loud > -60 ? max(-24, min(18, t.role.target - loud)) : 0
            t.highPassHz = t.role.highPass
            t.presenceDB = t.role.presence
            t.lowDB = t.role == .kick || t.role == .bass ? 1 : 0
            t.muted = false
            t.solo = false
            let words = Set(t.name.lowercased().components(separatedBy: CharacterSet.alphanumerics.inverted))
            if !words.isDisjoint(with: ["l", "left", "sx", "sinistra"]) {
                t.pan = -0.6
            } else if !words.isDisjoint(with: ["r", "right", "dx", "destra"]) {
                t.pan = 0.6
            } else {
                switch t.role {
                case .guitar: t.pan = 0.35 * guitarSide; guitarSide *= -1
                case .backing: t.pan = 0.4 * backingSide; backingSide *= -1
                case .keys: t.pan = 0.2
                case .synth: t.pan = -0.2
                default: t.pan = 0
                }
            }
            result[i] = t
        }
        // Livello del bus: il mix previsto sta intorno a −16 LUFS, lasciando spazio al mastering.
        let audible = result.filter { ($0.loudness ?? -70) > -60 }
        let energy = audible.reduce(0.0) { $0 + pow(10, $1.role.target / 10) }
        let predicted = energy > 0 ? 10 * log10(energy) : -16
        masterDB = max(-12, min(6, -16 - predicted))
        tracks = result
        lastMessage = "Mix automatico: livelli bilanciati per ruolo, filtri passa-alto, voce in evidenza, chitarre e cori aperti in stereo."
    }

    // MARK: Istruzioni a parole

    /// Interpreta istruzioni semplici come «voce più alta», «meno basso», «chitarre più larghe», «più brillante».
    func applyInstruction(_ text: String) {
        let s = text.lowercased()
        var changes: [String] = []
        let clauses = s.components(separatedBy: CharacterSet(charactersIn: ",.;")).flatMap { $0.components(separatedBy: " e ") }
        for clause in clauses where !clause.trimmingCharacters(in: .whitespaces).isEmpty {
            let c = " " + clause + " "
            let strong = c.contains("molto") || c.contains("parecchio") || c.contains("tanto")
            let step = strong ? 4.0 : 2.0
            let roles = Self.targetRoles(c)
            let label = roles == nil ? "tutto" : roles!.map(\.title).joined(separator: ", ")
            func match(_ t: MixTrack) -> Bool { roles?.contains(t.role) ?? true }

            if c.contains("solo ") && roles != nil && !c.contains("assolo") {
                for i in tracks.indices { tracks[i].solo = match(tracks[i]) }
                changes.append("solo: \(label)")
            } else if (c.contains("togli") || c.contains("senza") || c.contains("muta") || c.contains("elimina")), roles != nil {
                for i in tracks.indices where match(tracks[i]) { tracks[i].muted = true }
                changes.append("silenziato: \(label)")
            } else if c.contains("rimetti") || c.contains("riattiva") {
                for i in tracks.indices where match(tracks[i]) { tracks[i].muted = false; tracks[i].solo = false }
                changes.append("riattivato: \(label)")
            } else if c.contains("larg") || c.contains("ampi") || c.contains("apert") {
                for i in tracks.indices where match(tracks[i]) {
                    let p = tracks[i].pan == 0 ? (i % 2 == 0 ? -0.2 : 0.2) : tracks[i].pan * 1.4
                    tracks[i].pan = max(-1, min(1, p))
                }
                changes.append("più ampio: \(label)")
            } else if c.contains("strett") || c.contains("centr") || c.contains(" mono") {
                for i in tracks.indices where match(tracks[i]) { tracks[i].pan *= 0.5 }
                changes.append("più centrato: \(label)")
            } else if c.contains("brillant") || c.contains("aria") || c.contains("chiar") || c.contains("present") {
                for i in tracks.indices where match(tracks[i]) { tracks[i].presenceDB = min(8, tracks[i].presenceDB + step * 0.75) }
                changes.append("più brillante: \(label)")
            } else if c.contains("cald") || c.contains("scur") || c.contains("morbid") || c.contains("meno aspr") {
                for i in tracks.indices where match(tracks[i]) {
                    tracks[i].presenceDB = max(-8, tracks[i].presenceDB - step * 0.75)
                    tracks[i].lowDB = min(8, tracks[i].lowDB + step * 0.5)
                }
                changes.append("più caldo: \(label)")
            } else if c.contains("pulit") || c.contains("fango") || c.contains("rimbomb") || c.contains("impast") {
                for i in tracks.indices where match(tracks[i]) && tracks[i].role != .bass && tracks[i].role != .kick {
                    tracks[i].highPassHz = min(250, max(tracks[i].highPassHz, 80) + 40)
                    tracks[i].lowDB = max(-8, tracks[i].lowDB - 1.5)
                }
                changes.append("bassi ripuliti: \(label)")
            } else if Self.isUp(c) {
                if roles == nil { masterDB = min(12, masterDB + step) } else {
                    for i in tracks.indices where match(tracks[i]) { tracks[i].gainDB = min(24, tracks[i].gainDB + step) }
                }
                changes.append("+\(Int(step)) dB: \(label)")
            } else if Self.isDown(c) {
                if roles == nil { masterDB = max(-24, masterDB - step) } else {
                    for i in tracks.indices where match(tracks[i]) { tracks[i].gainDB = max(-40, tracks[i].gainDB - step) }
                }
                changes.append("−\(Int(step)) dB: \(label)")
            }
        }
        lastMessage = changes.isEmpty
            ? "Non ho capito l'istruzione. Prova: «voce più alta», «meno basso», «chitarre più larghe», «batteria più pulita», «più brillante», «togli i cori»."
            : "Fatto: " + changes.joined(separator: " · ")
    }

    private static func isUp(_ c: String) -> Bool {
        ["più alt", "più fort", "alza", "aument", " su ", "in avanti", "avanti", "più volume", "più presenza", "si sente poco", "non si sente"].contains { c.contains($0) }
            || (c.contains("più ") && !c.contains("più bass") && !c.contains("più pian"))
    }

    private static func isDown(_ c: String) -> Bool {
        ["meno", "abbass", "più bass", "più pian", "diminu", "riduci", "indietro", "troppo", "copre"].contains { c.contains($0) }
    }

    /// Strumenti nominati in una frase (nil = tutto il mix).
    private static func targetRoles(_ c: String) -> Set<MixTrack.Role>? {
        var r = Set<MixTrack.Role>()
        if c.contains("cori") || c.contains("coro") { r.insert(.backing) }
        if c.contains("voce") || c.contains("voci") || c.contains("cantant") || c.contains("vocal") { r.insert(.vocals) }
        if c.contains("cassa") { r.insert(.kick) }
        if c.contains("rullant") { r.insert(.snare) }
        if c.contains("batteri") || c.contains("drum") { r.formUnion([.drums, .kick, .snare]) }
        if c.contains(" basso") || c.contains(" bassi ") && !c.contains("più bass") { r.insert(.bass) }
        if c.contains("chitarr") { r.insert(.guitar) }
        if c.contains("piano") || c.contains("tastier") || c.contains("organo") { r.insert(.keys) }
        if c.contains("synth") || c.contains("pad") { r.insert(.synth) }
        if c.contains("effett") || c.contains(" fx") { r.insert(.fx) }
        return r.isEmpty ? nil : r
    }

    // MARK: Esportazione

    func export(format: ExportFormat, completion: ((URL) -> Void)? = nil) {
        guard !tracks.isEmpty else { return }
        busy = "Esportazione del mix…"
        let items = tracks.map { ($0, url(for: $0)) }
        let master = masterDB
        let dst = Exporter.exportsRoot().appendingPathComponent("\(Exporter.safeName(name)).\(format.fileExtension)")
        Task {
            do {
                try await Task.detached(priority: .userInitiated) {
                    try MultitrackEngine.renderOffline(tracks: items, masterDB: master, to: dst, settings: format.settings)
                }.value
                exportedURL = dst
                completion?(dst)
            } catch {
                self.error = error.localizedDescription
            }
            busy = nil
        }
    }
}

/// Grafo audio del mixaggio: ogni traccia → EQ (passa-alto, bassi, presenza, guadagno) → pan → bus master.
/// Lo stesso grafo serve per l'ascolto e per l'esportazione offline, quindi il risultato è identico.
@MainActor
@Observable
final class MultitrackEngine {
    private(set) var isPlaying = false
    private(set) var position: Double = 0
    let duration: Double

    private let engine = AVAudioEngine()
    @ObservationIgnored private var nodes: [UUID: (player: AVAudioPlayerNode, eq: AVAudioUnitEQ, file: AVAudioFile)] = [:]
    @ObservationIgnored private var order: [UUID] = []
    @ObservationIgnored private var startFrame: AVAudioFramePosition = 0
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var generation = 0
    private let sampleRate: Double
    private let totalFrames: AVAudioFramePosition

    init(tracks: [(MixTrack, URL)], masterDB: Double) throws {
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
        #endif
        var built: [UUID: (AVAudioPlayerNode, AVAudioUnitEQ, AVAudioFile)] = [:]
        var total: AVAudioFramePosition = 0
        for (t, url) in tracks {
            let file = try AVAudioFile(forReading: url)
            total = max(total, file.length)
            built[t.id] = (AVAudioPlayerNode(), AVAudioUnitEQ(numberOfBands: 3), file)
        }
        sampleRate = AudioIO.sampleRate
        totalFrames = total
        duration = Double(total) / AudioIO.sampleRate
        var pairs: [(AVAudioPlayerNode, AVAudioUnitEQ)] = []
        for (t, _) in tracks {
            guard let n = built[t.id] else { continue }
            nodes[t.id] = (n.0, n.1, n.2)
            order.append(t.id)
            pairs.append((n.0, n.1))
        }
        Self.connect(engine: engine, nodes: pairs)
        apply(tracks: tracks.map { $0.0 }, masterDB: masterDB)
        engine.prepare()
    }

    nonisolated static func connect(engine: AVAudioEngine, nodes: [(AVAudioPlayerNode, AVAudioUnitEQ)]) {
        let fmt = AudioIO.workingFormat
        for (p, e) in nodes {
            engine.attach(p)
            engine.attach(e)
            engine.connect(p, to: e, format: fmt)
            engine.connect(e, to: engine.mainMixerNode, format: fmt)
        }
    }

    nonisolated static func configure(player: AVAudioPlayerNode, eq: AVAudioUnitEQ, track t: MixTrack, audible: Bool) {
        let hp = eq.bands[0]
        hp.filterType = .highPass
        hp.frequency = Float(max(20, t.highPassHz))
        hp.bypass = t.highPassHz < 20
        let low = eq.bands[1]
        low.filterType = .lowShelf
        low.frequency = 120
        low.gain = Float(t.lowDB)
        low.bypass = t.lowDB == 0
        let pres = eq.bands[2]
        pres.filterType = .parametric
        pres.frequency = 3_000
        pres.bandwidth = 1.5
        pres.gain = Float(t.presenceDB)
        pres.bypass = t.presenceDB == 0
        eq.globalGain = Float(max(-96, min(24, t.gainDB)))
        player.volume = audible ? 1 : 0
        player.pan = Float(t.pan)
    }

    func apply(tracks: [MixTrack], masterDB: Double) {
        let anySolo = tracks.contains { $0.solo }
        for t in tracks {
            guard let n = nodes[t.id] else { continue }
            Self.configure(player: n.player, eq: n.eq, track: t, audible: anySolo ? t.solo : !t.muted)
        }
        engine.mainMixerNode.outputVolume = Float(min(1, dbToGain(masterDB)))
        // Oltre 0 dB il guadagno del bus si distribuisce sulle tracce.
        if masterDB > 0 {
            for t in tracks { nodes[t.id]?.eq.globalGain = Float(max(-96, min(24, t.gainDB + masterDB))) }
        }
    }

    func togglePlay() { isPlaying ? pause() : play() }

    func play() {
        guard !isPlaying, !order.isEmpty else { return }
        if !engine.isRunning { do { try engine.start() } catch { return } }
        if startFrame >= totalFrames - 1024 { startFrame = 0 }
        generation += 1
        let gen = generation
        var first = true
        for id in order {
            guard let n = nodes[id] else { continue }
            n.player.stop()
            let remaining = n.file.length - startFrame
            guard remaining > 0 else { continue }
            if first {
                n.player.scheduleSegment(n.file, startingFrame: startFrame, frameCount: AVAudioFrameCount(remaining), at: nil,
                                         completionCallbackType: .dataPlayedBack) { [weak self] _ in
                    Task { @MainActor in self?.finished(gen) }
                }
                first = false
            } else {
                n.player.scheduleSegment(n.file, startingFrame: startFrame, frameCount: AVAudioFrameCount(remaining), at: nil)
            }
        }
        let when = AVAudioTime(hostTime: mach_absolute_time() + AVAudioTime.hostTime(forSeconds: 0.05))
        for id in order { nodes[id]?.player.play(at: when) }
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
        startFrame = AVAudioFramePosition(max(0, min(duration, seconds)) * sampleRate)
        position = Double(startFrame) / sampleRate
        if was { play() }
    }

    func shutdown() {
        if isPlaying { stopNodes() }
        engine.stop()
    }

    private func stopNodes() {
        generation += 1
        for id in order { nodes[id]?.player.stop() }
        isPlaying = false
        timer?.invalidate()
        timer = nil
        position = Double(startFrame) / sampleRate
    }

    private func finished(_ gen: Int) {
        guard gen == generation else { return }
        startFrame = 0
        stopNodes()
    }

    private func currentFrame() -> AVAudioFramePosition {
        guard isPlaying, let id = order.first, let node = nodes[id]?.player,
              let nt = node.lastRenderTime, let pt = node.playerTime(forNodeTime: nt) else { return startFrame }
        return min(totalFrames, startFrame + max(0, pt.sampleTime))
    }

    private func tick() { position = Double(currentFrame()) / sampleRate }

    /// Rendering offline con lo stesso grafo.
    nonisolated static func renderOffline(tracks: [(MixTrack, URL)], masterDB: Double, to dst: URL, settings: [String: Any]) throws {
        let engine = AVAudioEngine()
        var items: [(AVAudioPlayerNode, AVAudioUnitEQ, AVAudioFile, MixTrack)] = []
        var total: AVAudioFramePosition = 0
        for (t, url) in tracks {
            let f = try AVAudioFile(forReading: url)
            total = max(total, f.length)
            items.append((AVAudioPlayerNode(), AVAudioUnitEQ(numberOfBands: 3), f, t))
        }
        connect(engine: engine, nodes: items.map { ($0.0, $0.1) })
        let anySolo = tracks.contains { $0.0.solo }
        for (p, e, _, t) in items {
            var tt = t
            if masterDB > 0 { tt.gainDB += masterDB }
            configure(player: p, eq: e, track: tt, audible: anySolo ? t.solo : !t.muted)
        }
        engine.mainMixerNode.outputVolume = Float(min(1, dbToGain(masterDB)))
        try engine.enableManualRenderingMode(.offline, format: AudioIO.workingFormat, maximumFrameCount: 4096)
        try engine.start()
        for (p, _, f, _) in items {
            p.scheduleFile(f, at: nil)
            p.play()
        }
        let out = try AudioIO.makeWriter(dst, settings: settings)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: engine.manualRenderingFormat,
                                            frameCapacity: engine.manualRenderingMaximumFrameCount) else {
            throw AudioIOError.cannotCreateBuffer
        }
        while engine.manualRenderingSampleTime < total {
            try Task.checkCancellation()
            let left = total - engine.manualRenderingSampleTime
            let n = AVAudioFrameCount(min(Int64(buffer.frameCapacity), left))
            let status = try engine.renderOffline(n, to: buffer)
            switch status {
            case .success:
                Exporter.clip(buffer)
                try out.write(from: buffer)
            case .insufficientDataFromInputNode, .cannotDoInCurrentContext:
                continue
            case .error:
                throw AudioIOError.cannotRead("errore di rendering")
            @unknown default:
                throw AudioIOError.cannotRead("errore di rendering")
            }
        }
        engine.stop()
    }
}
