import SwiftUI

struct MixingView: View {
    @Environment(MixSession.self) private var session
    @Environment(Router.self) private var router
    @State private var importing = false
    @State private var instruction = ""
    @State private var expanded: UUID?
    @AppStorage("mixFormat") private var format: ExportFormat = .wav24

    var body: some View {
        @Bindable var session = session
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(spacing: 16) {
                        if session.tracks.isEmpty {
                            empty
                        } else {
                            header
                            instructionsCard
                            if let engine = session.engine { MixTransport(engine: engine) }
                            VStack(spacing: 8) {
                                ForEach($session.tracks) { $track in
                                    MixTrackRow(track: $track, expanded: expanded == track.id,
                                                toggleExpanded: { withAnimation(.snappy) { expanded = expanded == track.id ? nil : track.id } },
                                                remove: { session.remove(track.id) })
                                }
                            }
                            masterCard
                        }
                        if let busy = session.busy {
                            ProgressView(busy).padding()
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: 860)
                    .frame(maxWidth: .infinity)
                }
            }
            .navigationTitle("Mixaggio")
            .toolbar {
                if !session.tracks.isEmpty {
                    ToolbarItem(placement: .primaryAction) {
                        Menu {
                            Button { importing = true } label: { Label("Aggiungi tracce", systemImage: "plus") }
                            Button(role: .destructive) { session.reset() } label: { Label("Nuova sessione", systemImage: "trash") }
                        } label: { Image(systemName: "ellipsis.circle") }
                    }
                }
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: ContentView.importTypes, allowsMultipleSelection: true) { result in
            if case .success(let urls) = result { session.add(urls, autoMix: session.tracks.isEmpty) }
        }
        .dropDestination(for: URL.self) { urls, _ in
            let files = urls.filter(\.isFileURL)
            guard !files.isEmpty else { return false }
            session.add(files, autoMix: session.tracks.isEmpty)
            return true
        }
        .onAppear(perform: consumeRoute)
        .onChange(of: router.mixInput) { _, _ in consumeRoute() }
        .alert("Errore", isPresented: Binding(get: { session.error != nil }, set: { if !$0 { session.error = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(session.error ?? "") }
    }

    private func consumeRoute() {
        guard let urls = router.mixInput else { return }
        router.mixInput = nil
        session.reset()
        session.add(urls, autoMix: true)
    }

    private var empty: some View {
        VStack(spacing: 20) {
            Image(systemName: "slider.vertical.3")
                .font(.system(size: 60, weight: .light))
                .foregroundStyle(Theme.accent)
            Text("Mix automatico.\nRifinito da te.").font(.largeTitle.bold()).multilineTextAlignment(.center)
            Text("Carica le tracce separate del tuo brano: livelli, filtri, presenza e stereo vengono impostati in automatico. Poi lo rifinisci con i cursori o scrivendo cosa vuoi, per esempio «voce più alta, meno basso».")
                .multilineTextAlignment(.center)
                .foregroundStyle(Theme.textDim)
            Button { importing = true } label: { Label("Scegli i file", systemImage: "plus.circle.fill") }
                .buttonStyle(GradientButtonStyle())
                .frame(maxWidth: 360)
            Text("Multitraccia o stem, qualsiasi formato. Puoi anche aprire qui gli stem di un brano separato.")
                .font(.caption)
                .foregroundStyle(Theme.textDim)
                .multilineTextAlignment(.center)
        }
        .padding(.vertical, 40)
    }

    private var header: some View {
        @Bindable var session = session
        return VStack(alignment: .leading, spacing: 10) {
            Text("NOME").font(.caption.weight(.semibold)).tracking(2).foregroundStyle(Theme.textDim)
            TextField("Nome del mix", text: $session.name)
                .font(.title2.bold())
                .textFieldStyle(.plain)
            HStack {
                Button { session.autoMix() } label: { Label("Mix automatico", systemImage: "wand.and.stars") }
                    .buttonStyle(.borderedProminent)
                Text("\(session.tracks.count) tracce").font(.caption).foregroundStyle(Theme.textDim)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private var instructionsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("DIMMI COSA CAMBIARE").font(.caption.weight(.semibold)).tracking(2).foregroundStyle(Theme.textDim)
            HStack {
                TextField("es. voce più alta, chitarre più larghe, meno basso", text: $instruction)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(apply)
                Button("Applica", action: apply).buttonStyle(.bordered).disabled(instruction.isEmpty)
            }
            ScrollView(.horizontal) {
                HStack {
                    ForEach(["voce più alta", "meno basso", "batteria più forte", "più brillante", "più caldo",
                             "chitarre più larghe", "voce più pulita", "togli i cori"], id: \.self) { s in
                        Chip(title: s) { session.applyInstruction(s) }
                    }
                }
            }
            .scrollIndicators(.hidden)
            if let msg = session.lastMessage {
                Text(msg).font(.caption).foregroundStyle(Theme.mint)
            }
        }
        .card()
    }

    private func apply() {
        guard !instruction.isEmpty else { return }
        session.applyInstruction(instruction)
        instruction = ""
    }

    private var masterCard: some View {
        @Bindable var session = session
        return VStack(alignment: .leading, spacing: 12) {
            SliderRow(title: "Bus master", value: $session.masterDB, range: -24...12, step: 0.5, format: "%+.1f dB")
            Picker("Formato", selection: $format) {
                ForEach(ExportFormat.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            HStack {
                Button { session.export(format: format) } label: { Label("Esporta il mix", systemImage: "square.and.arrow.down") }
                    .buttonStyle(.bordered)
                Button {
                    session.export(format: .wav24) { url in router.sendToMastering(url) }
                } label: { Label("Invia al mastering", systemImage: "dial.medium") }
                    .buttonStyle(.borderedProminent)
            }
            .disabled(session.busy != nil)
            if let url = session.exportedURL {
                HStack {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.mint)
                    Text(url.lastPathComponent).font(.caption).lineLimit(1)
                    Spacer()
                    ShareLink(item: url) { Image(systemName: "square.and.arrow.up") }
                }
            }
        }
        .card()
    }
}

struct MixTransport: View {
    @Bindable var engine: MultitrackEngine

    var body: some View {
        HStack(spacing: 14) {
            Button { engine.togglePlay() } label: {
                Image(systemName: engine.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(Theme.warm)
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.space, modifiers: [])
            VStack(spacing: 2) {
                Slider(value: Binding(get: { engine.position }, set: { engine.seek(to: $0) }), in: 0...max(0.1, engine.duration))
                HStack {
                    Text(engine.position.timeString)
                    Spacer()
                    Text(engine.duration.timeString)
                }
                .font(.caption.monospacedDigit())
                .foregroundStyle(Theme.textDim)
            }
        }
        .card(padding: 12)
    }
}

struct MixTrackRow: View {
    @Binding var track: MixTrack
    let expanded: Bool
    let toggleExpanded: () -> Void
    let remove: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Button(action: toggleExpanded) {
                    HStack(spacing: 10) {
                        Image(systemName: track.role.symbol)
                            .foregroundStyle(Theme.cyan)
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(Theme.cyan.opacity(0.12)))
                        VStack(alignment: .leading, spacing: 1) {
                            Text(track.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                            Text(track.role.title + String(format: " · %+.1f dB", track.gainDB)
                                 + (track.pan == 0 ? "" : (track.pan < 0 ? " · S" : " · D") + "\(Int(abs(track.pan) * 100))"))
                                .font(.caption2)
                                .foregroundStyle(Theme.textDim)
                        }
                    }
                }
                .buttonStyle(.plain)
                Spacer(minLength: 4)
                ToggleSquare(label: "S", on: track.solo, color: Theme.gold) { track.solo.toggle() }
                ToggleSquare(label: "M", on: track.muted, color: Theme.coral) { track.muted.toggle() }
            }
            Slider(value: $track.gainDB, in: -40...24, step: 0.5)
            if expanded {
                VStack(spacing: 8) {
                    Picker("Ruolo", selection: $track.role) {
                        ForEach(MixTrack.Role.allCases) { Label($0.title, systemImage: $0.symbol).tag($0) }
                    }
                    SliderRow(title: "Pan", value: $track.pan, range: -1...1, step: 0.05, format: "%+.0f", scale: 100)
                    SliderRow(title: "Passa-alto", value: $track.highPassHz, range: 0...300, step: 5, format: "%.0f Hz")
                    SliderRow(title: "Bassi", value: $track.lowDB, range: -12...12, step: 0.5, format: "%+.1f dB")
                    SliderRow(title: "Presenza", value: $track.presenceDB, range: -12...12, step: 0.5, format: "%+.1f dB")
                    HStack {
                        if let l = track.loudness {
                            Text(String(format: "Originale %.1f LUFS", l)).font(.caption).foregroundStyle(Theme.textDim)
                        }
                        Spacer()
                        Button("Rimuovi traccia", role: .destructive, action: remove).font(.caption)
                    }
                }
                .transition(.opacity)
            }
        }
        .padding(12)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.stroke))
        .opacity(track.muted ? 0.6 : 1)
    }
}
