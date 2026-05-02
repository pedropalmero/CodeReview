import SwiftUI

struct ContentView: View {
    @Environment(AppState.self) private var appState
    @Environment(ReviewStore.self) private var store

    var body: some View {
        NavigationSplitView {
            SidebarView()
        } detail: {
            MainView()
        }
        .navigationSplitViewStyle(.balanced)
    }
}
