import CmdTabCore
import SwiftUI

struct SettingsView: View {
    var settings: SettingsStore = SettingsStore.fromEnvironment(ProcessInfo.processInfo.environment)

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("CmdTab")
                .font(.title)
                .fontWeight(.semibold)

            Text("Shortcut")
                .font(.headline)
            Text("\(settings.activationChord.modifiers.sorted().joined(separator: " + ")) + \(settings.activationChord.key)")
                .font(.system(.body, design: .monospaced))
            Text("Configure before launch with CMDTAB_ACTIVATION_KEY and CMDTAB_ACTIVATION_MODIFIERS. Supported keys: Space, Grave, Escape, Tab. Command+Tab is reserved and ignored.")
                .foregroundStyle(.secondary)

            Toggle("Show ScreenCaptureKit thumbnails when Screen Recording is granted", isOn: .constant(settings.showPreviews))
                .disabled(true)
            Toggle("Include minimized windows", isOn: .constant(settings.includeMinimizedWindows))
                .disabled(true)

            Spacer()
        }
        .padding(24)
        .frame(minWidth: 420, minHeight: 260, alignment: .topLeading)
    }
}

#Preview {
    SettingsView()
}
