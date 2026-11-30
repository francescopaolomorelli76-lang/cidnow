import SwiftUI

@main
struct StemLabApp: App {
    @State private var library = Library()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(library)
                .preferredColorScheme(.dark)
                .tint(Theme.cyan)
                .onOpenURL { url in
                    // "Apri con StemLab" da File, Mail, AirDrop…
                    library.importFiles([url])
                }
                #if os(macOS)
                .frame(minWidth: 900, minHeight: 620)
                #endif
        }
        #if os(macOS)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Importa brano…") { library.showImporter = true }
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
