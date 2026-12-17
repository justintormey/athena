import BrilliantKit
import BrilliantGemini
import Network
import UIKit
import XCTest
@testable import Athena

/// Real conversations with the real Gemini service, through a virtual Halo.
/// Costs a little money, so it runs only from `scripts/live-test.sh`.
@MainActor
final class LiveGeminiTests: XCTestCase {
    private var glasses: BrilliantManager!
    private var session: GeminiSession!
    private var model: AthenaModel!
    private var place: String?
    private var placesAsked = 0
    private var microphone: Task<Void, Never>?
    private var queue: [Data] = []
    private var heard = ""
    private var reply = ""
    private var answered = Date()
    private var photos = 0
    private var ended: GeminiSessionEnd?
    private var key = ""
    private let environment = ProcessInfo.processInfo.environment

    override func setUp() async throws {
        key = environment["GEMINI_API_KEY"] ?? ""
        try XCTSkipIf(key.isEmpty, "run scripts/live-test.sh")
        glasses = BrilliantManager(
            defaults: UserDefaults(suiteName: UUID().uuidString)!, transport: EmulatorTransport(ports: [18765])
        )
        await glasses.connectAndPrepare(timeout: 20)
        if glasses.connectionState == .choosing {
            glasses.choose(EmulatorTransport.glasses(port: 18765))
            await glasses.connectAndPrepare(timeout: 20)
        }
        XCTAssertEqual(glasses.connectionState, .ready, glasses.problem ?? "")
        session = GeminiSession()
        let keys = KeyStore(service: "live")
        keys.save(key)
        model = AthenaModel(
            glasses: glasses, session: session, defaults: UserDefaults(suiteName: UUID().uuidString)!, keys: keys
        ) { [unowned self] in
            placesAsked += 1
            guard let place else { throw Whereabouts.Problem.notAllowed }
            return place
        }
        model.speaksReplies = false   // Quiet. Gemini sends the same either way.
        let (showHeard, showReply) = (session.onInputTranscript, session.onOutputTranscript)
        session.onInputTranscript = { [unowned self] in heard += $0; showHeard?($0) }
        session.onOutputTranscript = { [unowned self] in
            if reply.isEmpty { answered = Date() }
            reply += $0
            showReply?($0)
        }
        session.onPhoto = { [unowned self] _ in photos += 1 }
        session.onEnd = { [unowned self] in ended = $0 }
    }

    override func tearDown() async throws {
        microphone?.cancel()
        await session?.end()
        KeyStore(service: "live").save("")
        glasses?.disconnect()
    }

    private func start() async throws {
        let begun = Date()
        await model.start()
        XCTAssertTrue(session.isConnected, model.message ?? "")
        note("connected after \(seconds(since: begun))")
        // A microphone never stops, so silence goes out between sentences.
        // The conversation sets the glasses' microphone to LC3 when they cancel their
        // echo (the emulator does), so the sound goes in the way the glasses send it.
        let encoder = glasses.haloMicrophoneCodec == .lc3 ? try LC3Encoder() : nil
        microphone = Task {
            let link = NWConnection(host: "127.0.0.1", port: 19765, using: .tcp)
            link.start(queue: .global())
            defer { link.cancel() }
            var next = ContinuousClock.now
            while !Task.isCancelled {
                var sound = queue.isEmpty ? Data(count: 3200) : queue.removeFirst()
                if let encoder {
                    sound = stride(from: 0, to: 3200, by: 320).compactMap {
                        try? encoder.encode(pcmData: Data(sound[sound.startIndex + $0..<sound.startIndex + $0 + 320]))
                    }.reduce(Data(), +)
                }
                send(["mic": sound.base64EncodedString()], on: link)
                next += .milliseconds(100)
                try? await Task.sleep(until: next)
            }
        }
    }

    private func send(_ command: [String: String], on link: NWConnection) {
        let line = try! JSONSerialization.data(withJSONObject: command) + Data("\n".utf8)
        link.send(content: line, completion: .contentProcessed { _ in })
    }

    /// Plays a recording made by `scripts/live-test.sh` into the glasses' microphone.
    private func say(_ name: String) async throws {
        let sound = try Data(contentsOf: URL(fileURLWithPath: environment["SPEECH"]!).appendingPathComponent("\(name).pcm"))
        heard = ""
        reply = ""
        queue = stride(from: 0, to: sound.count, by: 3200).map {
            let piece = sound[$0..<min($0 + 3200, sound.count)]
            return piece + Data(count: 3200 - piece.count)
        }
        try await until("finished talking", 20) { self.queue.isEmpty }
    }

    private func until(_ what: String, _ limit: Double, _ check: () -> Bool) async throws {
        let begun = Date()
        while !check() {
            guard Date().timeIntervalSince(begun) < limit else {
                XCTFail("Never happened: \(what). Heard: \(heard). Reply: \(reply). Notice: \(session.notice ?? "none")")
                throw CancellationError()
            }
            try await Task.sleep(for: .milliseconds(50))
        }
        note("\(what) after \(seconds(since: begun))")
    }

    private func seconds(since date: Date) -> String { String(format: "%.1f s", Date().timeIntervalSince(date)) }
    private func note(_ text: String) { print("LIVE \(text)") }

    private func showSign() {
        let sign = UIGraphicsImageRenderer(size: CGSize(width: 640, height: 480)).jpegData(withCompressionQuality: 0.9) { context in
            UIColor.white.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 640, height: 480))
            "BAKERY\nClosed Tuesdays\nOpens at 7:30".draw(
                in: CGRect(x: 40, y: 80, width: 580, height: 380),
                withAttributes: [.font: UIFont.boldSystemFont(ofSize: 64), .foregroundColor: UIColor.black]
            )
        }
        let link = NWConnection(host: "127.0.0.1", port: 19765, using: .tcp)
        link.start(queue: .global())
        send(["picture": sign.base64EncodedString()], on: link)
    }

    func testDoublePressPhoto() async throws {
        showSign()
        try await start()
        try await Task.sleep(for: .seconds(1))
        await session.takePhoto()
        XCTAssertEqual(photos, 1)
        try await until("an answer about the photo", 20) { self.reply.localizedCaseInsensitiveContains("Tuesday") }
        note("reply: \(reply)")
    }

    /// The search suggestions arrive as an answer ends.
    private func suggestions() -> String? { model.transcript.last { $0.speaker == .athena }?.suggestions }

    func testLooksUpTheWeatherButNotASum() async throws {
        try await start()
        try await say("sum")
        try await until("the sum", 15) { self.reply.contains("56") || self.reply.localizedCaseInsensitiveContains("fifty") }
        try await Task.sleep(for: .seconds(5))
        XCTAssertNil(suggestions(), "searched for a sum")

        let asked = Date()
        try await say("weather")
        let finished = Date()
        try await until("search suggestions", 40) { self.suggestions() != nil }
        note("heard: \(heard) | reply: \(reply)")
        note("started answering \(String(format: "%.1f", answered.timeIntervalSince(finished))) s after the question")
        XCTAssertGreaterThan(answered, asked)
        XCTAssertLessThan(answered.timeIntervalSince(finished), 4)
        XCTAssertTrue(suggestions()!.localizedCaseInsensitiveContains("weather"))
        XCTAssertEqual(placesAsked, 0, "asked where the user is, though they named a city")
    }

    func testNearMe() async throws {
        place = "Logan Square, Chicago, IL, United States"
        try await start()
        try await say("near")
        try await until("search suggestions", 45) { self.suggestions() != nil }
        note("heard: \(heard) | reply: \(reply)")
        XCTAssertEqual(placesAsked, 1)
        XCTAssertTrue(suggestions()!.contains("Logan"), suggestions()!)
    }

    func testNearMeWithoutLocationAsks() async throws {
        try await start()
        try await say("near")
        try await until("a question back", 20) { self.reply.contains("?") }
        note("heard: \(heard) | reply: \(reply)")
        XCTAssertEqual(placesAsked, 1)
        XCTAssertNil(suggestions())
    }

    func testAskLookAndSayGoodbye() async throws {
        showSign()
        try await start()
        try await say("question")
        try await until("an answer", 15) { self.reply.localizedCaseInsensitiveContains("Canberra") }
        XCTAssertEqual(photos, 0, "took a photo nobody needed")
        note("heard: \(heard) | reply: \(reply)")
        try await Task.sleep(for: .seconds(4))

        try await say("look")
        try await until("a photo", 15) { self.photos == 1 }
        try await until("an answer about it", 20) { self.reply.localizedCaseInsensitiveContains("Tuesday") }
        note("heard: \(heard) | reply: \(reply)")
        try await Task.sleep(for: .seconds(4))

        XCTAssertNil(ended)
        try await say("goodbye")
        try await until("the conversation ended", 30) { self.ended != nil }
        note("heard: \(heard) | reply: \(reply)")
        XCTAssertEqual(ended, .assistant)
        XCTAssertFalse(session.isListening)
    }
}
