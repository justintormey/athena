import BrilliantKit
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

                Section("Replies") {
                    Toggle("Speak replies", isOn: $model.speaksReplies)
                    Picker("Voice", selection: $model.voice) {
                        ForEach(GeminiVoice.allCases, id: \.self) { Text($0.displayName).tag($0) }
                    }
                    .disabled(!model.speaksReplies)
                }

                Section {
                    TextEditor(text: $model.persona)
                        .frame(minHeight: 140)
                    Button("Reset to Standard") { model.persona = Persona.standard }
                        .disabled(model.persona == Persona.standard)
                } header: {
                    Text("Personality")
                }

                Section("Model") {
                    Picker("Gemini model", selection: $model.model) {
                        ForEach(AthenaModel.models, id: \.self) { Text($0).tag($0) }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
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
