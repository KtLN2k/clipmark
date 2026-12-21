import AppKit

/// Watches NSPasteboard for changes and records them into the store.
@MainActor
final class ClipboardMonitor {
    private let store: ClipStore
    private var timer: Timer?
    private var lastChangeCount: Int
    /// Set while Clipmark itself writes to the pasteboard (paste action),
    /// so we don't record our own paste as a new clip.
    var suppressNextChange = false

    init(store: ClipStore) {
        self.store = store
        self.lastChangeCount = NSPasteboard.general.changeCount
    }

    func start() {
        timer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    private func tick() {
        let board = NSPasteboard.general
        guard board.changeCount != lastChangeCount else { return }
        lastChangeCount = board.changeCount
        if suppressNextChange {
            suppressNextChange = false
            return
        }

        let front = NSWorkspace.shared.frontmostApplication
        let appName = front?.localizedName ?? "Unknown"
        let bundleID = front?.bundleIdentifier

        if let image = NSImage(pasteboard: board) {
            store.recordImage(image, sourceApp: appName, bundleID: bundleID)
            return
        }
        if let text = board.string(forType: .string) {
            store.record(text: text, sourceApp: appName, bundleID: bundleID)
        }
    }
}
