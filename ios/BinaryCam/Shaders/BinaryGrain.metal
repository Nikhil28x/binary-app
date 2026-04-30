#include <metal_stdlib>
#include "ShaderTypes.h"
using namespace metal;

struct VSOut {
    float4 position [[position]];
    float2 uv;
};

// Fullscreen triangle — no vertex buffer needed.
vertex VSOut bc_vertex(uint vid [[vertex_id]]) {
    float2 positions[3] = {
        float2(-1.0, -3.0),
        float2(-1.0,  1.0),
        float2( 3.0,  1.0)
    };
    float2 uvs[3] = {
        float2(0.0, 2.0),
        float2(0.0, 0.0),
        float2(2.0, 0.0)
    };
    VSOut o;
    o.position = float4(positions[vid], 0.0, 1.0);
    o.uv = uvs[vid];
    return o;
}

static inline float bc_hash(float2 p) {
    p = fract(p * float2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

// Aspect-fill (cover) mapping from viewport UV to camera UV.
static inline float2 bc_aspectFillUV(float2 uv, float viewAspect, float camAspect) {
    float2 out = uv;
    if (camAspect > viewAspect) {
        float scale = viewAspect / camAspect;
        out.x = (uv.x - 0.5) * scale + 0.5;
    } else {
        float scale = camAspect / viewAspect;
        out.y = (uv.y - 0.5) * scale + 0.5;
    }
    return clamp(out, 0.0, 1.0);
}

static inline float bc_lumaAt(texture2d<float, access::sample> tex,
                              sampler s,
                              float2 uv) {
    float3 rgb = tex.sample(s, uv).rgb;
    return dot(rgb, float3(0.2126, 0.7152, 0.0722));
}

// Sobel-style edge magnitude in camera-UV space.
static inline float bc_edgeAt(texture2d<float, access::sample> tex,
                              sampler s,
                              float2 uv,
                              float2 texel) {
    float tl = bc_lumaAt(tex, s, uv + texel * float2(-1.0, -1.0));
    float t  = bc_lumaAt(tex, s, uv + texel * float2( 0.0, -1.0));
    float tr = bc_lumaAt(tex, s, uv + texel * float2( 1.0, -1.0));
    float l  = bc_lumaAt(tex, s, uv + texel * float2(-1.0,  0.0));
    float r  = bc_lumaAt(tex, s, uv + texel * float2( 1.0,  0.0));
    float bl = bc_lumaAt(tex, s, uv + texel * float2(-1.0,  1.0));
    float b  = bc_lumaAt(tex, s, uv + texel * float2( 0.0,  1.0));
    float br = bc_lumaAt(tex, s, uv + texel * float2( 1.0,  1.0));

    float gx = -tl - 2.0 * l - bl + tr + 2.0 * r + br;
    float gy = -tl - 2.0 * t  - tr + bl + 2.0 * b  + br;
    return sqrt(gx * gx + gy * gy);
}

fragment float4 bc_binaryGrain(VSOut in [[stage_in]],
                               texture2d<float, access::sample> camera   [[texture(0)]],
                               texture2d<float, access::sample> mask     [[texture(1)]],
                               texture2d<float, access::sample> edge     [[texture(2)]],
                               texture2d<float, access::sample> glyphs   [[texture(3)]],
                               constant Uniforms& u [[buffer(0)]]) {
    constexpr sampler s(address::clamp_to_edge, filter::linear);

    float2 uv = in.uv;
    float viewAspect = u.viewportSize.x / u.viewportSize.y;

    // Cell coords in viewport pixel space.
    float2 cellSizeUV = float2(u.cellPx) / u.viewportSize;
    float2 cellId     = floor(uv / cellSizeUV);
    float2 cellUV     = (uv - cellId * cellSizeUV) / cellSizeUV;
    float2 cellCenter = (cellId + 0.5) * cellSizeUV;

    // Camera UV, aspect-filled.
    float2 camUV = bc_aspectFillUV(uv, viewAspect, u.cameraAspect);
    float2 cellCamUV = bc_aspectFillUV(cellCenter, viewAspect, u.cameraAspect);

    // 1. Base color = the camera, untouched.
    float3 baseColor = camera.sample(s, camUV).rgb;

    // 2. Edge strength sampled at this cell's center, in camera-pixel units.
    float2 texel = 1.0 / u.cameraSize;
    float edgeMag = bc_edgeAt(camera, s, cellCamUV, texel * 1.5);

    // Smooth threshold so the outline is a clean band, not a binary cut-off.
    // Tuned for typical indoor lighting; range is ~0.0–4.0 from the Sobel above.
    float lo = 0.55;
    float hi = 1.35;
    float edgeMask = smoothstep(lo, hi, edgeMag);

    if (edgeMask < 0.01) {
        return float4(baseColor, 1.0);
    }

    // 3. Pick glyph "0" or "1" based on luma + a hash so it doesn't look striped.
    float luma = bc_lumaAt(camera, s, cellCamUV);
    float n    = bc_hash(cellId + floor(u.time * 8.0));
    float pick = luma * 0.6 + n * 0.4;
    float which = pick > 0.5 ? 1.0 : 0.0;

    // 4. Sample the glyph atlas (left half "0", right half "1").
    float2 atlasUV = float2((which * 0.5) + cellUV.x * 0.5, cellUV.y);
    float  glyphAlpha = glyphs.sample(s, atlasUV).r;

    // 5. Compose: white glyph on top of the camera, fading away from edges.
    float3 glyphColor = float3(1.0);
    float  alpha      = glyphAlpha * edgeMask;
    float3 outColor   = mix(baseColor, glyphColor, clamp(alpha, 0.0, 1.0));

    return float4(outColor, 1.0);
}
