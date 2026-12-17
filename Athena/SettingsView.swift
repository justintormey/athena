import BrilliantKit
import BrilliantKitGemini
import SwiftUI

struct SettingsView: View {
    @Bindable var model: AthenaModel
    @State private var newKey = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                GlassesStatusSection(glasses: model.glasses)

                Section {
                    if model.hasKey {
                        LabeledContent("Key", value: "Saved")
                        Button("Remove Key", role: .destructive) { model.saveKey("") }
                    } else {
                        SecureField("Paste your key", text: $newKey)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .onSubmit(saveKey)
                        Button("Save Key", action: saveKey)
                            .disabled(newKey.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                } header: {
                    Text("Gemini")
                } footer: {
                    Text("Kept in this iPhone's Keychain.")
                }

                Section {
                    Toggle("Speak replies", isOn: $model.speaksReplies)
                    Picker("Voice", selection: $model.voice) {
                        ForEach(GeminiVoice.allCases, id: \.self) { Text($0.displayName).tag($0) }
                    }
                    .disabled(!model.speaksReplies)
                    Toggle("Play on the glasses", isOn: $model.repliesOnGlasses)
                        .disabled(!model.speaksReplies)
                } header: {
                    Text("Replies")
                } footer: {
                    Text("On glasses with a speaker, you can talk over a reply to stop it. Otherwise replies play on this iPhone or your headphones.")
                }

                Section {
                    Toggle("Wake when I speak", isOn: $model.wakesOnSound)
                    Stepper("Left or right: \(model.displayPanX)", value: $model.displayPanX, in: -HaloPan.limit...HaloPan.limit, step: 5)
                    Stepper("Up or down: \(model.displayPanY)", value: $model.displayPanY, in: -HaloPan.limit...HaloPan.limit, step: 5)
                    Button("Show Test Text") { Task { try? await model.glasses.displayText("Is this easy to read?") } }
                        .disabled(model.glasses.connectionState != .ready)
                    Button("Reset Position") {
                        model.displayPanX = 0
                        model.displayPanY = 0
                    }
                    .disabled(model.displayPanX == 0 && model.displayPanY == 0)
                } header: {
                    Text("Glasses")
                } footer: {
                    Text("The glasses sleep after 30 seconds without a conversation. A press wakes them, and so does talking near them when Wake when I speak is on; the words before the tone may be missed. The two steppers set where the text sits on the lens.")
                }

                Section {
                    TextEditor(text: $model.persona)
                        .frame(minHeight: 140)
                    Button("Reset to Standard") { model.persona = Persona.standard }
                        .disabled(model.persona == Persona.standard)
                } header: {
                    Text("Personality")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    private func saveKey() {
        model.saveKey(newKey)
        newKey = ""
    }
}
