import SwiftUI
import AppKit

struct PanelView: View {
    @ObservedObject var store: ClipStore
    var onPaste: (ClipItem, Bool) -> Void   // item, plainTextOnly
    var onClose: () -> Void

    @State private var query = ""
    @State private var selectedID: UUID?
    @FocusState private var searchFocused: Bool

    private var results: [ClipItem] { store.search(query) }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            if results.isEmpty {
                emptyState
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 12) {
                        ForEach(Array(results.enumerated()), id: \.element.id) { index, item in
                            ClipCard(item: item,
                                     store: store,
                                     shortcut: index < 9 ? index + 1 : nil,
                                     selected: item.id == selectedID)
                                .onTapGesture { select(item) }
                                .onTapGesture(count: 2) { onPaste(item, false) }
                        }
                    }
                    .padding(16)
                }
                .frame(height: 300)
            }
            Divider()
            footer
        }
        .frame(width: 860)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(.white.opacity(0.12)))
        .onAppear {
            searchFocused = true
            selectedID = results.first?.id
        }
        .onChange(of: query) { _, _ in selectedID = results.first?.id }
        .onKeyPress(.escape) { onClose(); return .handled }
        .onKeyPress(.return) {
            if let item = results.first(where: { $0.id == selectedID }) {
                onPaste(item, false)
            }
            return .handled
        }
        .onKeyPress(.leftArrow) { move(-1); return .handled }
        .onKeyPress(.rightArrow) { move(1); return .handled }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: "clipboard.fill")
                .foregroundStyle(.orange)
            Text("Clipmark").font(.headline)
            TextField("Search clipboard…", text: $query)
                .textFieldStyle(.roundedBorder)
                .focused($searchFocused)
            Text("⌘K").font(.caption).foregroundStyle(.secondary)
        }
        .padding(14)
    }

    private var footer: some View {
        HStack(spacing: 16) {
            Label("Paste", systemImage: "return")
            Text("⌘1–9 Quick paste")
            Text("P Pin")
            Spacer()
            Text("\(store.items.count) items · Stored locally")
            Text("Auto-clear in 30 days").foregroundStyle(.orange)
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "clipboard").font(.largeTitle).foregroundStyle(.secondary)
            Text(query.isEmpty ? "Copy something and it will show up here." : "No matches.")
                .foregroundStyle(.secondary)
        }
        .frame(height: 300)
    }

    private func select(_ item: ClipItem) { selectedID = item.id }

    private func move(_ delta: Int) {
        guard !results.isEmpty else { return }
        let current = results.firstIndex(where: { $0.id == selectedID }) ?? 0
        let next = min(max(current + delta, 0), results.count - 1)
        selectedID = results[next].id
    }
}

struct ClipCard: View {
    let item: ClipItem
    @ObservedObject var store: ClipStore
    let shortcut: Int?
    let selected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: item.kind.symbol)
                    .foregroundStyle(.orange)
                Text(item.kind.label).font(.subheadline.bold())
                Spacer()
                Button {
                    store.togglePin(item)
                } label: {
                    Image(systemName: item.pinned ? "pin.fill" : "pin")
                        .foregroundStyle(item.pinned ? .orange : .secondary)
                }
                .buttonStyle(.plain)
            }
            content
            Spacer()
            HStack {
                Text(item.sourceApp).lineLimit(1)
                Spacer()
                Text(item.createdAt, style: .relative)
                if let shortcut {
                    Text("⌘\(shortcut)")
                        .font(.caption2.bold())
                        .padding(.horizontal, 5).padding(.vertical, 2)
                        .background(.quaternary, in: RoundedRectangle(cornerRadius: 4))
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(width: 210, height: 268, alignment: .topLeading)
        .background(.background.opacity(0.6), in: RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(selected ? Color.orange : .white.opacity(0.1),
                              lineWidth: selected ? 2 : 1)
        )
        .contextMenu {
            Button(item.pinned ? "Unpin" : "Pin") { store.togglePin(item) }
            Button("Delete", role: .destructive) { store.delete(item) }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch item.kind {
        case .color:
            RoundedRectangle(cornerRadius: 10)
                .fill(Color(hex: item.preview) ?? .gray)
                .frame(height: 90)
            Text(item.preview).font(.system(.body, design: .monospaced))
        case .image:
            if let url = store.imageURL(for: item), let img = NSImage(contentsOf: url) {
                Image(nsImage: img)
                    .resizable().scaledToFill()
                    .frame(height: 130).clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }
            Text(item.preview).font(.caption).foregroundStyle(.secondary)
        case .code:
            Text(item.preview)
                .font(.system(.caption, design: .monospaced))
                .lineLimit(9)
                .frame(maxWidth: .infinity, alignment: .leading)
        case .link:
            Text(item.preview)
                .font(.callout)
                .foregroundStyle(.blue)
                .lineLimit(5)
        default:
            Text(item.preview)
                .font(.callout)
                .lineLimit(8)
        }
    }
}

extension Color {
    init?(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("#") { s.removeFirst() }
        guard let value = UInt64(s, radix: 16) else { return nil }
        let r, g, b: Double
        switch s.count {
        case 3:
            r = Double((value >> 8) & 0xF) / 15
            g = Double((value >> 4) & 0xF) / 15
            b = Double(value & 0xF) / 15
        case 6, 8:
            r = Double((value >> 16) & 0xFF) / 255
            g = Double((value >> 8) & 0xFF) / 255
            b = Double(value & 0xFF) / 255
        default:
            return nil
        }
        self.init(red: r, green: g, blue: b)
    }
}
