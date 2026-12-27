import Foundation
import Testing
@testable import SessionsCore

private let id = "7908acaa-01de-4813-a5ba-7095f509ce17"

private func tempDir() throws -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

private func transcript(_ lines: [String], name: String = id) throws -> URL {
    let url = try tempDir().appendingPathComponent("\(name).jsonl")
    try lines.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
    return url
}

private let user = #"{"type":"user","cwd":"/tmp/a","message":{"role":"user","content":"fix the bug"}}"#

@Test func readsIdFolderAndFirstPrompt() throws {
    let s = try #require(parseSession(transcript([user])))
    #expect(s.id == id)
    #expect(s.cwd == "/tmp/a")
    #expect(s.title == "fix the bug")
}

@Test func customTitleBeatsAiTitle() throws {
    let s = try #require(parseSession(transcript([
        user,
        #"{"type":"custom-title","customTitle":"Mine"}"#,
        #"{"type":"ai-title","aiTitle":"Robot"}"#,
    ])))
    #expect(s.title == "Mine")
}

@Test func halfWrittenLastLineIsIgnored() throws {
    let s = parseSession(try transcript([user, #"{"type":"ai-title","aiTi"#]))
    #expect(s?.title == "fix the bug")
}

@Test func hidesFilesWithoutUserMessageOrUUIDName() throws {
    #expect(parseSession(try transcript([#"{"type":"mode","cwd":"/tmp/a"}"#])) == nil)
    #expect(parseSession(try transcript([user], name: "agent-abc")) == nil)
}

@Test func quotesAwkwardFolders() {
    let s = Session(id: id, cwd: "/tmp/it's here", title: "t", lastActive: .now)
    #expect(resumeCommand(s) == #"cd '/tmp/it'\''s here' && claude --resume "# + id)
}

@Test func loadsNewestFirst() throws {
    let root = try tempDir()
    let project = root.appendingPathComponent("-tmp-a")
    try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
    let ids = [id, "be21016e-35ea-4d16-ab8e-3dd1015188fd"]
    for (i, name) in ids.enumerated() {
        let file = project.appendingPathComponent("\(name).jsonl")
        try user.write(to: file, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes(
            [.modificationDate: Date(timeIntervalSince1970: Double(1000 + i))], ofItemAtPath: file.path)
    }
    #expect(loadSessions(root: root).map(\.id) == ids.reversed())
}

@Test func metaSurvivesReload() throws {
    let file = try tempDir().appendingPathComponent("sub/meta.json")
    var store = MetaStore(file: file)
    try store.update(id) { $0.pinned = true; $0.name = "Keycloak" }
    #expect(MetaStore(file: file)[id] == Meta(pinned: true, name: "Keycloak"))
}

@Test func corruptMetaIsSetAside() throws {
    let file = try tempDir().appendingPathComponent("meta.json")
    try "nonsense".write(to: file, atomically: true, encoding: .utf8)
    #expect(MetaStore(file: file)[id] == Meta())
    #expect(FileManager.default.fileExists(atPath: file.path + ".bad"))
}
