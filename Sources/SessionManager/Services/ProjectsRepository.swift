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
            // Skip projects with no top-level session files (e.g. dirs that hold
            // only auxiliary subdirs like `memory/` or subagent traces). Without
            // a real session count, `lastModifiedAt` would also be undefined.
            guard count > 0 else { continue }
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
