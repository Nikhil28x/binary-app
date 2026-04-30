#ifndef ShaderTypes_h
#define ShaderTypes_h

#include <simd/simd.h>

typedef struct {
    simd_float2 viewportSize;   // pixels
    simd_float2 cameraSize;     // pixels of source camera texture (rotated to portrait)
    float       cellPx;         // glyph cell size in destination pixels
    float       time;           // seconds since app start
    float       jitterAmount;   // 0..1, fraction of luma noise
    float       edgeScrollPx;   // px / second of vertical scroll for edge field
    simd_float3 bg;
    simd_float3 dim;
    simd_float3 glyph;
    simd_float3 glyphForeground;
    simd_float3 accent;
    float       useMask;        // 0/1 — whether mask texture is valid
    float       useEdge;        // 0/1 — whether edge texture is valid
    float       cameraAspect;   // source w/h (for aspect-fill)
    float       _pad0;
} Uniforms;

#endif /* ShaderTypes_h */
