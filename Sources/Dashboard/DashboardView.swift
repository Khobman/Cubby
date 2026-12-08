import SwiftUI

enum DashboardSection: Hashable {
    case overview
    case drawer(UUID)
    case appearance
    case behavior
    case shortcuts
    case general
}

@MainActor
final class DashboardModel: ObservableObject {
    @Published var selection: DashboardSection? = .overview
}

struct DashboardView: View {
    @ObservedObject var model: DashboardModel
    @EnvironmentObject private var store: DrawerStore

    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 200, ideal: 220, max: 260)
        } detail: {
            detail
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(Color(nsColor: .textBackgroundColor))
        }
        .frame(minWidth: 900, minHeight: 600)
    }

    private var sidebar: some View {
        List(selection: $model.selection) {
            Label("Overview", systemImage: "square.grid.2x2").tag(DashboardSection.overview)

            Section("Drawers") {
                ForEach(store.library.drawers) { drawer in
                    Label {
                        Text(drawer.name).foregroundStyle(drawer.isVisible ? .primary : .secondary)
                    } icon: {
                        Image(systemName: drawer.symbol).foregroundStyle(drawer.tint.color)
                    }
                    .badge(drawer.items.count)
                    .tag(DashboardSection.drawer(drawer.id))
                    .contextMenu {
                        Button(drawer.isVisible ? "Hide on Desktop" : "Show on Desktop") {
                            store.update(drawer.id) { $0.isVisible.toggle() }
                        }
                        Button("Delete Drawer", role: .destructive) { store.deleteDrawer(drawer.id) }
                    }
                }
                .onMove { store.moveDrawers(from: $0, to: $1) }
            }

            Section("Customize") {
                Label("Appearance", systemImage: "paintbrush").tag(DashboardSection.appearance)
                Label("Behavior", systemImage: "cursorarrow.click.2").tag(DashboardSection.behavior)
                Label("Shortcuts", systemImage: "command").tag(DashboardSection.shortcuts)
                Label("General", systemImage: "gearshape").tag(DashboardSection.general)
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom) {
            Button {
                model.selection = .drawer(store.addDrawer())
            } label: {
                Label("New Drawer", systemImage: "plus")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
        }
    }

    @ViewBuilder private var detail: some View {
        switch model.selection ?? .overview {
        case .overview: OverviewPage(model: model)
        case .drawer(let id):
            if store.drawer(id) != nil {
                DrawerEditorPage(drawerID: id, model: model).id(id)
            } else {
                OverviewPage(model: model)
            }
        case .appearance: AppearancePage()
        case .behavior: BehaviorPage()
        case .shortcuts: ShortcutsPage()
        case .general: GeneralPage()
        }
    }
}

// MARK: - Overview

struct OverviewPage: View {
    @ObservedObject var model: DashboardModel
    @EnvironmentObject private var store: DrawerStore

    var body: some View {
        let lib = store.library
        let visible = store.visibleDrawers
        let missing = store.missing.count
        GeometryReader { geo in
            let contentWidth = geo.size.width - 64
            let previewWidth = min(max(contentWidth - 16 - 200 - 28, 340), 620)
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    PageHeader(title: "Overview",
                               subtitle: "\(visible.count) drawers on your desktop · \(store.totalItems) items · nothing copied") {
                        HStack(spacing: 8) {
                            Button("Customize Look") { model.selection = .appearance }
                            Button("New Drawer") { model.selection = .drawer(store.addDrawer()) }
                                .buttonStyle(.borderedProminent)
                        }
                        .controlSize(.large)
                    }

                    HStack(alignment: .top, spacing: 16) {
                        Card(padding: 14) {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Text("Your desktop").fontWeight(.semibold)
                                    Spacer()
                                    Text("\(lib.appearance.edge.title) edge · \(lib.interaction.openMode.title) to open")
                                        .font(.system(size: 11.5)).foregroundStyle(.secondary)
                                }
                                DesktopPreview(appearance: lib.appearance, drawers: visible,
                                               openDrawerID: (visible.max { $0.items.count < $1.items.count })?.id,
                                               width: previewWidth)
                            }
                            .frame(width: previewWidth)
                        }
                        VStack(spacing: 12) {
                            StatTile(value: store.totalItems, label: "Items stored", symbol: "tray", color: .blue)
                            StatTile(value: lib.drawers.count, label: "Drawers", symbol: "square.stack", color: .indigo)
                            StatTile(value: missing, label: missing == 1 ? "Missing file" : "Missing files",
                                     symbol: "exclamationmark.triangle", color: .orange)
                        }
                        .frame(minWidth: 180, maxWidth: .infinity)
                    }

                    HStack(alignment: .top, spacing: 16) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Drawers").fontWeight(.semibold)
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 168), spacing: 10)], spacing: 10) {
                                ForEach(lib.drawers) { drawer in
                                    DrawerCard(drawer: drawer) { model.selection = .drawer(drawer.id) }
                                }
                                Button { model.selection = .drawer(store.addDrawer()) } label: {
                                    VStack(spacing: 6) {
                                        Image(systemName: "plus").font(.system(size: 16))
                                        Text("New Drawer").font(.system(size: 12))
                                    }
                                    .foregroundStyle(.secondary)
                                    .frame(maxWidth: .infinity, minHeight: 112)
                                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .strokeBorder(Color.primary.opacity(0.14), style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .frame(maxWidth: .infinity)

                        VStack(alignment: .leading, spacing: 10) {
                            Text("Recently added").fontWeight(.semibold)
                            RecentList()
                        }
                        .frame(width: min(max(contentWidth * 0.36, 260), 380))
                    }
                }
                .padding(.horizontal, 32)
                .padding(.top, 28)
                .padding(.bottom, 28)
            }
        }
    }
}

struct StatTile: View {
    let value: Int
    let label: String
    let symbol: String
    let color: Color

    var body: some View {
        Card(padding: 14) {
            HStack(spacing: 12) {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(color.opacity(0.13))
                    .frame(width: 34, height: 34)
                    .overlay(Image(systemName: symbol).font(.system(size: 15, weight: .medium)).foregroundStyle(color))
                VStack(alignment: .leading, spacing: 0) {
                    Text("\(value)").font(.system(size: 22, weight: .bold).monospacedDigit())
                    Text(label).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
            }
        }
    }
}

struct DrawerCard: View {
    let drawer: Drawer
    let action: () -> Void
    @EnvironmentObject private var store: DrawerStore
    @State private var hovering = false

    var body: some View {
        Card(padding: 12) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    DrawerIconTile(drawer: drawer)
                    Text(drawer.name).fontWeight(.semibold).lineLimit(1)
                    Spacer()
                    Button {
                        store.update(drawer.id) { $0.isVisible.toggle() }
                    } label: {
                        Image(systemName: drawer.isVisible ? "eye" : "eye.slash").foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                    .help(drawer.isVisible ? "Hide on desktop" : "Show on desktop")
                }
                HStack(spacing: 4) {
                    ForEach(drawer.items.prefix(4)) { item in
                        ItemThumbnail(item: item, size: 30, missing: store.isMissing(item), tint: drawer.tint.color)
                    }
                    if drawer.items.isEmpty {
                        Text("Empty").font(.system(size: 11.5)).foregroundStyle(.tertiary)
                    }
                }
                .frame(height: 30)
                Text("\(drawer.items.count) items" + (drawer.isVisible ? "" : " · hidden"))
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }
        }
        .scaleEffect(hovering ? 1.01 : 1)
        .animation(.easeOut(duration: 0.15), value: hovering)
        .onHover { hovering = $0 }
        .onTapGesture(perform: action)
    }
}

struct RecentList: View {
    @EnvironmentObject private var store: DrawerStore

    var body: some View {
        let recent = store.recentItems(limit: 6)
        Card {
            if recent.isEmpty {
                Text("Files you drop into a drawer show up here.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 80)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(recent.enumerated()), id: \.element.item.id) { index, entry in
                        if index > 0 { Rectangle().fill(Color.primary.opacity(0.07)).frame(height: 0.5) }
                        HStack(spacing: 10) {
                            ItemThumbnail(item: entry.item, size: 30, missing: store.isMissing(entry.item), tint: entry.drawer.tint.color)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(entry.item.name).fontWeight(.medium).lineLimit(1).truncationMode(.middle)
                                Text(entry.item.addedAt.shortAddedText).font(.system(size: 11.5)).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(entry.drawer.name)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(entry.drawer.tint.color)
                                .padding(.horizontal, 8).padding(.vertical, 2)
                                .background(entry.drawer.tint.color.opacity(0.11), in: Capsule())
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .contentShape(Rectangle())
                        .onTapGesture(count: 2) { store.open(entry.item) }
                        .onDrag { store.dragProvider(for: entry.item) }
                    }
                }
            }
        }
    }
}
