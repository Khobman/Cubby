import SwiftUI
import AppKit

// MARK: - Basic value types

/// A color stored as sRGB components so it survives JSON round-trips.
struct RGBA: Codable, Hashable {
    var r: Double
    var g: Double
    var b: Double
    var a: Double = 1

    var color: Color { Color(.sRGB, red: r, green: g, blue: b, opacity: a) }
    var nsColor: NSColor { NSColor(srgbRed: r, green: g, blue: b, alpha: a) }

    static let blue = RGBA(r: 0.04, g: 0.52, b: 1.0)
    static let indigo = RGBA(r: 0.37, g: 0.36, b: 0.90)
    static let purple = RGBA(r: 0.69, g: 0.32, b: 0.87)
    static let pink = RGBA(r: 1.0, g: 0.22, b: 0.37)
    static let red = RGBA(r: 1.0, g: 0.27, b: 0.23)
    static let orange = RGBA(r: 1.0, g: 0.62, b: 0.04)
    static let yellow = RGBA(r: 1.0, g: 0.80, b: 0.0)
    static let green = RGBA(r: 0.19, g: 0.82, b: 0.35)
    static let teal = RGBA(r: 0.25, g: 0.78, b: 0.88)
    static let graphite = RGBA(r: 0.56, g: 0.56, b: 0.58)

    static let palette: [RGBA] = [.blue, .indigo, .purple, .pink, .red, .orange, .yellow, .green, .teal, .graphite]
}

extension RGBA {
    init(_ color: Color) {
        let ns = NSColor(color).usingColorSpace(.sRGB) ?? .gray
        self.init(r: Double(ns.redComponent), g: Double(ns.greenComponent), b: Double(ns.blueComponent), a: Double(ns.alphaComponent))
    }
}

enum ScreenEdge: String, Codable, CaseIterable, Identifiable {
    case left, right, top, bottom
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var isVertical: Bool { self == .left || self == .right }
}

enum TabLabel: String, Codable, CaseIterable, Identifiable {
    case icon, iconAndCount, name
    var id: String { rawValue }
    var title: String {
        switch self {
        case .icon: return "Icon"
        case .iconAndCount: return "Icon + count"
        case .name: return "Name"
        }
    }
}

enum TabStyle: String, Codable, CaseIterable, Identifiable {
    case glass, tinted, solid, outline
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

enum ItemLayout: String, Codable, CaseIterable { case grid, list }

enum ItemSort: String, Codable, CaseIterable, Identifiable {
    case manual, name, dateAdded, kind
    var id: String { rawValue }
    var title: String {
        switch self {
        case .manual: return "Manual"
        case .name: return "Name"
        case .dateAdded: return "Date Added"
        case .kind: return "Kind"
        }
    }
}

enum AppearanceMode: String, Codable, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
    var nsAppearance: NSAppearance? {
        switch self {
        case .system: return nil
        case .light: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        }
    }
}

enum BorderStyle: String, Codable, CaseIterable, Identifiable {
    case none, hairline, tinted
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

enum FontStyle: String, Codable, CaseIterable, Identifiable {
    case standard, rounded, serif, mono
    var id: String { rawValue }
    var title: String { self == .mono ? "Monospaced" : rawValue.capitalized }
    var design: Font.Design {
        switch self {
        case .standard: return .default
        case .rounded: return .rounded
        case .serif: return .serif
        case .mono: return .monospaced
        }
    }
}

enum AnimationPreset: String, Codable, CaseIterable, Identifiable {
    case snappy, smooth, gentle, none
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

enum HoverEffect: String, Codable, CaseIterable, Identifiable {
    case nudge, glow, none
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

enum OpenMode: String, Codable, CaseIterable, Identifiable {
    case click, hover
    var id: String { rawValue }
    var title: String { self == .click ? "Click" : "Hover" }
}

enum CollapseMode: String, Codable, CaseIterable, Identifiable {
    case clickOutside, mouseLeaves, manual
    var id: String { rawValue }
    var title: String {
        switch self {
        case .clickOutside: return "When I click elsewhere"
        case .mouseLeaves: return "When the pointer leaves"
        case .manual: return "Only with Esc or the tab"
        }
    }
}

// MARK: - Items and drawers

enum ItemKind: String, Codable { case file, folder, link }

struct DrawerItem: Codable, Identifiable, Hashable {
    var id = UUID()
    var kind: ItemKind
    var originalName: String
    var customName: String?
    /// Bookmark to the original file. Never a copy.
    var bookmark: Data?
    /// Last path the bookmark resolved to, used for display and duplicate checks.
    var path: String?
    var link: URL?
    var collectionID: UUID?
    var addedAt = Date()
    var contentType: String?
    var byteSize: Int64?

    var name: String {
        if let customName, !customName.trimmingCharacters(in: .whitespaces).isEmpty { return customName }
        return originalName
    }
}

struct DrawerCollection: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
}

struct Drawer: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var symbol: String
    var tint: RGBA
    var isVisible = true
    var showsCount = true
    var layout: ItemLayout = .grid
    var sort: ItemSort = .manual
    var items: [DrawerItem] = []
    var collections: [DrawerCollection] = []
}

// MARK: - Settings

struct AppearanceSettings: Codable, Hashable {
    var edge: ScreenEdge = .right
    /// 0 = start of the edge (top / left), 1 = end.
    var alignment: Double = 0.5
    var edgeInset: Double = 0
    /// Size across the edge (width for left/right edges).
    var tabThickness: Double = 34
    /// Size along the edge (height for left/right edges).
    var tabLength: Double = 88
    var tabSpacing: Double = 8
    var cornerRadius: Double = 10
    var panelWidth: Double = 404
    var panelHeight: Double = 540
    var tabStyle: TabStyle = .glass
    var label: TabLabel = .iconAndCount
    var opacity: Double = 0.86
    var blur = true
    var background: RGBA? = nil
    var mode: AppearanceMode = .system
    var border: BorderStyle = .hairline
    var shadow: Double = 0.55
    var font: FontStyle = .standard
    var animation: AnimationPreset = .smooth
    var speed: Double = 1.0
    var hover: HoverEffect = .nudge

    var tabWidthLabel: String { edge.isVertical ? "Tab width" : "Tab height" }
    var tabLengthLabel: String { edge.isVertical ? "Tab height" : "Tab width" }

    var openAnimation: Animation? {
        let base: Animation?
        switch animation {
        case .snappy: base = .spring(response: 0.26, dampingFraction: 0.86)
        case .smooth: base = .spring(response: 0.36, dampingFraction: 0.88)
        case .gentle: base = .spring(response: 0.52, dampingFraction: 0.86)
        case .none: base = nil
        }
        return base?.speed(max(0.25, speed))
    }

    /// How long to keep the panel on screen while it animates closed.
    var closeDuration: Double {
        switch animation {
        case .snappy: return 0.3 / speed
        case .smooth: return 0.42 / speed
        case .gentle: return 0.6 / speed
        case .none: return 0
        }
    }
}

struct KeyCombo: Codable, Hashable {
    var keyCode: UInt32
    /// Carbon modifier mask (cmdKey, optionKey, controlKey, shiftKey).
    var modifiers: UInt32
    var display: String
}

struct InteractionSettings: Codable, Hashable {
    var openMode: OpenMode = .click
    var hoverDelay: Double = 0.2
    var collapse: CollapseMode = .clickOutside
    var showOverFullScreen = true
    var allScreens = true
    var autoHide = false
    var autoHideDelay: Double = 4
    var overlayEnabled = true
    var toggleShortcut: KeyCombo? = KeyCombo(keyCode: 49, modifiers: 4096 | 2048, display: "⌃⌥Space")
    var dashboardShortcut: KeyCombo? = KeyCombo(keyCode: 43, modifiers: 4096 | 2048, display: "⌃⌥,")
    var numberShortcuts = true
}

struct Library: Codable, Hashable {
    var version = 1
    var drawers: [Drawer] = []
    var appearance = AppearanceSettings()
    var interaction = InteractionSettings()

    static var starter: Library {
        Library(drawers: [
            Drawer(name: "Downloads", symbol: "arrow.down.to.line", tint: .blue),
            Drawer(name: "Work", symbol: "briefcase", tint: .indigo),
            Drawer(name: "School", symbol: "graduationcap", tint: .orange),
            Drawer(name: "Images", symbol: "photo", tint: .pink),
            Drawer(name: "Temporary", symbol: "clock", tint: .graphite),
        ])
    }
}

// MARK: - Tolerant decoding
// New settings can be added later without wiping a user's saved library:
// any missing key falls back to its default value.

extension KeyedDecodingContainer {
    func value<T: Decodable>(_ key: Key, or fallback: T) -> T {
        ((try? decodeIfPresent(T.self, forKey: key)) ?? nil) ?? fallback
    }
}

extension AppearanceSettings {
    init(from decoder: Decoder) throws {
        self.init()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        edge = c.value(.edge, or: edge)
        alignment = c.value(.alignment, or: alignment)
        edgeInset = c.value(.edgeInset, or: edgeInset)
        tabThickness = c.value(.tabThickness, or: tabThickness)
        tabLength = c.value(.tabLength, or: tabLength)
        tabSpacing = c.value(.tabSpacing, or: tabSpacing)
        cornerRadius = c.value(.cornerRadius, or: cornerRadius)
        panelWidth = c.value(.panelWidth, or: panelWidth)
        panelHeight = c.value(.panelHeight, or: panelHeight)
        tabStyle = c.value(.tabStyle, or: tabStyle)
        label = c.value(.label, or: label)
        opacity = c.value(.opacity, or: opacity)
        blur = c.value(.blur, or: blur)
        background = c.value(.background, or: background)
        mode = c.value(.mode, or: mode)
        border = c.value(.border, or: border)
        shadow = c.value(.shadow, or: shadow)
        font = c.value(.font, or: font)
        animation = c.value(.animation, or: animation)
        speed = c.value(.speed, or: speed)
        hover = c.value(.hover, or: hover)
    }
}

extension InteractionSettings {
    init(from decoder: Decoder) throws {
        self.init()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        openMode = c.value(.openMode, or: openMode)
        hoverDelay = c.value(.hoverDelay, or: hoverDelay)
        collapse = c.value(.collapse, or: collapse)
        showOverFullScreen = c.value(.showOverFullScreen, or: showOverFullScreen)
        allScreens = c.value(.allScreens, or: allScreens)
        autoHide = c.value(.autoHide, or: autoHide)
        autoHideDelay = c.value(.autoHideDelay, or: autoHideDelay)
        overlayEnabled = c.value(.overlayEnabled, or: overlayEnabled)
        toggleShortcut = c.value(.toggleShortcut, or: toggleShortcut)
        dashboardShortcut = c.value(.dashboardShortcut, or: dashboardShortcut)
        numberShortcuts = c.value(.numberShortcuts, or: numberShortcuts)
    }
}

extension Drawer {
    init(from decoder: Decoder) throws {
        self.init(name: "Drawer", symbol: "tray", tint: .blue)
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = c.value(.id, or: id)
        name = c.value(.name, or: name)
        symbol = c.value(.symbol, or: symbol)
        tint = c.value(.tint, or: tint)
        isVisible = c.value(.isVisible, or: isVisible)
        showsCount = c.value(.showsCount, or: showsCount)
        layout = c.value(.layout, or: layout)
        sort = c.value(.sort, or: sort)
        items = c.value(.items, or: items)
        collections = c.value(.collections, or: collections)
    }
}

extension Library {
    init(from decoder: Decoder) throws {
        self.init()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = c.value(.version, or: version)
        drawers = try c.decode([Drawer].self, forKey: .drawers)
        appearance = c.value(.appearance, or: appearance)
        interaction = c.value(.interaction, or: interaction)
    }
}
