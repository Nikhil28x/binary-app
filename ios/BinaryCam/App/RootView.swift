import SwiftUI

struct RootView: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @StateObject private var camera = CameraSession()
    @StateObject private var capture = CaptureController()

    var body: some View {
        ZStack {
            themeStore.current.bg.asColor.ignoresSafeArea()

            ViewfinderView(camera: camera, theme: themeStore.current, capture: capture)
                .ignoresSafeArea()

            HUDOverlay(theme: themeStore.current,
                       cameraReady: camera.isRunning)
                .allowsHitTesting(false)

            // Shutter flash
            Color.white
                .opacity(capture.flashOpacity)
                .ignoresSafeArea()
                .allowsHitTesting(false)

            // Saved toast
            if capture.savedToast {
                VStack {
                    Spacer()
                    Text("> SAVED TO PHOTOS")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .background(.black.opacity(0.7))
                        .clipShape(Capsule())
                        .padding(.bottom, 130)
                        .transition(.opacity)
                }
                .allowsHitTesting(false)
            }

            VStack {
                Spacer()
                ShutterControls(
                    onCycleTheme: { themeStore.cycle() },
                    onShutter: { capture.shutter() },
                    theme: themeStore.current
                )
                .padding(.bottom, 24)
            }
        }
        .task {
            await camera.start()
        }
        .onDisappear {
            camera.stop()
        }
    }
}

#Preview {
    RootView().environmentObject(ThemeStore())
}
