import Foundation
import Combine

/// Navigazione tra le sezioni e passaggio di file tra di esse (stem → mix → master).
@MainActor
final class Router: ObservableObject {
    enum Tab: Hashable { case separator, mixing, mastering, tools }
    @Published var tab: Tab = .separator
    /// File da aprire nel mastering.
    @Published var masterInput: URL?
    /// Versione master consigliata per il file in arrivo (dal mixaggio).
    @Published var masterVersion: MasterSettings.Version?
    /// File da aggiungere a una nuova sessione di mixaggio.
    @Published var mixInput: [URL]?

    func sendToMastering(_ url: URL, version: MasterSettings.Version? = nil) {
        masterVersion = version
        masterInput = url
        tab = .mastering
    }

    func sendToMixing(_ urls: [URL]) {
        mixInput = urls
        tab = .mixing
    }
}
