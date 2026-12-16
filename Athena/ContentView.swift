import BrilliantKit
import SwiftUI

struct ContentView: View {
    let model: AthenaModel
    @State private var showsSettings = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if let advice = model.firmwareBanner { banner(advice) }
                transcript
                footer
            }
            .navigationTitle("Athena")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showsSettings = true } label: {
                        // iOS 26 drops a Label's text in a toolbar.
                        HStack(spacing: 5) {
                            Image(systemName: "eyeglasses")
                            Text(model.glassesLabel).font(.subheadline)
                        }
                        .padding(.horizontal, 4)
                    }
                    .tint(model.glasses.connectionState == .ready ? .green : .secondary)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Settings", systemImage: "gearshape") { showsSettings = true }
                }
            }
            .sheet(isPresented: $showsSettings) { SettingsView(model: model) }
        }
    }

    @ViewBuilder private var transcript: some View {
        if model.transcript.isEmpty, model.photo == nil {
            ContentUnavailableView {
                Label(model.session.isActive ? "Go ahead" : "Ask out loud", systemImage: "waveform")
            } description: {
                Text(model.session.isActive
                     ? "Just talk. Say you're done when you're done."
                     : "Press the button on your glasses, or start here. Your words, any photos, and roughly where you are if you allow it go to Google during a conversation. Nothing is sent outside one.")
            }
        } else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    ForEach(model.transcript) { entry in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(entry.speaker == .user ? "You" : "Athena")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Text(entry.text.trimmingCharacters(in: .whitespacesAndNewlines))
                                .foregroundStyle(entry.speaker == .user ? .secondary : .primary)
                                .textSelection(.enabled)
                            if let suggestions = entry.suggestions {
                                SearchSuggestions(html: suggestions)
                                    .frame(height: SearchSuggestions.height)
                                    .padding(.top, 6)
                            }
                        }
                    }
                    if let photo = model.photo {
                        Image(uiImage: photo)
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .accessibilityLabel("The photo Athena is looking at")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
            }
            .defaultScrollAnchor(.bottom)
        }
    }

    private var footer: some View {
        VStack(spacing: 12) {
            if let message = model.message {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
            }
            Text(model.status)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            if model.session.isActive {
                HStack {
                    secondary(model.session.isMuted ? "Unmute" : "Mute",
                              model.session.isMuted ? "mic.slash" : "mic") { model.session.toggleMicrophone() }
                    secondary("Hush", "speaker.slash") { model.session.stopSpeaking() }
                        .disabled(!model.session.isSpeaking)
                    if model.session.usesGlasses {
                        secondary("Photo", "camera") { Task { await model.session.takePhoto() } }
                            .disabled(model.session.isTakingPhoto)
                    }
                }
            }

            Button {
                if model.hasKey || model.session.isActive { model.toggle() } else { showsSettings = true }
            } label: {
                Text(model.session.isActive ? "End" : model.hasKey ? "Start talking" : "Add your Gemini key")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(model.session.isActive ? .red : .accentColor)
        }
        .padding()
        .background(.bar)
    }

    private func banner(_ advice: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            Text(advice)
                .font(.footnote)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button("Dismiss") { model.dismissFirmwareBanner() }
                .font(.footnote.weight(.semibold))
        }
        .padding()
        .background(Color.orange.opacity(0.15))
    }

    private func secondary(_ title: String, _ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.subheadline)
                .frame(maxWidth: .infinity, minHeight: 32)
        }
        .buttonStyle(.bordered)
    }
}
