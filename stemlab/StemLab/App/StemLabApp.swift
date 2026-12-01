import SwiftUI

@main
struct StemLabApp: App {
    @StateObject private var library = Library()
    @StateObject private var router = Router()
    @StateObject private var mixSession = MixSession()
    @StateObject private var mastering = MasteringSession()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(library)
                .environmentObject(router)
                .environmentObject(mixSession)
                .environmentObject(mastering)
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
                .environmentObject(library)
                .preferredColorScheme(.dark)
                .frame(width: 520, height: 560)
        }
        #endif
    }
}
