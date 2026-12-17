import BrilliantKit
import BrilliantKitGemini
import XCTest
@testable import Athena

@MainActor
final class AthenaModelTests: XCTestCase {
    private var keys: KeyStore!
    private var defaults: UserDefaults!

    override func setUp() async throws {
        keys = KeyStore(service: "test.\(UUID().uuidString)")
        defaults = UserDefaults(suiteName: UUID().uuidString)
    }

    override func tearDown() async throws { keys.save("") }

    private func make() -> AthenaModel {
        AthenaModel(glasses: BrilliantManager(defaults: defaults), defaults: defaults, keys: keys)
    }

    func testKeyIsKeptOnlyInTheKeychain() {
        let model = make()
        XCTAssertFalse(model.hasKey)
        model.saveKey("  example-key \n")
        XCTAssertTrue(model.hasKey)
        XCTAssertEqual(keys.read(), "example-key")
        XCTAssertFalse(defaults.dictionaryRepresentation().values.contains { "\($0)".contains("example-key") })
        XCTAssertTrue(make().hasKey)
        model.saveKey("")
        XCTAssertEqual(keys.read(), "")
    }

    func testStartingWithoutAKeySaysSo() async {
        let model = make()
        await model.start()
        XCTAssertFalse(model.session.isActive)
        XCTAssertNotNil(model.message)
    }

    func testTranscriptJoinsPiecesFromTheSameSpeaker() {
        let model = make()
        model.session.onInputTranscript?("What is ")
        model.session.onInputTranscript?("this?")
        model.session.onOutputTranscript?("A brass elbow.")
        model.session.onInputTranscript?("Thanks")
        XCTAssertEqual(model.transcript.map(\.text), ["What is this?", "A brass elbow.", "Thanks"])
    }

    func testPhotoIsDroppedWhenTheConversationEnds() {
        let model = make()
        let picture = UIGraphicsImageRenderer(size: CGSize(width: 4, height: 4)).jpegData(withCompressionQuality: 1) { _ in }
        model.session.onPhoto?(picture)
        XCTAssertNotNil(model.photo)
        model.session.onEnd?(.user)
        XCTAssertNil(model.photo)
    }

    func testSettingsSurviveARelaunch() {
        let model = make()
        model.speaksReplies = false
        model.voice = .charon
        model.persona = "Be brief."
        let again = make()
        XCTAssertFalse(again.speaksReplies)
        XCTAssertEqual(again.voice, .charon)
        XCTAssertEqual(again.persona, "Be brief.")
    }

    // MARK: Glasses

    /// A model whose glasses are connected and running their program.
    private func ready(_ fake: FakeGlasses) async -> AthenaModel {
        let glasses = BrilliantManager(defaults: defaults, transport: fake)
        let model = AthenaModel(glasses: glasses, defaults: defaults, keys: keys)
        glasses.choose(fake.pair)
        await glasses.connectAndPrepare()
        XCTAssertEqual(glasses.connectionState, .ready)
        return model
    }

    private func until(_ check: () -> Bool, _ what: String = "timed out", file: StaticString = #filePath, line: UInt = #line) async {
        for _ in 0..<800 where !check() { try? await Task.sleep(for: .milliseconds(10)) }
        XCTAssertTrue(check(), what, file: file, line: line)
    }

    func testPanSettingPersistsAndReachesTheGlasses() async {
        XCTAssertNil(make().glasses.displayPan, "never set here: the glasses keep their own")
        let fake = FakeGlasses()
        let model = await ready(fake)
        model.displayPanX = 10
        model.displayPanY = -5
        XCTAssertEqual(model.glasses.displayPan, HaloPan(x: 10, y: -5))
        // PAN, [x + 50][y + 50], once the changes settle.
        await until({ fake.payloads(of: 0x23).last == [60, 45] }, "no PAN message")
        XCTAssertEqual(fake.payloads(of: 0x23).count, 1)

        let again = make()
        XCTAssertEqual(again.displayPanX, 10)
        XCTAssertEqual(again.displayPanY, -5)
        XCTAssertEqual(again.glasses.displayPan, HaloPan(x: 10, y: -5))
    }

    func testRepliesOnGlassesSettingPicksTheOutput() {
        let model = make()
        XCTAssertTrue(model.repliesOnGlasses)
        XCTAssertEqual(model.config(key: "k").replyOutput, .automatic)
        model.repliesOnGlasses = false
        XCTAssertEqual(model.config(key: "k").replyOutput, .phone)
        XCTAssertFalse(make().repliesOnGlasses)
        XCTAssertNil(model.config(key: "k").endsWithoutSpeechAfter)
    }

    func testButtonWakeStartsAConversation() async throws {
        let gemini = try await QuietGemini()
        defer { gemini.stop() }
        keys.save("test")
        let fake = FakeGlasses()
        let model = await ready(fake)
        model.session.gemini.endpoint = gemini.endpoint
        fake.reply([1, 0x10, 0])   // asleep
        XCTAssertEqual(model.glasses.powerState, .standby)
        fake.reply([1, 0xFE, 2])   // woken by the button
        await until({ model.session.isConnected }, "no conversation")
        XCTAssertTrue(model.session.usesGlasses)
        XCTAssertEqual(fake.payloads(of: 0x30).last?.first, 1, "the glasses' microphone is on")
        XCTAssertTrue(model.glasses.keepsAwake)

        // Another wake during a conversation changes nothing.
        fake.reply([1, 0xFE, 2])
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertTrue(model.session.isActive)
        await model.session.end()
        XCTAssertFalse(model.glasses.keepsAwake)
    }

    func testSoundWakeWithNoSpeechGoesBackToSleep() async throws {
        let gemini = try await QuietGemini()
        defer { gemini.stop() }
        keys.save("test")
        let fake = FakeGlasses()
        let model = await ready(fake)
        model.session.gemini.endpoint = gemini.endpoint
        model.noSpeechLimit = 1
        var ends: [VoiceSessionEnd] = []
        let ended = model.session.onEnd
        model.session.onEnd = { ends.append($0); ended?($0) }

        fake.reply([1, 0xFE, 1])   // woken by a sound
        await until({ model.session.isConnected }, "no conversation")
        await until({ !ends.isEmpty }, "did not end")
        XCTAssertEqual(ends, [.noSpeech])
        XCTAssertNil(model.message)
        // Straight back to standby: asked now (bit2), with sound wake and listening on wake.
        await until({ model.glasses.powerState == .standby }, "not asleep")
        XCTAssertEqual(fake.payloads(of: 0x32).last, [0b111, 16, 0, 0, 0])

        // A press still starts an ordinary conversation, with no quiet end.
        fake.reply([1, 0xFE, 2])
        await until({ model.session.isConnected }, "no conversation")
        try await Task.sleep(for: .milliseconds(1500))
        XCTAssertTrue(model.session.isActive)
        await model.session.end()
    }

    func testFirmwareBannerFor0833NotFor0835() async {
        let old = FakeGlasses()
        old.ready = [0x01, 0x0a, 2, 0x1C] + Array("0.8.33".utf8)
        let model = await ready(old)
        let banner = model.firmwareBanner ?? ""
        XCTAssertTrue(banner.contains("0.8.33"), banner)
        XCTAssertTrue(banner.contains("forget the glasses"), banner)
        model.dismissFirmwareBanner()
        XCTAssertNil(model.firmwareBanner)

        // Back on the next connection.
        old.drop()
        await until({ model.glasses.connectionState != .ready })
        await until({ model.glasses.connectionState == .ready }, "no reconnect")
        XCTAssertNotNil(model.firmwareBanner)

        defaults = UserDefaults(suiteName: UUID().uuidString)
        let current = await ready(FakeGlasses())
        XCTAssertNil(current.firmwareBanner)
    }

    func testWakeOnSoundOffDisablesSoundWake() async {
        let fake = FakeGlasses()
        let model = await ready(fake)
        // Idle 30 s, sound wake and listening on wake, a 16 kHz PCM wake microphone (no echo cancelling).
        await until({ fake.payloads(of: 0x32).last == [0b011, 16, 0, 0, 30] }, "no policy")
        model.wakesOnSound = false
        await until({ fake.payloads(of: 0x32).last == [0b010, 16, 0, 0, 30] }, "sound wake still on")
        XCTAssertEqual(model.glasses.standbyPolicy?.soundWake, false)
        XCTAssertFalse(make().wakesOnSound)
    }

    func testTheModelIsToldWhetherItCanSee() {
        XCTAssertTrue(Persona.rules(hasGlasses: true).contains("look tool"))
        XCTAssertTrue(Persona.rules(hasGlasses: false).contains("cannot see"))
    }
}
