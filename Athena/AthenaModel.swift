import BrilliantKit
import Foundation
import Observation
import UIKit

struct TranscriptEntry: Identifiable, Equatable {
    enum Speaker { case user, athena }
    let id = UUID()
    let speaker: Speaker
    var text: String
    /// Google's search suggestions, when the answer used search.
    var suggestions: String?
}

/// Joins the glasses, the conversation and the screen. BrilliantKit does the work.
@MainActor
@Observable
final class AthenaModel {
    let glasses: BrilliantManager
    let session: VoiceSession

    private(set) var transcript: [TranscriptEntry] = []
    /// The last photo of this conversation. Held in memory only, and dropped when it ends.
    private(set) var photo: UIImage?
    private(set) var message: String?
    private(set) var hasKey: Bool

    var voice: GeminiVoice { didSet { defaults.set(voice.rawValue, forKey: "voice") } }
    var persona: String { didSet { defaults.set(persona, forKey: "persona") } }
    var speaksReplies: Bool { didSet { defaults.set(speaksReplies, forKey: "speaksReplies") } }

    private let defaults: UserDefaults
    private let keys: KeyStore
    private let whereabouts = Whereabouts()
    private let findPlace: @MainActor () async throws -> String
    private var lookups: [Task<Void, Never>] = []
    private var background = UIBackgroundTaskIdentifier.invalid

    init(
        glasses: BrilliantManager, session: VoiceSession = VoiceSession(),
        defaults: UserDefaults = .standard, keys: KeyStore = KeyStore(),
        findPlace: (@MainActor () async throws -> String)? = nil
    ) {
        self.findPlace = findPlace ?? { [whereabouts] in try await whereabouts.find() }
        self.glasses = glasses
        self.session = session
        self.defaults = defaults
        self.keys = keys
        hasKey = !keys.read().isEmpty
        voice = defaults.string(forKey: "voice").flatMap(GeminiVoice.init) ?? .aoede
        persona = defaults.string(forKey: "persona") ?? Persona.standard
        speaksReplies = defaults.object(forKey: "speaksReplies") as? Bool ?? true

        session.onInputTranscript = { [weak self] in self?.add($0, from: .user) }
        session.onOutputTranscript = { [weak self] in self?.add($0, from: .athena) }
        session.onSearchSuggestions = { [weak self] in self?.show($0) }
        session.onToolCall = { [weak self] in self?.handle($0) }
        session.onPhoto = { [weak self] in self?.photo = UIImage(data: $0) }
        session.onEnd = { [weak self] in self?.ended($0) }
        glasses.onButtonSingle = { [weak self] in self?.toggle() }
        glasses.onButtonDouble = { [weak self] in
            guard let self, self.session.isActive else { return }
            Task { await self.session.takePhoto() }
        }
    }

    static func live() -> AthenaModel {
        #if DEBUG
        // Lets the simulator talk to BrilliantKit's virtual Halo and stand-in Gemini.
        let environment = ProcessInfo.processInfo.environment
        if let ports = environment["HALO_PORTS"]?.split(separator: ",").compactMap({ UInt16($0) }), !ports.isEmpty {
            let defaults = UserDefaults(suiteName: "virtual")!
            defaults.removePersistentDomain(forName: "virtual")
            let model = AthenaModel(
                glasses: BrilliantManager(defaults: defaults, transport: EmulatorTransport(ports: ports)),
                defaults: defaults, keys: KeyStore(service: "virtual")
            )
            if let endpoint = environment["GEMINI_ENDPOINT"].flatMap(URL.init) {
                model.session.gemini.endpoint = endpoint
                model.saveKey("stand-in")
            }
            return model
        }
        #endif
        let model = AthenaModel(glasses: BrilliantManager(restoreIdentifier: "Athena.glasses"))
        // The first time waits for a tap, so iOS asks about Bluetooth when it makes sense.
        if model.glasses.chosen != nil { Task { await model.glasses.connectAndPrepare() } }
        return model
    }

    // MARK: Conversation

    /// The glasses button and the button on screen do the same thing.
    func toggle() {
        if session.isActive {
            Task { await session.end() }
        } else {
            Task { await start() }
        }
    }

    func start() async {
        guard !session.isActive else { return }
        let key = keys.read()
        guard !key.isEmpty else {
            message = "Add your Gemini key in Settings first."
            try? await glasses.displayText("Add a key on your phone")
            return
        }
        transcript = []
        photo = nil
        message = nil
        holdAwake()
        lookups.append(Task { await whereabouts.prepare() })
        let hasGlasses = glasses.connectionState == .ready
        do {
            try await session.start(config: VoiceSessionConfig(
                apiKey: key,
                voice: voice,
                systemInstruction: persona + "\n\n" + Persona.rules(hasGlasses: hasGlasses),
                glasses: glasses,
                functionDeclarations: [Whereabouts.tool],
                searchesWeb: true,
                speaksReplies: speaksReplies
            ))
        } catch {
            message = error.localizedDescription
        }
        letSleep()
    }

    private func ended(_ reason: VoiceSessionEnd) {
        photo = nil
        lookups.forEach { $0.cancel() }
        lookups = []
        whereabouts.forget()
        if case .failed(let text) = reason { message = text }
    }

    private func add(_ text: String, from speaker: TranscriptEntry.Speaker) {
        if transcript.last?.speaker == speaker {
            transcript[transcript.count - 1].text += text
        } else {
            transcript.append(TranscriptEntry(speaker: speaker, text: text))
        }
    }

    /// They arrive as the answer ends, so they belong to the latest one.
    private func show(_ suggestions: String) {
        guard let answer = transcript.lastIndex(where: { $0.speaker == .athena }) else { return }
        transcript[answer].suggestions = suggestions
    }

    private func handle(_ calls: [GeminiToolCall]) {
        for call in calls {
            lookups.append(Task {
                let result: [String: Any]
                do {
                    result = ["near": try await findPlace(), "accuracy": "within a few kilometers"]
                } catch {
                    result = ["error": "\(error.localizedDescription) Ask them where they are."]
                }
                guard !Task.isCancelled else { return }
                try? await session.gemini.sendToolResponse(id: call.id, name: call.name, result: result)
            })
        }
    }

    /// Asks iOS for time to connect when the button is pressed with the phone
    /// locked. After that, the sound arriving from the glasses keeps it going.
    private func holdAwake() {
        letSleep()
        background = UIApplication.shared.beginBackgroundTask { [weak self] in
            MainActor.assumeIsolated { self?.letSleep() }
        }
    }

    private func letSleep() {
        guard background != .invalid else { return }
        UIApplication.shared.endBackgroundTask(background)
        background = .invalid
    }

    // MARK: Settings

    func saveKey(_ key: String) {
        if !keys.save(key) { message = "The key could not be saved." }
        hasKey = !keys.read().isEmpty
    }

    // MARK: Status

    var glassesLabel: String {
        let status = GlassesStatus(glasses)
        guard status.isReady else { return status.isBusy ? status.stateText : "Connect" }
        return glasses.batteryLevel.map { "\($0)%" } ?? "Connected"
    }

    var status: String {
        guard session.isActive else {
            return glasses.connectionState == .ready ? "Press the button on your glasses" : "Ready on this iPhone"
        }
        if let notice = session.notice { return notice }
        if session.isTakingPhoto { return "Taking a photo" }
        if session.isSpeaking { return "Answering" }
        if !session.isListening { return "Microphone off" }
        return session.usesGlasses ? "Listening through your glasses" : "Listening on this iPhone"
    }
}
