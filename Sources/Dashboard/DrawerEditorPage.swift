import SwiftUI

struct DrawerEditorPage: View {
    let drawerID: UUID
    @ObservedObject var model: DashboardModel
    @EnvironmentObject private var store: DrawerStore
    @EnvironmentObject private var overlay: OverlayController
    @State private var confirmDelete = false
    @State private var customColor: Color = .blue

    static let symbols = [
        "tray", "tray.2", "arrow.down.to.line", "briefcase", "graduationcap", "photo", "clock", "doc.text",
        "folder", "star", "heart", "bookmark", "paperclip", "link", "camera", "film",
        "music.note", "book", "pencil", "paintbrush", "hammer", "cart", "gift", "airplane",
        "house", "building.2", "leaf", "flame", "bolt", "lightbulb", "cube", "archivebox",
        "shippingbox", "tag", "flag", "person.2", "gamecontroller", "terminal", "chart.bar", "lock",
    ]

    var body: some View {
        if let drawer = store.drawer(drawerID) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header(drawer)
                    HStack(alignment: .top, spacing: 20) {
                        VStack(alignment: .leading, spacing: 20) {
                            lookGroup(drawer)
                            optionsGroup(drawer)
                            collectionsGroup(drawer)
                        }
                        .frame(width: 360)
                        itemsGroup(drawer)
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(.horizontal, 32)
                .padding(.vertical, 28)
            }
            .confirmationDialog("Delete “\(drawer.name)”?", isPresented: $confirmDelete) {
                Button("Delete Drawer", role: .destructive) {
                    model.selection = .overview
                    store.deleteDrawer(drawerID)
                }
            } message: {
                Text("Your files stay where they are. Only the drawer and its links are removed.")
            }
            .onAppear { customColor = drawer.tint.color }
        }
    }

    private func header(_ drawer: Drawer) -> some View {
        HStack(spacing: 14) {
            DrawerIconTile(drawer: drawer, size: 52)
            VStack(alignment: .leading, spacing: 2) {
                TextField("Drawer name", text: store.drawerBinding(drawerID, \.name, fallback: ""))
                    .textFieldStyle(.plain)
                    .font(.system(size: 24, weight: .bold))
                Text("\(drawer.items.count) items · \(drawer.isVisible ? "Shown on desktop" : "Hidden from desktop")")
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Toggle("Show on desktop", isOn: store.drawerBinding(drawerID, \.isVisible, fallback: true))
                .toggleStyle(.switch)
                .controlSize(.small)
            Button("Open Drawer") { overlay.open(drawerID) }
                .disabled(!drawer.isVisible)
            Button(role: .destructive) { confirmDelete = true } label: { Image(systemName: "trash") }
                .help("Delete drawer")
        }
        .controlSize(.large)
    }

    private func lookGroup(_ drawer: Drawer) -> some View {
        SettingsGroup(title: "Look") {
            VStack(alignment: .leading, spacing: 10) {
                Text("Icon").font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(32), spacing: 6), count: 8), spacing: 6) {
                    ForEach(Self.symbols, id: \.self) { symbol in
                        let selected = drawer.symbol == symbol
                        Button { store.update(drawerID) { $0.symbol = symbol } } label: {
                            Image(systemName: symbol)
                                .font(.system(size: 14))
                                .frame(width: 32, height: 32)
                                .foregroundStyle(selected ? .white : .primary)
                                .background(selected ? drawer.tint.color : Color.primary.opacity(0.05),
                                            in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                Text("Color").font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary).padding(.top, 4)
                HStack(spacing: 8) {
                    ForEach(RGBA.palette, id: \.self) { color in
                        Button { store.update(drawerID) { $0.tint = color }; customColor = color.color } label: {
                            Circle().fill(color.color).frame(width: 22, height: 22)
                                .overlay(Circle().strokeBorder(Color.primary.opacity(drawer.tint == color ? 0.7 : 0), lineWidth: 2).padding(-3))
                        }
                        .buttonStyle(.plain)
                    }
                    ColorPicker("", selection: Binding(get: { customColor }, set: { c in
                        customColor = c
                        store.update(drawerID) { $0.tint = RGBA(c) }
                    }), supportsOpacity: false)
                    .labelsHidden()
                }
            }
            .padding(12)
        }
    }

    private func optionsGroup(_ drawer: Drawer) -> some View {
        SettingsGroup(title: "Tab and contents") {
            ToggleRow(label: "Show item count on tab", isOn: store.drawerBinding(drawerID, \.showsCount, fallback: true))
            SettingsRow(label: "Layout") {
                Picker("", selection: store.drawerBinding(drawerID, \.layout, fallback: .grid)) {
                    Text("Grid").tag(ItemLayout.grid)
                    Text("List").tag(ItemLayout.list)
                }
                .pickerStyle(.segmented).labelsHidden().frame(width: 130)
            }
            SettingsRow(label: "Sort by", last: true) {
                Picker("", selection: store.drawerBinding(drawerID, \.sort, fallback: .manual)) {
                    ForEach(ItemSort.allCases) { Text($0.title).tag($0) }
                }
                .labelsHidden().frame(width: 130)
            }
        }
    }

    private func collectionsGroup(_ drawer: Drawer) -> some View {
        SettingsGroup(title: "Collections") {
            ForEach(drawer.collections) { c in
                VStack(spacing: 0) {
                    HStack {
                        TextField("Name", text: Binding(
                            get: { store.drawer(drawerID)?.collections.first { $0.id == c.id }?.name ?? "" },
                            set: { v in store.update(drawerID) { d in
                                if let i = d.collections.firstIndex(where: { $0.id == c.id }) { d.collections[i].name = v }
                            } }
                        ))
                        .textFieldStyle(.plain)
                        Spacer()
                        Text("\(drawer.items.filter { $0.collectionID == c.id }.count)")
                            .foregroundStyle(.secondary).monospacedDigit()
                        Button { store.deleteCollection(c.id, in: drawerID) } label: {
                            Image(systemName: "minus.circle.fill").foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 12)
                    .frame(minHeight: 38)
                    Rectangle().fill(Color.primary.opacity(0.07)).frame(height: 0.5).padding(.leading, 12)
                }
            }
            Button {
                store.addCollection(named: "New Collection", to: drawerID)
            } label: {
                Label("Add Collection", systemImage: "plus")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 38)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(Color.accentColor)
        }
    }

    private func itemsGroup(_ drawer: Drawer) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("ITEMS").font(.system(size: 11, weight: .semibold)).tracking(0.4).foregroundStyle(.secondary)
                Spacer()
                Button("Add Files…") { addFiles() }.controlSize(.small)
            }
            .padding(.leading, 4)
            if drawer.items.isEmpty {
                Card {
                    VStack(spacing: 6) {
                        Image(systemName: "tray.and.arrow.down").font(.system(size: 22, weight: .light)).foregroundStyle(drawer.tint.color)
                        Text("Drop files here or on the drawer's tab.").font(.system(size: 12)).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 160)
                }
                .onDrop(of: DropReader.types, isTargeted: nil) { providers in
                    overlay.drop(providers, into: drawerID); return true
                }
            } else {
                List {
                    ForEach(drawer.items) { item in
                        HStack {
                            ItemRow(item: item, missing: store.isMissing(item), selected: false, tint: drawer.tint.color,
                                    renaming: .constant(nil), onRename: { _ in })
                            Button { store.remove([item.id], from: drawerID) } label: {
                                Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
                            }
                            .buttonStyle(.plain)
                            .help("Remove from drawer")
                        }
                        .contentShape(Rectangle())
                        .onTapGesture(count: 2) { store.open(item) }
                        .onDrag { store.dragProvider(for: item) }
                    }
                    .onMove { store.moveItems(in: drawerID, from: $0, to: $1) }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .frame(height: min(CGFloat(drawer.items.count) * 52 + 8, 460))
                .background(Color.primary.opacity(0.028), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.primary.opacity(0.1), lineWidth: 0.5))
                .onDrop(of: DropReader.types, isTargeted: nil) { providers in
                    overlay.drop(providers, into: drawerID); return true
                }
                if drawer.sort != .manual {
                    Text("Drag to reorder when sorting is set to Manual.")
                        .font(.system(size: 11.5)).foregroundStyle(.secondary).padding(.leading, 4)
                }
            }
        }
    }

    private func addFiles() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = true
        panel.prompt = "Add to Drawer"
        if panel.runModal() == .OK { store.add(panel.urls, to: drawerID) }
    }
}
