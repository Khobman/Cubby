import AppKit
import Combine
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    static private(set) weak var shared: AppDelegate?

    let store = DrawerStore.shared
    private(set) lazy var overlay = OverlayController(store: store)
    let dashboardModel = DashboardModel()
    private var dashboardWindow: NSWindow?
    private var cancellables = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppDelegate.shared = self
        NSApp.setActivationPolicy(.accessory)

        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--render-previews") {
            let output = i + 1 < args.count ? args[i + 1] : FileManager.default.currentDirectoryPath
            Task {
                await PreviewRenderer.run(output: URL(fileURLWithPath: output, isDirectory: true))
                exit(0)
            }
            return
        }

        overlay.start()
        HotKeyCenter.shared.onTrigger = { [weak self] action in self?.handle(action) }
        store.$library
            .map(\.interaction)
            .removeDuplicates()
            .sink { [weak self] in self?.registerHotKeys($0) }
            .store(in: &cancellables)
        store.refreshAvailability()

        if store.isFirstLaunch && !args.contains("--no-dashboard") {
            showDashboard()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        store.saveNow(synchronously: true)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showDashboard()
        return false
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        store.refreshAvailability()
    }

    // MARK: Shortcuts

    private func handle(_ action: HotKeyCenter.Action) {
        switch action {
        case .toggleOverlay: overlay.toggleLastDrawer()
        case .dashboard: showDashboard()
        case .drawer(let index): overlay.openDrawer(atIndex: index)
        }
    }

    private func registerHotKeys(_ i: InteractionSettings) {
        var bindings: [(KeyCombo, HotKeyCenter.Action)] = []
        if let combo = i.toggleShortcut { bindings.append((combo, .toggleOverlay)) }
        if let combo = i.dashboardShortcut { bindings.append((combo, .dashboard)) }
        if i.numberShortcuts {
            for (n, code) in HotKeyCenter.numberKeyCodes.enumerated() {
                bindings.append((KeyCombo(keyCode: code, modifiers: HotKeyCenter.controlOption, display: "⌃⌥\(n + 1)"), .drawer(n)))
            }
        }
        HotKeyCenter.shared.register(bindings)
    }

    // MARK: Dashboard

    func showDashboard(section: DashboardSection? = nil) {
        if let section { dashboardModel.selection = section }
        if dashboardWindow == nil {
            let root = DashboardView(model: dashboardModel)
                .environmentObject(store)
                .environmentObject(overlay)
            let host = NSHostingController(rootView: root)
            host.sizingOptions = []
            let window = NSWindow(contentViewController: host)
            window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.title = "Cubby"
            window.setContentSize(NSSize(width: 1100, height: 740))
            window.minSize = NSSize(width: 900, height: 600)
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.center()
            window.setFrameAutosaveName("CubbyDashboard")
            dashboardWindow = window
        }
        NSApp.setActivationPolicy(.regular)
        dashboardWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func windowWillClose(_ notification: Notification) {
        guard (notification.object as? NSWindow) === dashboardWindow else { return }
        NSApp.setActivationPolicy(.accessory)
        // Free the dashboard entirely while it's closed; it's rebuilt on demand.
        DispatchQueue.main.async { [weak self] in
            self?.dashboardWindow?.contentViewController = nil
            self?.dashboardWindow = nil
        }
    }
}
