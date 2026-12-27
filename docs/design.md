# Claude Sessions — design (approved 2026-12-27)

**Why:** after a restart, running Claude Code sessions are gone and finding their IDs in history is slow.

**Goal:** a native SwiftUI Mac app that lists every session and resumes one in a click.

- List from `~/.claude/projects/*/<id>.jsonl`: title, project folder, last active; newest first; search.
- Resume: open Terminal in the session folder and run `claude --resume <id>`. Also copy that command.
- Pin and rename, stored in the app's own file.

**Non-goals:** adding IDs by hand, editing or deleting transcripts, changing `cleanupPeriodDays`, syncing.

**Approaches:** auto-list (picked); manual ID notebook (only holds what was saved in time); shell script (not an app).
