import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        Form {
            Section("Transcription") {
                SecureField("Deepgram API Key", text: $appState.deepgramApiKey)
                    .textFieldStyle(.roundedBorder)
            }

            Section("AI Provider") {
                Picker("Provider", selection: $appState.selectedProvider) {
                    Text("Claude").tag("claude")
                    Text("OpenAI").tag("openai")
                    Text("Ollama (local)").tag("ollama")
                }

                switch appState.selectedProvider {
                case "claude":
                    SecureField("Claude API Key", text: $appState.claudeApiKey)
                        .textFieldStyle(.roundedBorder)
                case "openai":
                    SecureField("OpenAI API Key", text: $appState.openaiApiKey)
                        .textFieldStyle(.roundedBorder)
                case "ollama":
                    Text("Make sure Ollama is running locally on port 11434.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                default:
                    EmptyView()
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 450)
        .padding()
        .onChange(of: appState.deepgramApiKey) { _, _ in appState.saveSettings() }
        .onChange(of: appState.claudeApiKey) { _, _ in appState.saveSettings() }
        .onChange(of: appState.openaiApiKey) { _, _ in appState.saveSettings() }
        .onChange(of: appState.selectedProvider) { _, _ in appState.saveSettings() }
    }
}
