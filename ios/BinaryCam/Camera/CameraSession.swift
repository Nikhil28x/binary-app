import AVFoundation
import CoreMedia
import CoreVideo
import Combine
import UIKit

/// Owns the AVCaptureSession. UI-observable state is published on the main actor;
/// session configuration runs on a dedicated serial queue.
final class CameraSession: ObservableObject, @unchecked Sendable {
    @MainActor @Published private(set) var isRunning: Bool = false
    @MainActor @Published private(set) var lastError: String?

    let frameProvider = FrameProvider()

    private let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "binarycam.camera.session")
    private let videoQueue = DispatchQueue(label: "binarycam.camera.video", qos: .userInteractive)

    private var configured = false

    func start() async {
        let granted = await Self.requestCameraPermission()
        guard granted else {
            await MainActor.run { self.lastError = "Camera permission denied." }
            return
        }
        sessionQueue.async { [weak self] in
            guard let self else { return }
            self.configureIfNeeded()
            if !self.session.isRunning {
                self.session.startRunning()
                let running = self.session.isRunning
                Task { @MainActor in self.isRunning = running }
            }
        }
    }

    func stop() {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            if self.session.isRunning { self.session.stopRunning() }
            Task { @MainActor in self.isRunning = false }
        }
    }

    @MainActor
    func requestPhoto() {
        // Phase 6 will implement photo capture from the Metal drawable.
        let g = UIImpactFeedbackGenerator(style: .rigid)
        g.impactOccurred()
    }

    // MARK: - Permission

    private static func requestCameraPermission() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: return true
        case .notDetermined:
            return await withCheckedContinuation { cont in
                AVCaptureDevice.requestAccess(for: .video) { ok in cont.resume(returning: ok) }
            }
        default: return false
        }
    }

    // MARK: - Configuration (sessionQueue only)

    private func configureIfNeeded() {
        dispatchPrecondition(condition: .onQueue(sessionQueue))
        guard !configured else { return }

        session.beginConfiguration()
        session.sessionPreset = .hd1920x1080

        if let device = preferredCamera(),
           let input = try? AVCaptureDeviceInput(device: device),
           session.canAddInput(input) {
            session.addInput(input)
            configureFrameRate(device: device, target: 30)
        } else {
            Task { @MainActor in self.lastError = "No camera available." }
            session.commitConfiguration()
            return
        }

        let output = AVCaptureVideoDataOutput()
        output.alwaysDiscardsLateVideoFrames = true
        output.videoSettings = [
            kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA)
        ]
        output.setSampleBufferDelegate(frameProvider, queue: videoQueue)

        if session.canAddOutput(output) {
            session.addOutput(output)
            if let conn = output.connection(with: .video) {
                conn.videoRotationAngle = 90
                conn.isVideoMirrored = false
            }
        }

        session.commitConfiguration()
        configured = true
    }

    private func preferredCamera() -> AVCaptureDevice? {
        let types: [AVCaptureDevice.DeviceType] = [
            .builtInTripleCamera, .builtInDualWideCamera, .builtInWideAngleCamera
        ]
        let discovery = AVCaptureDevice.DiscoverySession(
            deviceTypes: types,
            mediaType: .video,
            position: .back
        )
        return discovery.devices.first
    }

    private func configureFrameRate(device: AVCaptureDevice, target: Int32) {
        guard let range = device.activeFormat.videoSupportedFrameRateRanges.first else { return }
        let fps = max(min(Double(target), range.maxFrameRate), range.minFrameRate)
        do {
            try device.lockForConfiguration()
            device.activeVideoMinFrameDuration = CMTime(value: 1, timescale: CMTimeScale(fps))
            device.activeVideoMaxFrameDuration = CMTime(value: 1, timescale: CMTimeScale(fps))
            device.unlockForConfiguration()
        } catch {
            // Non-fatal.
        }
    }
}
