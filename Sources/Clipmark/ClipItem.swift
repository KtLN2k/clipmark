import Foundation

enum ClipKind: String, Codable {
    case text, link, color, code, email, image, file

    var label: String {
        switch self {
        case .text: return "Text"
        case .link: return "Link"
        case .color: return "Color"
        case .code: return "Code"
        case .email: return "Email"
        case .image: return "Image"
        case .file: return "File"
        }
    }

    var symbol: String {
        switch self {
        case .text: return "doc.text"
        case .link: return "link"
        case .color: return "paintpalette"
        case .code: return "chevron.left.forwardslash.chevron.right"
        case .email: return "envelope"
        case .image: return "photo"
        case .file: return "folder"
        }
    }
}

struct ClipItem: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var kind: ClipKind
    var text: String
    var sourceApp: String
    var sourceBundleID: String?
    var createdAt: Date = Date()
    var pinned: Bool = false
    /// For images/files: path relative to the app support folder.
    var assetPath: String?

    var preview: String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? kind.label : trimmed
    }
}

enum ClipClassifier {
    static func classify(_ raw: String) -> ClipKind {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.range(of: #"^#(?:[0-9a-fA-F]{3}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$"#, options: .regularExpression) != nil {
            return .color
        }
        if s.range(of: #"^[^@\s]+@[^@\s]+\.[^@\s]+$"#, options: .regularExpression) != nil {
            return .email
        }
        if let url = URL(string: s), let scheme = url.scheme,
           ["http", "https"].contains(scheme), url.host != nil, !s.contains(" ") {
            return .link
        }
        let codeHints = ["func ", "function ", "import ", "const ", "let ", "var ",
                         "class ", "def ", "return ", "=>", "</", "{", "};", "();"]
        let lines = s.split(separator: "\n")
        if lines.count >= 2, codeHints.contains(where: { s.contains($0) }) {
            return .code
        }
        return .text
    }

    /// Patterns that should never be stored: API keys, tokens, card numbers.
    static func looksSensitive(_ raw: String) -> Bool {
        let patterns = [
            #"sk-[A-Za-z0-9]{20,}"#,                 // OpenAI-style keys
            #"gh[pousr]_[A-Za-z0-9]{20,}"#,          // GitHub tokens
            #"AKIA[0-9A-Z]{16}"#,                    // AWS access keys
            #"xox[baprs]-[A-Za-z0-9-]{10,}"#,        // Slack tokens
            #"-----BEGIN [A-Z ]*PRIVATE KEY-----"#,  // private keys
            #"\b(?:\d[ -]?){13,16}\b"#               // card-like numbers
        ]
        return patterns.contains {
            raw.range(of: $0, options: .regularExpression) != nil
        }
    }
}
