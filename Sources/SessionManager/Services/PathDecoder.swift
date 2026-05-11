import Foundation

enum PathDecoder {
    /// Decodes a Claude Code project directory name (e.g. "-Users-foo-bar")
    /// into its absolute path representation ("/Users/foo/bar").
    /// Lossy mapping; use the decoded path for display only.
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
