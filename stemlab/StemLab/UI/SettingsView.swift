import SwiftUI
import CoreML
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject private var library: Library
    @Environment(\.dismiss) private var dismiss
    @State private var importing = false
    @State private var installMessage: String?
    @State private var installed = NeuralMaskEstimator.installedTargets
    @State private var storage: Int64 = 0

    var body: some View {
        Form {
            Section {
                Picker("Modalità predefinita", selection: $library.defaultSettings.mode) {
                    ForEach(SeparationSettings.Mode.allCases) { m in
                        Text("\(m.title) – \(m.detail)").tag(m)
                    }
                }
                Picker("Motore", selection: $library.defaultSettings.engine) {
                    ForEach(SeparationSettings.Engine.allCases) { e in
                        Text(e.title).tag(e)
                    }
                }
                .disabled(!DemucsSeparator.isAvailable && installed.count < NeuralMaskEstimator.targets.count)
                .onChange(of: library.defaultSettings.engine) { _ in
                    UserDefaults.standard.set(true, forKey: "engineChosen")
                }
                VStack(alignment: .leading) {
                    HStack {
                        Text("Estrazione della voce")
                        Spacer()
                        Text(focusLabel).foregroundStyle(.secondary)
                    }
                    Slider(value: $library.defaultSettings.vocalFocus, in: 0...1)
                }
            } header: {
                Text("Separazione")
            } footer: {
                Text("Il motore spettrale integrato usa l'immagine stereo e la struttura armonica/percussiva del brano. Più estrazione = voce più completa, ma con più strumenti residui.")
            }

            Section {
                ForEach(NeuralMaskEstimator.targets) { t in
                    HStack {
                        Label(t.title, systemImage: t.symbol)
                        Spacer()
                        Image(systemName: installed.contains(t) ? "checkmark.circle.fill" : "circle.dashed")
                            .foregroundStyle(installed.contains(t) ? Theme.mint : .secondary)
                    }
                }
                Button("Importa modelli Core ML…") { importing = true }
                if let installMessage {
                    Text(installMessage).font(.caption).foregroundStyle(.secondary)
                }
            } header: {
                Text("Modelli neurali")
            } footer: {
                Text("Per la massima qualità importa i file umx_vocals, umx_drums, umx_bass e umx_other (.mlpackage o .mlmodel) creati con lo script tools/convert_openunmix.py. Restano sul dispositivo.")
            }

            Section("Spazio") {
                HStack { Text("Brani separati"); Spacer(); Text("\(library.projects.count)").foregroundStyle(.secondary) }
                HStack { Text("Spazio occupato"); Spacer(); Text(ByteCountFormatter.string(fromByteCount: storage, countStyle: .file)).foregroundStyle(.secondary) }
            }

            Section("Privacy") {
                Label("Nessun caricamento: l'audio non lascia mai il dispositivo.", systemImage: "lock.shield")
                Label("Nessun account, nessun limite di durata o di download.", systemImage: "infinity")
            }
        }
        .groupedForm()
        .navigationTitle("Impostazioni")
        .toolbar {
            #if os(iOS)
            ToolbarItem(placement: .confirmationAction) { Button("Fine") { dismiss() } }
            #endif
        }
        .task { storage = library.storageUsed }
        .fileImporter(isPresented: $importing,
                      allowedContentTypes: [UTType(filenameExtension: "mlmodel"), UTType(filenameExtension: "mlpackage"), UTType.package, UTType.data].compactMap { $0 },
                      allowsMultipleSelection: true) { result in
            guard case .success(let urls) = result else { return }
            Task { await install(urls) }
        }
    }

    private var focusLabel: String {
        switch library.defaultSettings.vocalFocus {
        case ..<0.34: return "prudente"
        case ..<0.67: return "bilanciata"
        default: return "aggressiva"
        }
    }

    private func install(_ urls: [URL]) async {
        var ok: [String] = []
        var failed: [String] = []
        for url in urls {
            let name = url.deletingPathExtension().lastPathComponent.lowercased()
            guard let target = NeuralMaskEstimator.targets.first(where: { name.contains($0.rawValue) }) else {
                failed.append(url.lastPathComponent)
                continue
            }
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            do {
                // chiusura sincrona: usa la compilazione sincrona, disponibile su tutte le versioni
                let compiled: URL = try { try MLModel.compileModel(at: url) }()
                let dst = NeuralMaskEstimator.userModelsFolder.appendingPathComponent("umx_\(target.rawValue).mlmodelc")
                try? FileManager.default.removeItem(at: dst)
                try FileManager.default.moveItem(at: compiled, to: dst)
                ok.append(target.title)
            } catch {
                failed.append("\(url.lastPathComponent) (\(error.localizedDescription))")
            }
        }
        installed = NeuralMaskEstimator.installedTargets
        if installed.count == NeuralMaskEstimator.targets.count {
            library.defaultSettings.engine = .neural
        }
        var parts: [String] = []
        if !ok.isEmpty { parts.append("Installati: " + ok.joined(separator: ", ")) }
        if !failed.isEmpty { parts.append("Non riconosciuti: " + failed.joined(separator: ", ")) }
        installMessage = parts.joined(separator: "\n")
    }
}
