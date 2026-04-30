import SwiftUI
import UIKit

/// Bridge between SwiftUI and the MetalRenderer for shutter actions.
@MainActor
final class CaptureController: ObservableObject {
    weak var renderer: MetalRenderer?

    @Published var flashOpacity: Double = 0.0
    @Published var savedToast: Bool = false

    func attach(_ renderer: MetalRenderer) {
        self.renderer = renderer
        renderer.onCaptureComplete = { [weak self] ok in
            Task { @MainActor in self?.handleResult(ok) }
        }
    }

    func shutter() {
        UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
        renderer?.requestPhoto()
        // Quick white flash.
        flashOpacity = 1.0
        withAnimation(.easeOut(duration: 0.18)) { flashOpacity = 0.0 }
    }

    private func handleResult(_ ok: Bool) {
        guard ok else { return }
        savedToast = true
        Task {
            try? await Task.sleep(nanoseconds: 1_400_000_000)
            await MainActor.run { self.savedToast = false }
        }
    }
}
