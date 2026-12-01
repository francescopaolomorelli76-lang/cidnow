import SwiftUI

struct RootView: View {
    @EnvironmentObject private var router: Router

    var body: some View {
        TabView(selection: $router.tab) {
            ContentView()
                .tabItem { Label("Separatore", systemImage: "arrow.triangle.branch") }
                .tag(Router.Tab.separator)
            MixingView()
                .tabItem { Label("Mixaggio", systemImage: "slider.vertical.3") }
                .tag(Router.Tab.mixing)
            MasteringView()
                .tabItem { Label("Mastering", systemImage: "dial.medium") }
                .tag(Router.Tab.mastering)
            ToolsView()
                .tabItem { Label("Strumenti", systemImage: "wrench.and.screwdriver") }
                .tag(Router.Tab.tools)
        }
    }
}
