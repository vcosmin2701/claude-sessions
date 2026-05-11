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
        #expect(PathDecoder.decode("relative-name") == "relative/name")
    }

    @Test func displayNameIsLastPathComponent() {
        #expect(PathDecoder.displayName(forEncoded: "-Users-alice-Code-myproject") == "myproject")
    }

    @Test func displayNameFallsBackToEncodedWhenEmpty() {
        #expect(PathDecoder.displayName(forEncoded: "-") == "/")
    }
}
