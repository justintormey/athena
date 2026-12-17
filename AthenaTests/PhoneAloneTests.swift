import AVFoundation
import BrilliantKit
import BrilliantGemini
import Network
import XCTest
@testable import Athena

/// Needs the stand-in Gemini from BrilliantKit/Tools/halo-emulator and
/// microphone access. `scripts/test.sh` sets both up.
@MainActor
final class PhoneAloneTests: XCTestCase {
    private var session: GeminiSession!
    private var ended: GeminiSessionEnd?

    override func setUp() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["VIRTUAL_HALO"] != nil, "run scripts/test.sh")
        try XCTSkipUnless(AVAudioApplication.shared.recordPermission == .granted, "no microphone access")
        session = GeminiSession()
        session.gemini.endpoint = URL(string: "ws://127.0.0.1:18770")!
        session.onEnd = { [unowned self] in ended = $0 }
    }

    override func tearDown() async throws { await session?.end() }

    private func start(silence: TimeInterval) async throws {
        try await session.start(config: GeminiSessionConfig(apiKey: "test", systemInstruction: "test", silenceLimit: silence))
        XCTAssertTrue(session.isListening)
        // A spoken reply, as Gemini sends it.
        session.gemini.onOutputTranscript?("Most close at six on weekdays.")
        session.gemini.onTurnComplete?()
    }

    /// Tells the stand-in what to do next.
    private func gemini(_ command: [String: Any]) async throws -> [String: Any] {
        let link = NWConnection(host: "127.0.0.1", port: 19770, using: .tcp)
        link.start(queue: .global())
        defer { link.cancel() }
        let line = try JSONSerialization.data(withJSONObject: command) + Data("\n".utf8)
        link.send(content: line, completion: .contentProcessed { _ in })
        var reply = Data()
        while reply.last != 0x0A {
            reply += try await withCheckedThrowingContinuation { (done: CheckedContinuation<Data, Error>) in
                link.receive(minimumIncompleteLength: 1, maximumLength: 1 << 20) { data, _, _, error in
                    if let data { done.resume(returning: data) } else { done.resume(throwing: error ?? CancellationError()) }
                }
            }
        }
        return try JSONSerialization.jsonObject(with: reply) as? [String: Any] ?? [:]
    }

    private func waitForEnd(_ seconds: Double) async {
        let limit = Date().addingTimeInterval(seconds)
        while ended == nil, Date() < limit { try? await Task.sleep(for: .milliseconds(100)) }
    }

    func testSayingYouAreDoneStopsTheMicrophone() async throws {
        try await start(silence: 60)
        session.gemini.onToolCall?([GeminiToolCall(id: "1", name: GeminiSession.endTool, args: [:])])
        await waitForEnd(8)
        XCTAssertEqual(ended, .assistant)
        XCTAssertFalse(session.isListening)
    }

    /// So that talking over a reply can interrupt it.
    func testKeepsListeningWhileItSpeaks() async throws {
        try await session.start(config: GeminiSessionConfig(apiKey: "test", systemInstruction: "test"))
        _ = try await gemini(["say": "one two three four five six seven eight nine ten eleven twelve"])   // 4 seconds
        try await Task.sleep(for: .milliseconds(700))
        XCTAssertTrue(session.isSpeaking)
        let before = try await gemini(["log": true])["audio_bytes"] as? Int ?? 0
        try await Task.sleep(for: .seconds(1))
        XCTAssertTrue(session.isSpeaking)
        let after = try await gemini(["log": true])["audio_bytes"] as? Int ?? 0
        XCTAssertGreaterThan(after - before, 16000, "the microphone was off during the reply")
    }

    func testSearchSuggestionsAndLocation() async throws {
        let keys = KeyStore(service: "test.\(UUID().uuidString)")
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        defer { keys.save("") }
        keys.save("test")
        func result(_ model: AthenaModel) async throws -> [String: Any] {
            _ = try await gemini(["reset": true])
            model.session.gemini.endpoint = URL(string: "ws://127.0.0.1:18770")!
            await model.start()
            XCTAssertTrue(model.session.isConnected, model.message ?? "")
            _ = try await gemini(["tool": "find_location"])
            for _ in 0..<150 {
                let results = try await gemini(["log": true])["tool_results"] as? [[String: Any]]
                if let first = results?.first { return first["response"] as? [String: Any] ?? [:] }
                try await Task.sleep(for: .milliseconds(100))
            }
            return [:]
        }

        // The simulator's real location, set by scripts/test.sh.
        let allowed = AthenaModel(glasses: BrilliantManager(defaults: defaults), defaults: defaults, keys: keys)
        let place = try await result(allowed)["near"] as? String
        XCTAssertTrue(place?.contains("Chicago") == true || place?.contains("41.8") == true, place ?? "no place")
        allowed.session.gemini.onOutputTranscript?("It is raining.")
        _ = try await gemini(["send": ["serverContent": ["groundingMetadata": ["searchEntryPoint": ["renderedContent": "<a>weather</a>"]]]]])
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(allowed.transcript.last?.suggestions, "<a>weather</a>")
        await allowed.session.end()

        let refused = AthenaModel(glasses: BrilliantManager(defaults: defaults), defaults: defaults, keys: keys) { throw Whereabouts.Problem.notAllowed }
        let problem = try await result(refused)["error"] as? String
        XCTAssertEqual(problem, "The user has not allowed location. Ask them where they are.")
        await refused.session.end()
    }

    func testQuietStopsTheMicrophone() async throws {
        try await start(silence: 2)
        await waitForEnd(8)
        XCTAssertEqual(ended, .silence)
        XCTAssertFalse(session.isListening)
    }
}
