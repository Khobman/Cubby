import SwiftUI

// MARK: - Appearance (preview first, then apply)

struct AppearancePage: View {
    @EnvironmentObject private var store: DrawerStore
    @State private var draft = AppearanceSettings()
    @State private var loaded = false
    @State private var previewOpen = true
    @State private var previewDark = false

    private var applied: AppearanceSettings { store.library.appearance }
    private var changeCount: Int {
        let a = Mirror(reflecting: draft).children.map { String(describing: $0.value) }
        let b = Mirror(reflecting: applied).children.map { String(describing: $0.value) }
        return zip(a, b).filter { $0 != $1 }.count
    }

    var body: some View {
        HStack(spacing: 0) {
            ScrollView {
                form
                    .padding(.horizontal, 24)
                    .padding(.top, 28)
                    .padding(.bottom, 24)
            }
            .frame(width: 440)
            Rectangle().fill(Color.primary.opacity(0.08)).frame(width: 0.5)
            preview
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { applyBar }
        .onAppear {
            if !loaded { draft = applied; loaded = true }
        }
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 18) {
            PageHeader(title: "Appearance", subtitle: "Preview on the right, then apply.")

            SettingsGroup(title: "Position") {
                SettingsRow(label: "Screen edge") {
                    Picker("", selection: $draft.edge) {
                        ForEach(ScreenEdge.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented).labelsHidden().frame(width: 230)
                }
                SliderRow(label: "Position along edge", value: $draft.alignment, range: 0...1, step: 0.05) { v in
                    v < 0.03 ? "Start" : v > 0.97 ? "End" : abs(v - 0.5) < 0.03 ? "Center" : "\(Int(v * 100))%"
                }
                SliderRow(label: "Distance from edge", value: $draft.edgeInset, range: 0...40, last: true) { "\(Int($0)) pt" }
            }

            SettingsGroup(title: "Size") {
                SliderRow(label: draft.tabWidthLabel, value: $draft.tabThickness, range: 20...64) { "\(Int($0)) pt" }
                SliderRow(label: draft.tabLengthLabel, value: $draft.tabLength, range: 36...200) { "\(Int($0)) pt" }
                SliderRow(label: "Space between tabs", value: $draft.tabSpacing, range: 0...24) { "\(Int($0)) pt" }
                SliderRow(label: "Corner radius", value: $draft.cornerRadius, range: 0...20) { "\(Int($0)) pt" }
                SliderRow(label: "Drawer width", value: $draft.panelWidth, range: 300...640, step: 4) { "\(Int($0))" }
                SliderRow(label: "Drawer height", value: $draft.panelHeight, range: 320...820, step: 4, last: true) { "\(Int($0))" }
            }

            SettingsGroup(title: "Style") {
                SettingsRow(label: "Tab style") {
                    Picker("", selection: $draft.tabStyle) {
                        ForEach(TabStyle.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented).labelsHidden().frame(width: 230)
                }
                SettingsRow(label: "Label") {
                    Picker("", selection: $draft.label) {
                        ForEach(TabLabel.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden().frame(width: 140)
                }
                SettingsRow(label: "Appearance") {
                    Picker("", selection: $draft.mode) {
                        ForEach(AppearanceMode.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented).labelsHidden().frame(width: 190)
                }
                SliderRow(label: "Opacity", value: $draft.opacity, range: 0.4...1, step: 0.01) { "\(Int($0 * 100))%" }
                ToggleRow(label: "Blur behind", isOn: $draft.blur)
                SettingsRow(label: "Background tint") {
                    Toggle("", isOn: Binding(get: { draft.background != nil },
                                             set: { draft.background = $0 ? RGBA(r: 0.85, g: 0.88, b: 0.98) : nil }))
                        .toggleStyle(.switch).controlSize(.small).labelsHidden()
                    if draft.background != nil {
                        ColorPicker("", selection: Binding(get: { draft.background?.color ?? .white },
                                                           set: { draft.background = RGBA($0) }), supportsOpacity: false)
                            .labelsHidden()
                    }
                }
                SettingsRow(label: "Border") {
                    Picker("", selection: $draft.border) {
                        ForEach(BorderStyle.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented).labelsHidden().frame(width: 190)
                }
                SliderRow(label: "Shadow", value: $draft.shadow, range: 0...1, step: 0.05) { v in
                    v < 0.05 ? "None" : v < 0.4 ? "Light" : v < 0.75 ? "Soft" : "Deep"
                }
                SettingsRow(label: "Typeface", last: true) {
                    Picker("", selection: $draft.font) {
                        ForEach(FontStyle.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden().frame(width: 140)
                }
            }

            SettingsGroup(title: "Motion") {
                SettingsRow(label: "Preset") {
                    Picker("", selection: $draft.animation) {
                        ForEach(AnimationPreset.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented).labelsHidden().frame(width: 230)
                }
                SliderRow(label: "Speed", value: $draft.speed, range: 0.5...2, step: 0.1) { String(format: "%.1f×", $0) }
                SettingsRow(label: "Hover effect", last: true) {
                    Picker("", selection: $draft.hover) {
                        ForEach(HoverEffect.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented).labelsHidden().frame(width: 190)
                }
            }

            Button("Reset to Defaults") { draft = AppearanceSettings() }
                .buttonStyle(.link)
                .padding(.leading, 4)
        }
    }

    private var preview: some View {
        GeometryReader { geo in
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Live preview").fontWeight(.semibold)
                    Spacer()
                    Picker("", selection: $previewDark) {
                        Text("Light").tag(false)
                        Text("Dark").tag(true)
                    }
                    .pickerStyle(.segmented).labelsHidden().frame(width: 120)
                }
                let visible = store.visibleDrawers
                let openID = visible.first(where: { !$0.items.isEmpty })?.id ?? visible.first?.id
                DesktopPreview(appearance: draft, drawers: visible, openDrawerID: previewOpen ? openID : nil,
                               showWindow: false, width: max(geo.size.width - 52, 200))
                    .environment(\.colorScheme, draft.mode.colorScheme ?? (previewDark ? .dark : .light))
                Button {
                    previewOpen = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        withAnimation(draft.openAnimation) { previewOpen = true }
                    }
                } label: {
                    Label("Replay open animation", systemImage: "play")
                }
                .buttonStyle(.link)
                Spacer()
            }
            .padding(.horizontal, 26)
            .padding(.top, 28)
        }
    }

    private var applyBar: some View {
        let changes = changeCount
        return HStack(spacing: 10) {
            Circle().fill(changes > 0 ? Color.orange : Color.green).frame(width: 8, height: 8)
            Text(changes == 0 ? "Your desktop matches this preview" : (changes == 1 ? "1 change not applied yet" : "\(changes) changes not applied yet"))
                .foregroundStyle(.secondary)
            Spacer()
            Button("Revert") { draft = applied }
                .disabled(changes == 0)
            Button("Apply to Desktop") { store.library.appearance = draft }
                .buttonStyle(.borderedProminent)
                .disabled(changes == 0)
                .keyboardShortcut(.defaultAction)
        }
        .controlSize(.large)
        .padding(.horizontal, 20)
        .frame(height: 56)
        .background(.bar)
        .overlay(alignment: .top) { Rectangle().fill(Color.primary.opacity(0.1)).frame(height: 0.5) }
    }
}

// MARK: - Behavior

struct BehaviorPage: View {
    @EnvironmentObject private var store: DrawerStore

    var body: some View {
        let i = store.library.interaction
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                PageHeader(title: "Behavior", subtitle: "How drawers open, close and stay out of your way.")
                    .padding(.bottom, 4)

                SettingsGroup(title: "Opening") {
                    SettingsRow(label: "Open drawers with") {
                        Picker("", selection: store.binding(\.interaction.openMode)) {
                            ForEach(OpenMode.allCases) { Text($0.title).tag($0) }
                        }
                        .pickerStyle(.segmented).labelsHidden().frame(width: 150)
                    }
                    if i.openMode == .hover {
                        SliderRow(label: "Hover delay", value: store.binding(\.interaction.hoverDelay), range: 0...1, step: 0.05) {
                            String(format: "%.2fs", $0)
                        }
                    }
                    SettingsRow(label: "Close the drawer", last: true) {
                        Picker("", selection: store.binding(\.interaction.collapse)) {
                            ForEach(CollapseMode.allCases) { Text($0.title).tag($0) }
                        }
                        .labelsHidden().frame(width: 220)
                    }
                }

                SettingsGroup(title: "Visibility") {
                    ToggleRow(label: "Show drawers on the desktop", isOn: store.binding(\.interaction.overlayEnabled))
                    ToggleRow(label: "Show over full-screen apps", isOn: store.binding(\.interaction.showOverFullScreen))
                    ToggleRow(label: "Show on every display", isOn: store.binding(\.interaction.allScreens))
                    ToggleRow(label: "Fade tabs when not in use",
                              detail: "Tabs tuck mostly out of sight until your pointer comes near.",
                              isOn: store.binding(\.interaction.autoHide), last: !i.autoHide)
                    if i.autoHide {
                        SliderRow(label: "Fade after", value: store.binding(\.interaction.autoHideDelay), range: 1...15, last: true) {
                            "\(Int($0))s"
                        }
                    }
                }

                SettingsGroup(title: "Drawers on the desktop") {
                    ForEach(Array(store.library.drawers.enumerated()), id: \.element.id) { index, drawer in
                        SettingsRow(label: drawer.name, last: index == store.library.drawers.count - 1) {
                            Toggle("", isOn: store.drawerBinding(drawer.id, \.isVisible, fallback: true))
                                .toggleStyle(.switch).controlSize(.small).labelsHidden()
                        }
                    }
                }
                Text("Hidden drawers keep their contents. Turn them back on any time.")
                    .font(.system(size: 11.5)).foregroundStyle(.secondary).padding(.leading, 4)
            }
            .frame(maxWidth: 620, alignment: .leading)
            .padding(.horizontal, 32)
            .padding(.vertical, 28)
        }
    }
}

// MARK: - Shortcuts

struct ShortcutsPage: View {
    @EnvironmentObject private var store: DrawerStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                PageHeader(title: "Shortcuts", subtitle: "Work from any app without reaching for the mouse.")
                    .padding(.bottom, 4)
                SettingsGroup(title: "Global shortcuts") {
                    SettingsRow(label: "Open or close drawers", detail: "Reopens the drawer you used last.") {
                        ShortcutRecorder(combo: store.binding(\.interaction.toggleShortcut))
                    }
                    SettingsRow(label: "Open the dashboard") {
                        ShortcutRecorder(combo: store.binding(\.interaction.dashboardShortcut))
                    }
                    ToggleRow(label: "⌃⌥1 – ⌃⌥9 open drawers in order", isOn: store.binding(\.interaction.numberShortcuts), last: true)
                }
                SettingsGroup(title: "Inside a drawer") {
                    SettingsRow(label: "Search") { keycap("⌘F") }
                    SettingsRow(label: "Open item") { keycap("Double-click") }
                    SettingsRow(label: "Close drawer", last: true) { keycap("Esc") }
                }
            }
            .frame(maxWidth: 620, alignment: .leading)
            .padding(.horizontal, 32)
            .padding(.vertical, 28)
        }
    }

    private func keycap(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .medium))
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
    }
}

// MARK: - General

struct GeneralPage: View {
    @EnvironmentObject private var store: DrawerStore
    @State private var launchAtLogin = LoginItem.isEnabled

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                PageHeader(title: "General", subtitle: "Startup, storage and housekeeping.")
                    .padding(.bottom, 4)
                SettingsGroup(title: "Startup") {
                    ToggleRow(label: "Open Cubby when you log in",
                              detail: "Works best when Cubby is in your Applications folder.",
                              isOn: Binding(get: { launchAtLogin }, set: { v in
                                  LoginItem.set(v)
                                  launchAtLogin = LoginItem.isEnabled
                              }), last: true)
                }
                SettingsGroup(title: "Storage") {
                    SettingsRow(label: "Files are never copied",
                                detail: "Cubby saves a link to each file and follows it if you move or rename the file.") { EmptyView() }
                    SettingsRow(label: "Check for missing files") {
                        Button("Check Now") { store.refreshAvailability() }
                    }
                    SettingsRow(label: "Library folder", last: true) {
                        Button("Show in Finder") {
                            if let folder = store.dataFolder { NSWorkspace.shared.activateFileViewerSelecting([folder]) }
                        }
                    }
                }
                SettingsGroup(title: "About") {
                    SettingsRow(label: "Version", last: true) {
                        Text(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.1")
                            .foregroundStyle(.secondary)
                    }
                }
                Button("Quit Cubby") { NSApp.terminate(nil) }
                    .padding(.leading, 4)
            }
            .frame(maxWidth: 620, alignment: .leading)
            .padding(.horizontal, 32)
            .padding(.vertical, 28)
        }
    }
}
