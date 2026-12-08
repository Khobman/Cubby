import SwiftUI

extension DrawerStore {
    /// Two-way binding into the library, for dashboard controls.
    func binding<T>(_ keyPath: WritableKeyPath<Library, T>) -> Binding<T> {
        Binding(get: { self.library[keyPath: keyPath] }, set: { self.library[keyPath: keyPath] = $0 })
    }

    func drawerBinding<T>(_ id: UUID, _ keyPath: WritableKeyPath<Drawer, T>, fallback: T) -> Binding<T> {
        Binding(
            get: { self.drawer(id)?[keyPath: keyPath] ?? fallback },
            set: { v in self.update(id) { $0[keyPath: keyPath] = v } }
        )
    }
}

/// A rounded card like the mockups: very light fill and a hairline edge.
struct Card<Content: View>: View {
    var padding: CGFloat = 0
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .background(Color.primary.opacity(0.028), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.primary.opacity(0.1), lineWidth: 0.5))
    }
}

struct PageHeader<Trailing: View>: View {
    let title: String
    let subtitle: String
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 24, weight: .bold)).tracking(-0.4)
                Text(subtitle).foregroundStyle(.secondary)
            }
            Spacer()
            trailing
        }
    }
}

extension PageHeader where Trailing == EmptyView {
    init(title: String, subtitle: String) {
        self.init(title: title, subtitle: subtitle) { EmptyView() }
    }
}

/// Grouped settings section, styled after System Settings.
struct SettingsGroup<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.uppercased())
                .font(.system(size: 11, weight: .semibold))
                .tracking(0.4)
                .foregroundStyle(.secondary)
                .padding(.leading, 4)
            VStack(spacing: 0) { content }
                .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5))
        }
    }
}

struct SettingsRow<Control: View>: View {
    let label: String
    var detail: String? = nil
    var last = false
    @ViewBuilder var control: Control

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(label).lineLimit(1).fixedSize()
                    if let detail {
                        Text(detail).font(.system(size: 11.5)).foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 12)
                control
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .frame(minHeight: 38)
            if !last {
                Rectangle().fill(Color.primary.opacity(0.07)).frame(height: 0.5).padding(.leading, 12)
            }
        }
    }
}

struct SliderRow: View {
    let label: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    var step: Double = 1
    var last = false
    let format: (Double) -> String

    var body: some View {
        SettingsRow(label: label, last: last) {
            // Snap in the setter instead of using `step:`, which draws tick marks.
            Slider(value: Binding(get: { value }, set: { value = (($0 / step).rounded() * step).clamped(to: range) }), in: range)
                .controlSize(.small)
                .frame(width: 130)
            Text(format(value))
                .font(.system(size: 12).monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 52, alignment: .trailing)
        }
    }
}

struct ToggleRow: View {
    let label: String
    var detail: String? = nil
    @Binding var isOn: Bool
    var last = false

    var body: some View {
        SettingsRow(label: label, detail: detail, last: last) {
            Toggle("", isOn: $isOn).toggleStyle(.switch).controlSize(.small).labelsHidden()
        }
    }
}

struct DrawerIconTile: View {
    let drawer: Drawer
    var size: CGFloat = 26

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
            .fill(drawer.tint.color)
            .frame(width: size, height: size)
            .overlay(Image(systemName: drawer.symbol).font(.system(size: size * 0.5, weight: .semibold)).foregroundStyle(.white))
    }
}

/// Records a global shortcut by listening for the next key press.
struct ShortcutRecorder: View {
    @Binding var combo: KeyCombo?
    @State private var recording = false
    @State private var monitor: Any?

    var body: some View {
        HStack(spacing: 6) {
            Button {
                recording ? stop() : start()
            } label: {
                Text(recording ? "Type shortcut…" : (combo?.display ?? "Record Shortcut"))
                    .font(.system(size: 12, weight: .medium).monospacedDigit())
                    .frame(minWidth: 110)
            }
            .buttonStyle(.bordered)
            .tint(recording ? .accentColor : nil)
            if combo != nil && !recording {
                Button { combo = nil } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary) }
                    .buttonStyle(.plain)
                    .help("Clear shortcut")
            }
        }
        .onDisappear(perform: stop)
    }

    private func start() {
        recording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == 53 { stop(); return nil } // Esc cancels
            if let new = HotKeyCenter.combo(from: event) {
                combo = new
                stop()
                return nil
            }
            NSSound.beep()
            return nil
        }
    }

    private func stop() {
        recording = false
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }
}

/// A miniature, non-interactive desktop that shows how the overlay will look.
struct DesktopPreview: View {
    let appearance: AppearanceSettings
    let drawers: [Drawer]
    var openDrawerID: UUID?
    var hoveredDrawerID: UUID?
    var showWindow = true
    var width: CGFloat
    var previewSelection: UUID?
    var previewHover: UUID?

    static let screen = CGSize(width: 1440, height: 900)
    static let visibleFrame = CGRect(x: 0, y: 86, width: 1440, height: 900 - 28 - 86)

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let scale = width / Self.screen.width
        let layout = StripLayout(appearance: appearance, count: drawers.count, visibleFrame: Self.visibleFrame)
        ZStack(alignment: .topLeading) {
            wallpaper
            if showWindow { fakeWindow }
            menuBar
            dock
            ForEach(Array(drawers.enumerated()), id: \.element.id) { index, drawer in
                let r = layout.tabRect(index)
                DrawerTabView(drawer: drawer, appearance: appearance,
                              isOpen: drawer.id == openDrawerID, isHovered: drawer.id == hoveredDrawerID)
                    .position(x: r.midX, y: Self.screen.height - r.midY)
            }
            if let open = openDrawerID, let index = drawers.firstIndex(where: { $0.id == open }) {
                let r = layout.panelRect(for: index)
                DrawerPanelView(drawerID: open, previewSelection: previewSelection, previewHover: previewHover)
                    .frame(width: r.width, height: r.height)
                    .position(x: r.midX, y: Self.screen.height - r.midY)
                    .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: appearance.edge.anchor))
                        .combined(with: .offset(appearance.edge.inward(-26))))
            }
        }
        .frame(width: Self.screen.width, height: Self.screen.height, alignment: .topLeading)
        .fontDesign(appearance.font.design)
        .environment(\.isSnapshot, true)
        .scaleEffect(scale, anchor: .topLeading)
        .frame(width: Self.screen.width * scale, height: Self.screen.height * scale, alignment: .topLeading)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5))
        .allowsHitTesting(false)
    }

    private var dark: Bool { scheme == .dark }

    private var wallpaper: some View {
        ZStack {
            LinearGradient(colors: dark ? [Color(red: 0.10, green: 0.10, blue: 0.16), Color(red: 0.14, green: 0.16, blue: 0.23)]
                                        : [Color(red: 0.91, green: 0.84, blue: 0.81), Color(red: 0.73, green: 0.78, blue: 0.90)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            RadialGradient(colors: [(dark ? Color(red: 0.23, green: 0.16, blue: 0.29) : Color(red: 0.95, green: 0.72, blue: 0.64)), .clear],
                           center: UnitPoint(x: 0.15, y: 0.85), startRadius: 0, endRadius: 760)
            RadialGradient(colors: [(dark ? Color(red: 0.12, green: 0.23, blue: 0.35) : Color(red: 0.62, green: 0.71, blue: 0.91)), .clear],
                           center: UnitPoint(x: 0.85, y: 0.15), startRadius: 0, endRadius: 620)
            RadialGradient(colors: [(dark ? Color.clear : Color(red: 0.78, green: 0.66, blue: 0.85)), .clear],
                           center: UnitPoint(x: 0.6, y: 0.75), startRadius: 0, endRadius: 560)
        }
        .frame(width: Self.screen.width, height: Self.screen.height)
    }

    private var menuBar: some View {
        HStack(spacing: 18) {
            Text("Finder").fontWeight(.bold)
            ForEach(["File", "Edit", "View", "Go", "Window", "Help"], id: \.self) { Text($0) }
            Spacer()
            Image(systemName: "tray.2")
            Image(systemName: "wifi")
            Image(systemName: "battery.100")
            Text("Mon Dec 8  8:14 PM")
        }
        .font(.system(size: 13, weight: .medium))
        .foregroundStyle(dark ? .white : .black.opacity(0.85))
        .padding(.horizontal, 14)
        .frame(width: Self.screen.width, height: 28)
        .background((dark ? Color.black : Color.white).opacity(0.3))
    }

    private var dock: some View {
        let colors: [Color] = [.blue, .white, .orange, .green, .pink, .purple, .gray, .red]
        return HStack(spacing: 8) {
            ForEach(colors.indices, id: \.self) { i in
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(colors[i].gradient)
                    .frame(width: 50, height: 50)
            }
        }
        .padding(8)
        .background((dark ? Color.black : Color.white).opacity(0.3), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .position(x: Self.screen.width / 2, y: Self.screen.height - 41)
    }

    private var fakeWindow: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                ForEach([Color.red, .yellow, .green], id: \.self) { Circle().fill($0.opacity(0.85)).frame(width: 12, height: 12) }
                Text("Quarterly Plan").font(.system(size: 13, weight: .semibold)).foregroundStyle(.secondary).padding(.leading, 8)
            }
            .padding(.horizontal, 14)
            .frame(height: 44)
            Rectangle().fill(Color.primary.opacity(0.1)).frame(height: 0.5)
            VStack(alignment: .leading, spacing: 11) {
                Text("Q1 Launch Plan").font(.system(size: 26, weight: .bold))
                ForEach([1.0, 0.96, 0.92, 0.98, 0.6, 0.0, 0.94, 0.99, 0.88, 0.7], id: \.self) { w in
                    RoundedRectangle(cornerRadius: 3).fill(Color.primary.opacity(w == 0 ? 0 : 0.08))
                        .frame(width: 660 * w, height: 9)
                }
            }
            .padding(.horizontal, 80)
            .padding(.top, 46)
            Spacer()
        }
        .frame(width: 820, height: 600)
        .background(dark ? Color(white: 0.14) : Color.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .shadow(color: .black.opacity(0.25), radius: 30, y: 14)
        .offset(x: 150, y: 90)
    }
}

extension Double {
    func clamped(to range: ClosedRange<Double>) -> Double { Swift.min(Swift.max(self, range.lowerBound), range.upperBound) }
}
