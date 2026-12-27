import AppKit
import SessionsCore
import SwiftUI

@main
struct ClaudeSessionsApp: App {
    var body: some Scene {
        Window("Claude Sessions", id: "main") {
            ContentView().frame(minWidth: 640, minHeight: 400)
        }
    }
}

@MainActor @Observable
final class Model {
    var sessions: [Session] = []
    var query = ""
    var error: String?
    var showTemporary = false
    var loading = false
    private var meta = MetaStore(file: URL.applicationSupportDirectory.appending(path: "ClaudeSessions/meta.json"))

    func reload() async {
        loading = true
        let root = FileManager.default.homeDirectoryForCurrentUser.appending(path: ".claude/projects")
        sessions = await Task.detached { loadSessions(root: root) }.value
        loading = false
    }

    func title(_ s: Session) -> String { meta[s.id].name ?? s.title }
    func isPinned(_ s: Session) -> Bool { meta[s.id].pinned }

    func visible(pinned: Bool) -> [Session] {
        sessions.filter { s in
            isPinned(s) == pinned
                && (pinned || showTemporary || !s.cwd.hasPrefix("/private/tmp/"))
                && (query.isEmpty || [title(s), s.title, s.cwd, s.id].contains { $0.localizedCaseInsensitiveContains(query) })
        }
    }

    func update(_ s: Session, _ change: (inout Meta) -> Void) {
        do { try meta.update(s.id, change) } catch { self.error = "Could not save: \(error.localizedDescription)" }
    }

    func copy(_ s: Session) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(resumeCommand(s), forType: .string)
    }

    /// Opens Terminal through a .command file, which needs no Automation permission.
    func resume(_ s: Session) {
        var isFolder: ObjCBool = false
        guard FileManager.default.fileExists(atPath: s.cwd, isDirectory: &isFolder), isFolder.boolValue else {
            error = "The folder \(s.cwd) no longer exists. Recreate it to resume this session."
            return
        }
        let script = FileManager.default.temporaryDirectory.appending(path: "resume-\(s.id).command")
        do {
            try "#!/bin/zsh -il\nrm -f -- \"$0\"\n\(resumeCommand(s))\nexec zsh -il\n"
                .write(to: script, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: script.path)
            if !NSWorkspace.shared.open(script) { error = "Could not open Terminal. Use Copy instead." }
        } catch {
            self.error = error.localizedDescription
        }
    }
}

struct ContentView: View {
    @State private var model = Model()
    @State private var renaming: Session?
    @State private var newName = ""

    var body: some View {
        List {
            section("Pinned", model.visible(pinned: true))
            section("All sessions", model.visible(pinned: false))
        }
        .overlay {
            if model.loading && model.sessions.isEmpty { ProgressView("Reading sessions…") }
            else if model.sessions.isEmpty { ContentUnavailableView("No sessions found", systemImage: "terminal") }
        }
        .searchable(text: $model.query, prompt: "Title, folder or session ID")
        .toolbar {
            Toggle("Temporary folders", systemImage: "clock.badge.questionmark", isOn: $model.showTemporary)
                .help("Show sessions that ran in /private/tmp")
            Button("Refresh", systemImage: "arrow.clockwise") { Task { await model.reload() } }
        }
        .task { await model.reload() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            Task { await model.reload() }
        }
        .alert("Rename session", isPresented: .constant(renaming != nil), presenting: renaming) { s in
            TextField("Name (empty restores the original)", text: $newName)
            Button("Save") {
                let name = newName.trimmingCharacters(in: .whitespaces)
                model.update(s) { $0.name = name.isEmpty ? nil : name }
                renaming = nil
            }
            Button("Cancel", role: .cancel) { renaming = nil }
        }
        .alert("Claude Sessions", isPresented: .constant(model.error != nil)) {
            Button("OK") { model.error = nil }
        } message: {
            Text(model.error ?? "")
        }
    }

    @ViewBuilder
    private func section(_ name: String, _ sessions: [Session]) -> some View {
        if !sessions.isEmpty {
            Section(name) { ForEach(sessions) { row($0) } }
        }
    }

    private func row(_ s: Session) -> some View {
        HStack(spacing: 12) {
            Button {
                model.update(s) { $0.pinned.toggle() }
            } label: {
                Image(systemName: model.isPinned(s) ? "pin.fill" : "pin")
            }
            .buttonStyle(.borderless)
            .help(model.isPinned(s) ? "Unpin" : "Pin")

            VStack(alignment: .leading, spacing: 2) {
                Text(model.title(s)).font(.headline).lineLimit(1)
                Text("\((s.cwd as NSString).abbreviatingWithTildeInPath) · \(s.lastActive.formatted(.relative(presentation: .named)))")
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                Text(s.id).font(.caption2.monospaced()).foregroundStyle(.tertiary).textSelection(.enabled)
            }
            Spacer()
            Button("Copy", systemImage: "doc.on.doc") { model.copy(s) }.help("Copy the resume command")
            Button("Resume", systemImage: "play.fill") { model.resume(s) }
        }
        .padding(.vertical, 4)
        .contextMenu {
            Button("Rename…") { newName = model.title(s); renaming = s }
        }
    }
}
