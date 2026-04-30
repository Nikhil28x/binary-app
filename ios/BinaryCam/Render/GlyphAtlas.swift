import Foundation
import Metal
import CoreText
import CoreGraphics

/// Builds a 2-cell texture: left half is "0", right half is "1", both in white on black.
/// Sampled by the shader with cellUV.
enum GlyphAtlas {
    static func makeTexture(device: MTLDevice, cellSize: Int = 128) -> MTLTexture? {
        let w = cellSize * 2
        let h = cellSize
        guard
            let cs = CGColorSpace(name: CGColorSpace.sRGB),
            let ctx = CGContext(
                data: nil,
                width: w, height: h,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: cs,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
        else { return nil }

        ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))

        let fontSize = CGFloat(cellSize) * 0.85
        let font = pickMonoFont(size: fontSize)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: CGColor(red: 1, green: 1, blue: 1, alpha: 1)
        ]
        drawGlyph("0", in: CGRect(x: 0,        y: 0, width: cellSize, height: cellSize), ctx: ctx, attrs: attrs)
        drawGlyph("1", in: CGRect(x: cellSize, y: 0, width: cellSize, height: cellSize), ctx: ctx, attrs: attrs)

        guard let img = ctx.makeImage() else { return nil }

        let desc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .rgba8Unorm,
            width: w, height: h,
            mipmapped: false
        )
        desc.usage = [.shaderRead]
        desc.storageMode = .shared
        guard let tex = device.makeTexture(descriptor: desc) else { return nil }

        guard let data = ctx.data else { return nil }
        let bpr = ctx.bytesPerRow
        tex.replace(
            region: MTLRegionMake2D(0, 0, w, h),
            mipmapLevel: 0,
            withBytes: data,
            bytesPerRow: bpr
        )
        _ = img // keep reference alive until upload completes
        return tex
    }

    private static func drawGlyph(_ ch: String,
                                  in rect: CGRect,
                                  ctx: CGContext,
                                  attrs: [NSAttributedString.Key: Any]) {
        let str = NSAttributedString(string: ch, attributes: attrs)
        let line = CTLineCreateWithAttributedString(str)
        let bounds = CTLineGetBoundsWithOptions(line, [.useGlyphPathBounds])

        let x = rect.midX - bounds.midX
        let y = rect.midY - bounds.midY
        ctx.textMatrix = .identity
        ctx.textPosition = CGPoint(x: x, y: y)
        CTLineDraw(line, ctx)
    }

    private static func pickMonoFont(size: CGFloat) -> CTFont {
        let candidates = [
            "BerkeleyMono-Bold", "BerkeleyMono-Regular",
            "IBMPlexMono-Bold", "IBMPlexMono-Medium",
            "JetBrainsMono-Bold", "JetBrainsMono-Medium",
            "Menlo-Bold", "Menlo-Regular"
        ]
        for name in candidates {
            let f = CTFontCreateWithName(name as CFString, size, nil)
            let actual = CTFontCopyPostScriptName(f) as String
            if actual == name { return f }
        }
        // System monospaced fallback (always present).
        let desc = CTFontDescriptorCreateWithAttributes([
            kCTFontFamilyNameAttribute: "Menlo"
        ] as CFDictionary)
        return CTFontCreateWithFontDescriptor(desc, size, nil)
    }
}
