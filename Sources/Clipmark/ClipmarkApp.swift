import SwiftUI
import AppKit
import Carbon.HIToolbox

@main
struct ClipmarkApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate

    var body: some Scene {
        MenuBarExtra("Clipmark", systemImage: "clipboard.fill") {
            Button("Open Clipmark  ⌘⇧V") { delegate.togglePanel() }
            Divider()
            Button(delegate.store.paused ? "Resume tracking" : "Pause tracking") {
                delegate.store.paused.toggle()
            }
            Button("Clear all…", role: .destructive) { delegate.store.clearAll() }
            Divider()
            Button("Quit Clipmark") { NSApp.terminate(nil) }
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let store = ClipStore()
    private var monitor: ClipboardMonitor!
    private var panel: NSPanel?
    private var hotKeyRef: EventHotKeyRef?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        monitor = ClipboardMonitor(store: store)
        monitor.start()
        registerHotKey()
    }

    // MARK: - Global hotkey ⌘⇧V

    private func registerHotKey() {
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                      eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, userData -> OSStatus in
            guard let userData else { return noErr }
            let delegate = Unmanaged<AppDelegate>.fromOpaque(userData).takeUnretainedValue()
            Task { @MainActor in delegate.togglePanel() }
            return noErr
        }, 1, &eventType, Unmanaged.passUnretained(self).toOpaque(), nil)

        let hotKeyID = EventHotKeyID(signature: OSType(0x434C_504D), id: 1) // "CLPM"
        RegisterEventHotKey(UInt32(kVK_ANSI_V),
                            UInt32(cmdKey | shiftKey),
                            hotKeyID,
                            GetApplicationEventTarget(),
                            0,
                            &hotKeyRef)
    }

    // MARK: - Panel

    func togglePanel() {
        if let panel, panel.isVisible {
            panel.orderOut(nil)
            return
        }
        let view = PanelView(store: store,
                             onPaste: { [weak self] item, plain in
                                 self?.paste(item, plainTextOnly: plain)
                             },
                             onClose: { [weak self] in self?.panel?.orderOut(nil) })
        let hosting = NSHostingView(rootView: view)
        hosting.frame = NSRect(x: 0, y: 0, width: 860, height: 420)

        let panel = NSPanel(contentRect: hosting.frame,
                            styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered,
                            defer: false)
        panel.contentView = hosting
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.backgroundColor = .clear
        panel.hasShadow = true
        if let screen = NSScreen.main {
            let frame = screen.visibleFrame
            panel.setFrameOrigin(NSPoint(x: frame.midX - 430, y: frame.midY - 160))
        }
        self.panel = panel
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }

    // MARK: - Paste

    private func paste(_ item: ClipItem, plainTextOnly: Bool) {
        panel?.orderOut(nil)
        let board = NSPasteboard.general
        board.clearContents()
        monitor.suppressNextChange = true

        if item.kind == .image, let url = store.imageURL(for: item),
           let image = NSImage(contentsOf: url) {
            board.writeObjects([image])
        } else {
            board.setString(item.text, forType: .string)
        }

        // Simulate ⌘V into the frontmost app. Needs Accessibility permission;
        // without it, the clip is still on the clipboard for a manual paste.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            let source = CGEventSource(stateID: .combinedSessionState)
            let keyDown = CGEvent(keyboardEventSource: source,
                                  virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: true)
            let keyUp = CGEvent(keyboardEventSource: source,
                                virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: false)
            keyDown?.flags = .maskCommand
            keyUp?.flags = .maskCommand
            keyDown?.post(tap: .cghidEventTap)
            keyUp?.post(tap: .cghidEventTap)
        }
    }
}
