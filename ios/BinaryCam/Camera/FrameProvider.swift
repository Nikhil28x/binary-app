import AVFoundation
import CoreMedia
import CoreVideo

protocol FrameConsumer: AnyObject {
    func frameProvider(_ provider: FrameProvider, didProduce pixelBuffer: CVPixelBuffer, presentationTime: CMTime)
}

/// Thread-safe latest-frame holder with delegate callback. The Metal renderer
/// pulls from this on the GPU thread; the delegate fires on the capture queue.
final class FrameProvider: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {

    private let lock = NSLock()
    private var _latest: CVPixelBuffer?

    weak var consumer: FrameConsumer?

    var latest: CVPixelBuffer? {
        lock.lock(); defer { lock.unlock() }
        return _latest
    }

    func captureOutput(_ output: AVCaptureOutput,
                       didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let pts = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)

        lock.lock()
        _latest = pixelBuffer
        lock.unlock()

        consumer?.frameProvider(self, didProduce: pixelBuffer, presentationTime: pts)
    }
}
