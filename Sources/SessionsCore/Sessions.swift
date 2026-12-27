import Foundation

public struct Session: Identifiable, Hashable, Sendable {
    public let id: String
    public let cwd: String
    public let title: String
    public let lastActive: Date

    public init(id: String, cwd: String, title: String, lastActive: Date) {
        (self.id, self.cwd, self.title, self.lastActive) = (id, cwd, title, lastActive)
    }
}

/// Title records, best first, as (record type, field holding the text).
private let titleKinds = [("custom-title", "customTitle"), ("ai-title", "aiTitle"), ("agent-name", "agentName")]
private let titlePrefixes = titleKinds.map { Data("{\"type\":\"\($0.0)\"".utf8) }

private func object(_ line: Data) -> [String: Any]? {
    (try? JSONSerialization.jsonObject(with: line)) as? [String: Any]
}

private func promptText(_ record: [String: Any]) -> String? {
    let content = (record["message"] as? [String: Any])?["content"]
    let text = content as? String
        ?? (content as? [[String: Any]])?.compactMap { $0["text"] as? String }.first
    // Text starting with "<" is injected by Claude Code (command wrappers, reminders).
    guard let line = text?.trimmingCharacters(in: .whitespacesAndNewlines), !line.hasPrefix("<"),
          let first = line.split(separator: "\n").first else { return nil }
    return String(first.prefix(100))
}

public func parseSession(_ url: URL) -> Session? {
    let id = url.deletingPathExtension().lastPathComponent
    guard UUID(uuidString: id) != nil,
          let data = try? Data(contentsOf: url, options: .mappedIfSafe) else { return nil }

    var cwd: String?
    var prompt: String?
    var hasUser = false
    var titles: [String?] = [nil, nil, nil]
    let userMarker = Data(#""type":"user""#.utf8)
    let cwdMarker = Data(#""cwd":""#.utf8)

    for line in data.split(separator: UInt8(ascii: "\n")) {
        if let kind = titlePrefixes.firstIndex(where: { line.starts(with: $0) }) {
            if let text = object(line)?[titleKinds[kind].1] as? String { titles[kind] = text }
        } else if (cwd == nil && line.range(of: cwdMarker) != nil)
                    || (prompt == nil && line.range(of: userMarker) != nil),
                  let record = object(line) {
            cwd = cwd ?? record["cwd"] as? String
            if record["type"] as? String == "user", record["isMeta"] as? Bool != true {
                hasUser = true
                prompt = prompt ?? promptText(record)
            }
        }
    }

    guard hasUser, let cwd else { return nil }
    let modified = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
    return Session(id: id, cwd: cwd, title: titles.compactMap { $0 }.first ?? prompt ?? "Untitled",
                   lastActive: modified ?? .distantPast)
}

/// Sessions under `root` (normally ~/.claude/projects), newest first.
public func loadSessions(root: URL) -> [Session] {
    let files = FileManager.default
    let projects = (try? files.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
    return projects
        .flatMap { (try? files.contentsOfDirectory(at: $0, includingPropertiesForKeys: nil)) ?? [] }
        .filter { $0.pathExtension == "jsonl" }
        .compactMap(parseSession)
        .sorted { $0.lastActive > $1.lastActive }
}

public func shellQuote(_ text: String) -> String {
    "'" + text.replacingOccurrences(of: "'", with: #"'\''"#) + "'"
}

public func resumeCommand(_ session: Session) -> String {
    "cd \(shellQuote(session.cwd)) && claude --resume \(session.id)"
}
