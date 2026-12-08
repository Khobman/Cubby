import AppKit
import Combine
import UniformTypeIdentifiers

/// The single source of truth shared by the overlay and the dashboard.
/// Any change to `library` is saved to disk (debounced, atomic) and
/// immediately republished to every view that observes the store.
@MainActor
final class DrawerStore: ObservableObject {
    static let shared = DrawerStore()

    @Published var library: Library {
        didSet { if library != oldValue { scheduleSave() } }
    }
    /// Item IDs whose original file could not be found.
    @Published private(set) var missing: Set<UUID> = []

    let isFirstLaunch: Bool
    let dataFolder: URL?
    private let fileURL: URL?
    private var saveWork: DispatchWorkItem?
    private static let ioQueue = DispatchQueue(label: "cubby.store.io", qos: .utility)

    /// In-memory store used for preview rendering. Nothing touches disk.
    init(inMemory library: Library) {
        self.library = library
        fileURL = nil
        dataFolder = nil
        isFirstLaunch = false
    }

    private init() {
        let fm = FileManager.default
        let dir = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Cubby", isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("library.json")
        dataFolder = dir
        fileURL = url

        if let data = try? Data(contentsOf: url) {
            if let decoded = try? JSONDecoder().decode(Library.self, from: data) {
                library = decoded
                isFirstLaunch = false
            } else {
                // Keep the unreadable file so nothing is lost, then start fresh.
                let stamp = Int(Date().timeIntervalSince1970)
                try? fm.copyItem(at: url, to: dir.appendingPathComponent("library-unreadable-\(stamp).json"))
                library = .starter
                isFirstLaunch = true
            }
        } else {
            library = .starter
            isFirstLaunch = true
        }
    }

    // MARK: Saving

    private func scheduleSave() {
        guard fileURL != nil else { return }
        saveWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.saveNow(synchronously: false) }
        saveWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
    }

    func saveNow(synchronously: Bool = false) {
        saveWork?.cancel()
        saveWork = nil
        guard let fileURL else { return }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(library) else { return }
        // .atomic writes to a temp file then renames, so a crash can't leave half a file.
        if synchronously {
            Self.ioQueue.sync { try? data.write(to: fileURL, options: .atomic) }
        } else {
            Self.ioQueue.async { try? data.write(to: fileURL, options: .atomic) }
        }
    }

    // MARK: Lookup

    var visibleDrawers: [Drawer] { library.drawers.filter(\.isVisible) }
    var totalItems: Int { library.drawers.reduce(0) { $0 + $1.items.count } }

    func drawer(_ id: UUID) -> Drawer? { library.drawers.first { $0.id == id } }
    private func index(of id: UUID) -> Int? { library.drawers.firstIndex { $0.id == id } }

    func isMissing(_ item: DrawerItem) -> Bool { missing.contains(item.id) }

    func recentItems(limit: Int) -> [(drawer: Drawer, item: DrawerItem)] {
        library.drawers
            .flatMap { d in d.items.map { (drawer: d, item: $0) } }
            .sorted { $0.item.addedAt > $1.item.addedAt }
            .prefix(limit)
            .map { $0 }
    }

    // MARK: Drawers

    @discardableResult
    func addDrawer(name: String = "New Drawer", symbol: String = "tray", tint: RGBA? = nil) -> UUID {
        let used = Set(library.drawers.map(\.tint))
        let color = tint ?? RGBA.palette.first { !used.contains($0) } ?? .blue
        let drawer = Drawer(name: name, symbol: symbol, tint: color)
        library.drawers.append(drawer)
        return drawer.id
    }

    func deleteDrawer(_ id: UUID) {
        library.drawers.removeAll { $0.id == id }
    }

    func moveDrawers(from source: IndexSet, to destination: Int) {
        library.drawers.move(fromOffsets: source, toOffset: destination)
    }

    func update(_ id: UUID, _ change: (inout Drawer) -> Void) {
        guard let i = index(of: id) else { return }
        change(&library.drawers[i])
    }

    // MARK: Collections

    @discardableResult
    func addCollection(named name: String, to drawerID: UUID) -> UUID? {
        let c = DrawerCollection(name: name)
        update(drawerID) { $0.collections.append(c) }
        return c.id
    }

    func deleteCollection(_ id: UUID, in drawerID: UUID) {
        update(drawerID) { d in
            d.collections.removeAll { $0.id == id }
            for i in d.items.indices where d.items[i].collectionID == id { d.items[i].collectionID = nil }
        }
    }

    // MARK: Items

    /// Adds dropped or picked URLs. File URLs become bookmarks, web URLs become links.
    func add(_ urls: [URL], to drawerID: UUID, collection: UUID? = nil) {
        guard let i = index(of: drawerID) else { return }
        var drawer = library.drawers[i]
        let existingPaths = Set(drawer.items.compactMap(\.path))
        let existingLinks = Set(drawer.items.compactMap(\.link))
        var added: [DrawerItem] = []

        for url in urls {
            if url.isFileURL {
                let path = url.standardizedFileURL.path
                guard !existingPaths.contains(path), let item = Self.makeFileItem(url) else { continue }
                var newItem = item
                newItem.collectionID = collection
                added.append(newItem)
            } else if let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" {
                guard !existingLinks.contains(url) else { continue }
                added.append(DrawerItem(kind: .link, originalName: Self.linkTitle(url), link: url, collectionID: collection))
            }
        }
        guard !added.isEmpty else { return }
        drawer.items.insert(contentsOf: added, at: 0)
        library.drawers[i] = drawer
        for item in added { missing.remove(item.id) }
    }

    static func makeFileItem(_ url: URL) -> DrawerItem? {
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .contentTypeKey, .fileSizeKey, .isPackageKey]
        let values = try? url.resourceValues(forKeys: keys)
        guard let bookmark = try? url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil) else { return nil }
        let isFolder = (values?.isDirectory ?? false) && !(values?.isPackage ?? false)
        return DrawerItem(
            kind: isFolder ? .folder : .file,
            originalName: url.lastPathComponent,
            bookmark: bookmark,
            path: url.standardizedFileURL.path,
            contentType: values?.contentType?.identifier,
            byteSize: values?.fileSize.map(Int64.init)
        )
    }

    static func linkTitle(_ url: URL) -> String {
        let host = (url.host ?? url.absoluteString).replacingOccurrences(of: "www.", with: "")
        let path = url.path.split(separator: "/").last.map(String.init) ?? ""
        return path.isEmpty ? host : "\(host)/\(path)"
    }

    func remove(_ itemIDs: Set<UUID>, from drawerID: UUID) {
        update(drawerID) { $0.items.removeAll { itemIDs.contains($0.id) } }
        missing.subtract(itemIDs)
    }

    func rename(_ itemID: UUID, in drawerID: UUID, to name: String) {
        update(drawerID) { d in
            guard let i = d.items.firstIndex(where: { $0.id == itemID }) else { return }
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            d.items[i].customName = (trimmed.isEmpty || trimmed == d.items[i].originalName) ? nil : trimmed
        }
    }

    func setCollection(_ collectionID: UUID?, for itemID: UUID, in drawerID: UUID) {
        update(drawerID) { d in
            guard let i = d.items.firstIndex(where: { $0.id == itemID }) else { return }
            d.items[i].collectionID = collectionID
        }
    }

    func move(_ itemID: UUID, from source: UUID, to target: UUID) {
        guard source != target, let s = index(of: source), let t = index(of: target),
              let i = library.drawers[s].items.firstIndex(where: { $0.id == itemID }) else { return }
        var item = library.drawers[s].items.remove(at: i)
        item.collectionID = nil
        library.drawers[t].items.insert(item, at: 0)
    }

    func moveItems(in drawerID: UUID, from source: IndexSet, to destination: Int) {
        update(drawerID) { $0.items.move(fromOffsets: source, toOffset: destination) }
    }

    /// Points a missing item at a new file chosen by the user.
    func relocate(_ itemID: UUID, in drawerID: UUID, to url: URL) {
        guard let fresh = Self.makeFileItem(url) else { return }
        update(drawerID) { d in
            guard let i = d.items.firstIndex(where: { $0.id == itemID }) else { return }
            d.items[i].bookmark = fresh.bookmark
            d.items[i].path = fresh.path
            d.items[i].kind = fresh.kind
            d.items[i].originalName = fresh.originalName
            d.items[i].contentType = fresh.contentType
            d.items[i].byteSize = fresh.byteSize
        }
        missing.remove(itemID)
    }

    // MARK: Resolving bookmarks

    /// Resolves an item to a URL on disk, or nil if the original is gone.
    nonisolated static func resolve(_ item: DrawerItem) -> (url: URL?, refreshed: Data?) {
        guard let data = item.bookmark else { return (nil, nil) }
        var stale = false
        guard let url = try? URL(resolvingBookmarkData: data, options: [.withoutUI, .withoutMounting],
                                 relativeTo: nil, bookmarkDataIsStale: &stale) else {
            // Fall back to the last known path in case the bookmark itself broke.
            if let path = item.path, FileManager.default.fileExists(atPath: path) {
                return (URL(fileURLWithPath: path), nil)
            }
            return (nil, nil)
        }
        let path = url.path
        if path.contains("/.Trash/") || !FileManager.default.fileExists(atPath: path) { return (nil, nil) }
        let refreshed = stale ? try? url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil) : nil
        return (url, refreshed)
    }

    func url(for item: DrawerItem) -> URL? {
        if item.kind == .link { return item.link }
        return Self.resolve(item).url
    }

    /// Checks every file in a drawer off the main thread and updates `missing`.
    /// Bookmarks are refreshed when a file was moved or renamed.
    func refreshAvailability(of drawerID: UUID? = nil) {
        let drawers = drawerID.flatMap { id in library.drawers.filter { $0.id == id } } ?? library.drawers
        let items = drawers.flatMap { d in d.items.filter { $0.kind != .link }.map { (d.id, $0) } }
        guard !items.isEmpty else { return }
        Task { [weak self] in
            let result = await Task.detached(priority: .utility) { () -> (Set<UUID>, Set<UUID>, [(UUID, UUID, Data, String)]) in
                var gone = Set<UUID>()
                var found = Set<UUID>()
                var updates: [(UUID, UUID, Data, String)] = []
                for (drawerID, item) in items {
                    let resolved = DrawerStore.resolve(item)
                    if let url = resolved.url {
                        found.insert(item.id)
                        if let data = resolved.refreshed { updates.append((drawerID, item.id, data, url.path)) }
                        else if url.path != item.path, let data = item.bookmark { updates.append((drawerID, item.id, data, url.path)) }
                    } else {
                        gone.insert(item.id)
                    }
                }
                return (gone, found, updates)
            }.value
            guard let self else { return }
            self.missing.subtract(result.1)
            self.missing.formUnion(result.0)
            for (d, itemID, data, path) in result.2 {
                self.update(d) { drawer in
                    guard let i = drawer.items.firstIndex(where: { $0.id == itemID }) else { return }
                    drawer.items[i].bookmark = data
                    drawer.items[i].path = path
                }
            }
        }
    }

    /// Synchronous variant used when rendering previews.
    func refreshAvailabilityNow() {
        for d in library.drawers {
            for item in d.items where item.kind != .link {
                if Self.resolve(item).url == nil { missing.insert(item.id) } else { missing.remove(item.id) }
            }
        }
    }

    // MARK: Actions

    func open(_ item: DrawerItem) {
        guard let url = url(for: item) else { return }
        NSWorkspace.shared.open(url)
    }

    func reveal(_ item: DrawerItem) {
        guard item.kind != .link, let url = url(for: item) else { return }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    func copyPath(_ item: DrawerItem) {
        let text = item.kind == .link ? item.link?.absoluteString : url(for: item)?.path
        guard let text else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    func dragProvider(for item: DrawerItem) -> NSItemProvider {
        guard let url = url(for: item) else { return NSItemProvider() }
        let provider = NSItemProvider(object: url as NSURL)
        provider.suggestedName = item.name
        return provider
    }
}
