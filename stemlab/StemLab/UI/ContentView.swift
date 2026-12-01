import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @EnvironmentObject private var library: Library
    @State private var selection: UUID?
    @State private var showSettings = false
    @State private var dropTargeted = false

    static let importTypes: [UTType] = [.audio, .movie, .mpeg4Movie, .quickTimeMovie, .mpeg4Audio, .mp3, .wav, .aiff]
        + [UTType(filenameExtension: "flac"), UTType(filenameExtension: "ogg"), UTType(filenameExtension: "opus")].compactMap { $0 }

    @State private var lastJobCount = 0

    private var sidebar: some View {
        LibraryView(selection: $selection, showSettings: $showSettings)
    }

    private var detail: some View {
        ZStack {
            AppBackground()
            if let project = library.project(selection) {
                switch project.status {
                case .ready:
                    PlayerView(projectID: project.id)
                        .id(project.id)
                case .processing:
                    ProcessingDetail(projectID: project.id)
                case .failed:
                    FailedDetail(project: project)
                }
            } else {
                WelcomeDetail()
            }
        }
    }

    @ViewBuilder private var split: some View {
        if #available(iOS 16, macOS 13, *) {
            NavigationSplitView {
                sidebar
                    #if os(macOS)
                    .navigationSplitViewColumnWidth(min: 300, ideal: 340, max: 420)
                    #endif
            } detail: {
                detail
            }
        } else {
            NavigationView {
                sidebar.frame(minWidth: 300, idealWidth: 340)
                detail
            }
        }
    }

    var body: some View {
        split
        .fileImporter(isPresented: $library.showImporter, allowedContentTypes: Self.importTypes,
                      allowsMultipleSelection: true) { result in
            if case .success(let urls) = result {
                library.importFiles(urls)
                if urls.count == 1 { selection = nil }
            }
        }
        .fileDrop(isTargeted: $dropTargeted) { files in
            library.importFiles(files)
        }
        .overlay {
            if dropTargeted {
                RoundedRectangle(cornerRadius: 24)
                    .strokeBorder(Theme.accent, style: StrokeStyle(lineWidth: 3, dash: [10, 8]))
                    .background(Theme.bgTop.opacity(0.6))
                    .overlay(Label("Rilascia per separare", systemImage: "arrow.down.circle").font(.title2.bold()))
                    .padding(12)
                    .allowsHitTesting(false)
            }
        }
        .sheet(isPresented: $showSettings) {
            NavStack { SettingsView() }
                .environmentObject(library)
                .preferredColorScheme(.dark)
        }
        .alert("Errore", isPresented: Binding(get: { library.lastError != nil }, set: { if !$0 { library.lastError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(library.lastError ?? "")
        }
        .onChange(of: library.jobs.count) { new in
            let old = lastJobCount
            lastJobCount = new
            // Quando una separazione termina, apri il brano se non stai già ascoltando altro.
            if new < old, selection == nil, let latest = library.projects.first, latest.status == .ready {
                selection = latest.id
            }
        }
    }
}

struct WelcomeDetail: View {
    @EnvironmentObject private var library: Library

    var body: some View {
        VStack(spacing: 22) {
            LogoView(size: 120)
            VStack(spacing: 8) {
                Text("Separa qualsiasi brano")
                    .font(.largeTitle.bold())
                Text("Voce, batteria, basso e tutto il resto, su questo dispositivo.\nNiente caricamenti, niente account, niente limiti.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Theme.textDim)
            }
            Button {
                library.showImporter = true
            } label: {
                Label("Importa un brano", systemImage: "square.and.arrow.down")
            }
            .buttonStyle(GradientButtonStyle())
            .frame(maxWidth: 320)
            #if os(macOS)
            Text("oppure trascina qui un file audio o video")
                .font(.footnote)
                .foregroundStyle(Theme.textDim)
            #endif
        }
        .padding(32)
    }
}

struct ProcessingDetail: View {
    @EnvironmentObject private var library: Library
    let projectID: UUID

    var body: some View {
        VStack(spacing: 18) {
            if let job = library.jobs.first(where: { $0.id == projectID }) {
                JobProgressView(job: job)
                Button("Annulla", role: .destructive) { library.cancel(projectID) }
                    .buttonStyle(.bordered)
            } else {
                ProgressView()
            }
        }
        .padding(32)
    }
}

private struct JobProgressView: View {
    @ObservedObject var job: Job

    var body: some View {
        VStack(spacing: 18) {
            if true {
                ProgressView(value: job.fraction)
                    .progressViewStyle(.circular)
                    .scaleEffect(1.6)
                    .padding(.bottom, 8)
                Text(job.title).font(.title2.bold()).multilineTextAlignment(.center)
                Text(job.phase).foregroundStyle(Theme.textDim)
                Text("\(Int(job.fraction * 100))%")
                    .font(.system(.largeTitle, design: .rounded).weight(.bold))
                    .foregroundStyle(Theme.accent)
            }
        }
    }
}

struct FailedDetail: View {
    @EnvironmentObject private var library: Library
    let project: Project

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 48))
                .foregroundStyle(Theme.coral)
            Text(project.title).font(.title2.bold())
            Text(project.errorMessage ?? "Qualcosa è andato storto.")
                .foregroundStyle(Theme.textDim)
                .multilineTextAlignment(.center)
            HStack {
                Button("Riprova") {
                    if library.reprocess(project.id, settings: project.settings) { library.delete(project.id) }
                }
                    .buttonStyle(.borderedProminent)
                Button("Elimina", role: .destructive) { library.delete(project.id) }
                    .buttonStyle(.bordered)
            }
        }
        .padding(32)
    }
}
