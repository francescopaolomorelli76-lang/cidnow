import SwiftUI

struct LibraryView: View {
    @Environment(Library.self) private var library
    @Binding var selection: UUID?
    @Binding var showSettings: Bool
    @State private var renaming: Project?
    @State private var newTitle = ""

    var body: some View {
        @Bindable var library = library
        List(selection: $selection) {
            Section {
                ImportCard()
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))
                    .listRowSeparator(.hidden)
            }

            if !library.jobs.isEmpty {
                Section("In elaborazione") {
                    ForEach(library.jobs) { job in
                        JobRow(job: job)
                            .tag(job.id)
                            .listRowBackground(Color.clear)
                    }
                }
            }

            let done = library.projects.filter { p in !library.jobs.contains { $0.id == p.id } }
            Section(done.isEmpty ? "" : "I tuoi brani") {
                ForEach(done) { project in
                    ProjectRow(project: project)
                        .tag(project.id)
                        .listRowBackground(selection == project.id ? Theme.cardStrong : Color.clear)
                        .contextMenu {
                            Button { startRename(project) } label: { Label("Rinomina", systemImage: "pencil") }
                            Menu {
                                ForEach(SeparationSettings.Mode.allCases) { mode in
                                    Button(mode.title + " – " + mode.detail) {
                                        var s = project.settings
                                        s.mode = mode
                                        library.reprocess(project.id, settings: s)
                                    }
                                }
                            } label: { Label("Separa di nuovo", systemImage: "arrow.triangle.2.circlepath") }
                            Divider()
                            Button(role: .destructive) { delete(project.id) } label: { Label("Elimina", systemImage: "trash") }
                        }
                        .swipeActions {
                            Button(role: .destructive) { delete(project.id) } label: { Label("Elimina", systemImage: "trash") }
                        }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(AppBackground())
        .navigationTitle("StemLab")
        .toolbar {
            #if os(iOS)
            ToolbarItem(placement: .topBarLeading) { LogoView(size: 30) }
            ToolbarItem(placement: .topBarTrailing) {
                Button { showSettings = true } label: { Image(systemName: "gearshape") }
            }
            #else
            ToolbarItem {
                Button { library.showImporter = true } label: { Label("Importa", systemImage: "plus") }
            }
            #endif
        }
        .alert("Rinomina", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
            TextField("Titolo", text: $newTitle)
            Button("Salva") {
                if let p = renaming, !newTitle.trimmingCharacters(in: .whitespaces).isEmpty {
                    library.update(p.id) { $0.title = newTitle }
                }
                renaming = nil
            }
            Button("Annulla", role: .cancel) { renaming = nil }
        }
    }

    private func startRename(_ p: Project) {
        newTitle = p.title
        renaming = p
    }

    private func delete(_ id: UUID) {
        if selection == id { selection = nil }
        library.delete(id)
    }
}

/// Riquadro per avviare una nuova separazione.
struct ImportCard: View {
    @Environment(Library.self) private var library

    var body: some View {
        @Bindable var library = library
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "wand.and.stars")
                    .font(.title3)
                    .foregroundStyle(Theme.warm)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Nuova separazione").font(.headline)
                    Text("Tutto avviene sul dispositivo").font(.caption).foregroundStyle(Theme.textDim)
                }
            }
            Picker("Modalità", selection: $library.defaultSettings.mode) {
                ForEach(SeparationSettings.Mode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            Text(library.defaultSettings.mode.detail)
                .font(.caption)
                .foregroundStyle(Theme.textDim)
            Button {
                library.showImporter = true
            } label: {
                Label("Carica un brano", systemImage: "arrow.up.circle.fill")
            }
            .buttonStyle(GradientButtonStyle())
            Text("MP3 · WAV · AIFF · FLAC · M4A · ALAC · video MP4/MOV")
                .font(.caption2)
                .foregroundStyle(Theme.mint.opacity(0.8))
                .frame(maxWidth: .infinity)
        }
        .card()
    }
}

struct JobRow: View {
    let job: Job
    @Environment(Library.self) private var library

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(job.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                Spacer()
                Button { library.cancel(job.id) } label: { Image(systemName: "xmark.circle.fill") }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.textDim)
            }
            ProgressView(value: job.fraction).tint(Theme.cyan)
            Text(job.phase).font(.caption).foregroundStyle(Theme.textDim)
        }
        .padding(.vertical, 6)
    }
}

struct ProjectRow: View {
    let project: Project

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(LinearGradient(colors: [Theme.cyan.opacity(0.25), Theme.coral.opacity(0.2)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                Image(systemName: project.status == .failed ? "exclamationmark.triangle" : "waveform")
                    .foregroundStyle(project.status == .failed ? Theme.coral : .white)
            }
            .frame(width: 44, height: 44)
            VStack(alignment: .leading, spacing: 3) {
                Text(project.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                HStack(spacing: 6) {
                    if let artist = project.artist { Text(artist).lineLimit(1) }
                    if project.duration > 0 { Text(project.duration.timeString) }
                }
                .font(.caption)
                .foregroundStyle(Theme.textDim)
                HStack(spacing: 6) {
                    if let key = project.key { Text(key.shortName + " · " + key.camelot) }
                    if let bpm = project.bpm { Text("\(Int(bpm.rounded())) BPM") }
                    if !project.stems.isEmpty { Text("\(project.stems.count) stem") }
                }
                .font(.caption2.weight(.medium))
                .foregroundStyle(Theme.mint.opacity(0.85))
            }
        }
        .padding(.vertical, 4)
    }
}
