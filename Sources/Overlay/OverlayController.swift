import AppKit
import Combine
import SwiftUI

/// State shared with the expanded drawer's SwiftUI content.
@MainActor
final class PanelState: ObservableObject {
    @Published var presented = false
    @Published var drawerID: UUID?
    @Published var edge: ScreenEdge = .right
}

/// Owns the overlay: one tab strip per screen plus a single expanded drawer panel.
/// It is event driven (no timers or polling), so it costs nothing while idle.
@MainActor
final class OverlayController: ObservableObject {
    let store: DrawerStore
    let panelState = PanelState()

    @Published private(set) var openDrawerID: UUID?
    @Published private(set) var hoveredTab: UUID?
    @Published private(set) var isIdle = false
    /// Set while an open/save panel is up so the drawer doesn't auto-close.
    var isModal = false

    private var strips: [CGDirectDisplayID: FloatingPanel] = [:]
    private var panel: FloatingPanel?
    private var openScreenID: CGDirectDisplayID?
    private var cancellables = Set<AnyCancellable>()
    private var clickMonitor: Any?
    private var keyMonitor: Any?
    private var pendingHoverOpen: DispatchWorkItem?
    private var pendingLeaveClose: DispatchWorkItem?
    private var pendingOrderOut: DispatchWorkItem?
    private var pendingIdle: DispatchWorkItem?
    private var pendingRelease: DispatchWorkItem?
    private var pointerInPanel = false
    private var pointerInStrip = false
    private var lastGeometry: GeometryKey?
    private var lastOpened: UUID?

    private struct GeometryKey: Equatable {
        var appearance: AppearanceSettings
        var visible: [UUID]
        var allScreens: Bool
        var enabled: Bool
        var fullScreen: Bool
        var screens: [CGRect]
    }

    init(store: DrawerStore) {
        self.store = store
    }

    func start() {
        apply(store.library)
        store.$library
            .sink { [weak self] lib in self?.apply(lib) }
            .store(in: &cancellables)
        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .sink { [weak self] _ in
                guard let self else { return }
                self.lastGeometry = nil
                self.apply(self.store.library)
            }
            .store(in: &cancellables)
    }

    // MARK: Strips

    private func screens(for lib: Library) -> [NSScreen] {
        lib.interaction.allScreens ? NSScreen.screens : [NSScreen.main ?? NSScreen.screens.first].compactMap { $0 }
    }

    private func apply(_ lib: Library) {
        let visible = lib.drawers.filter(\.isVisible)
        let screens = screens(for: lib)
        let key = GeometryKey(appearance: lib.appearance, visible: visible.map(\.id),
                              allScreens: lib.interaction.allScreens, enabled: lib.interaction.overlayEnabled,
                              fullScreen: lib.interaction.showOverFullScreen, screens: screens.map(\.frame))
        guard key != lastGeometry else { return }
        lastGeometry = key

        // Close the drawer if it was hidden or deleted.
        if let open = openDrawerID, !visible.contains(where: { $0.id == open }) { close(animated: false) }

        guard lib.interaction.overlayEnabled, !visible.isEmpty else {
            close(animated: false)
            strips.values.forEach { $0.orderOut(nil) }
            strips.removeAll()
            return
        }

        var keep: [CGDirectDisplayID: FloatingPanel] = [:]
        for screen in screens {
            let id = screen.displayID
            let layout = StripLayout(appearance: lib.appearance, count: visible.count, visibleFrame: screen.visibleFrame)
            let strip = strips[id] ?? makeStrip(for: id)
            strip.setFrame(layout.windowFrame, display: true)
            strip.setFullScreenVisible(lib.interaction.showOverFullScreen)
            strip.appearance = lib.appearance.mode.nsAppearance
            strip.orderFrontRegardless()
            keep[id] = strip
        }
        for (id, strip) in strips where keep[id] == nil { strip.orderOut(nil) }
        strips = keep

        if let open = openDrawerID { position(drawerID: open, in: lib) }
        wake()
    }

    private func makeStrip(for screenID: CGDirectDisplayID) -> FloatingPanel {
        let strip = FloatingPanel(acceptsKey: false)
        let root = TabStripView(screenID: screenID)
            .environmentObject(store)
            .environmentObject(self)
        strip.contentView = NSHostingView(rootView: root)
        return strip
    }

    // MARK: Opening and closing

    func toggle(_ drawerID: UUID, screenID: CGDirectDisplayID? = nil) {
        if openDrawerID == drawerID { close() } else { open(drawerID, screenID: screenID) }
    }

    func open(_ drawerID: UUID, screenID: CGDirectDisplayID? = nil) {
        let lib = store.library
        guard lib.interaction.overlayEnabled, lib.drawers.contains(where: { $0.id == drawerID && $0.isVisible }) else { return }
        pendingOrderOut?.cancel()
        pendingRelease?.cancel()
        pendingHoverOpen?.cancel()

        openScreenID = screenID ?? NSScreen.underMouse?.displayID ?? NSScreen.main?.displayID
        let switching = panelState.presented
        openDrawerID = drawerID
        lastOpened = drawerID
        position(drawerID: drawerID, in: lib)

        let p = panel ?? makePanel()
        p.appearance = lib.appearance.mode.nsAppearance
        p.setFullScreenVisible(lib.interaction.showOverFullScreen)
        p.orderFrontRegardless()
        p.makeKey()

        panelState.edge = lib.appearance.edge
        if switching {
            withAnimation(.easeOut(duration: 0.16)) { panelState.drawerID = drawerID }
        } else {
            panelState.drawerID = drawerID
            withAnimation(lib.appearance.openAnimation) { panelState.presented = true }
        }
        installMonitors()
        store.refreshAvailability(of: drawerID)
        wake()
    }

    func close(animated: Bool = true) {
        guard panelState.presented || openDrawerID != nil else { return }
        openDrawerID = nil
        removeMonitors()
        let a = store.library.appearance
        if animated, let anim = a.openAnimation {
            withAnimation(anim) { panelState.presented = false }
        } else {
            panelState.presented = false
        }
        let work = DispatchWorkItem { [weak self] in
            guard let self, !self.panelState.presented else { return }
            self.panel?.orderOut(nil)
            self.panelState.drawerID = nil
            self.scheduleRelease()
        }
        pendingOrderOut = work
        DispatchQueue.main.asyncAfter(deadline: .now() + (animated ? a.closeDuration + 0.05 : 0), execute: work)
        wake()
    }

    /// Toggle shortcut: closes the open drawer, or reopens the last one.
    func toggleLastDrawer() {
        if openDrawerID != nil { close(); return }
        let visible = store.visibleDrawers
        let target = visible.first { $0.id == lastOpened } ?? visible.first
        if let target { open(target.id) }
    }

    func openDrawer(atIndex index: Int) {
        let visible = store.visibleDrawers
        guard visible.indices.contains(index) else { return }
        toggle(visible[index].id)
    }

    private func position(drawerID: UUID, in lib: Library) {
        let visible = lib.drawers.filter(\.isVisible)
        guard let index = visible.firstIndex(where: { $0.id == drawerID }) else { return }
        let screen = NSScreen.screens.first { $0.displayID == openScreenID } ?? NSScreen.main
        guard let screen else { return }
        let layout = StripLayout(appearance: lib.appearance, count: visible.count, visibleFrame: screen.visibleFrame)
        let rect = layout.panelRect(for: index).insetBy(dx: -StripLayout.panelPad, dy: -StripLayout.panelPad)
        (panel ?? makePanel()).setFrame(rect, display: true)
    }

    private func makePanel() -> FloatingPanel {
        let p = FloatingPanel(acceptsKey: true)
        let root = ExpandedPanelRoot(state: panelState)
            .environmentObject(store)
            .environmentObject(self)
        p.contentView = NSHostingView(rootView: root)
        panel = p
        return p
    }

    /// After the drawer has been closed for a while, drop its window and
    /// cached thumbnails so idle memory stays small.
    private func scheduleRelease() {
        pendingRelease?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, !self.panelState.presented else { return }
            self.panel?.contentView = nil
            self.panel?.close()
            self.panel = nil
            ThumbnailCache.shared.purge()
        }
        pendingRelease = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 45, execute: work)
    }

    // MARK: Monitors

    private func installMonitors() {
        if clickMonitor == nil {
            clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
                DispatchQueue.main.async { self?.outsideClick() }
            }
        }
        if keyMonitor == nil {
            keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                if event.keyCode == 53, let self, self.openDrawerID != nil, !self.isModal { // Esc
                    self.close()
                    return nil
                }
                return event
            }
        }
    }

    private func removeMonitors() {
        if let m = clickMonitor { NSEvent.removeMonitor(m); clickMonitor = nil }
        if let m = keyMonitor { NSEvent.removeMonitor(m); keyMonitor = nil }
    }

    private func outsideClick() {
        guard !isModal, store.library.interaction.collapse != .manual else { return }
        close()
    }

    // MARK: Hover

    func tabHover(_ drawerID: UUID, screenID: CGDirectDisplayID, inside: Bool) {
        let interaction = store.library.interaction
        if inside {
            pointerInStrip = true
            hoveredTab = drawerID
            pendingLeaveClose?.cancel()
            wake()
            guard interaction.openMode == .hover, openDrawerID != drawerID else { return }
            pendingHoverOpen?.cancel()
            let delay = openDrawerID == nil ? interaction.hoverDelay : 0.05
            let work = DispatchWorkItem { [weak self] in
                guard let self, self.hoveredTab == drawerID else { return }
                self.open(drawerID, screenID: screenID)
            }
            pendingHoverOpen = work
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
        } else {
            if hoveredTab == drawerID { hoveredTab = nil }
            pointerInStrip = hoveredTab != nil
            pendingHoverOpen?.cancel()
            scheduleLeaveClose()
            wake()
        }
    }

    func panelHover(_ inside: Bool) {
        pointerInPanel = inside
        if inside { pendingLeaveClose?.cancel() } else { scheduleLeaveClose() }
    }

    private func scheduleLeaveClose() {
        let i = store.library.interaction
        guard openDrawerID != nil, i.collapse == .mouseLeaves || (i.openMode == .hover && i.collapse != .manual) else { return }
        pendingLeaveClose?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, !self.pointerInPanel, !self.pointerInStrip, !self.isModal else { return }
            // Don't close in the middle of a drag out of the drawer.
            if NSEvent.pressedMouseButtons != 0 { self.scheduleLeaveClose(); return }
            self.close()
        }
        pendingLeaveClose = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
    }

    // MARK: Auto-hide

    private func wake() {
        pendingIdle?.cancel()
        if isIdle { withAnimation(.easeOut(duration: 0.2)) { isIdle = false } }
        let i = store.library.interaction
        guard i.autoHide else { return }
        let work = DispatchWorkItem { [weak self] in
            guard let self, !self.pointerInStrip, self.openDrawerID == nil else { return }
            withAnimation(.easeInOut(duration: 0.35)) { self.isIdle = true }
        }
        pendingIdle = work
        DispatchQueue.main.asyncAfter(deadline: .now() + i.autoHideDelay, execute: work)
    }

    // MARK: Drag and drop

    private var springWork: DispatchWorkItem?

    func drop(_ providers: [NSItemProvider], into drawerID: UUID, collection: UUID? = nil) {
        DropReader.read(providers) { [weak self] urls in
            self?.store.add(urls, to: drawerID, collection: collection)
        }
    }

    /// Hovering a drag over a tab springs its drawer open, like Finder folders.
    func dragHover(_ drawerID: UUID, screenID: CGDirectDisplayID, inside: Bool) {
        springWork?.cancel()
        wake()
        guard inside, openDrawerID != drawerID else { return }
        let work = DispatchWorkItem { [weak self] in self?.open(drawerID, screenID: screenID) }
        springWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7, execute: work)
    }

    /// Runs an open panel or alert without the drawer collapsing underneath it.
    func runModal<T>(_ body: () -> T) -> T {
        isModal = true
        NSApp.activate(ignoringOtherApps: true)
        defer { isModal = false }
        return body()
    }
}

extension NSScreen {
    var displayID: CGDirectDisplayID {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
    }

    static var underMouse: NSScreen? {
        let point = NSEvent.mouseLocation
        return screens.first { NSMouseInRect(point, $0.frame, false) }
    }
}
