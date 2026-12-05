import SwiftUI

struct SettingsView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Oscillate")
                .font(.system(size: 18, weight: .semibold))
            Text("Settings arrive as features land.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
            Spacer()
        }
        .padding(20)
        .frame(width: 420, height: 220, alignment: .topLeading)
    }
}
