import AppKit
import QuickLookThumbnailing
import SwiftUI
import UniformTypeIdentifiers

/// Small, bounded thumbnail cache. Thumbnails are generated lazily by
/// Quick Look at the size they're shown and evicted under memory pressure,
/// so a big drawer doesn't hold big images in RAM.
@MainActor
final class ThumbnailCache {
    static let shared = ThumbnailCache()
    private let cache = NSCache<NSString, NSImage>()

    private init() {
        cache.countLimit = 300
        cache.totalCostLimit = 24 * 1024 * 1024 // ~24 MB of decoded pixels at most
    }

    func cached(_ url: URL, size: CGFloat) -> NSImage? {
        cache.object(forKey: key(url, size))
    }

    func thumbnail(for url: URL, size: CGFloat) async -> NSImage {
        let k = key(url, size)
        if let hit = cache.object(forKey: k) { return hit }
        let scale = NSScreen.main?.backingScaleFactor ?? 2
        let request = QLThumbnailGenerator.Request(fileAt: url, size: CGSize(width: size, height: size),
                                                   scale: scale, representationTypes: .all)
        let image: NSImage
        if let rep = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request) {
            image = rep.nsImage
        } else {
            image = NSWorkspace.shared.icon(forFile: url.path)
        }
        let pixels = Int(size * scale * size * scale * 4)
        cache.setObject(image, forKey: k, cost: pixels)
        return image
    }

    func purge() { cache.removeAllObjects() }

    private func key(_ url: URL, _ size: CGFloat) -> NSString { "\(Int(size))|\(url.path)" as NSString }
}

/// Shows a Quick Look thumbnail for an item, or a fitting icon.
struct ItemThumbnail: View {
    let item: DrawerItem
    let size: CGFloat
    var missing = false
    var tint: Color = .accentColor
    @EnvironmentObject private var store: DrawerStore
    @State private var image: NSImage?

    var body: some View {
        Group {
            if item.kind == .link {
                RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
                    .fill(tint.opacity(0.13))
                    .overlay(Image(systemName: "globe").font(.system(size: size * 0.42, weight: .regular)).foregroundStyle(tint))
                    .frame(width: size * 0.86, height: size * 0.86)
            } else if let image {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .shadow(color: .black.opacity(isPhotoLike ? 0.18 : 0), radius: 1, y: 0.5)
            } else {
                Image(nsImage: fallbackIcon)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            }
        }
        .frame(width: size, height: size)
        .saturation(missing ? 0 : 1)
        .opacity(missing ? 0.45 : 1)
        .task(id: item.path) { await load() }
    }

    private var isPhotoLike: Bool {
        guard let id = item.contentType, let type = UTType(id) else { return false }
        return type.conforms(to: .image) || type.conforms(to: .movie)
    }

    private var fallbackIcon: NSImage {
        if let id = item.contentType, let type = UTType(id) { return NSWorkspace.shared.icon(for: type) }
        return NSWorkspace.shared.icon(for: item.kind == .folder ? .folder : .data)
    }

    private func load() async {
        guard item.kind != .link, !missing, let url = store.url(for: item) else { return }
        if let hit = ThumbnailCache.shared.cached(url, size: size) { image = hit; return }
        image = await ThumbnailCache.shared.thumbnail(for: url, size: size)
    }
}
