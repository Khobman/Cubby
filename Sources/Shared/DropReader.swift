import AppKit
import UniformTypeIdentifiers

/// Reads file and web URLs out of drag-and-drop item providers.
enum DropReader {
    static let types: [UTType] = [.fileURL, .url]

    private final class Box { var urls: [URL] = [] }

    static func read(_ providers: [NSItemProvider], completion: @escaping ([URL]) -> Void) {
        let group = DispatchGroup()
        let box = Box()
        let lock = NSLock()
        for provider in providers where provider.canLoadObject(ofClass: URL.self) {
            group.enter()
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                if let url {
                    lock.lock(); box.urls.append(url); lock.unlock()
                }
                group.leave()
            }
        }
        group.notify(queue: .main) { completion(box.urls) }
    }
}
