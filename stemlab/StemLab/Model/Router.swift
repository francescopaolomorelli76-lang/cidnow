import Foundation
import Observation

/// Navigazione tra le sezioni e passaggio di file tra di esse (stem → mix → master).
@MainActor
@Observable
final class Router {
    enum Tab: Hashable { case separator, mixing, mastering, tools }
    var tab: Tab = .separator
    /// File da aprire nel mastering.
    var masterInput: URL?
    /// Versione master consigliata per il file in arrivo (dal mixaggio).
    var masterVersion: MasterSettings.Version?
    /// File da aggiungere a una nuova sessione di mixaggio.
    var mixInput: [URL]?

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
