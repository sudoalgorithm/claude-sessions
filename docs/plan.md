# Claude Sessions Implementation Plan

**Spec:** design.md. **Stack:** Swift package, SwiftUI, Swift Testing, macOS 14+, no dependencies.
**Execution:** in this session (small app, three dependent tasks).

## Constraints
- Transcripts are read-only. Only `~/.claude/projects/*/<uuid>.jsonl` (no subagent files).
- Title: last custom-title, else last ai-title, else last agent-name, else first user text, else "Untitled".
- Folder: first `cwd` in the file (that is where `--resume` finds the session).
- Pins and names: `~/Library/Application Support/ClaudeSessions/meta.json`.

## Review Focus
1. Folder with spaces or quotes: command stays correctly quoted.
2. Half-written last line (killed by restart): session still listed.
3. File with no user message: hidden.
4. Folder no longer exists: resume says so instead of running elsewhere.
5. Corrupt meta.json: app still lists sessions and keeps the bad file aside.

## Tasks
1. `Sources/SessionsCore`: `Session`, `parseSession(_ url: URL) -> Session?`, `loadSessions(root: URL) -> [Session]`, `resumeCommand(_ s: Session) -> String`; tests first (focus 1-3).
2. `MetaStore` (pin, rename, save, load); tests first (focus 5).
3. `Sources/ClaudeSessions`: SwiftUI list, search, copy, open in Terminal (focus 4); `build.sh` makes `ClaudeSessions.app`; run it on the real data.
