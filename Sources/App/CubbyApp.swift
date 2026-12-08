import SwiftUI

@main
struct CubbyApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra {
            MenuBarContent()
                .environmentObject(DrawerStore.shared)
        } label: {
            Image(systemName: "tray.2")
        }
    }
}

struct MenuBarContent: View {
    @EnvironmentObject private var store: DrawerStore

    var body: some View {
        Button("Open Dashboard…") { AppDelegate.shared?.showDashboard() }
            .keyboardShortcut(",")
        Divider()
        ForEach(Array(store.visibleDrawers.enumerated()), id: \.element.id) { index, drawer in
            Button("\(drawer.name)  (\(drawer.items.count))") { AppDelegate.shared?.overlay.toggle(drawer.id) }
        }
        Divider()
        Toggle("Show Drawers on Desktop", isOn: store.binding(\.interaction.overlayEnabled))
        Divider()
        Button("Quit Cubby") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }
}
