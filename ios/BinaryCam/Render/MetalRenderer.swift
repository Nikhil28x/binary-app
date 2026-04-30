import Foundation
import Metal
import MetalKit
import CoreVideo
import CoreImage
import UIKit
import simd

final class MetalRenderer: NSObject, MTKViewDelegate {
    let device: MTLDevice
    private let commandQueue: MTLCommandQueue
    private let pipelineState: MTLRenderPipelineState
    private let textureCache: CVMetalTextureCache
    private let glyphTexture: MTLTexture
    private let dummyTexture: MTLTexture
    private let ciContext: CIContext

    private weak var frameProvider: FrameProvider?
    private let startTime = CFAbsoluteTimeGetCurrent()

    var theme: Theme = .matrix
    var cellPx: Float = 8.0
    var jitterAmount: Float = 0.04

    private var pendingCapture: Bool = false
    private let captureLock = NSLock()
    var onCaptureComplete: ((Bool) -> Void)?

    init?(device: MTLDevice, frameProvider: FrameProvider, pixelFormat: MTLPixelFormat) {
        guard let queue = device.makeCommandQueue() else { return nil }
        self.device = device
        self.commandQueue = queue
        self.frameProvider = frameProvider
        self.ciContext = CIContext(mtlDevice: device, options: [.workingColorSpace: NSNull()])

        var cache: CVMetalTextureCache?
        CVMetalTextureCacheCreate(kCFAllocatorDefault, nil, device, nil, &cache)
        guard let cache else { return nil }
        self.textureCache = cache

        guard
            let library = device.makeDefaultLibrary(),
            let vfn = library.makeFunction(name: "bc_vertex"),
            let ffn = library.makeFunction(name: "bc_binaryGrain")
        else {
            assertionFailure("Failed to load Metal library / functions")
            return nil
        }

        let desc = MTLRenderPipelineDescriptor()
        desc.vertexFunction = vfn
        desc.fragmentFunction = ffn
        desc.colorAttachments[0].pixelFormat = pixelFormat
        do {
            self.pipelineState = try device.makeRenderPipelineState(descriptor: desc)
        } catch {
            assertionFailure("Pipeline state failure: \(error)")
            return nil
        }

        guard let glyph = GlyphAtlas.makeTexture(device: device) else { return nil }
        self.glyphTexture = glyph

        let dummyDesc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .r8Unorm, width: 1, height: 1, mipmapped: false
        )
        dummyDesc.usage = [.shaderRead]
        dummyDesc.storageMode = .shared
        guard let dummy = device.makeTexture(descriptor: dummyDesc) else { return nil }
        var zero: UInt8 = 0
        dummy.replace(region: MTLRegionMake2D(0, 0, 1, 1), mipmapLevel: 0, withBytes: &zero, bytesPerRow: 1)
        self.dummyTexture = dummy

        super.init()
    }

    /// Arm a still capture. The next rendered frame will be saved to Photos.
    func requestPhoto() {
        captureLock.lock()
        pendingCapture = true
        captureLock.unlock()
    }

    // MARK: - MTKViewDelegate

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) { /* noop */ }

    func draw(in view: MTKView) {
        guard
            let drawable = view.currentDrawable,
            let rpd = view.currentRenderPassDescriptor,
            let cmd = commandQueue.makeCommandBuffer(),
            let enc = cmd.makeRenderCommandEncoder(descriptor: rpd)
        else { return }

        let cameraTex = currentCameraTexture()
        let camW = Float(cameraTex?.width ?? 1)
        let camH = Float(cameraTex?.height ?? 1)
        let viewW = Float(view.drawableSize.width)
        let viewH = Float(view.drawableSize.height)

        var u = Uniforms(
            viewportSize: SIMD2<Float>(viewW, viewH),
            cameraSize: SIMD2<Float>(camW, camH),
            cellPx: cellPx * Float(view.contentScaleFactor),
            time: Float(CFAbsoluteTimeGetCurrent() - startTime),
            jitterAmount: jitterAmount,
            edgeScrollPx: 60.0,
            bg: theme.bg,
            dim: theme.dim,
            glyph: theme.glyph,
            glyphForeground: theme.glyphForeground,
            accent: theme.accent,
            useMask: 0.0,
            useEdge: 0.0,
            cameraAspect: camW / max(camH, 1.0),
            _pad0: 0.0
        )

        enc.setRenderPipelineState(pipelineState)
        enc.setFragmentTexture(cameraTex ?? dummyTexture, index: 0)
        enc.setFragmentTexture(dummyTexture, index: 1)
        enc.setFragmentTexture(dummyTexture, index: 2)
        enc.setFragmentTexture(glyphTexture, index: 3)
        enc.setFragmentBytes(&u, length: MemoryLayout<Uniforms>.stride, index: 0)
        enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        enc.endEncoding()

        // Photo capture: blit the drawable into a shared-storage texture, then
        // read it back on completion. Requires MTKView.framebufferOnly == false.
        captureLock.lock()
        let shouldCapture = pendingCapture
        if shouldCapture { pendingCapture = false }
        captureLock.unlock()

        var captureTex: MTLTexture?
        if shouldCapture {
            let dt = drawable.texture
            let cdesc = MTLTextureDescriptor.texture2DDescriptor(
                pixelFormat: dt.pixelFormat,
                width: dt.width,
                height: dt.height,
                mipmapped: false
            )
            cdesc.usage = [.shaderRead]
            cdesc.storageMode = .shared
            if let copy = device.makeTexture(descriptor: cdesc),
               let blit = cmd.makeBlitCommandEncoder() {
                blit.copy(
                    from: dt,
                    sourceSlice: 0,
                    sourceLevel: 0,
                    sourceOrigin: MTLOriginMake(0, 0, 0),
                    sourceSize: MTLSizeMake(dt.width, dt.height, 1),
                    to: copy,
                    destinationSlice: 0,
                    destinationLevel: 0,
                    destinationOrigin: MTLOriginMake(0, 0, 0)
                )
                blit.endEncoding()
                captureTex = copy
            }
        }

        cmd.present(drawable)

        if let captureTex {
            cmd.addCompletedHandler { [weak self] _ in
                self?.savePhoto(from: captureTex)
            }
        }

        cmd.commit()
    }

    // MARK: - Photo save

    private func savePhoto(from texture: MTLTexture) {
        let callback = onCaptureComplete
        guard let cg = makeCGImage(from: texture) else {
            DispatchQueue.main.async { callback?(false) }
            return
        }
        let image = UIImage(cgImage: cg)
        Task {
            let ok = await PhotoSaver.save(image)
            await MainActor.run { callback?(ok) }
        }
    }

    private func makeCGImage(from texture: MTLTexture) -> CGImage? {
        let ci = CIImage(mtlTexture: texture, options: [.colorSpace: CGColorSpaceCreateDeviceRGB()])
        guard let ci else { return nil }
        // Drawable comes out flipped vs. UIImage's coord system; flip vertically.
        let flipped = ci.transformed(by: CGAffineTransform(scaleX: 1, y: -1)
            .translatedBy(x: 0, y: -ci.extent.height))
        return ciContext.createCGImage(flipped, from: flipped.extent)
    }

    // MARK: - Camera → Metal texture

    private func currentCameraTexture() -> MTLTexture? {
        guard let pb = frameProvider?.latest else { return nil }
        let w = CVPixelBufferGetWidth(pb)
        let h = CVPixelBufferGetHeight(pb)

        var cvTex: CVMetalTexture?
        let status = CVMetalTextureCacheCreateTextureFromImage(
            kCFAllocatorDefault,
            textureCache,
            pb,
            nil,
            .bgra8Unorm,
            w, h,
            0,
            &cvTex
        )
        guard status == kCVReturnSuccess, let cvTex else { return nil }
        return CVMetalTextureGetTexture(cvTex)
    }
}
