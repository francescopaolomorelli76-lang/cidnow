import SwiftUI

@main
struct StemLabApp: App {
    @State private var library = Library()
    @State private var router = Router()
    @State private var mixSession = MixSession()
    @State private var mastering = MasteringSession()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(library)
                .environment(router)
                .environment(mixSession)
                .environment(mastering)
                .preferredColorScheme(.dark)
                .tint(Theme.cyan)
                .onOpenURL { url in
                    // "Apri con StemLab" da File, Mail, AirDrop…
                    if url.pathExtension.lowercased() == "mid" || url.pathExtension.lowercased() == "midi" {
                        router.tab = .tools
                    } else {
                        router.tab = .separator
                        library.importFiles([url])
                    }
                }
                #if os(macOS)
                .frame(minWidth: 900, minHeight: 620)
                #endif
        }
        #if os(macOS)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Separa un brano…") {
                    router.tab = .separator
                    library.showImporter = true
                }
                .keyboardShortcut("o")
            }
        }
        #endif

        #if os(macOS)
        Settings {
            SettingsView()
                .environment(library)
                .preferredColorScheme(.dark)
                .frame(width: 520, height: 560)
        }
        #endif
    }
}
