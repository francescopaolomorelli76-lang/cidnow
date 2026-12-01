import Foundation
import Combine
#if os(iOS)
import UIKit
#endif

/// Avanzamento di una separazione in corso.
@MainActor
final class Job: Identifiable, ObservableObject {
    let id: UUID
    @Published var title: String
    @Published var phase: String = "In coda…"
    @Published var fraction: Double = 0
    var task: Task<Void, Never>?

    init(id: UUID, title: String) {
        self.id = id
        self.title = title
    }
}

/// Archivio dei brani separati, salvati sul dispositivo.
@MainActor
final class Library: ObservableObject {
    @Published private(set) var projects: [Project] = []
    @Published private(set) var jobs: [Job] = []
    @Published var defaultSettings: SeparationSettings {
        didSet { saveSettings() }
    }
    @Published var showImporter = false
    @Published var lastError: String?

    let root: URL
    private var peaksCache: [UUID: [StemKind: [Float]]] = [:]

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        root = base.appendingPathComponent("StemLab/Projects", isDirectory: true)
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        if let data = UserDefaults.standard.data(forKey: "separationSettings"),
           let s = try? JSONDecoder().decode(SeparationSettings.self, from: data) {
            defaultSettings = s
        } else {
            defaultSettings = SeparationSettings()
        }
        // Con HTDemucs incluso nell'app il motore neurale è quello predefinito.
        if DemucsSeparator.isAvailable {
            if UserDefaults.standard.object(forKey: "engineChosen") == nil { defaultSettings.engine = .neural }
        } else if defaultSettings.engine == .neural && !NeuralMaskEstimator.isAvailable {
            defaultSettings.engine = .dsp
        }
        load()
    }

    private func saveSettings() {
        if let data = try? JSONEncoder().encode(defaultSettings) {
            UserDefaults.standard.set(data, forKey: "separationSettings")
        }
    }

    func folder(for id: UUID) -> URL { root.appendingPathComponent(id.uuidString, isDirectory: true) }

    func project(_ id: UUID?) -> Project? {
        guard let id else { return nil }
        return projects.first { $0.id == id }
    }

    func load() {
        let fm = FileManager.default
        let dirs = (try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
        var loaded: [Project] = []
        for dir in dirs {
            let url = dir.appendingPathComponent("project.json")
            guard let data = try? Data(contentsOf: url),
                  var p = try? JSONDecoder().decode(Project.self, from: data) else { continue }
            if p.status == .processing {
                // L'app è stata chiusa durante l'elaborazione.
                p.status = .failed
                p.errorMessage = "Elaborazione interrotta. Riprova."
            }
            loaded.append(p)
        }
        projects = loaded.sorted { $0.createdAt > $1.createdAt }
    }

    func save(_ project: Project) {
        if let i = projects.firstIndex(where: { $0.id == project.id }) {
            projects[i] = project
        } else {
            projects.insert(project, at: 0)
        }
        let dir = folder(for: project.id)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted]
        if let data = try? encoder.encode(project) {
            try? data.write(to: dir.appendingPathComponent("project.json"), options: .atomic)
        }
    }

    func update(_ id: UUID, _ change: (inout Project) -> Void) {
        guard var p = project(id) else { return }
        change(&p)
        save(p)
    }

    func delete(_ id: UUID) {
        if let job = jobs.first(where: { $0.id == id }) {
            job.task?.cancel()
            jobs.removeAll { $0.id == id }
        }
        projects.removeAll { $0.id == id }
        peaksCache[id] = nil
        try? FileManager.default.removeItem(at: folder(for: id))
    }

    func peaks(for id: UUID) -> [StemKind: [Float]] {
        if let cached = peaksCache[id] { return cached }
        let url = folder(for: id).appendingPathComponent("peaks.json")
        guard let data = try? Data(contentsOf: url),
              let raw = try? JSONDecoder().decode([String: [Float]].self, from: data) else { return [:] }
        var result: [StemKind: [Float]] = [:]
        for (k, v) in raw { if let kind = StemKind(rawValue: k) { result[kind] = v } }
        peaksCache[id] = result
        return result
    }

    var storageUsed: Int64 {
        let fm = FileManager.default
        guard let e = fm.enumerator(at: root, includingPropertiesForKeys: [.fileSizeKey]) else { return 0 }
        var total: Int64 = 0
        for case let url as URL in e {
            total += Int64((try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
        }
        return total
    }

    // MARK: Importazione

    /// Copia i file scelti dall'utente (con accesso protetto) e avvia la separazione.
    func importFiles(_ urls: [URL], settings: SeparationSettings? = nil) {
        for url in urls {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            let inbox = FileManager.default.temporaryDirectory.appendingPathComponent("inbox-\(UUID().uuidString)", isDirectory: true)
            do {
                try FileManager.default.createDirectory(at: inbox, withIntermediateDirectories: true)
                let copy = inbox.appendingPathComponent(url.lastPathComponent)
                try FileManager.default.copyItem(at: url, to: copy)
                startSeparation(of: copy, settings: settings ?? defaultSettings, cleanup: inbox)
            } catch {
                lastError = "Impossibile aprire «\(url.lastPathComponent)»: \(error.localizedDescription)"
            }
        }
    }

    /// Rielabora un brano già importato (es. con altre impostazioni).
    @discardableResult
    func reprocess(_ id: UUID, settings: SeparationSettings) -> Bool {
        guard let old = project(id) else { return false }
        let original = folder(for: id).appendingPathComponent("original.caf")
        guard FileManager.default.fileExists(atPath: original.path) else {
            lastError = "Il file originale non è disponibile: importa di nuovo il brano."
            return false
        }
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("re-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        let copy = tmp.appendingPathComponent("\(Exporter.safeName(old.title)).caf")
        do {
            try FileManager.default.copyItem(at: original, to: copy)
            startSeparation(of: copy, settings: settings, cleanup: tmp, titleOverride: old.title, artistOverride: old.artist)
            return true
        } catch {
            lastError = error.localizedDescription
            return false
        }
    }

    private func startSeparation(of source: URL, settings: SeparationSettings, cleanup: URL?,
                                 titleOverride: String? = nil, artistOverride: String? = nil) {
        var project = Project(title: titleOverride ?? source.deletingPathExtension().lastPathComponent,
                              artist: artistOverride, settings: settings)
        project.engineUsed = settings.engine
        save(project)
        let job = Job(id: project.id, title: project.title)
        jobs.insert(job, at: 0)
        let dir = folder(for: project.id)
        let id = project.id

        #if os(iOS)
        let bg = BackgroundTaskBox()
        bg.id = UIApplication.shared.beginBackgroundTask(withName: "Separazione") {
            Task { @MainActor in bg.end() }
        }
        #endif

        job.task = Task.detached(priority: .userInitiated) { [weak self] in
            let report: @Sendable (String, Double) -> Void = { phase, fraction in
                Task { @MainActor in
                    job.phase = phase
                    job.fraction = fraction
                }
            }
            do {
                let result = try await Self.process(source: source, folder: dir, project: project,
                                                    titleOverride: titleOverride, report: report)
                await MainActor.run {
                    self?.save(result)
                    self?.jobs.removeAll { $0.id == id }
                }
            } catch {
                let cancelled = error is CancellationError
                await MainActor.run {
                    guard let self else { return }
                    self.jobs.removeAll { $0.id == id }
                    if cancelled {
                        self.delete(id)
                    } else {
                        self.update(id) {
                            $0.status = .failed
                            $0.errorMessage = error.localizedDescription
                        }
                    }
                }
            }
            if let cleanup { try? FileManager.default.removeItem(at: cleanup) }
            #if os(iOS)
            await MainActor.run { bg.end() }
            #endif
        }
    }

    func cancel(_ id: UUID) {
        jobs.first { $0.id == id }?.task?.cancel()
    }

    /// Pipeline completa, fuori dal thread principale.
    nonisolated private static func process(source: URL, folder: URL, project: Project, titleOverride: String?,
                                            report: @escaping @Sendable (String, Double) -> Void) async throws -> Project {
        var p = project
        let fm = FileManager.default
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        let stemsDir = folder.appendingPathComponent("stems", isDirectory: true)
        try? fm.removeItem(at: stemsDir)
        try fm.createDirectory(at: stemsDir, withIntermediateDirectories: true)

        // 1. Decodifica
        report("Lettura del file…", 0)
        let original = folder.appendingPathComponent("original.caf")
        let info = try await AudioIO.decode(source, to: original) { f in report("Lettura del file…", 0.08 * f) }
        if titleOverride == nil {
            p.title = info.title
            p.artist = info.artist
        }
        p.frameCount = info.frames
        p.sampleRate = info.sampleRate
        p.duration = Double(info.frames) / info.sampleRate
        p.isMono = info.isMono

        // 2. Analisi
        report("Analisi di tempo e tonalità…", 0.08)
        try Task.checkCancellation()
        let analysis = (try? Analysis.analyze(original)) ?? Analysis.Result()
        p.bpm = analysis.bpm
        p.beatOffset = analysis.beatOffset
        p.key = analysis.key

        // 3. Separazione
        report("Separazione degli stem…", 0.15)
        let peaks: [StemKind: [Float]]
        if p.settings.engine == .neural, DemucsSeparator.isAvailable {
            // HTDemucs: separazione neurale di qualità professionale
            report("Separazione neurale (HTDemucs)…", 0.15)
            let demucs = try DemucsSeparator()
            let result = try demucs.run(input: original, folder: stemsDir, mode: p.settings.mode) { f in
                report("Separazione neurale (HTDemucs)…", 0.15 + 0.8 * f)
            }
            peaks = result.peaks
            p.stems = result.stems
            p.engineUsed = .neural
        } else {
            let estimator: MaskEstimator
            if p.settings.engine == .neural, let neural = try? NeuralMaskEstimator(mode: p.settings.mode) {
                estimator = neural
                p.engineUsed = .neural
            } else {
                estimator = SpectralMaskEstimator(mode: p.settings.mode, vocalFocus: p.settings.vocalFocus)
                p.engineUsed = .dsp
            }
            let separator = StemSeparator(estimator: estimator)
            peaks = try separator.run(input: original, folder: stemsDir) { f in
                report("Separazione degli stem…", 0.15 + 0.8 * f)
            }
            p.stems = estimator.stems
        }
        p.mix = Dictionary(uniqueKeysWithValues: p.stems.map { ($0, StemMix()) })

        // 4. Accordi (dalla base senza voce, se disponibile)
        report("Ricerca degli accordi…", 0.955)
        let chordSource = p.stems.contains(.instrumental) ? stemsDir.appendingPathComponent("instrumental.caf") : original
        p.chords = try? ChordDetector.detect(chordSource, bpm: p.bpm, offset: p.beatOffset)

        // 5. Metronomo e forme d'onda
        report("Metronomo…", 0.96)
        if let bpm = p.bpm {
            try ClickTrack.write(to: folder.appendingPathComponent("click.caf"), duration: p.duration,
                                 bpm: bpm, offset: p.beatOffset ?? 0)
            p.hasClick = true
        }
        var raw: [String: [Float]] = [:]
        let globalMax = max(peaks.values.compactMap { $0.max() }.max() ?? 1, 1e-6)
        for (k, v) in peaks {
            raw[k.rawValue] = v.map { $0 / globalMax }
        }
        try JSONEncoder().encode(raw).write(to: folder.appendingPathComponent("peaks.json"))
        p.status = .ready
        p.errorMessage = nil
        report("Fatto", 1)
        return p
    }

    /// Rigenera la traccia clic dopo una modifica di BPM o allineamento.
    func regenerateClick(_ id: UUID, bpm: Double, offset: Double) async throws {
        guard let p = project(id) else { return }
        let url = folder(for: id).appendingPathComponent("click.caf")
        let duration = p.duration
        try await Task.detached(priority: .userInitiated) {
            try ClickTrack.write(to: url, duration: duration, bpm: bpm, offset: offset)
        }.value
        update(id) {
            $0.bpm = bpm
            $0.beatOffset = offset
            $0.hasClick = true
        }
    }
}

#if os(iOS)
/// Mantiene viva l'elaborazione per qualche istante se l'app passa in background.
final class BackgroundTaskBox: @unchecked Sendable {
    var id: UIBackgroundTaskIdentifier = .invalid

    @MainActor func end() {
        guard id != .invalid else { return }
        UIApplication.shared.endBackgroundTask(id)
        id = .invalid
    }
}
#endif
