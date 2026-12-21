import Foundation
import AppKit

@MainActor
final class ClipStore: ObservableObject {
    @Published private(set) var items: [ClipItem] = []
    @Published var paused = false

    private let maxItems = 500
    private let retentionDays = 30

    /// Apps whose copies are never recorded (password managers & co).
    private let ignoredBundleIDs: Set<String> = [
        "com.1password.1password",
        "com.agilebits.onepassword7",
        "com.bitwarden.desktop",
        "com.apple.keychainaccess",
        "org.keepassxc.keepassxc",
        "com.lastpass.LastPass",
        "me.proton.pass"
    ]

    private var supportDir: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("Clipmark", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private var storeFile: URL { supportDir.appendingPathComponent("clips.json") }

    init() { load() }

    // MARK: - Recording

    func record(text: String, sourceApp: String, bundleID: String?) {
        guard !paused else { return }
        if let bundleID, ignoredBundleIDs.contains(bundleID) { return }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if ClipClassifier.looksSensitive(trimmed) { return }
        if items.first?.text == text { return } // consecutive duplicate

        let item = ClipItem(kind: ClipClassifier.classify(text),
                            text: text,
                            sourceApp: sourceApp,
                            sourceBundleID: bundleID)
        items.insert(item, at: 0)
        trim()
        save()
    }

    func recordImage(_ image: NSImage, sourceApp: String, bundleID: String?) {
        guard !paused else { return }
        if let bundleID, ignoredBundleIDs.contains(bundleID) { return }
        guard let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:]) else { return }
        let name = "img-\(UUID().uuidString).png"
        let url = supportDir.appendingPathComponent(name)
        guard (try? png.write(to: url)) != nil else { return }
        let size = image.size
        let item = ClipItem(kind: .image,
                            text: "Image \(Int(size.width))×\(Int(size.height))",
                            sourceApp: sourceApp,
                            sourceBundleID: bundleID,
                            assetPath: name)
        items.insert(item, at: 0)
        trim()
        save()
    }

    // MARK: - Actions

    func togglePin(_ item: ClipItem) {
        guard let i = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[i].pinned.toggle()
        sort()
        save()
    }

    func delete(_ item: ClipItem) {
        if let path = item.assetPath {
            try? FileManager.default.removeItem(at: supportDir.appendingPathComponent(path))
        }
        items.removeAll { $0.id == item.id }
        save()
    }

    func clearAll() {
        for item in items {
            if let path = item.assetPath {
                try? FileManager.default.removeItem(at: supportDir.appendingPathComponent(path))
            }
        }
        items = []
        save()
    }

    func imageURL(for item: ClipItem) -> URL? {
        guard let path = item.assetPath else { return nil }
        return supportDir.appendingPathComponent(path)
    }

    func search(_ query: String) -> [ClipItem] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return items }
        return items.filter {
            $0.text.lowercased().contains(q)
                || $0.sourceApp.lowercased().contains(q)
                || $0.kind.label.lowercased().contains(q)
        }
    }

    // MARK: - Persistence

    private func sort() {
        items.sort {
            if $0.pinned != $1.pinned { return $0.pinned }
            return $0.createdAt > $1.createdAt
        }
    }

    private func trim() {
        let cutoff = Calendar.current.date(byAdding: .day, value: -retentionDays, to: Date()) ?? Date()
        items.removeAll { !$0.pinned && $0.createdAt < cutoff }
        if items.count > maxItems {
            let pinned = items.filter(\.pinned)
            let rest = Array(items.filter { !$0.pinned }.prefix(max(0, maxItems - pinned.count)))
            items = pinned + rest
            sort()
        }
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(items) else { return }
        try? data.write(to: storeFile, options: .atomic)
    }

    private func load() {
        guard let data = try? Data(contentsOf: storeFile),
              let decoded = try? JSONDecoder().decode([ClipItem].self, from: data) else { return }
        items = decoded
        trim()
    }
}
