import AVFoundation
import BrilliantKit
import XCTest

/// Needs the stand-in Gemini from BrilliantKit/Tools/halo-emulator and
/// microphone access. `scripts/test.sh` sets both up.
@MainActor
final class PhoneAloneTests: XCTestCase {
    private var session: VoiceSession!
    private var ended: VoiceSessionEnd?

    override func setUp() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["VIRTUAL_HALO"] != nil, "run scripts/test.sh")
        try XCTSkipUnless(AVAudioApplication.shared.recordPermission == .granted, "no microphone access")
        session = VoiceSession()
        session.gemini.endpoint = URL(string: "ws://127.0.0.1:18770")!
        session.onEnd = { [unowned self] in ended = $0 }
    }

    override func tearDown() async throws { await session?.end() }

    private func start(silence: TimeInterval) async throws {
        try await session.start(config: VoiceSessionConfig(apiKey: "test", systemInstruction: "test", silenceLimit: silence))
        XCTAssertTrue(session.isListening)
        // A spoken reply, as Gemini sends it.
        session.gemini.onOutputTranscript?("Most close at six on weekdays.")
        session.gemini.onTurnComplete?()
    }

    private func waitForEnd(_ seconds: Double) async {
        let limit = Date().addingTimeInterval(seconds)
        while ended == nil, Date() < limit { try? await Task.sleep(for: .milliseconds(100)) }
    }

    func testSayingYouAreDoneStopsTheMicrophone() async throws {
        try await start(silence: 60)
        session.gemini.onToolCall?([GeminiToolCall(id: "1", name: VoiceSession.endTool, args: [:])])
        await waitForEnd(8)
        XCTAssertEqual(ended, .assistant)
        XCTAssertFalse(session.isListening)
    }

    func testQuietStopsTheMicrophone() async throws {
        try await start(silence: 2)
        await waitForEnd(8)
        XCTAssertEqual(ended, .silence)
        XCTAssertFalse(session.isListening)
    }
}
