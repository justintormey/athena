import BrilliantKit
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

    func testTheModelIsToldWhetherItCanSee() {
        XCTAssertTrue(Persona.rules(hasGlasses: true).contains("look tool"))
        XCTAssertTrue(Persona.rules(hasGlasses: false).contains("cannot see"))
    }
}
