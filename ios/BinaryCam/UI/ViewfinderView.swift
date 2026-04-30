import SwiftUI
import MetalKit

struct ViewfinderView: UIViewRepresentable {
    let camera: CameraSession
    let theme: Theme
    let capture: CaptureController

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> MTKView {
        let device = MTLCreateSystemDefaultDevice()!
        let view = MTKView(frame: .zero, device: device)
        view.colorPixelFormat = .bgra8Unorm
        view.framebufferOnly = false  // needed so we can blit the drawable for photo capture
        view.isOpaque = true
        view.clearColor = MTLClearColorMake(0, 0, 0, 1)
        view.preferredFramesPerSecond = 60
        view.contentMode = .scaleAspectFill

        if let renderer = MetalRenderer(
            device: device,
            frameProvider: camera.frameProvider,
            pixelFormat: view.colorPixelFormat
        ) {
            renderer.theme = theme
            view.delegate = renderer
            context.coordinator.renderer = renderer
            capture.attach(renderer)
        }
        return view
    }

    func updateUIView(_ uiView: MTKView, context: Context) {
        context.coordinator.renderer?.theme = theme
    }

    final class Coordinator {
        var renderer: MetalRenderer?
    }
}
