# SessionManager

A minimalist macOS app for browsing your Claude Code projects and reading session transcripts.

It reads `~/.claude/projects/` and never writes to it.

## Features

- Three-column layout: **Projects → Sessions → Transcript**
- Filter projects, search sessions
- Sort by last modified or message/session count
- Live refresh — new sessions appear as Claude Code writes them
- Loading spinner while indexing
- Follows system light/dark mode

## Requirements

- macOS 26 (Tahoe) or later
- Xcode 26 / Swift 6.2 to build

## Build & run

```bash
swift run -c release SessionManager
```

Or open `Package.swift` in Xcode and hit ⌘R.

## Tests

```bash
swift test
```

27 unit tests covering the parser, indexer, repository, path decoder, and all three view models.

## Architecture

MVVM, no third-party dependencies.

```
Sources/SessionManager/
├── App/             SessionManagerApp, RootView
├── Models/          Project, Session, Message, SessionEvent
├── Services/        ProjectsRepository, SessionIndexer, SessionParser,
│                    DirectoryWatcher, PathDecoder
├── ViewModels/      ProjectsListVM, SessionsListVM, TranscriptVM  (@Observable)
└── Views/           ProjectsListView, SessionsListView, TranscriptView,
                     Components/ (ProjectRow, SessionRow, MessageBubble)
```

- Services are pure and testable — they don't import SwiftUI.
- View models are `@MainActor` `@Observable` and don't import SwiftUI either.
- Views are thin and forward intent (selection, search text) to view models.
- The JSONL parser streams line-by-line so large session files don't blow memory.
- The filesystem watcher uses `DispatchSource.makeFileSystemObjectSource` with a 250 ms debounce.

## Limitations

- Read-only. No editing, deleting, exporting, or launching sessions.
- Renders only user/assistant text. Tool-use blocks, thinking blocks, and attachments are skipped.
- Lossy decoding of project directory names (the encoding is `/` ↔ `-`, so paths containing `-` are ambiguous). The decoded path is shown for display only.

## License

MIT
