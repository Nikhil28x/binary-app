import SwiftUI

struct HUDOverlay: View {
    let theme: Theme
    let cameraReady: Bool

    @State private var blink = false

    var body: some View {
        VStack {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("> BINARYCAM v0.1")
                    Text("> THEME  \(theme.name)")
                    Text(cameraReady ? "> SCANNING…" : "> CAM OFFLINE")
                        .opacity(cameraReady ? (blink ? 1.0 : 0.55) : 1.0)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(timestamp)
                    Text("MODE  GRAIN")
                }
            }
            .font(.system(size: 10, weight: .medium, design: .monospaced))
            .foregroundStyle(theme.glyph.asColor)
            .padding(.horizontal, 16)
            .padding(.top, 8)

            Spacer()
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true)) {
                blink.toggle()
            }
        }
    }

    private var timestamp: String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f.string(from: Date())
    }
}
