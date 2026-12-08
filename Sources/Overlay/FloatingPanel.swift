import AppKit

/// Borderless, non-activating panel that floats above other apps
/// without stealing focus. Transparent areas let clicks pass through.
final class FloatingPanel: NSPanel {
    var acceptsKey = false

    convenience init(acceptsKey: Bool) {
        self.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        self.acceptsKey = acceptsKey
        isFloatingPanel = true
        level = .statusBar
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        hidesOnDeactivate = false
        isMovable = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        becomesKeyOnlyIfNeeded = !acceptsKey
    }

    override var canBecomeKey: Bool { acceptsKey }
    override var canBecomeMain: Bool { false }

    func setFullScreenVisible(_ visible: Bool) {
        var behavior: NSWindow.CollectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        if visible { behavior.insert(.fullScreenAuxiliary) }
        collectionBehavior = behavior
    }
}
