# macOS Claude Code Session Manager — Design

**Date:** 2026-05-11
**Status:** Approved (ready for implementation plan)

## 1. Purpose

A minimalist native macOS application to browse Claude Code projects and view their sessions. Read-only: the app never modifies anything under `~/.claude/projects/`.

It answers two questions quickly:

- Which projects has Claude Code been used in?
- For a given project, what sessions exist and what was discussed in each?

## 2. Non-goals (YAGNI)

- No editing, deleting, exporting, or renaming sessions.
- No launching Claude Code / Terminal / iTerm from the app.
- No iCloud sync, settings panel, telemetry, or analytics/cost reporting.
- No tool-use / thinking-block rendering (transcripts show user + assistant text only).
- No MCP, hooks, or settings inspection.

## 3. Stack & target

- **Platform:** macOS 26 (Tahoe) minimum deployment target.
- **Toolchain:** Xcode 26, Swift 6 with strict concurrency.
- **UI:** SwiftUI only (no AppKit bridging in v1).
- **State:** Observation framework (`@Observable`) for view models. No Combine, no `ObservableObject`.
- **Dependencies:** None. Standard library + Foundation only.
- **Distribution:** Local build for personal use. Unsigned developer build is acceptable.

## 4. Data source

Claude Code stores sessions on disk at:

```
~/.claude/projects/<encoded-cwd>/<session-uuid>.jsonl
```

Where `<encoded-cwd>` is the absolute project path with `/` replaced by `-` (leading `-` kept). Example:

```
-Users-alice-Code-myproject  ↔  /Users/alice/Code/myproject
```

Each `.jsonl` file contains one JSON event per line. Relevant event shapes (other types are ignored):

- `type: "user"` — `{ message: { role: "user", content: <string|array> }, timestamp, sessionId, cwd, gitBranch, version }`
- `type: "assistant"` — `{ message: { role: "assistant", content: <array of blocks>, model }, timestamp, ... }`
- Other types (`file-history-snapshot`, `attachment`, `summary`, etc.) — parsed for metadata only (timestamps, version, gitBranch); not rendered.

Assistant `content` is an array of typed blocks. v1 renders only `text` blocks; `tool_use`, `tool_result`, and `thinking` blocks are skipped.

## 5. Architecture (MVVM, clean separation)

```
SessionManager/
├── App/
│   ├── SessionManagerApp.swift          @main, WindowGroup
│   └── RootView.swift                   NavigationSplitView container
├── Models/
│   ├── Project.swift
│   ├── Session.swift
│   ├── SessionEvent.swift               JSONL line decoder
│   └── Message.swift
├── Services/                            pure, no UI imports
│   ├── ProjectsRepository.swift         enumerate ~/.claude/projects/
│   ├── SessionIndexer.swift             cheap metadata scan per .jsonl
│   ├── SessionParser.swift              full streaming parse → [Message]
│   ├── DirectoryWatcher.swift           DispatchSource + AsyncStream
│   └── PathDecoder.swift                "-Users-..." ↔ "/Users/..."
├── ViewModels/
│   ├── ProjectsListVM.swift
│   ├── SessionsListVM.swift
│   └── TranscriptVM.swift
├── Views/
│   ├── ProjectsListView.swift
│   ├── SessionsListView.swift
│   ├── TranscriptView.swift
│   └── Components/
│       ├── ProjectRow.swift
│       ├── SessionRow.swift
│       └── MessageBubble.swift
└── Tests/
    ├── ServicesTests/                   parser + indexer + path decoder
    ├── ViewModelsTests/                 filter, sort, search logic
    └── Fixtures/                        sample .jsonl files
```

**Rules:**
- Views only read VM state and forward intents (button taps, search text). No business logic.
- VMs hold `@Observable` state and call services. No SwiftUI imports in VMs.
- Services are stateless or hold caches only; they never touch UI types.
- Models are plain `Sendable` structs.

## 6. Models

```swift
struct Project: Identifiable, Sendable, Hashable {
    let id: String              // encoded directory name
    let decodedPath: String     // "/Users/alice/Code/myproject"
    let displayName: String     // last path component, e.g. "yori"
    let sessionCount: Int
    let lastModifiedAt: Date
}

struct Session: Identifiable, Sendable, Hashable {
    let id: UUID                // session UUID from filename
    let fileURL: URL
    let startedAt: Date
    let lastModifiedAt: Date
    let messageCount: Int       // user + assistant text messages only
    let model: String?          // last seen assistant model id
    let gitBranch: String?
    let claudeVersion: String?
    let firstUserMessagePreview: String  // truncated to ~120 chars
}

struct Message: Identifiable, Sendable, Hashable {
    let id: UUID
    let role: Role              // .user | .assistant
    let text: String            // concatenated text blocks
    let timestamp: Date
}
```

## 7. Services

### ProjectsRepository
- `listProjects() async throws -> [Project]`
- Reads `~/.claude/projects/`, filters to directories, builds `Project` per directory.
- `sessionCount` and `lastModifiedAt` come from a directory enumeration counting `*.jsonl` files and taking max `contentModificationDate`.

### SessionIndexer
- `index(projectDir: URL) async throws -> [Session]`
- For each `.jsonl` file in the project directory:
  - Filename → `id` (UUID).
  - `startedAt` ← first event with a `timestamp`.
  - `lastModifiedAt` ← file mtime.
  - `messageCount`, `firstUserMessagePreview` ← stream lines, count user+assistant events, capture first user `text`.
  - `model`, `gitBranch`, `claudeVersion` ← last observed value while streaming.
- Uses `FileHandle` line iteration to avoid loading large files into memory.

### SessionParser
- `parse(_ url: URL) -> AsyncThrowingStream<Message, Error>`
- Streams JSONL → decodes each line as `SessionEvent` → emits `Message` for user/assistant text events only.
- Multi-block assistant content is joined with `\n\n`.

### DirectoryWatcher
- Wraps `DispatchSource.makeFileSystemObjectSource(fileDescriptor:eventMask:.write, queue:)` on a given directory.
- Exposes `AsyncStream<Void>` with **250 ms debounce** to coalesce rapid bursts.
- One watcher on `~/.claude/projects/` (for project add/remove) plus one on the currently selected project's directory (for session changes). Detached when the selection changes.

### PathDecoder
- `decode("-Users-alice-Code-myproject") -> "/Users/alice/Code/myproject"`
- Reverse: `encode(_:)`.
- Simple `/` ↔ `-` substitution. Leading `-` represents leading `/`. Documented assumption: project paths in Claude Code don't legitimately contain `-` ambiguity vs `/` — we accept this lossy decoding and use the result for **display only**.

## 8. ViewModels

### ProjectsListVM
- State: `projects: [Project]`, `filterText: String`, `sortMode: SortMode`, `selectedProjectID: String?`.
- Actions: `refresh()`, `setFilter(_)`, `setSort(_)`.
- Derived: filtered + sorted projects.

### SessionsListVM
- Owned per selected project. State: `sessions: [Session]`, `searchText: String`, `sortMode: SortMode`, `selectedSessionID: UUID?`, `transcriptCache: [UUID: [Message]]`.
- `searchText` matches against `firstUserMessagePreview` and, if a session has been opened at least once, its cached transcript text.
- Sorts: last-modified (default) | message-count, asc/desc.

### TranscriptVM
- State: `messages: [Message]`, `loadingState: .idle | .loading | .loaded | .error(Error)`.
- `load(_ session: Session)` consumes the parser stream and appends messages incrementally; updates `SessionsListVM.transcriptCache` on completion.

## 9. UI

Three-column `NavigationSplitView` with `.sidebar` styling. System fonts, default tints, no custom chrome.

**Column 1 — Projects (≈220 pt)**
- Search field bound to `filterText`.
- Sort menu in toolbar.
- List of `ProjectRow`: `displayName` (primary) + `sessionCount · relative date` (secondary).

**Column 2 — Sessions (≈320 pt)**
- Search field bound to `searchText`.
- Sort menu in toolbar.
- List of `SessionRow`: first-message preview (primary), then `relative date · N msgs · branch`.

**Column 3 — Transcript (flexible)**
- Header: model · git branch · message count · started-at.
- Scrollable list of `MessageBubble` (alternating alignment / subtle background to differentiate user vs assistant). Selectable text via `.textSelection(.enabled)`.
- Empty state when no session selected.

System light/dark mode is followed automatically (no manual toggle).

## 10. Live refresh

- `DirectoryWatcher` on `~/.claude/projects/` → triggers `ProjectsListVM.refresh()`.
- `DirectoryWatcher` on the selected project directory → triggers `SessionsListVM.refresh()`.
- Refreshes diff against existing state and patch rather than replacing whole arrays (preserves selection and scroll position).
- Watchers run on a background queue; VM updates hop to `@MainActor`.

## 11. Error handling

- Filesystem errors surface as inline empty-state messages ("Couldn't read ~/.claude/projects: <reason>"). No alerts.
- Malformed JSONL lines are skipped silently (Claude Code occasionally writes events the app doesn't model). Parser logs a debug message but does not fail the session.
- A session that fails entirely shows an error state in the transcript pane with the file path and underlying error.

## 12. Testing

- **Service tests:** `SessionParser` (golden fixtures: empty file, malformed lines, multi-block assistant, very long line); `SessionIndexer` (counts + previews); `PathDecoder` (round-trip); `ProjectsRepository` (against temp dir).
- **VM tests:** filter/sort/search behavior with in-memory fakes of the services.
- No UI tests in v1.
- Test target uses Swift Testing (`@Test`, `#expect`) rather than XCTest.

## 13. Out-of-scope candidates for v2

(Not built now — listed so the architecture can absorb them later without rework.)

- Tool-use / thinking block rendering.
- Cost / token usage summary per session.
- Export session as Markdown.
- Launch Claude Code in Terminal/iTerm for a selected project.
- Pin / favorite projects.
- Full-text search across **all** projects (not just within one).
