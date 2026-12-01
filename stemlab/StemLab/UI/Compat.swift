import SwiftUI
import UniformTypeIdentifiers
#if os(macOS)
import AppKit
#endif

// Alternative compatibili con macOS 12 Monterey alle API SwiftUI più recenti.

/// Contenitore di navigazione: NavigationStack dove c'è, NavigationView altrimenti.
struct NavStack<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        if #available(iOS 16, macOS 13, *) {
            NavigationStack { content() }
        } else {
            NavigationView { content() }
        }
    }
}

/// Scorrimento orizzontale senza barre.
struct HScroll<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) { content() }
    }
}

/// Messaggio a pagina intera (al posto di ContentUnavailableView).
struct EmptyStateView: View {
    let title: String
    let systemImage: String
    var message: String = ""

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: systemImage).font(.system(size: 44)).foregroundStyle(Theme.coral)
            Text(title).font(.title2.bold())
            if !message.isEmpty {
                Text(message).foregroundStyle(Theme.textDim).multilineTextAlignment(.center)
            }
        }
        .padding(32)
    }
}

/// Condivisione di un file: foglio di condivisione dove disponibile, altrimenti «Mostra nel Finder».
struct ShareButton: View {
    let urls: [URL]
    var title: String? = nil

    init(_ url: URL, title: String? = nil) { urls = [url]; self.title = title }
    init(all: [URL], title: String? = nil) { urls = all; self.title = title }

    var body: some View {
        if #available(iOS 16, macOS 13, *) {
            if urls.count == 1, let u = urls.first {
                ShareLink(item: u) { label }
            } else {
                ShareLink(items: urls) { label }
            }
        } else {
            #if os(macOS)
            Button { NSWorkspace.shared.activateFileViewerSelecting(urls) } label: {
                if let title { Label(title, systemImage: "folder") } else { Image(systemName: "folder") }
            }
            .help("Mostra nel Finder")
            #else
            EmptyView()
            #endif
        }
    }

    @ViewBuilder private var label: some View {
        if let title { Label(title, systemImage: "square.and.arrow.up") } else { Image(systemName: "square.and.arrow.up") }
    }
}

/// Richiesta di un nome in un piccolo foglio (i campi di testo negli avvisi esistono solo da macOS 13).
struct NamePromptSheet: View {
    let title: String
    let placeholder: String
    @Binding var text: String
    let onSave: (String) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(title).font(.headline)
            TextField(placeholder, text: $text)
                .textFieldStyle(.roundedBorder)
                .onSubmit(save)
            HStack {
                Spacer()
                Button("Annulla", role: .cancel) { dismiss() }
                Button("Salva", action: save)
                    .buttonStyle(.borderedProminent)
                    .disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(20)
        .frame(minWidth: 320)
    }

    private func save() {
        let t = text.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty else { return }
        onSave(t)
        dismiss()
    }
}

extension View {
    func namePrompt(_ title: String, isPresented: Binding<Bool>, text: Binding<String>,
                    placeholder: String = "Nome", onSave: @escaping (String) -> Void) -> some View {
        sheet(isPresented: isPresented) {
            NamePromptSheet(title: title, placeholder: placeholder, text: text, onSave: onSave)
                .preferredColorScheme(.dark)
        }
    }

    /// Trascinamento di file nella finestra.
    func fileDrop(isTargeted: Binding<Bool>? = nil, perform: @escaping ([URL]) -> Void) -> some View {
        onDrop(of: [UTType.fileURL], isTargeted: isTargeted) { providers in
            var urls: [URL] = []
            let group = DispatchGroup()
            let lock = NSLock()
            for p in providers {
                group.enter()
                _ = p.loadObject(ofClass: URL.self) { url, _ in
                    if let url, url.isFileURL { lock.lock(); urls.append(url); lock.unlock() }
                    group.leave()
                }
            }
            group.notify(queue: .main) { if !urls.isEmpty { perform(urls) } }
            return !providers.isEmpty
        }
    }

    @ViewBuilder func groupedForm() -> some View {
        if #available(iOS 16, macOS 13, *) { formStyle(.grouped) } else { self }
    }

    @ViewBuilder func hideListBackground() -> some View {
        if #available(iOS 16, macOS 13, *) { scrollContentBackground(.hidden) } else { self }
    }
}

extension Animation {
    static var smooth25: Animation { .easeInOut(duration: 0.25) }
}
