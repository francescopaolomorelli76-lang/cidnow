import SwiftUI
#if os(macOS)
import AppKit
#endif

struct ExportSheet: View {
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    let project: Project
    let mix: [StemKind: StemMix]

    @AppStorage("exportFormat") private var format: ExportFormat = .wav24
    @State private var selected: Set<StemKind> = []
    @State private var includeMix = false
    @State private var includeClick = false
    @State private var includeMIDI = false
    @State private var zip = true
    @State private var running = false
    @State private var progress: Double = 0
    @State private var phase = ""
    @State private var results: [URL] = []
    @State private var error: String?
    @State private var task: Task<Void, Never>?

    var body: some View {
        NavigationStack {
            Form {
                if results.isEmpty {
                    Section("Formato") {
                        Picker("Formato", selection: $format) {
                            ForEach(ExportFormat.allCases) { f in
                                VStack(alignment: .leading) {
                                    Text(f.title)
                                    Text(f.detail).font(.caption).foregroundStyle(.secondary)
                                }
                                .tag(f)
                            }
                        }
                        .pickerStyle(.inline)
                        .labelsHidden()
                    }
                    Section {
                        ForEach(project.stems) { kind in
                            Toggle(isOn: Binding(get: { selected.contains(kind) },
                                                 set: { if $0 { selected.insert(kind) } else { selected.remove(kind) } })) {
                                Label(kind.title, systemImage: kind.symbol).foregroundStyle(kind.color)
                            }
                        }
                    } header: {
                        HStack {
                            Text("Stem")
                            Spacer()
                            Button(selected.count == project.stems.count ? "Nessuno" : "Tutti") {
                                selected = selected.count == project.stems.count ? [] : Set(project.stems)
                            }
                            .font(.caption)
                        }
                    }
                    Section("Extra") {
                        Toggle(isOn: $includeMix) {
                            VStack(alignment: .leading) {
                                Text("Mix attuale")
                                Text(mixDescription).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        if project.hasClick {
                            Toggle("Traccia clic (\(formatBPM(project.bpm ?? 120)) BPM)", isOn: $includeClick)
                        }
                        Toggle(isOn: $includeMIDI) {
                            VStack(alignment: .leading) {
                                Text("MIDI")
                                Text("Melodia di voce e basso, colpi di batteria").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        Toggle("Un unico file ZIP", isOn: $zip)
                    }
                    Section {
                        if running {
                            VStack(alignment: .leading, spacing: 8) {
                                ProgressView(value: progress)
                                Text(phase).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        if let error {
                            Text(error).foregroundStyle(Theme.coral)
                        }
                    } footer: {
                        Text("Gli stem sono allineati al campione con il brano originale. Velocità e tonalità di esercizio non vengono applicate ai file esportati.")
                    }
                } else {
                    Section("Pronto") {
                        ForEach(results, id: \.self) { url in
                            HStack {
                                Image(systemName: url.pathExtension == "zip" ? "doc.zipper" : (url.pathExtension == "mid" ? "pianokeys" : "waveform"))
                                    .foregroundStyle(Theme.cyan)
                                Text(url.lastPathComponent).lineLimit(2)
                                Spacer()
                                ShareLink(item: url) { Image(systemName: "square.and.arrow.up") }
                            }
                        }
                    }
                    Section {
                        if results.count > 1 {
                            ShareLink(items: results) { Label("Condividi tutto", systemImage: "square.and.arrow.up.on.square") }
                        }
                        #if os(macOS)
                        Button {
                            NSWorkspace.shared.activateFileViewerSelecting(results)
                        } label: { Label("Mostra nel Finder", systemImage: "folder") }
                        #endif
                    } footer: {
                        #if os(macOS)
                        Text("I file sono nella cartella Download › StemLab.")
                        #else
                        Text("I file sono anche nell'app File › Su iPhone › StemLab › Esportazioni.")
                        #endif
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Esporta")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(results.isEmpty ? "Annulla" : "Chiudi") {
                        task?.cancel()
                        dismiss()
                    }
                }
                if results.isEmpty {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Esporta") { start() }
                            .disabled(running || nothingSelected)
                    }
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 460, minHeight: 560)
        #endif
        .onAppear { if selected.isEmpty { selected = Set(project.stems) } }
    }

    private var nothingSelected: Bool {
        selected.isEmpty && !includeMix && !includeClick && !includeMIDI
    }

    private var mixDescription: String {
        let anySolo = project.stems.contains { mix[$0]?.solo == true }
        let audible = project.stems.filter { k in
            let m = mix[k] ?? StemMix()
            return anySolo ? m.solo : !m.muted
        }
        if audible.count == project.stems.count { return "Tutti gli stem con i volumi attuali" }
        if audible.isEmpty { return "Nessuno stem attivo" }
        return audible.map(\.title).joined(separator: " + ")
    }

    private func start() {
        running = true
        error = nil
        var request = ExportRequest()
        request.format = format
        request.stems = selected
        request.includeMix = includeMix
        request.mixName = "Mix (" + mixDescription.replacingOccurrences(of: " + ", with: ", ") + ")"
        request.includeClick = includeClick
        request.includeMIDI = includeMIDI
        request.zip = zip
        let folder = library.folder(for: project.id)
        let project = self.project
        let mix = self.mix
        task = Task {
            do {
                let urls = try await Task.detached(priority: .userInitiated) {
                    try Exporter.run(project: project, folder: folder, mix: mix, request: request) { f, p in
                        Task { @MainActor in
                            progress = f
                            phase = p
                        }
                    }
                }.value
                results = urls
            } catch is CancellationError {
            } catch {
                self.error = error.localizedDescription
            }
            running = false
        }
    }
}
