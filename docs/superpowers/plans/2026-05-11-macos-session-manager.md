# macOS Claude Code Session Manager — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a minimalist, read-only native macOS app that browses `~/.claude/projects/` and shows Claude Code session transcripts, following MVVM with `@Observable` view models.

**Architecture:** SwiftUI three-column `NavigationSplitView`. Pure-Swift services parse JSONL session files and watch the filesystem; `@Observable` view models bridge to the views. No third-party dependencies; no tool-use / thinking block rendering in v1.

**Tech Stack:** Swift 6 (strict concurrency), SwiftUI, Observation framework, Foundation `DispatchSource` for file watching, Swift Testing for tests, Swift Package Manager as the build system (the package is openable in Xcode 26; `swift run` launches the app for personal use).

**Reference spec:** `docs/superpowers/specs/2026-05-11-macos-session-manager-design.md`

**Conventions used throughout this plan:**
- Working directory: `~/Code/session-manager` (already a git repo).
- All paths in this plan are **relative to that working directory** unless absolute.
- TDD: write the failing test, see it fail, implement, see it pass, commit.
- Commit after every task. Use Conventional Commits prefixes (`chore:`, `feat:`, `test:`, `refactor:`).
- Run `swift build` before each commit to ensure the package compiles.
- Run `swift test` to run the unit-test suite.

---

## File map (locked in before tasks)

```
.
├── Package.swift                                    Task 1
├── .gitignore                                       Task 1
├── Sources/SessionManager/
│   ├── App/
│   │   ├── SessionManagerApp.swift                  Task 12
│   │   └── RootView.swift                           Task 12
│   ├── Models/
│   │   ├── Project.swift                            Task 2
│   │   ├── Session.swift                            Task 2
│   │   ├── Message.swift                            Task 2
│   │   └── SessionEvent.swift                       Task 4
│   ├── Services/
│   │   ├── PathDecoder.swift                        Task 3
│   │   ├── SessionParser.swift                      Task 5
│   │   ├── SessionIndexer.swift                     Task 6
│   │   ├── ProjectsRepository.swift                 Task 7
│   │   └── DirectoryWatcher.swift                   Task 8
│   ├── ViewModels/
│   │   ├── ProjectsListVM.swift                     Task 9
│   │   ├── SessionsListVM.swift                     Task 10
│   │   └── TranscriptVM.swift                       Task 11
│   └── Views/
│       ├── ProjectsListView.swift                   Task 13
│       ├── SessionsListView.swift                   Task 14
│       ├── TranscriptView.swift                     Task 15
│       └── Components/
│           ├── ProjectRow.swift                     Task 13
│           ├── SessionRow.swift                     Task 14
│           └── MessageBubble.swift                  Task 15
└── Tests/SessionManagerTests/
    ├── PathDecoderTests.swift                       Task 3
    ├── SessionEventTests.swift                      Task 4
    ├── SessionParserTests.swift                     Task 5
    ├── SessionIndexerTests.swift                    Task 6
    ├── ProjectsRepositoryTests.swift                Task 7
    ├── ProjectsListVMTests.swift                    Task 9
    ├── SessionsListVMTests.swift                    Task 10
    ├── TranscriptVMTests.swift                      Task 11
    └── Fixtures/
        ├── simple.jsonl                             Task 5
        ├── malformed.jsonl                          Task 5
        └── empty.jsonl                              Task 5
```

---

### Task 1: Bootstrap the SwiftPM package

**Files:**
- Create: `Package.swift`
- Create: `.gitignore`
- Create: `Sources/SessionManager/App/.gitkeep` (placeholder so directory is tracked)
- Create: `Tests/SessionManagerTests/.gitkeep`

- [ ] **Step 1: Write `Package.swift`**

```swift
// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "SessionManager",
    platforms: [.macOS(.v26)],
    products: [
        .executable(name: "SessionManager", targets: ["SessionManager"])
    ],
    targets: [
        .executableTarget(
            name: "SessionManager",
            path: "Sources/SessionManager",
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        ),
        .testTarget(
            name: "SessionManagerTests",
            dependencies: ["SessionManager"],
            path: "Tests/SessionManagerTests",
            resources: [.copy("Fixtures")],
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        )
    ]
)
```

- [ ] **Step 2: Write `.gitignore`**

```
.DS_Store
.build/
.swiftpm/
*.xcodeproj
.vscode/
```

- [ ] **Step 3: Create directory placeholders so empty dirs are committed**

Run:

```bash
mkdir -p Sources/SessionManager/{App,Models,Services,ViewModels,Views/Components}
mkdir -p Tests/SessionManagerTests/Fixtures
touch Sources/SessionManager/App/.gitkeep Tests/SessionManagerTests/Fixtures/.gitkeep
```

- [ ] **Step 4: Verify the empty package builds**

Run: `swift build`
Expected: `error: Source files for target SessionManager should be located under .../Sources/SessionManager` OR a `no sources` warning — that's fine, we just want SwiftPM to recognize the layout. If you see `error: failed to resolve dependencies`, stop and fix.

Workaround if SwiftPM refuses to build an empty target: create a temporary stub.

```bash
printf "// placeholder\n" > Sources/SessionManager/App/_placeholder.swift
swift build
```

Expected after stub: build succeeds. Delete the stub afterward:

```bash
rm Sources/SessionManager/App/_placeholder.swift
```

- [ ] **Step 5: Commit**

```bash
git add Package.swift .gitignore Sources Tests
git commit -m "chore: bootstrap SessionManager Swift package"
```

---

### Task 2: Domain models — `Project`, `Session`, `Message`, `Role`

**Files:**
- Create: `Sources/SessionManager/Models/Project.swift`
- Create: `Sources/SessionManager/Models/Session.swift`
- Create: `Sources/SessionManager/Models/Message.swift`

- [ ] **Step 1: Write `Project.swift`**

```swift
import Foundation

struct Project: Identifiable, Sendable, Hashable {
    let id: String
    let decodedPath: String
    let displayName: String
    let sessionCount: Int
    let lastModifiedAt: Date
}
```

- [ ] **Step 2: Write `Session.swift`**

```swift
import Foundation

struct Session: Identifiable, Sendable, Hashable {
    let id: UUID
    let fileURL: URL
    let startedAt: Date
    let lastModifiedAt: Date
    let messageCount: Int
    let model: String?
    let gitBranch: String?
    let claudeVersion: String?
    let firstUserMessagePreview: String
}
```

- [ ] **Step 3: Write `Message.swift`**

```swift
import Foundation

enum Role: String, Sendable, Hashable, Codable {
    case user
    case assistant
}

struct Message: Identifiable, Sendable, Hashable {
    let id: UUID
    let role: Role
    let text: String
    let timestamp: Date
}
```

- [ ] **Step 4: Build to confirm models compile**

Run: `swift build`
Expected: success (target may still emit "no @main" warning — that's OK until Task 12).

- [ ] **Step 5: Commit**

```bash
git add Sources/SessionManager/Models
git commit -m "feat(models): add Project, Session, Message, Role"
```

---

### Task 3: `PathDecoder` service (TDD)

**Files:**
- Create: `Sources/SessionManager/Services/PathDecoder.swift`
- Test: `Tests/SessionManagerTests/PathDecoderTests.swift`

- [ ] **Step 1: Write the failing tests**

```swift
import Testing
@testable import SessionManager

struct PathDecoderTests {
    @Test func decodesLeadingDashToSlash() {
        #expect(PathDecoder.decode("-Users-alice-Code-myproject") == "/Users/alice/Code/myproject")
    }

    @Test func decodesRootOnlyName() {
        #expect(PathDecoder.decode("-") == "/")
    }

    @Test func decodeReturnsInputUnchangedWhenNoLeadingDash() {
        // Defensive: we still hand back something readable.
        #expect(PathDecoder.decode("relative-name") == "relative/name")
    }

    @Test func displayNameIsLastPathComponent() {
        #expect(PathDecoder.displayName(forEncoded: "-Users-alice-Code-myproject") == "yori")
    }

    @Test func displayNameFallsBackToEncodedWhenEmpty() {
        #expect(PathDecoder.displayName(forEncoded: "-") == "/")
    }
}
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `swift test --filter PathDecoderTests`
Expected: compile error — `PathDecoder` not defined.

- [ ] **Step 3: Implement `PathDecoder.swift`**

```swift
import Foundation

enum PathDecoder {
    /// Decodes a Claude Code project directory name (e.g. "-Users-foo-bar")
    /// into its absolute path representation ("/Users/foo/bar").
    /// This is a lossy mapping (paths containing literal "-" are indistinguishable
    /// from "/"). Use the decoded path for display only.
    static func decode(_ encoded: String) -> String {
        encoded.replacingOccurrences(of: "-", with: "/")
    }

    /// Returns the last path component of the decoded path, suitable as a
    /// short display label. Falls back to the decoded string if there is none.
    static func displayName(forEncoded encoded: String) -> String {
        let decoded = decode(encoded)
        let trimmed = decoded.hasSuffix("/") && decoded.count > 1
            ? String(decoded.dropLast())
            : decoded
        let last = (trimmed as NSString).lastPathComponent
        return last.isEmpty ? decoded : last
    }
}
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `swift test --filter PathDecoderTests`
Expected: all 5 tests pass.

- [ ] **Step 5: Commit**

```bash
git add Sources/SessionManager/Services/PathDecoder.swift Tests/SessionManagerTests/PathDecoderTests.swift
git commit -m "feat(services): add PathDecoder with tests"
```

---

### Task 4: `SessionEvent` decoding (TDD)

The JSONL files contain heterogeneous event types. We model only what we need and ignore the rest.

**Files:**
- Create: `Sources/SessionManager/Models/SessionEvent.swift`
- Test: `Tests/SessionManagerTests/SessionEventTests.swift`

- [ ] **Step 1: Write the failing tests**

```swift
import Testing
import Foundation
@testable import SessionManager

struct SessionEventTests {
    @Test func decodesUserTextMessage() throws {
        let json = #"""
        {"type":"user","timestamp":"2026-04-27T04:58:25.595Z","sessionId":"S","cwd":"/x","gitBranch":"main","version":"2.1.119","message":{"role":"user","content":"hello"}}
        """#
        let event = try SessionEvent.decode(line: json)
        #expect(event?.kind == .userMessage)
        #expect(event?.text == "hello")
        #expect(event?.gitBranch == "main")
        #expect(event?.version == "2.1.119")
    }

    @Test func decodesAssistantTextBlocks() throws {
        let json = #"""
        {"type":"assistant","timestamp":"2026-04-27T04:59:00Z","message":{"role":"assistant","model":"claude-opus-4-7","content":[{"type":"text","text":"hi"},{"type":"text","text":"there"}]}}
        """#
        let event = try SessionEvent.decode(line: json)
        #expect(event?.kind == .assistantMessage)
        #expect(event?.text == "hi\n\nthere")
        #expect(event?.model == "claude-opus-4-7")
    }

    @Test func skipsAssistantNonTextBlocks() throws {
        let json = #"""
        {"type":"assistant","timestamp":"2026-04-27T04:59:00Z","message":{"role":"assistant","content":[{"type":"tool_use","id":"x","name":"Bash","input":{}},{"type":"text","text":"only this"}]}}
        """#
        let event = try SessionEvent.decode(line: json)
        #expect(event?.text == "only this")
    }

    @Test func decodesUnknownTypeAsMetadata() throws {
        let json = #"""
        {"type":"file-history-snapshot","timestamp":"2026-04-27T04:58:25.595Z","version":"2.1.119"}
        """#
        let event = try SessionEvent.decode(line: json)
        #expect(event?.kind == .other)
        #expect(event?.text == nil)
        #expect(event?.version == "2.1.119")
    }

    @Test func malformedLineReturnsNil() throws {
        #expect(try SessionEvent.decode(line: "not json at all") == nil)
        #expect(try SessionEvent.decode(line: "") == nil)
    }
}
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `swift test --filter SessionEventTests`
Expected: compile error — `SessionEvent` not defined.

- [ ] **Step 3: Implement `SessionEvent.swift`**

```swift
import Foundation

struct SessionEvent: Sendable {
    enum Kind: Sendable {
        case userMessage
        case assistantMessage
        case other
    }

    let kind: Kind
    let timestamp: Date?
    let text: String?
    let model: String?
    let gitBranch: String?
    let version: String?

    static func decode(line: String) throws -> SessionEvent? {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let data = trimmed.data(using: .utf8) else {
            return nil
        }
        guard let raw = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }

        let type = raw["type"] as? String ?? ""
        let timestamp = (raw["timestamp"] as? String).flatMap(Self.iso8601.date(from:))
        let gitBranch = raw["gitBranch"] as? String
        let version = raw["version"] as? String

        switch type {
        case "user":
            let text = Self.extractUserText(from: raw["message"])
            return SessionEvent(
                kind: .userMessage,
                timestamp: timestamp,
                text: text,
                model: nil,
                gitBranch: gitBranch,
                version: version
            )
        case "assistant":
            let message = raw["message"] as? [String: Any]
            let model = message?["model"] as? String
            let text = Self.extractAssistantText(from: message)
            return SessionEvent(
                kind: .assistantMessage,
                timestamp: timestamp,
                text: text,
                model: model,
                gitBranch: gitBranch,
                version: version
            )
        default:
            return SessionEvent(
                kind: .other,
                timestamp: timestamp,
                text: nil,
                model: nil,
                gitBranch: gitBranch,
                version: version
            )
        }
    }

    private static let iso8601: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private static func extractUserText(from message: Any?) -> String? {
        guard let message = message as? [String: Any] else { return nil }
        if let str = message["content"] as? String { return str }
        if let blocks = message["content"] as? [[String: Any]] {
            return collectText(from: blocks)
        }
        return nil
    }

    private static func extractAssistantText(from message: [String: Any]?) -> String? {
        guard let blocks = message?["content"] as? [[String: Any]] else { return nil }
        let text = collectText(from: blocks)
        return text.isEmpty ? nil : text
    }

    private static func collectText(from blocks: [[String: Any]]) -> String {
        let parts: [String] = blocks.compactMap { block in
            guard (block["type"] as? String) == "text",
                  let text = block["text"] as? String else { return nil }
            return text
        }
        return parts.joined(separator: "\n\n")
    }
}
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `swift test --filter SessionEventTests`
Expected: all 5 tests pass.

- [ ] **Step 5: Commit**

```bash
git add Sources/SessionManager/Models/SessionEvent.swift Tests/SessionManagerTests/SessionEventTests.swift
git commit -m "feat(models): add SessionEvent decoder for user/assistant/other"
```

---

### Task 5: `SessionParser` — streaming JSONL → `Message` (TDD)

**Files:**
- Create: `Sources/SessionManager/Services/SessionParser.swift`
- Test: `Tests/SessionManagerTests/SessionParserTests.swift`
- Test: `Tests/SessionManagerTests/Fixtures/simple.jsonl`
- Test: `Tests/SessionManagerTests/Fixtures/malformed.jsonl`
- Test: `Tests/SessionManagerTests/Fixtures/empty.jsonl`

- [ ] **Step 1: Write fixture `simple.jsonl`**

(Three lines: one snapshot, one user, one assistant.)

```
{"type":"file-history-snapshot","timestamp":"2026-04-27T04:58:25.000Z"}
{"type":"user","timestamp":"2026-04-27T04:58:26.000Z","message":{"role":"user","content":"hello"}}
{"type":"assistant","timestamp":"2026-04-27T04:58:27.000Z","message":{"role":"assistant","model":"claude-opus-4-7","content":[{"type":"text","text":"hi there"}]}}
```

- [ ] **Step 2: Write fixture `malformed.jsonl`**

```
not json
{"type":"user","timestamp":"2026-04-27T04:58:26.000Z","message":{"role":"user","content":"hello"}}
{broken
```

- [ ] **Step 3: Write fixture `empty.jsonl`**

(A zero-byte file. Create with `: > Tests/SessionManagerTests/Fixtures/empty.jsonl`.)

- [ ] **Step 4: Write the failing tests**

```swift
import Testing
import Foundation
@testable import SessionManager

struct SessionParserTests {
    private func fixtureURL(_ name: String) -> URL {
        Bundle.module.url(forResource: name, withExtension: nil, subdirectory: "Fixtures")!
    }

    @Test func parsesSimpleFixtureIntoTwoMessages() async throws {
        let url = fixtureURL("simple.jsonl")
        var messages: [Message] = []
        for try await message in SessionParser.parse(url) {
            messages.append(message)
        }
        #expect(messages.count == 2)
        #expect(messages[0].role == .user)
        #expect(messages[0].text == "hello")
        #expect(messages[1].role == .assistant)
        #expect(messages[1].text == "hi there")
    }

    @Test func skipsMalformedLines() async throws {
        let url = fixtureURL("malformed.jsonl")
        var messages: [Message] = []
        for try await message in SessionParser.parse(url) {
            messages.append(message)
        }
        #expect(messages.count == 1)
        #expect(messages[0].text == "hello")
    }

    @Test func handlesEmptyFile() async throws {
        let url = fixtureURL("empty.jsonl")
        var messages: [Message] = []
        for try await message in SessionParser.parse(url) {
            messages.append(message)
        }
        #expect(messages.isEmpty)
    }
}
```

- [ ] **Step 5: Run tests to verify they fail**

Run: `swift test --filter SessionParserTests`
Expected: compile error — `SessionParser` not defined.

- [ ] **Step 6: Implement `SessionParser.swift`**

```swift
import Foundation

enum SessionParser {
    /// Streams a JSONL Claude Code session file as user/assistant `Message`s,
    /// skipping events that aren't text-bearing user or assistant turns.
    /// Malformed lines are skipped silently.
    static func parse(_ url: URL) -> AsyncThrowingStream<Message, Error> {
        AsyncThrowingStream { continuation in
            Task.detached {
                do {
                    let handle = try FileHandle(forReadingFrom: url)
                    defer { try? handle.close() }
                    for try await line in handle.bytes.lines {
                        guard let event = try? SessionEvent.decode(line: line) else { continue }
                        guard let text = event.text, !text.isEmpty else { continue }
                        let role: Role
                        switch event.kind {
                        case .userMessage: role = .user
                        case .assistantMessage: role = .assistant
                        case .other: continue
                        }
                        let message = Message(
                            id: UUID(),
                            role: role,
                            text: text,
                            timestamp: event.timestamp ?? .distantPast
                        )
                        continuation.yield(message)
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
        }
    }
}
```

- [ ] **Step 7: Run tests to verify they pass**

Run: `swift test --filter SessionParserTests`
Expected: all 3 tests pass.

- [ ] **Step 8: Commit**

```bash
git add Sources/SessionManager/Services/SessionParser.swift Tests/SessionManagerTests/SessionParserTests.swift Tests/SessionManagerTests/Fixtures
git commit -m "feat(services): add streaming SessionParser with fixtures"
```

---

### Task 6: `SessionIndexer` — cheap metadata scan (TDD)

**Files:**
- Create: `Sources/SessionManager/Services/SessionIndexer.swift`
- Test: `Tests/SessionManagerTests/SessionIndexerTests.swift`

- [ ] **Step 1: Write the failing tests**

```swift
import Testing
import Foundation
@testable import SessionManager

struct SessionIndexerTests {
    @Test func indexesSimpleFixture() async throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }

        let sessionID = UUID()
        let file = tmp.appendingPathComponent("\(sessionID.uuidString).jsonl")
        let lines = [
            #"{"type":"user","timestamp":"2026-04-27T04:58:26.000Z","gitBranch":"main","version":"2.1.119","message":{"role":"user","content":"first message preview"}}"#,
            #"{"type":"assistant","timestamp":"2026-04-27T04:58:27.000Z","message":{"role":"assistant","model":"claude-opus-4-7","content":[{"type":"text","text":"reply"}]}}"#
        ]
        try lines.joined(separator: "\n").write(to: file, atomically: true, encoding: .utf8)

        let sessions = try await SessionIndexer.index(projectDir: tmp)
        #expect(sessions.count == 1)
        let session = sessions[0]
        #expect(session.id == sessionID)
        #expect(session.messageCount == 2)
        #expect(session.firstUserMessagePreview == "first message preview")
        #expect(session.model == "claude-opus-4-7")
        #expect(session.gitBranch == "main")
        #expect(session.claudeVersion == "2.1.119")
    }

    @Test func ignoresNonJsonlFiles() async throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }
        try "not a session".write(
            to: tmp.appendingPathComponent("readme.txt"),
            atomically: true, encoding: .utf8
        )
        let sessions = try await SessionIndexer.index(projectDir: tmp)
        #expect(sessions.isEmpty)
    }

    @Test func truncatesLongPreview() async throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }
        let long = String(repeating: "a", count: 500)
        let line = #"{"type":"user","timestamp":"2026-04-27T04:58:26.000Z","message":{"role":"user","content":"\#(long)"}}"#
        let file = tmp.appendingPathComponent("\(UUID().uuidString).jsonl")
        try line.write(to: file, atomically: true, encoding: .utf8)

        let sessions = try await SessionIndexer.index(projectDir: tmp)
        #expect(sessions.count == 1)
        #expect(sessions[0].firstUserMessagePreview.count <= 120)
    }
}
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `swift test --filter SessionIndexerTests`
Expected: compile error — `SessionIndexer` not defined.

- [ ] **Step 3: Implement `SessionIndexer.swift`**

```swift
import Foundation

enum SessionIndexer {
    static let previewLimit = 120

    static func index(projectDir: URL) async throws -> [Session] {
        let fm = FileManager.default
        guard let entries = try? fm.contentsOfDirectory(
            at: projectDir,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        var sessions: [Session] = []
        for url in entries where url.pathExtension == "jsonl" {
            if let session = try await indexSession(at: url) {
                sessions.append(session)
            }
        }
        return sessions
    }

    private static func indexSession(at url: URL) async throws -> Session? {
        let uuidPart = url.deletingPathExtension().lastPathComponent
        guard let id = UUID(uuidString: uuidPart) else { return nil }

        let attrs = try FileManager.default.attributesOfItem(atPath: url.path)
        let mtime = (attrs[.modificationDate] as? Date) ?? Date()

        var startedAt: Date?
        var firstUserPreview: String?
        var messageCount = 0
        var lastModel: String?
        var lastBranch: String?
        var lastVersion: String?

        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        for try await line in handle.bytes.lines {
            guard let event = try? SessionEvent.decode(line: line) else { continue }
            if startedAt == nil, let ts = event.timestamp { startedAt = ts }
            if let branch = event.gitBranch { lastBranch = branch }
            if let version = event.version { lastVersion = version }
            switch event.kind {
            case .userMessage:
                if let text = event.text, !text.isEmpty {
                    messageCount += 1
                    if firstUserPreview == nil {
                        firstUserPreview = String(text.prefix(previewLimit))
                    }
                }
            case .assistantMessage:
                if let text = event.text, !text.isEmpty {
                    messageCount += 1
                    if let model = event.model { lastModel = model }
                }
            case .other:
                continue
            }
        }

        return Session(
            id: id,
            fileURL: url,
            startedAt: startedAt ?? mtime,
            lastModifiedAt: mtime,
            messageCount: messageCount,
            model: lastModel,
            gitBranch: lastBranch,
            claudeVersion: lastVersion,
            firstUserMessagePreview: firstUserPreview ?? "(no user message yet)"
        )
    }
}
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `swift test --filter SessionIndexerTests`
Expected: all 3 tests pass.

- [ ] **Step 5: Commit**

```bash
git add Sources/SessionManager/Services/SessionIndexer.swift Tests/SessionManagerTests/SessionIndexerTests.swift
git commit -m "feat(services): add SessionIndexer for cheap session metadata"
```

---

### Task 7: `ProjectsRepository` — enumerate `~/.claude/projects/` (TDD)

**Files:**
- Create: `Sources/SessionManager/Services/ProjectsRepository.swift`
- Test: `Tests/SessionManagerTests/ProjectsRepositoryTests.swift`

- [ ] **Step 1: Write the failing tests**

```swift
import Testing
import Foundation
@testable import SessionManager

struct ProjectsRepositoryTests {
    @Test func listsDirectoriesWithSessionCounts() async throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }

        let projA = tmp.appendingPathComponent("-Users-foo-projA")
        let projB = tmp.appendingPathComponent("-Users-foo-projB")
        try FileManager.default.createDirectory(at: projA, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: projB, withIntermediateDirectories: true)
        try "".write(to: projA.appendingPathComponent("\(UUID().uuidString).jsonl"),
                     atomically: true, encoding: .utf8)
        try "".write(to: projA.appendingPathComponent("\(UUID().uuidString).jsonl"),
                     atomically: true, encoding: .utf8)
        try "".write(to: projB.appendingPathComponent("\(UUID().uuidString).jsonl"),
                     atomically: true, encoding: .utf8)

        let repo = ProjectsRepository(rootDirectory: tmp)
        let projects = try await repo.listProjects()
        #expect(projects.count == 2)
        let byID = Dictionary(uniqueKeysWithValues: projects.map { ($0.id, $0) })
        #expect(byID["-Users-foo-projA"]?.sessionCount == 2)
        #expect(byID["-Users-foo-projB"]?.sessionCount == 1)
        #expect(byID["-Users-foo-projA"]?.displayName == "projA")
        #expect(byID["-Users-foo-projA"]?.decodedPath == "/Users/foo/projA")
    }

    @Test func returnsEmptyWhenRootMissing() async throws {
        let bogus = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let repo = ProjectsRepository(rootDirectory: bogus)
        let projects = try await repo.listProjects()
        #expect(projects.isEmpty)
    }
}
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `swift test --filter ProjectsRepositoryTests`
Expected: compile error — `ProjectsRepository` not defined.

- [ ] **Step 3: Implement `ProjectsRepository.swift`**

```swift
import Foundation

struct ProjectsRepository: Sendable {
    let rootDirectory: URL

    /// Default points at `~/.claude/projects/`.
    static var `default`: ProjectsRepository {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return ProjectsRepository(rootDirectory: home.appendingPathComponent(".claude/projects", isDirectory: true))
    }

    func listProjects() async throws -> [Project] {
        let fm = FileManager.default
        guard fm.fileExists(atPath: rootDirectory.path),
              let entries = try? fm.contentsOfDirectory(
                at: rootDirectory,
                includingPropertiesForKeys: [.isDirectoryKey, .contentModificationDateKey],
                options: [.skipsHiddenFiles])
        else { return [] }

        var result: [Project] = []
        for url in entries {
            let isDir = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            guard isDir else { continue }
            let id = url.lastPathComponent
            let (count, mtime) = sessionCountAndMTime(in: url)
            result.append(
                Project(
                    id: id,
                    decodedPath: PathDecoder.decode(id),
                    displayName: PathDecoder.displayName(forEncoded: id),
                    sessionCount: count,
                    lastModifiedAt: mtime
                )
            )
        }
        return result
    }

    private func sessionCountAndMTime(in dir: URL) -> (Int, Date) {
        let fm = FileManager.default
        guard let entries = try? fm.contentsOfDirectory(
            at: dir,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else { return (0, .distantPast) }
        var count = 0
        var latest: Date = .distantPast
        for url in entries where url.pathExtension == "jsonl" {
            count += 1
            if let m = try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate,
               m > latest {
                latest = m
            }
        }
        return (count, latest)
    }
}
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `swift test --filter ProjectsRepositoryTests`
Expected: both tests pass.

- [ ] **Step 5: Commit**

```bash
git add Sources/SessionManager/Services/ProjectsRepository.swift Tests/SessionManagerTests/ProjectsRepositoryTests.swift
git commit -m "feat(services): add ProjectsRepository"
```

---

### Task 8: `DirectoryWatcher` (no unit tests — FS event timing is flaky in CI)

We rely on this in the live-refresh path. We'll smoke-test it in Task 16 end-to-end.

**Files:**
- Create: `Sources/SessionManager/Services/DirectoryWatcher.swift`

- [ ] **Step 1: Implement `DirectoryWatcher.swift`**

```swift
import Foundation

/// Watches a directory for any write-class change and exposes a debounced
/// AsyncStream that ticks once per burst (250ms quiescence).
final class DirectoryWatcher: @unchecked Sendable {
    private let url: URL
    private let queue = DispatchQueue(label: "DirectoryWatcher", qos: .utility)
    private var source: DispatchSourceFileSystemObject?
    private var fd: Int32 = -1

    let events: AsyncStream<Void>
    private let continuation: AsyncStream<Void>.Continuation
    private var debounceItem: DispatchWorkItem?

    init(url: URL) {
        self.url = url
        var continuation: AsyncStream<Void>.Continuation!
        self.events = AsyncStream { continuation = $0 }
        self.continuation = continuation
    }

    deinit { stop() }

    func start() {
        guard source == nil else { return }
        let fd = open(url.path, O_EVTONLY)
        guard fd >= 0 else { return }
        self.fd = fd
        let src = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .extend, .rename, .delete],
            queue: queue
        )
        src.setEventHandler { [weak self] in self?.scheduleDebouncedTick() }
        src.setCancelHandler { [weak self] in
            guard let self else { return }
            if self.fd >= 0 { close(self.fd) }
            self.fd = -1
        }
        src.resume()
        self.source = src
    }

    func stop() {
        source?.cancel()
        source = nil
        continuation.finish()
    }

    private func scheduleDebouncedTick() {
        debounceItem?.cancel()
        let item = DispatchWorkItem { [weak self] in
            self?.continuation.yield()
        }
        debounceItem = item
        queue.asyncAfter(deadline: .now() + .milliseconds(250), execute: item)
    }
}
```

- [ ] **Step 2: Confirm it builds**

Run: `swift build`
Expected: success.

- [ ] **Step 3: Commit**

```bash
git add Sources/SessionManager/Services/DirectoryWatcher.swift
git commit -m "feat(services): add debounced DirectoryWatcher"
```

---

### Task 9: `ProjectsListVM` (TDD)

**Files:**
- Create: `Sources/SessionManager/ViewModels/ProjectsListVM.swift`
- Test: `Tests/SessionManagerTests/ProjectsListVMTests.swift`

- [ ] **Step 1: Write the failing tests**

```swift
import Testing
import Foundation
@testable import SessionManager

@MainActor
struct ProjectsListVMTests {
    private func sample(_ name: String, count: Int, daysAgo: Int) -> Project {
        Project(
            id: "-Users-foo-\(name)",
            decodedPath: "/Users/foo/\(name)",
            displayName: name,
            sessionCount: count,
            lastModifiedAt: Date(timeIntervalSinceNow: TimeInterval(-daysAgo * 86_400))
        )
    }

    @Test func filterIsSubstringCaseInsensitive() {
        let vm = ProjectsListVM()
        vm.projects = [sample("yori", count: 1, daysAgo: 1),
                       sample("Lumen", count: 1, daysAgo: 2),
                       sample("blitz-ios", count: 1, daysAgo: 3)]
        vm.filterText = "LU"
        #expect(vm.visibleProjects.map(\.displayName) == ["Lumen"])
    }

    @Test func sortByLastModifiedDescendingIsDefault() {
        let vm = ProjectsListVM()
        vm.projects = [sample("a", count: 1, daysAgo: 3),
                       sample("b", count: 1, daysAgo: 1),
                       sample("c", count: 1, daysAgo: 2)]
        #expect(vm.visibleProjects.map(\.displayName) == ["b", "c", "a"])
    }

    @Test func sortBySessionCountDescending() {
        let vm = ProjectsListVM()
        vm.projects = [sample("a", count: 5, daysAgo: 3),
                       sample("b", count: 1, daysAgo: 1),
                       sample("c", count: 9, daysAgo: 2)]
        vm.sortMode = .sessionCount
        #expect(vm.visibleProjects.map(\.displayName) == ["c", "a", "b"])
    }
}
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `swift test --filter ProjectsListVMTests`
Expected: compile error — `ProjectsListVM` not defined.

- [ ] **Step 3: Implement `ProjectsListVM.swift`**

```swift
import Foundation
import Observation

enum ProjectSortMode: Sendable {
    case lastModified
    case sessionCount
}

@MainActor
@Observable
final class ProjectsListVM {
    var projects: [Project] = []
    var filterText: String = ""
    var sortMode: ProjectSortMode = .lastModified
    var selectedProjectID: String?
    var errorMessage: String?

    private let repository: ProjectsRepository

    init(repository: ProjectsRepository = .default) {
        self.repository = repository
    }

    var visibleProjects: [Project] {
        let filtered: [Project]
        if filterText.isEmpty {
            filtered = projects
        } else {
            let needle = filterText.lowercased()
            filtered = projects.filter { $0.displayName.lowercased().contains(needle)
                                       || $0.decodedPath.lowercased().contains(needle) }
        }
        switch sortMode {
        case .lastModified:
            return filtered.sorted { $0.lastModifiedAt > $1.lastModifiedAt }
        case .sessionCount:
            return filtered.sorted { $0.sessionCount > $1.sessionCount }
        }
    }

    func refresh() async {
        do {
            projects = try await repository.listProjects()
            errorMessage = nil
        } catch {
            errorMessage = "Couldn't read projects: \(error.localizedDescription)"
        }
    }
}
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `swift test --filter ProjectsListVMTests`
Expected: all 3 tests pass.

- [ ] **Step 5: Commit**

```bash
git add Sources/SessionManager/ViewModels/ProjectsListVM.swift Tests/SessionManagerTests/ProjectsListVMTests.swift
git commit -m "feat(viewmodels): add ProjectsListVM with filter/sort"
```

---

### Task 10: `SessionsListVM` (TDD)

**Files:**
- Create: `Sources/SessionManager/ViewModels/SessionsListVM.swift`
- Test: `Tests/SessionManagerTests/SessionsListVMTests.swift`

- [ ] **Step 1: Write the failing tests**

```swift
import Testing
import Foundation
@testable import SessionManager

@MainActor
struct SessionsListVMTests {
    private func sample(_ preview: String, count: Int, daysAgo: Int) -> Session {
        Session(
            id: UUID(),
            fileURL: URL(fileURLWithPath: "/tmp/\(UUID().uuidString).jsonl"),
            startedAt: Date(timeIntervalSinceNow: TimeInterval(-daysAgo * 86_400)),
            lastModifiedAt: Date(timeIntervalSinceNow: TimeInterval(-daysAgo * 86_400)),
            messageCount: count,
            model: "claude-opus-4-7",
            gitBranch: "main",
            claudeVersion: "2.1.119",
            firstUserMessagePreview: preview
        )
    }

    @Test func searchMatchesPreview() {
        let vm = SessionsListVM()
        vm.sessions = [sample("fix the bug", count: 1, daysAgo: 1),
                       sample("ship the thing", count: 2, daysAgo: 2)]
        vm.searchText = "bug"
        #expect(vm.visibleSessions.count == 1)
    }

    @Test func defaultSortIsLastModifiedDescending() {
        let vm = SessionsListVM()
        let a = sample("a", count: 1, daysAgo: 3)
        let b = sample("b", count: 1, daysAgo: 1)
        vm.sessions = [a, b]
        #expect(vm.visibleSessions.map(\.firstUserMessagePreview) == ["b", "a"])
    }

    @Test func sortByMessageCountDescending() {
        let vm = SessionsListVM()
        vm.sessions = [sample("low", count: 1, daysAgo: 1),
                       sample("high", count: 10, daysAgo: 5)]
        vm.sortMode = .messageCount
        #expect(vm.visibleSessions.map(\.firstUserMessagePreview) == ["high", "low"])
    }
}
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `swift test --filter SessionsListVMTests`
Expected: compile error.

- [ ] **Step 3: Implement `SessionsListVM.swift`**

```swift
import Foundation
import Observation

enum SessionSortMode: Sendable {
    case lastModified
    case messageCount
}

@MainActor
@Observable
final class SessionsListVM {
    var sessions: [Session] = []
    var searchText: String = ""
    var sortMode: SessionSortMode = .lastModified
    var selectedSessionID: UUID?
    var errorMessage: String?

    /// Cached transcripts so search can scan loaded sessions.
    var transcriptCache: [UUID: [Message]] = [:]

    var visibleSessions: [Session] {
        let filtered: [Session]
        if searchText.isEmpty {
            filtered = sessions
        } else {
            let needle = searchText.lowercased()
            filtered = sessions.filter { session in
                if session.firstUserMessagePreview.lowercased().contains(needle) { return true }
                if let cached = transcriptCache[session.id] {
                    return cached.contains { $0.text.lowercased().contains(needle) }
                }
                return false
            }
        }
        switch sortMode {
        case .lastModified:
            return filtered.sorted { $0.lastModifiedAt > $1.lastModifiedAt }
        case .messageCount:
            return filtered.sorted { $0.messageCount > $1.messageCount }
        }
    }

    func refresh(projectDirectory: URL) async {
        do {
            sessions = try await SessionIndexer.index(projectDir: projectDirectory)
            errorMessage = nil
        } catch {
            errorMessage = "Couldn't read sessions: \(error.localizedDescription)"
        }
    }
}
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `swift test --filter SessionsListVMTests`
Expected: all 3 tests pass.

- [ ] **Step 5: Commit**

```bash
git add Sources/SessionManager/ViewModels/SessionsListVM.swift Tests/SessionManagerTests/SessionsListVMTests.swift
git commit -m "feat(viewmodels): add SessionsListVM with search/sort"
```

---

### Task 11: `TranscriptVM` (TDD)

**Files:**
- Create: `Sources/SessionManager/ViewModels/TranscriptVM.swift`
- Test: `Tests/SessionManagerTests/TranscriptVMTests.swift`

- [ ] **Step 1: Write the failing tests**

```swift
import Testing
import Foundation
@testable import SessionManager

@MainActor
struct TranscriptVMTests {
    @Test func loadsMessagesFromFixture() async throws {
        let url = Bundle.module.url(forResource: "simple.jsonl", withExtension: nil, subdirectory: "Fixtures")!
        let session = Session(
            id: UUID(),
            fileURL: url,
            startedAt: .now,
            lastModifiedAt: .now,
            messageCount: 2,
            model: "claude-opus-4-7",
            gitBranch: "main",
            claudeVersion: "2.1.119",
            firstUserMessagePreview: "hello"
        )
        let vm = TranscriptVM()
        await vm.load(session)
        #expect(vm.loadingState == .loaded)
        #expect(vm.messages.count == 2)
        #expect(vm.messages.first?.role == .user)
    }
}
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `swift test --filter TranscriptVMTests`
Expected: compile error.

- [ ] **Step 3: Implement `TranscriptVM.swift`**

```swift
import Foundation
import Observation

@MainActor
@Observable
final class TranscriptVM {
    enum LoadingState: Equatable {
        case idle
        case loading
        case loaded
        case error(String)
    }

    var session: Session?
    var messages: [Message] = []
    var loadingState: LoadingState = .idle

    func load(_ session: Session) async {
        self.session = session
        self.messages = []
        self.loadingState = .loading
        do {
            var collected: [Message] = []
            for try await message in SessionParser.parse(session.fileURL) {
                collected.append(message)
            }
            self.messages = collected
            self.loadingState = .loaded
        } catch {
            self.loadingState = .error(error.localizedDescription)
        }
    }

    func clear() {
        session = nil
        messages = []
        loadingState = .idle
    }
}
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `swift test --filter TranscriptVMTests`
Expected: test passes.

- [ ] **Step 5: Commit**

```bash
git add Sources/SessionManager/ViewModels/TranscriptVM.swift Tests/SessionManagerTests/TranscriptVMTests.swift
git commit -m "feat(viewmodels): add TranscriptVM"
```

---

### Task 12: App entry point + `RootView`

**Files:**
- Create: `Sources/SessionManager/App/SessionManagerApp.swift`
- Create: `Sources/SessionManager/App/RootView.swift`

- [ ] **Step 1: Implement `SessionManagerApp.swift`**

```swift
import SwiftUI

@main
struct SessionManagerApp: App {
    @State private var projectsVM = ProjectsListVM()
    @State private var sessionsVM = SessionsListVM()
    @State private var transcriptVM = TranscriptVM()

    var body: some Scene {
        Window("Claude Code Sessions", id: "main") {
            RootView(
                projectsVM: projectsVM,
                sessionsVM: sessionsVM,
                transcriptVM: transcriptVM
            )
            .frame(minWidth: 900, minHeight: 560)
            .task { await projectsVM.refresh() }
        }
    }
}
```

- [ ] **Step 2: Implement `RootView.swift`**

```swift
import SwiftUI

struct RootView: View {
    @Bindable var projectsVM: ProjectsListVM
    @Bindable var sessionsVM: SessionsListVM
    @Bindable var transcriptVM: TranscriptVM

    var body: some View {
        NavigationSplitView {
            ProjectsListView(vm: projectsVM)
                .frame(minWidth: 200, idealWidth: 220)
        } content: {
            SessionsListView(vm: sessionsVM)
                .frame(minWidth: 280, idealWidth: 320)
        } detail: {
            TranscriptView(vm: transcriptVM)
                .frame(minWidth: 380)
        }
        .onChange(of: projectsVM.selectedProjectID) { _, newValue in
            handleProjectChange(newValue)
        }
        .onChange(of: sessionsVM.selectedSessionID) { _, newValue in
            handleSessionChange(newValue)
        }
    }

    private func handleProjectChange(_ id: String?) {
        sessionsVM.sessions = []
        sessionsVM.selectedSessionID = nil
        transcriptVM.clear()
        guard let id,
              let project = projectsVM.projects.first(where: { $0.id == id })
        else { return }
        let dir = ProjectsRepository.default.rootDirectory.appendingPathComponent(project.id, isDirectory: true)
        Task { await sessionsVM.refresh(projectDirectory: dir) }
    }

    private func handleSessionChange(_ id: UUID?) {
        guard let id, let session = sessionsVM.sessions.first(where: { $0.id == id }) else {
            transcriptVM.clear()
            return
        }
        Task { await transcriptVM.load(session) }
    }
}
```

- [ ] **Step 3: Confirm it builds (views still need to exist)**

Run: `swift build`
Expected: compile errors — `ProjectsListView`, `SessionsListView`, `TranscriptView` not yet defined. Acceptable — these are added in Tasks 13–15. **Do not commit yet** until those views exist; otherwise the package is broken between tasks.

- [ ] **Step 4: Hold the commit until Tasks 13–15 are done.**

Note for the executor: skip the commit at the end of Task 12 and proceed directly to Task 13. The combined commit happens after Task 15.

---

### Task 13: `ProjectsListView` + `ProjectRow`

**Files:**
- Create: `Sources/SessionManager/Views/ProjectsListView.swift`
- Create: `Sources/SessionManager/Views/Components/ProjectRow.swift`

- [ ] **Step 1: Implement `ProjectRow.swift`**

```swift
import SwiftUI

struct ProjectRow: View {
    let project: Project

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(project.displayName)
                .font(.body)
                .lineLimit(1)
            Text("\(project.sessionCount) sessions · \(project.lastModifiedAt.formatted(.relative(presentation: .named)))")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(.vertical, 2)
    }
}
```

- [ ] **Step 2: Implement `ProjectsListView.swift`**

```swift
import SwiftUI

struct ProjectsListView: View {
    @Bindable var vm: ProjectsListVM

    var body: some View {
        List(selection: $vm.selectedProjectID) {
            ForEach(vm.visibleProjects) { project in
                ProjectRow(project: project)
                    .tag(project.id as String?)
            }
        }
        .listStyle(.sidebar)
        .searchable(text: $vm.filterText, placement: .sidebar, prompt: "Filter projects")
        .toolbar {
            ToolbarItem(placement: .automatic) {
                Menu {
                    Picker("Sort by", selection: $vm.sortMode) {
                        Text("Last modified").tag(ProjectSortMode.lastModified)
                        Text("Session count").tag(ProjectSortMode.sessionCount)
                    }
                } label: {
                    Image(systemName: "arrow.up.arrow.down")
                }
            }
        }
        .overlay {
            if let message = vm.errorMessage {
                ContentUnavailableView("No projects", systemImage: "tray", description: Text(message))
            } else if vm.visibleProjects.isEmpty {
                ContentUnavailableView("No projects", systemImage: "tray")
            }
        }
        .navigationTitle("Projects")
    }
}
```

- [ ] **Step 3: Hold the commit (see Task 12)**

---

### Task 14: `SessionsListView` + `SessionRow`

**Files:**
- Create: `Sources/SessionManager/Views/SessionsListView.swift`
- Create: `Sources/SessionManager/Views/Components/SessionRow.swift`

- [ ] **Step 1: Implement `SessionRow.swift`**

```swift
import SwiftUI

struct SessionRow: View {
    let session: Session

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(session.firstUserMessagePreview)
                .font(.body)
                .lineLimit(2)
            HStack(spacing: 6) {
                Text(session.lastModifiedAt.formatted(.relative(presentation: .named)))
                Text("·")
                Text("\(session.messageCount) msgs")
                if let branch = session.gitBranch {
                    Text("·")
                    Text(branch)
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
        .padding(.vertical, 2)
    }
}
```

- [ ] **Step 2: Implement `SessionsListView.swift`**

```swift
import SwiftUI

struct SessionsListView: View {
    @Bindable var vm: SessionsListVM

    var body: some View {
        List(selection: $vm.selectedSessionID) {
            ForEach(vm.visibleSessions) { session in
                SessionRow(session: session)
                    .tag(session.id as UUID?)
            }
        }
        .searchable(text: $vm.searchText, prompt: "Search sessions")
        .toolbar {
            ToolbarItem(placement: .automatic) {
                Menu {
                    Picker("Sort by", selection: $vm.sortMode) {
                        Text("Last modified").tag(SessionSortMode.lastModified)
                        Text("Message count").tag(SessionSortMode.messageCount)
                    }
                } label: {
                    Image(systemName: "arrow.up.arrow.down")
                }
            }
        }
        .overlay {
            if vm.sessions.isEmpty {
                ContentUnavailableView("No sessions", systemImage: "doc.text")
            } else if vm.visibleSessions.isEmpty {
                ContentUnavailableView.search
            }
        }
        .navigationTitle("Sessions")
    }
}
```

- [ ] **Step 3: Hold the commit**

---

### Task 15: `TranscriptView` + `MessageBubble`, then commit Tasks 12–15

**Files:**
- Create: `Sources/SessionManager/Views/TranscriptView.swift`
- Create: `Sources/SessionManager/Views/Components/MessageBubble.swift`

- [ ] **Step 1: Implement `MessageBubble.swift`**

```swift
import SwiftUI

struct MessageBubble: View {
    let message: Message

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(message.role == .user ? "You" : "Claude")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(message.text)
                .font(.body)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(message.role == .user ? Color.accentColor.opacity(0.10) : Color.secondary.opacity(0.08))
                )
        }
    }
}
```

- [ ] **Step 2: Implement `TranscriptView.swift`**

```swift
import SwiftUI

struct TranscriptView: View {
    @Bindable var vm: TranscriptVM

    var body: some View {
        Group {
            switch vm.loadingState {
            case .idle:
                ContentUnavailableView("No session selected", systemImage: "bubble.left.and.bubble.right")
            case .loading:
                ProgressView().controlSize(.small)
            case .loaded:
                transcript
            case .error(let message):
                ContentUnavailableView("Couldn't load session", systemImage: "exclamationmark.triangle", description: Text(message))
            }
        }
        .navigationTitle(vm.session.map(sessionTitle) ?? "Transcript")
        .navigationSubtitle(vm.session.map(sessionSubtitle) ?? "")
    }

    private var transcript: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                ForEach(vm.messages) { MessageBubble(message: $0) }
            }
            .padding(16)
        }
    }

    private func sessionTitle(_ session: Session) -> String {
        session.firstUserMessagePreview
    }

    private func sessionSubtitle(_ session: Session) -> String {
        var parts: [String] = []
        if let model = session.model { parts.append(model) }
        if let branch = session.gitBranch { parts.append(branch) }
        parts.append("\(session.messageCount) msgs")
        return parts.joined(separator: " · ")
    }
}
```

- [ ] **Step 3: Build the whole package**

Run: `swift build`
Expected: success, no errors. Warnings about unused selectors are OK.

- [ ] **Step 4: Run the full test suite to confirm nothing regressed**

Run: `swift test`
Expected: all tests pass.

- [ ] **Step 5: Commit Tasks 12–15 together**

```bash
git add Sources/SessionManager/App Sources/SessionManager/Views
git commit -m "feat(ui): add app entry, RootView, and three-column SwiftUI views"
```

---

### Task 16: Live refresh wiring

**Files:**
- Modify: `Sources/SessionManager/App/RootView.swift`

- [ ] **Step 1: Add watchers to `RootView`**

Replace the `RootView` body and helpers section with the version below. The change adds two `DirectoryWatcher` instances stored in `@State` and starts/stops them in response to lifecycle and selection events. **Replace the entire contents of `RootView.swift`** with:

```swift
import SwiftUI

struct RootView: View {
    @Bindable var projectsVM: ProjectsListVM
    @Bindable var sessionsVM: SessionsListVM
    @Bindable var transcriptVM: TranscriptVM

    @State private var rootWatcher: DirectoryWatcher?
    @State private var projectWatcher: DirectoryWatcher?

    var body: some View {
        NavigationSplitView {
            ProjectsListView(vm: projectsVM)
                .frame(minWidth: 200, idealWidth: 220)
        } content: {
            SessionsListView(vm: sessionsVM)
                .frame(minWidth: 280, idealWidth: 320)
        } detail: {
            TranscriptView(vm: transcriptVM)
                .frame(minWidth: 380)
        }
        .task { startRootWatcher() }
        .onDisappear {
            rootWatcher?.stop()
            projectWatcher?.stop()
        }
        .onChange(of: projectsVM.selectedProjectID) { _, newValue in
            handleProjectChange(newValue)
        }
        .onChange(of: sessionsVM.selectedSessionID) { _, newValue in
            handleSessionChange(newValue)
        }
    }

    private func startRootWatcher() {
        let root = ProjectsRepository.default.rootDirectory
        let watcher = DirectoryWatcher(url: root)
        watcher.start()
        rootWatcher = watcher
        Task { @MainActor in
            for await _ in watcher.events {
                await projectsVM.refresh()
            }
        }
    }

    private func handleProjectChange(_ id: String?) {
        projectWatcher?.stop()
        projectWatcher = nil
        sessionsVM.sessions = []
        sessionsVM.selectedSessionID = nil
        transcriptVM.clear()

        guard let id,
              let project = projectsVM.projects.first(where: { $0.id == id })
        else { return }

        let dir = ProjectsRepository.default.rootDirectory.appendingPathComponent(project.id, isDirectory: true)
        Task { await sessionsVM.refresh(projectDirectory: dir) }

        let watcher = DirectoryWatcher(url: dir)
        watcher.start()
        projectWatcher = watcher
        Task { @MainActor in
            for await _ in watcher.events {
                await sessionsVM.refresh(projectDirectory: dir)
            }
        }
    }

    private func handleSessionChange(_ id: UUID?) {
        guard let id, let session = sessionsVM.sessions.first(where: { $0.id == id }) else {
            transcriptVM.clear()
            return
        }
        Task { await transcriptVM.load(session) }
    }
}
```

- [ ] **Step 2: Build**

Run: `swift build`
Expected: success.

- [ ] **Step 3: Run tests**

Run: `swift test`
Expected: all tests still pass.

- [ ] **Step 4: Commit**

```bash
git add Sources/SessionManager/App/RootView.swift
git commit -m "feat(app): live refresh via DirectoryWatcher on root + project dir"
```

---

### Task 17: End-to-end smoke + finalize

- [ ] **Step 1: Run the app**

Run: `swift run SessionManager`
Expected: A window titled "Claude Code Sessions" opens. The left column lists your projects from `~/.claude/projects/`. Selecting a project populates the middle column with sessions. Selecting a session shows the transcript in the right pane.

- [ ] **Step 2: Smoke checks (manual)**

Confirm each:
- Filter field on the left narrows the project list.
- Sort menus (left and middle toolbars) flip ordering.
- Search field on the middle column narrows sessions by preview text.
- Opening a different session swaps the transcript.
- Closing and reopening the window restores empty selection cleanly.

If a check fails, file the failure as a follow-up: do not patch ad hoc.

- [ ] **Step 3: Final test run**

Run: `swift test`
Expected: all tests pass.

- [ ] **Step 4: No commit unless smoke surfaced a fix.** Otherwise the task ends.

---

## Done definition

- `swift build` succeeds.
- `swift test` is green.
- `swift run SessionManager` launches a working three-column viewer against the real `~/.claude/projects/` directory on this machine.
- All commits follow the Conventional Commits style above.
- No files in `~/.claude/` have been written to (the app is read-only by design).
