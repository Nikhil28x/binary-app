import SwiftUI

struct ShutterControls: View {
    let onCycleTheme: () -> Void
    let onShutter: () -> Void
    let theme: Theme

    var body: some View {
        HStack(spacing: 32) {
            controlButton(label: "0/1") { onCycleTheme() }

            Button(action: onShutter) {
                ZStack {
                    Circle()
                        .stroke(theme.glyph.asColor, lineWidth: 2)
                        .frame(width: 76, height: 76)
                    Circle()
                        .fill(theme.glyph.asColor)
                        .frame(width: 60, height: 60)
                    Text("REC")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(theme.bg.asColor)
                }
            }
            .buttonStyle(.plain)

            controlButton(label: "···") { /* future settings */ }
        }
    }

    private func controlButton(label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .foregroundStyle(theme.glyph.asColor)
                .frame(width: 52, height: 52)
                .overlay(
                    Circle().stroke(theme.glyph.asColor.opacity(0.45), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}
