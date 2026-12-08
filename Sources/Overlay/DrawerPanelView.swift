import SwiftUI
import UniformTypeIdentifiers

/// Root of the expanded drawer window. Shows nothing while closed, so the
/// drawer's views (and their thumbnails) are freed between uses.
struct ExpandedPanelRoot: View {
    @ObservedObject var state: PanelState
    @EnvironmentObject private var store: DrawerStore
    @EnvironmentObject private var overlay: OverlayController

    var body: some View {
        let a = store.library.appearance
        ZStack {
            if state.presented, let id = state.drawerID, store.drawer(id) != nil {
                DrawerPanelView(drawerID: id)
                    .id(id)
                    .onHover { overlay.panelHover($0) }
                    .transition(
                        .asymmetric(
                            insertion: .opacity
                                .combined(with: .scale(scale: 0.96, anchor: state.edge.anchor))
                                .combined(with: .offset(state.edge.inward(-26))),
                            removal: .opacity
                                .combined(with: .scale(scale: 0.97, anchor: state.edge.anchor))
                                .combined(with: .offset(state.edge.inward(-18)))
                        )
                    )
            }
        }
        .padding(StripLayout.panelPad)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .fontDesign(a.font.design)
    }
}

/// The open drawer: header, search, collections and items.
struct DrawerPanelView: View {
    let drawerID: UUID
    /// Previews pass fixed state; the real drawer leaves these nil.
    var previewSelection: UUID? = nil
    var previewHover: UUID? = nil

    @EnvironmentObject private var store: DrawerStore
    @EnvironmentObject private var overlay: OverlayController
    @State private var query = ""
    @State private var collection: UUID?
    @State private var selection: UUID?
    @State private var renaming: UUID?
    @State private var dropTargeted = false
    @State private var addingCollection = false
    @State private var newCollectionName = ""
    @FocusState private var searchFocused: Bool

    private var a: AppearanceSettings { store.library.appearance }
    private var radius: CGFloat { CGFloat(min(max(a.cornerRadius + 4, 8), 22)) }

    var body: some View {
        if let drawer = store.drawer(drawerID) {
            content(drawer)
        }
    }

    private func content(_ drawer: Drawer) -> some View {
        let tint = drawer.tint.color
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return VStack(spacing: 0) {
            header(drawer)
            searchField(drawer)
            chips(drawer)
            hairline
            items(drawer)
                .frame(maxHeight: .infinity)
            hairline.opacity(0.8)
            footer
        }
        .background { GlassFill(appearance: a).clipShape(shape) }
        .overlay {
            if a.border != .none {
                shape.strokeBorder(a.border == .tinted ? tint.opacity(0.5) : Color.primary.opacity(0.14), lineWidth: a.border == .tinted ? 1 : 0.5)
            }
        }
        .overlay {
            if dropTargeted {
                shape.inset(by: 6)
                    .strokeBorder(tint, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                    .background(tint.opacity(0.06), in: shape.inset(by: 6))
                    .allowsHitTesting(false)
            }
        }
        .clipShape(shape)
        .shadow(color: .black.opacity(0.26 * a.shadow * 1.6), radius: 22 * a.shadow * 1.4, y: 10 * a.shadow)
        .shadow(color: .black.opacity(0.08), radius: 2, y: 1)
        .onDrop(of: DropReader.types, isTargeted: $dropTargeted) { providers in
            overlay.drop(providers, into: drawerID, collection: collection)
            return true
        }
        .onAppear {
            if let p = previewSelection { selection = p }
        }
    }

    private var hairline: some View {
        Rectangle().fill(Color.primary.opacity(0.1)).frame(height: 0.5)
    }

    // MARK: Header

    private func header(_ drawer: Drawer) -> some View {
        let missingCount = drawer.items.filter { store.isMissing($0) }.count
        let layout = Binding(get: { drawer.layout }, set: { v in store.update(drawerID) { $0.layout = v } })
        return HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(drawer.tint.color)
                .frame(width: 30, height: 30)
                .overlay(Image(systemName: drawer.symbol).font(.system(size: 14, weight: .semibold)).foregroundStyle(.white))
            VStack(alignment: .leading, spacing: 1) {
                Text(drawer.name).font(.system(size: 15, weight: .semibold)).lineLimit(1)
                Text(subtitle(count: drawer.items.count, missing: missingCount))
                    .font(.system(size: 11.5)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            MiniSegment(options: [(ItemLayout.grid, "square.grid.2x2"), (ItemLayout.list, "list.bullet")], selection: layout)
            IconButton(symbol: "plus", help: "Add Files…") { addFiles() }
            Menu {
                Picker("Sort By", selection: Binding(get: { drawer.sort }, set: { v in store.update(drawerID) { $0.sort = v } })) {
                    ForEach(ItemSort.allCases) { Text($0.title).tag($0) }
                }
                Button("Paste Link") { pasteLink() }
                Button("Add Files…") { addFiles() }
                Divider()
                Button("Hide This Drawer") {
                    overlay.close()
                    store.update(drawerID) { $0.isVisible = false }
                }
                Button("Customize Drawer…") { AppDelegate.shared?.showDashboard(section: .drawer(drawerID)) }
            } label: {
                Image(systemName: "ellipsis").font(.system(size: 13, weight: .medium)).frame(width: 26, height: 24)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 14)
        .padding(.top, 14)
        .padding(.bottom, 10)
    }

    private func subtitle(count: Int, missing: Int) -> String {
        let items = count == 1 ? "1 item" : "\(count) items"
        return missing > 0 ? "\(items) · \(missing) missing" : items
    }

    // MARK: Search and collections

    private func searchField(_ drawer: Drawer) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
            TextField("Search \(drawer.name)", text: $query)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .focused($searchFocused)
            if query.isEmpty {
                Text("⌘F").font(.system(size: 11)).foregroundStyle(.tertiary)
            } else {
                Button { query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary) }
                    .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 9)
        .frame(height: 28)
        .background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
        .padding(.horizontal, 14)
        .padding(.bottom, 10)
        .background {
            Button("") { searchFocused = true }.keyboardShortcut("f", modifiers: .command).opacity(0)
        }
    }

    private func chips(_ drawer: Drawer) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                chip("All", selected: collection == nil, tint: drawer.tint.color) { collection = nil }
                ForEach(drawer.collections) { c in
                    chip(c.name, selected: collection == c.id, tint: drawer.tint.color) {
                        collection = collection == c.id ? nil : c.id
                    }
                    .contextMenu {
                        Button("Delete Collection") {
                            if collection == c.id { collection = nil }
                            store.deleteCollection(c.id, in: drawerID)
                        }
                    }
                    .onDrop(of: DropReader.types, isTargeted: nil) { providers in
                        overlay.drop(providers, into: drawerID, collection: c.id)
                        return true
                    }
                }
                Button { addingCollection = true } label: {
                    Image(systemName: "plus").font(.system(size: 10, weight: .bold))
                        .padding(.horizontal, 8).padding(.vertical, 6)
                        .background(Color.primary.opacity(0.05), in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help("New Collection")
                .popover(isPresented: $addingCollection, arrowEdge: .bottom) {
                    HStack {
                        TextField("Collection name", text: $newCollectionName)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 170)
                            .onSubmit(commitCollection)
                        Button("Add", action: commitCollection).keyboardShortcut(.defaultAction)
                    }
                    .padding(10)
                }
            }
            .padding(.horizontal, 14)
        }
        .padding(.bottom, 12)
    }

    private func commitCollection() {
        let name = newCollectionName.trimmingCharacters(in: .whitespaces)
        if !name.isEmpty { collection = store.addCollection(named: name, to: drawerID) }
        newCollectionName = ""
        addingCollection = false
    }

    private func chip(_ title: String, selected: Bool, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .lineLimit(1)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .foregroundStyle(selected ? Color.white : Color.primary.opacity(0.8))
                .background(selected ? tint : Color.primary.opacity(0.05), in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: Items

    private func filtered(_ drawer: Drawer) -> [DrawerItem] {
        var list = drawer.items
        if let collection { list = list.filter { $0.collectionID == collection } }
        let q = query.trimmingCharacters(in: .whitespaces)
        if !q.isEmpty {
            list = list.filter { $0.name.localizedCaseInsensitiveContains(q) || ($0.link?.absoluteString.localizedCaseInsensitiveContains(q) ?? false) }
        }
        switch drawer.sort {
        case .manual: break
        case .name: list.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        case .dateAdded: list.sort { $0.addedAt > $1.addedAt }
        case .kind: list.sort { ($0.contentType ?? $0.kind.rawValue, $0.name) < ($1.contentType ?? $1.kind.rawValue, $1.name) }
        }
        return list
    }

    @ViewBuilder private func items(_ drawer: Drawer) -> some View {
        let list = filtered(drawer)
        if list.isEmpty {
            emptyState(drawer, searching: !query.isEmpty)
        } else {
            ScrollView {
                if drawer.layout == .grid {
                    let columns = max(2, Int((a.panelWidth - 24) / 90))
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: columns), spacing: 4) {
                        ForEach(list) { item in
                            ItemTile(item: item, missing: store.isMissing(item), selected: selection == item.id,
                                     forcedHover: previewHover == item.id, tint: drawer.tint.color,
                                     renaming: $renaming, onRename: { store.rename(item.id, in: drawerID, to: $0) })
                                .modifier(ItemInteractions(item: item, drawer: drawer, selection: $selection, renaming: $renaming))
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                } else {
                    LazyVStack(spacing: 1) {
                        ForEach(list) { item in
                            ItemRow(item: item, missing: store.isMissing(item), selected: selection == item.id,
                                    tint: drawer.tint.color, renaming: $renaming,
                                    onRename: { store.rename(item.id, in: drawerID, to: $0) })
                                .modifier(ItemInteractions(item: item, drawer: drawer, selection: $selection, renaming: $renaming))
                        }
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 6)
                }
            }
            .scrollIndicators(.automatic)
        }
    }

    private func emptyState(_ drawer: Drawer, searching: Bool) -> some View {
        VStack(spacing: 8) {
            Image(systemName: searching ? "magnifyingglass" : "tray.and.arrow.down")
                .font(.system(size: 26, weight: .light))
                .foregroundStyle(drawer.tint.color)
            Text(searching ? "No matches" : "Drop files here")
                .font(.system(size: 13, weight: .semibold))
            Text(searching ? "Try a different name." : "Files stay where they are.\nCubby keeps a link, not a copy.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var footer: some View {
        HStack {
            Text("Drop files or links here to add them")
            Spacer()
            if let index = store.visibleDrawers.firstIndex(where: { $0.id == drawerID }), index < 9,
               store.library.interaction.numberShortcuts {
                Text("⌃⌥\(index + 1)")
            }
        }
        .font(.system(size: 11.5))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    // MARK: Actions

    private func addFiles() {
        let urls: [URL] = overlay.runModal {
            let panel = NSOpenPanel()
            panel.allowsMultipleSelection = true
            panel.canChooseDirectories = true
            panel.canChooseFiles = true
            panel.prompt = "Add to Drawer"
            return panel.runModal() == .OK ? panel.urls : []
        }
        store.add(urls, to: drawerID, collection: collection)
        overlay.open(drawerID)
    }

    private func pasteLink() {
        let pb = NSPasteboard.general
        let url = (pb.readObjects(forClasses: [NSURL.self]) as? [URL])?.first
            ?? pb.string(forType: .string).flatMap { URL(string: $0.trimmingCharacters(in: .whitespacesAndNewlines)) }
        if let url { store.add([url], to: drawerID, collection: collection) }
    }
}

// MARK: - Item gestures and menu

private struct ItemInteractions: ViewModifier {
    let item: DrawerItem
    let drawer: Drawer
    @Binding var selection: UUID?
    @Binding var renaming: UUID?
    @EnvironmentObject private var store: DrawerStore
    @EnvironmentObject private var overlay: OverlayController

    func body(content: Content) -> some View {
        let missing = store.isMissing(item)
        content
            .contentShape(Rectangle())
            .onTapGesture(count: 2) { if !missing { store.open(item) } }
            .simultaneousGesture(TapGesture().onEnded { selection = item.id })
            .onDrag { store.dragProvider(for: item) }
            .contextMenu {
                if missing {
                    Button("Locate Original…") { locate() }
                    Button("Remove from Drawer") { store.remove([item.id], from: drawer.id) }
                    Divider()
                }
                Button("Open") { store.open(item) }.disabled(missing)
                if item.kind != .link {
                    Button("Show in Finder") { store.reveal(item) }.disabled(missing)
                }
                Button(item.kind == .link ? "Copy Link" : "Copy Path") { store.copyPath(item) }.disabled(missing && item.kind != .link)
                Button("Rename…") { renaming = item.id }
                if !drawer.collections.isEmpty {
                    Menu("Move to Collection") {
                        Button("None") { store.setCollection(nil, for: item.id, in: drawer.id) }
                        ForEach(drawer.collections) { c in
                            Button(c.name) { store.setCollection(c.id, for: item.id, in: drawer.id) }
                        }
                    }
                }
                Menu("Move to Drawer") {
                    ForEach(store.library.drawers.filter { $0.id != drawer.id }) { d in
                        Button(d.name) { store.move(item.id, from: drawer.id, to: d.id) }
                    }
                }
                if !missing {
                    Divider()
                    Button("Remove from Drawer") { store.remove([item.id], from: drawer.id) }
                }
            }
    }

    private func locate() {
        let url: URL? = overlay.runModal {
            let panel = NSOpenPanel()
            panel.canChooseDirectories = item.kind == .folder
            panel.canChooseFiles = item.kind != .folder
            panel.message = "Find “\(item.originalName)”"
            panel.prompt = "Use This"
            return panel.runModal() == .OK ? panel.url : nil
        }
        if let url { store.relocate(item.id, in: drawer.id, to: url) }
        overlay.open(drawer.id)
    }
}

// MARK: - Item views

struct ItemTile: View {
    let item: DrawerItem
    let missing: Bool
    let selected: Bool
    var forcedHover = false
    let tint: Color
    @Binding var renaming: UUID?
    let onRename: (String) -> Void
    @State private var hovering = false

    var body: some View {
        VStack(spacing: 6) {
            ZStack(alignment: .bottomTrailing) {
                ItemThumbnail(item: item, size: 56, missing: missing, tint: tint)
                    .frame(height: 60)
                if missing { MissingBadge().offset(x: 6, y: -2) }
            }
            if renaming == item.id {
                RenameField(initial: item.name, onCommit: { onRename($0); renaming = nil }, onCancel: { renaming = nil })
            } else {
                Text(item.name)
                    .font(.system(size: 11.5))
                    .lineLimit(2)
                    .truncationMode(.middle)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(selected ? Color.white : (missing ? Color.secondary : Color.primary))
                    .padding(.horizontal, selected ? 4 : 0)
                    .background(selected ? tint : .clear, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                    .frame(maxWidth: 82)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 104, alignment: .top)
        .padding(.vertical, 8)
        .padding(.horizontal, 2)
        .background(
            selected ? tint.opacity(0.16) : ((hovering || forcedHover) ? Color.primary.opacity(0.045) : .clear),
            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
        )
        .onHover { hovering = $0 }
        .help(missing ? "The original file can't be found" : item.name)
    }
}

struct ItemRow: View {
    let item: DrawerItem
    let missing: Bool
    let selected: Bool
    let tint: Color
    @Binding var renaming: UUID?
    let onRename: (String) -> Void
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 11) {
            ItemThumbnail(item: item, size: 34, missing: missing, tint: tint)
                .frame(width: 38, height: 38)
            VStack(alignment: .leading, spacing: 1) {
                if renaming == item.id {
                    RenameField(initial: item.name, onCommit: { onRename($0); renaming = nil }, onCancel: { renaming = nil })
                } else {
                    Text(item.name)
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .foregroundStyle(missing ? .secondary : .primary)
                }
                HStack(spacing: 4) {
                    if missing {
                        Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 9.5)).foregroundStyle(.orange)
                    }
                    Text(missing ? "Original file can't be found" : ItemMeta.describe(item))
                        .font(.system(size: 11.5))
                        .foregroundStyle(missing ? Color.orange : Color.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 6)
            Text(item.addedAt.shortAddedText)
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            selected ? tint.opacity(0.14) : (hovering ? Color.primary.opacity(0.04) : .clear),
            in: RoundedRectangle(cornerRadius: 7, style: .continuous)
        )
        .onHover { hovering = $0 }
    }
}

struct MissingBadge: View {
    var body: some View {
        Circle()
            .fill(Color.yellow)
            .frame(width: 18, height: 18)
            .overlay(Image(systemName: "exclamationmark").font(.system(size: 10, weight: .heavy)).foregroundStyle(.black.opacity(0.8)))
            .shadow(color: .black.opacity(0.25), radius: 1.5, y: 1)
    }
}

struct RenameField: View {
    let initial: String
    let onCommit: (String) -> Void
    let onCancel: () -> Void
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        TextField("", text: $text)
            .textFieldStyle(.roundedBorder)
            .font(.system(size: 11.5))
            .focused($focused)
            .onSubmit { onCommit(text) }
            .onExitCommand(perform: onCancel)
            .onAppear { text = initial; focused = true }
            .frame(maxWidth: 180)
    }
}

enum ItemMeta {
    static func describe(_ item: DrawerItem) -> String {
        switch item.kind {
        case .link:
            return "Link · \(item.link?.host?.replacingOccurrences(of: "www.", with: "") ?? "web")"
        case .folder:
            return "Folder"
        case .file:
            let kind = item.contentType.flatMap { UTType($0)?.localizedDescription } ?? "Document"
            if let size = item.byteSize { return "\(kind.capitalizedFirst) · \(size.fileSizeText)" }
            return kind.capitalizedFirst
        }
    }
}

extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
