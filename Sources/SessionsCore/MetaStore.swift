import Foundation

public struct Meta: Codable, Equatable, Sendable {
    public var pinned = false
    public var name: String?

    public init(pinned: Bool = false, name: String? = nil) {
        (self.pinned, self.name) = (pinned, name)
    }
}

/// Pins and custom names, kept apart from Claude Code's own files.
public struct MetaStore: Sendable {
    private let file: URL
    private var entries: [String: Meta] = [:]

    public init(file: URL) {
        self.file = file
        guard let data = try? Data(contentsOf: file) else { return }
        do {
            entries = try JSONDecoder().decode([String: Meta].self, from: data)
        } catch {
            // Keep the unreadable file so the next save does not overwrite it.
            let aside = URL(fileURLWithPath: file.path + ".bad")
            try? FileManager.default.removeItem(at: aside)
            try? FileManager.default.moveItem(at: file, to: aside)
        }
    }

    public subscript(id: String) -> Meta { entries[id] ?? Meta() }

    public mutating func update(_ id: String, _ change: (inout Meta) -> Void) throws {
        var meta = self[id]
        change(&meta)
        entries[id] = meta == Meta() ? nil : meta
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(entries).write(to: file, options: .atomic)
    }
}
