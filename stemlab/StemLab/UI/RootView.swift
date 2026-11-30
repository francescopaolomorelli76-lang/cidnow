import SwiftUI

struct RootView: View {
    @Environment(Router.self) private var router

    var body: some View {
        @Bindable var router = router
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
