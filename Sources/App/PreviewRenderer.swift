import AppKit
import SwiftUI

/// `Cubby --render-previews <folder>` renders the real SwiftUI views with
/// sample files to PNGs. CI uses this to show what each build looks like.
@MainActor
enum PreviewRenderer {
    static func run(output: URL) async {
        let fm = FileManager.default
        try? fm.createDirectory(at: output, withIntermediateDirectories: true)

        let samples = fm.temporaryDirectory.appendingPathComponent("CubbySamples", isDirectory: true)
        try? fm.removeItem(at: samples)
        try? fm.createDirectory(at: samples, withIntermediateDirectories: true)
        let library = makeLibrary(in: samples)
        let store = DrawerStore(inMemory: library)
        store.refreshAvailabilityNow()
        let overlay = OverlayController(store: store)
        let model = DashboardModel()

        // Warm the thumbnail cache so renders aren't caught mid-load.
        for drawer in store.library.drawers {
            for item in drawer.items {
                guard let url = store.url(for: item), item.kind != .link else { continue }
                for size in [56.0, 34.0, 30.0] { _ = await ThumbnailCache.shared.thumbnail(for: url, size: size) }
            }
        }

        let drawers = store.library.drawers
        let work = drawers[1]
        let appearance = store.library.appearance

        func env<V: View>(_ v: V) -> some View {
            v.environmentObject(store).environmentObject(overlay)
        }

        await snapshot(env(DesktopPreview(appearance: appearance, drawers: drawers, hoveredDrawerID: drawers[2].id, width: 1440)),
                       size: CGSize(width: 1440, height: 900), dark: false, to: output.appendingPathComponent("1-overlay.png"))
        await snapshot(env(DesktopPreview(appearance: appearance, drawers: drawers, openDrawerID: work.id, width: 1440,
                                          previewSelection: work.items.first?.id)),
                       size: CGSize(width: 1440, height: 900), dark: false, to: output.appendingPathComponent("2-drawer-open.png"))

        store.update(work.id) { $0.layout = .list }
        var tinted = appearance
        tinted.tabStyle = .tinted
        await snapshot(env(DesktopPreview(appearance: tinted, drawers: store.library.drawers, openDrawerID: work.id, width: 1440)),
                       size: CGSize(width: 1440, height: 900), dark: true, to: output.appendingPathComponent("3-drawer-list-dark.png"))
        store.update(work.id) { $0.layout = .grid }

        for (name, section) in [("4-dashboard-overview", DashboardSection.overview),
                                ("5-dashboard-appearance", .appearance),
                                ("6-dashboard-drawer", .drawer(work.id)),
                                ("7-dashboard-behavior", .behavior)] {
            model.selection = section
            await snapshotWindow(env(DashboardView(model: model)), size: CGSize(width: 1180, height: 760),
                                 to: output.appendingPathComponent("\(name).png"))
        }

        try? fm.removeItem(at: samples)
    }

    // MARK: Rendering

    private static func snapshot<V: View>(_ view: V, size: CGSize, dark: Bool, to url: URL) async {
        let host = NSHostingView(rootView: view.frame(width: size.width, height: size.height))
        let window = NSWindow(contentRect: CGRect(origin: .zero, size: size), styleMask: [.borderless], backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        window.contentView = host
        window.orderFrontRegardless()
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        write(host, size: size, background: nil, to: url)
        window.orderOut(nil)
    }

    private static func snapshotWindow<V: View>(_ view: V, size: CGSize, to url: URL) async {
        let host = NSHostingController(rootView: view)
        host.sizingOptions = []
        let window = NSWindow(contentViewController: host)
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.appearance = NSAppearance(named: .aqua)
        window.setContentSize(size)
        window.setFrameOrigin(.zero)
        window.orderFrontRegardless()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let target = window.contentView?.superview ?? window.contentView!
        write(target, size: target.bounds.size, background: .windowBackgroundColor, to: url)
        window.orderOut(nil)
        window.contentViewController = nil
    }

    private static func write(_ view: NSView, size: CGSize, background: NSColor?, to url: URL) {
        view.layoutSubtreeIfNeeded()
        guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: rep)
        let image = NSImage(size: view.bounds.size)
        image.addRepresentation(rep)

        let out = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: rep.pixelsWide, pixelsHigh: rep.pixelsHigh,
                                   bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        out.size = view.bounds.size
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: out)
        if let background {
            background.setFill()
            NSRect(origin: .zero, size: view.bounds.size).fill()
        }
        image.draw(in: NSRect(origin: .zero, size: view.bounds.size))
        NSGraphicsContext.restoreGraphicsState()
        try? out.representation(using: .png, properties: [:])?.write(to: url)
    }

    // MARK: Sample data

    private static func makeLibrary(in dir: URL) -> Library {
        func file(_ name: String, _ write: (URL) -> Void) -> URL {
            let url = dir.appendingPathComponent(name)
            write(url)
            return url
        }
        let pitch = file("Pitch Deck v3.pdf") { pdf($0, title: "Pitch Deck", accent: .systemIndigo) }
        let invoice = file("Invoice-0423.pdf") { pdf($0, title: "Invoice 0423", accent: .systemRed) }
        let syllabus = file("Biology Syllabus.pdf") { pdf($0, title: "Biology 101", accent: .systemOrange) }
        let mood = file("Moodboard.png") { png($0, colors: [.systemYellow, .systemOrange, .systemPurple]) }
        let offsite = file("Team Offsite.png") { png($0, colors: [.systemTeal, .systemBlue, .systemGreen]) }
        let sunset = file("Sunset.jpg") { png($0, colors: [.systemPink, .systemOrange, .systemIndigo]) }
        let shot = file("Screenshot 4.12 PM.png") { png($0, colors: [.systemBlue, .white, .systemCyan]) }
        let notes = file("Meeting Notes.md") { try? "# Meeting notes\n\n- Launch on the 14th\n- Review the deck\n".write(to: $0, atomically: true, encoding: .utf8) }
        let budget = file("Budget 2027.csv") { try? "Item,Q1,Q2\nDesign,1200,1400\nAds,800,950\n".write(to: $0, atomically: true, encoding: .utf8) }
        let audio = file("Interview.m4a") { FileManager.default.createFile(atPath: $0.path, contents: Data()) }
        let movie = file("Demo Recording.mov") { FileManager.default.createFile(atPath: $0.path, contents: Data()) }
        let essay = file("Essay Draft.txt") { try? "The essay begins here.".write(to: $0, atomically: true, encoding: .utf8) }
        let brand = dir.appendingPathComponent("Brand Assets", isDirectory: true)
        try? FileManager.default.createDirectory(at: brand, withIntermediateDirectories: true)
        let contract = file("Contract Draft.docx") { FileManager.default.createFile(atPath: $0.path, contents: Data("x".utf8)) }

        func items(_ urls: [URL]) -> [DrawerItem] { urls.compactMap(DrawerStore.makeFileItem) }

        var drawers = Library.starter.drawers
        let day: TimeInterval = 86_400
        drawers[0].items = items([sunset, budget, essay])
        drawers[1].items = items([pitch, mood, brand, budget, shot]) +
            [DrawerItem(kind: .link, originalName: "Launch board", link: URL(string: "https://www.figma.com/file/launch"))] +
            items([movie, audio, contract, notes, offsite, invoice])
        drawers[1].collections = [DrawerCollection(name: "Q1 Launch"), DrawerCollection(name: "Invoices"), DrawerCollection(name: "Notes")]
        drawers[2].items = items([syllabus, essay])
        drawers[3].items = items([mood, offsite, sunset, shot])
        drawers[4].items = items([notes])
        for d in drawers.indices {
            for i in drawers[d].items.indices {
                drawers[d].items[i].addedAt = Date().addingTimeInterval(-Double(i) * day * 0.6 - Double(d) * 3600)
            }
        }
        // The contract's original is gone, so it shows as missing.
        try? FileManager.default.removeItem(at: contract)
        return Library(drawers: drawers)
    }

    private static func pdf(_ url: URL, title: String, accent: NSColor) {
        var box = CGRect(x: 0, y: 0, width: 612, height: 792)
        guard let ctx = CGContext(url as CFURL, mediaBox: &box, nil) else { return }
        ctx.beginPDFPage(nil)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        accent.setFill()
        NSRect(x: 0, y: 690, width: 612, height: 102).fill()
        (title as NSString).draw(at: NSPoint(x: 48, y: 720), withAttributes: [.font: NSFont.boldSystemFont(ofSize: 40), .foregroundColor: NSColor.white])
        NSColor(white: 0.85, alpha: 1).setFill()
        for i in 0..<16 {
            NSRect(x: 48, y: 630 - i * 34, width: [500, 470, 510, 380][i % 4], height: 12).fill()
        }
        NSGraphicsContext.restoreGraphicsState()
        ctx.endPDFPage()
        ctx.closePDF()
    }

    private static func png(_ url: URL, colors: [NSColor]) {
        let size = NSSize(width: 640, height: 440)
        let image = NSImage(size: size)
        image.lockFocus()
        NSGradient(colors: colors)?.draw(in: NSRect(origin: .zero, size: size), angle: -35)
        NSColor.white.withAlphaComponent(0.85).setFill()
        NSBezierPath(ovalIn: NSRect(x: 430, y: 280, width: 90, height: 90)).fill()
        image.unlockFocus()
        guard let tiff = image.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
              let data = rep.representation(using: url.pathExtension == "jpg" ? .jpeg : .png, properties: [:]) else { return }
        try? data.write(to: url)
    }
}
