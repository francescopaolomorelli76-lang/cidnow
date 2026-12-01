import AVFoundation
import Combine

/// Un messaggio della chat di mixaggio, con lo stato prima e dopo (per annullare o tornare a quel punto).
struct ChatEntry: Identifiable {
    let id = UUID()
    let request: String
    let reply: String
    let changes: [String]
    let before: MixState
    let after: MixState
}

/// Preset salvati: le regolazioni per ruolo da riusare su un nuovo brano.
struct MixPreset: Codable, Identifiable {
    var id = UUID()
    var name: String
    var direction: MixDirection
    var groups: [MixGroup: GroupSettings]
    var byRole: [MixTrack.Role: MixTrack]
}

/// Sessione di mixaggio (una per volta, salvata sul dispositivo).
@MainActor
final class MixSession: ObservableObject {
    @Published var state = MixState() {
        didSet {
            save()
            player?.apply(state)
        }
    }
    @Published private(set) var player: MixPlayer?
    @Published private(set) var chat: [ChatEntry] = []
    @Published private(set) var busy: String?
    @Published private(set) var progress: Double?
    @Published var error: String?
    @Published private(set) var exportedURLs: [URL] = []
    @Published private(set) var presets: [MixPreset] = []

    let folder: URL

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        folder = base.appendingPathComponent("StemLab/Mix", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if let data = try? Data(contentsOf: folder.appendingPathComponent("state.json")),
           var s = try? JSONDecoder().decode(MixState.self, from: data) {
            s.tracks = s.tracks.filter { FileManager.default.fileExists(atPath: folder.appendingPathComponent($0.file).path) }
            state = s
        }
        if let data = UserDefaults.standard.data(forKey: "mixPresets"),
           let p = try? JSONDecoder().decode([MixPreset].self, from: data) {
            presets = p
        }
        rebuildPlayer()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(state) {
            try? data.write(to: folder.appendingPathComponent("state.json"), options: .atomic)
        }
    }

    func url(for t: MixTrack) -> URL {
        if t.pitch.enabled, let tuned = t.tunedFile {
            let u = folder.appendingPathComponent(tuned)
            if FileManager.default.fileExists(atPath: u.path) { return u }
        }
        return folder.appendingPathComponent(t.file)
    }

    private var files: [(UUID, URL)] { state.tracks.map { ($0.id, url(for: $0)) } }

    private func rebuildPlayer() {
        let wasAt = player?.position
        player?.shutdown()
        player = nil
        guard !state.tracks.isEmpty else { return }
        do {
            let p = try MixPlayer(state: state, files: files)
            if let wasAt { p.seek(to: wasAt) }
            player = p
        } catch {
            self.error = error.localizedDescription
        }
    }

    // MARK: Tracce

    func reset() {
        player?.shutdown()
        player = nil
        for t in state.tracks {
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(t.file))
            if let tuned = t.tunedFile { try? FileManager.default.removeItem(at: folder.appendingPathComponent(tuned)) }
        }
        state = MixState()
        chat = []
        exportedURLs = []
    }

    func remove(_ id: UUID) {
        guard let t = state.tracks.first(where: { $0.id == id }) else { return }
        player?.shutdown()
        player = nil
        state.tracks.removeAll { $0.id == id }
        try? FileManager.default.removeItem(at: folder.appendingPathComponent(t.file))
        rebuildPlayer()
    }

    /// Aggiunge file audio/video o archivi ZIP con le tracce.
    func add(_ urls: [URL], autoMix: Bool) {
        busy = "Importazione delle tracce…"
        let folder = self.folder
        Task {
            var added: [MixTrack] = []
            for url in urls {
                do {
                    let tracks = try await Task.detached(priority: .userInitiated) { () -> [MixTrack] in
                        let scoped = url.startAccessingSecurityScopedResource()
                        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                        var sources = [url]
                        var cleanup: URL?
                        if url.pathExtension.lowercased() == "zip" {
                            let dir = FileManager.default.temporaryDirectory.appendingPathComponent("zip-\(UUID().uuidString)")
                            sources = try ZipReader.extractAudio(url, to: dir)
                            cleanup = dir
                        }
                        defer { if let cleanup { try? FileManager.default.removeItem(at: cleanup) } }
                        var result: [MixTrack] = []
                        for src in sources {
                            let file = "\(UUID().uuidString).caf"
                            let dst = folder.appendingPathComponent(file)
                            _ = try await AudioIO.decode(src, to: dst) { _ in }
                            let name = src.deletingPathExtension().lastPathComponent
                            let report = try? LoudnessMeter.measure(dst, truePeak: false)
                            result.append(MixTrack(name: name, file: file, role: .guess(name),
                                                   loudness: report?.integrated, peakDB: report?.samplePeak))
                        }
                        return result
                    }.value
                    added += tracks
                } catch {
                    self.error = "«\(url.lastPathComponent)»: \(error.localizedDescription)"
                }
            }
            player?.shutdown()
            player = nil
            var s = state
            s.tracks += added
            if s.tracks.count > 60 {
                s.tracks = Array(s.tracks.prefix(60))
                self.error = "Al massimo 60 tracce per brano: le altre non sono state aggiunte."
            }
            if autoMix { MixResolver.autoTreat(&s) }
            state = s
            busy = nil
            rebuildPlayer()
            await analyze()
        }
    }

    /// Tempo (per il delay) e tonalità (per l'intonazione), dal mix delle tracce non vocali.
    private func analyze() async {
        let instrumental = state.tracks.filter { $0.role.group != .vocals }
        let pick = (instrumental.isEmpty ? state.tracks : instrumental)
        guard !pick.isEmpty else { return }
        var s = state
        s.tracks = pick.map { var t = $0; t.pitch.enabled = false; return t }
        s.direction = .clarity
        let files = pick.map { ($0.id, folder.appendingPathComponent($0.file)) }
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("analysis-\(UUID().uuidString).caf")
        let result = try? await Task.detached(priority: .utility) { () -> Analysis.Result in
            defer { try? FileManager.default.removeItem(at: tmp) }
            try MixGraph.render(state: s, files: files, to: tmp, settings: AudioIO.workingFormat.settings)
            return try Analysis.analyze(tmp)
        }.value
        if let result {
            state.bpm = result.bpm
            state.key = result.key
        }
    }

    // MARK: Direzione e bilanciamento

    func setDirection(_ d: MixDirection) { state.direction = d }

    func setBalance(_ b: BalanceMode) {
        var s = state
        s.balance = b
        MixResolver.applyBalance(&s)
        state = s
    }

    func setGenre(_ g: Genre) {
        var s = state
        s.genre = g
        if g != .auto { s.direction = g.suggested }
        MixResolver.applyBalance(&s)
        state = s
    }

    func autoMix() {
        var s = state
        MixResolver.autoTreat(&s)
        record(request: "Mix automatico", reply: "Ho rifatto il mix automatico da zero.", changes: ["livelli, filtri, compressione, mandate e stereo per ruolo"], newState: s)
    }

    // MARK: Intonazione

    func setPitch(_ id: UUID, _ p: PitchCorrection) {
        guard let i = state.tracks.firstIndex(where: { $0.id == id }) else { return }
        let old = state.tracks[i].pitch
        state.tracks[i].pitch = p
        let needsRender = p.enabled && (state.tracks[i].tunedFile == nil || old.strength != p.strength
            || old.smoothness != p.smoothness || old.spots != p.spots || old.voice != p.voice || old.keyOverride != p.keyOverride || !old.enabled)
        if needsRender {
            renderPitch(id)
        } else if old.enabled != p.enabled {
            rebuildPlayer()
        }
    }

    private func renderPitch(_ id: UUID) {
        guard let t = state.tracks.first(where: { $0.id == id }) else { return }
        guard let key = t.pitch.keyOverride ?? state.key else {
            error = "Tonalità non ancora rilevata: scegline una nelle impostazioni dell'intonazione."
            return
        }
        busy = "Intonazione di «\(t.name)»…"
        let src = folder.appendingPathComponent(t.file)
        let tunedName = "\(t.id.uuidString)-tuned.caf"
        let dst = folder.appendingPathComponent(tunedName)
        let settings = t.pitch
        Task {
            do {
                try await Task.detached(priority: .userInitiated) {
                    try PitchCorrector.process(src, to: dst, settings: settings, key: key)
                }.value
                if let i = state.tracks.firstIndex(where: { $0.id == id }) { state.tracks[i].tunedFile = tunedName }
                rebuildPlayer()
            } catch {
                self.error = error.localizedDescription
            }
            busy = nil
        }
    }

    // MARK: Chat e cronologia

    private func record(request: String, reply: String, changes: [String], newState: MixState) {
        let before = state
        state = newState
        chat.append(ChatEntry(request: request, reply: reply, changes: changes, before: before, after: newState))
    }

    /// Annulla un passaggio (e quelli successivi).
    func undo(_ id: UUID) {
        guard let i = chat.firstIndex(where: { $0.id == id }) else { return }
        restore(chat[i].before)
        chat.removeSubrange(i...)
    }

    func undoLast() {
        if let last = chat.last { undo(last.id) }
    }

    /// Torna allo stato subito dopo questo passaggio.
    func returnTo(_ id: UUID) {
        guard let i = chat.firstIndex(where: { $0.id == id }) else { return }
        restore(chat[i].after)
        chat.removeSubrange((i + 1)...)
    }

    private func restore(_ s: MixState) {
        let filesChanged = s.tracks.map(\.id) != state.tracks.map(\.id)
            || zip(s.tracks, state.tracks).contains { $0.pitch.enabled != $1.pitch.enabled }
        state = s
        if filesChanged { rebuildPlayer() }
    }

    func send(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var s = state
        let changes = MixInstructions.apply(trimmed, to: &s)
        if changes.isEmpty {
            chat.append(ChatEntry(request: trimmed,
                                  reply: "Non ho capito. Prova per esempio: «voce più alta», «batteria più incisiva», «meno riverbero sulla chitarra», «sposta le tastiere a sinistra», «stereo più ampio», «abbassa un po' il basso».",
                                  changes: [], before: state, after: state))
            return
        }
        let wantsPitch = trimmed.lowercased().contains("intona") || trimmed.lowercased().contains("autotune")
            || trimmed.lowercased().contains("stonat")
        record(request: trimmed, reply: "Fatto: " + changes.joined(separator: " · "), changes: changes, newState: s)
        if wantsPitch {
            for t in state.tracks where t.role.group == .vocals && t.pitch.enabled { renderPitch(t.id) }
        }
    }

    // MARK: Preset

    func savePreset(name: String) {
        var byRole: [MixTrack.Role: MixTrack] = [:]
        for t in state.tracks where byRole[t.role] == nil { byRole[t.role] = t }
        presets.append(MixPreset(name: name, direction: state.direction, groups: state.groups, byRole: byRole))
        if let data = try? JSONEncoder().encode(presets) { UserDefaults.standard.set(data, forKey: "mixPresets") }
    }

    func deletePreset(_ id: UUID) {
        presets.removeAll { $0.id == id }
        if let data = try? JSONEncoder().encode(presets) { UserDefaults.standard.set(data, forKey: "mixPresets") }
    }

    func applyPreset(_ p: MixPreset) {
        var s = state
        s.direction = p.direction
        s.groups = p.groups
        for i in s.tracks.indices {
            guard let ref = p.byRole[s.tracks[i].role] else { continue }
            var t = s.tracks[i]
            t.gainDB = ref.gainDB; t.pan = ref.pan; t.highPassHz = ref.highPassHz; t.lowPassHz = ref.lowPassHz
            t.lowDB = ref.lowDB; t.midDB = ref.midDB; t.presenceDB = ref.presenceDB; t.airDB = ref.airDB
            t.comp = ref.comp; t.reverbSend = ref.reverbSend; t.delaySend = ref.delaySend
            t.saturation = ref.saturation; t.gate = ref.gate
            s.tracks[i] = t
        }
        record(request: "Preset «\(p.name)»", reply: "Preset applicato.", changes: ["preset \(p.name)"], newState: s)
    }

    // MARK: Esportazione

    /// Mix pronto per il mastering: WAV 32 bit float, senza limiter, true peak ≤ −1,2 dBTP.
    /// Chiarezza e Punch vanno al mastering in Modern, Spazio in Open.
    func exportForMastering(completion: @escaping (URL, MasterSettings.Version) -> Void) {
        guard !state.tracks.isEmpty else { return }
        busy = "Preparo il mix per il mastering…"
        progress = 0
        let s = state
        let files = self.files
        let dst = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(Exporter.safeName(state.name)) - \(state.direction.title).wav")
        let version: MasterSettings.Version = s.direction == .space ? .open : .modern
        Task {
            do {
                try await Task.detached(priority: .userInitiated) {
                    try MixGraph.render(state: s, files: files, to: dst, settings: ExportFormat.wav32f.settings, limiter: false) { p in
                        Task { @MainActor in self.progress = p * 0.9 }
                    }
                    let tp = try LoudnessMeter.measure(dst).truePeak
                    if tp > -1.2 {
                        let audio = try StereoAudio.load(dst)
                        let g = Float(dbToGain(-1.2 - tp))
                        for i in 0..<audio.count { audio.left[i] *= g; audio.right[i] *= g }
                        try audio.writeUnclipped(to: dst, settings: ExportFormat.wav32f.settings)
                    }
                }.value
                completion(dst, version)
            } catch {
                self.error = error.localizedDescription
            }
            busy = nil
            progress = nil
        }
    }

    /// Esporta il mix (o i tre mix: Chiarezza, Punch, Spazio). `completion` riceve il primo file.
    func export(format: ExportFormat, allDirections: Bool = false, completion: ((URL) -> Void)? = nil) {
        guard !state.tracks.isEmpty else { return }
        busy = allDirections ? "Rendering dei tre mix…" : "Rendering del mix…"
        progress = 0
        let base = state
        let files = self.files
        let name = Exporter.safeName(state.name)
        let directions = allDirections ? MixDirection.allCases : [state.direction]
        Task {
            var urls: [URL] = []
            do {
                for (i, d) in directions.enumerated() {
                    var s = base
                    s.direction = d
                    let dst = Exporter.exportsRoot().appendingPathComponent("\(name) - \(d.title).\(format.fileExtension)")
                    let count = Double(directions.count)
                    try await Task.detached(priority: .userInitiated) {
                        try MixGraph.render(state: s, files: files, to: dst, settings: format.settings) { p in
                            Task { @MainActor in self.progress = (Double(i) + p) / count }
                        }
                    }.value
                    urls.append(dst)
                }
                exportedURLs = urls
                if let first = urls.first { completion?(first) }
            } catch {
                self.error = error.localizedDescription
            }
            busy = nil
            progress = nil
        }
    }
}
