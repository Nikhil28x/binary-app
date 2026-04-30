# BinaryCam

iOS camera app that **outlines** the live feed with `0`s and `1`s. Real camera, untouched, with a shimmering binary trace running along every detected edge in real time. Tap the shutter and what you see is what gets saved to Photos.

> Shot in MATRIX theme on an iPhone 15 Pro. The base image is your actual camera; only the glyphs along edges are added.

---

## Status

| Phase | What it does | Status |
|---|---|---|
| 0 | Project bootstrap (XcodeGen, Info.plist, asset catalog) | ✅ |
| 1 | Camera capture (AVCaptureSession, 1080p @ 30 fps, BGRA) | ✅ |
| 2 | Metal pipeline + GPU Sobel edge detection + binary glyph overlay | ✅ |
| 3 | Photo capture → save to Photos library | ✅ |
| 4 | Person segmentation (Vision) for cleaner human outlines | ⏳ |
| 5 | Object detection (Core ML / YOLO) + decode-style HUD labels | ⏳ |
| 6 | Video recording (AVAssetWriter, baked overlay) | ⏳ |
| 7 | Theme polish, post-processing (bloom, chromatic aberration), settings | ⏳ |

See [`PLAN.md`](PLAN.md) for the full roadmap.

---

## Quickstart

Requires macOS with **Xcode 16+** and **Homebrew**.

```bash
cd ios
./setup.sh                # installs xcodegen if needed, generates BinaryCam.xcodeproj
open BinaryCam.xcodeproj
```

In Xcode:
1. Pick your team in **Signing & Capabilities** (bundle id is `in.cosol.binarycam` — change if it conflicts with one of yours).
2. Select an **iPhone 13 or newer** as the run destination. The simulator has no camera, so you must run on hardware to see the actual outline trace.
3. ⌘R. Grant **Camera** + **Add to Photos** permissions on first launch.

If you don't have Xcode 26 yet you may also need to run once: `xcodebuild -downloadComponent MetalToolchain`.

---

## How it works

```
camera ──► CMSampleBuffer ──► CVMetalTextureCache (zero-copy) ──► MTKView
                                                                    │
                                                                    ▼
                                                        ┌──────────────────────┐
                                                        │  BinaryGrain.metal   │
                                                        │                      │
                                                        │  1. sample camera    │
                                                        │  2. Sobel edge mag   │
                                                        │     at cell center   │
                                                        │  3. if edge strong:  │
                                                        │       pick "0" or    │
                                                        │       "1" by luma+   │
                                                        │       hash(time)     │
                                                        │     blend white      │
                                                        │     glyph over feed  │
                                                        │     else: pass-thru  │
                                                        └──────────┬───────────┘
                                                                   ▼
                                              drawable ──► present (preview)
                                                       └─► blit to shared tex
                                                            ──► CIImage ──► UIImage
                                                            ──► PHPhotoLibrary
```

Edge detection is a 3×3 Sobel run **on the GPU per frame** from camera luma — no Vision/CPU work, no model files. Each cell of the screen-space grid is either passed through unchanged (camera color) or stamped with a `0` or `1` glyph drawn in white. The choice between `0` and `1` is `0.6 * luma + 0.4 * hash(cellId, time)` so the trace shimmers along moving edges instead of looking striped.

Photo capture reads the same Metal drawable that's on screen, so the saved JPG is pixel-identical to the viewfinder.

---

## Project layout

```
cool_app/
├── PLAN.md                     concept, architecture, full roadmap
├── README.md                   you are here
├── docs/
│   ├── aesthetic.md            theme tokens, type, motion, "what we are NOT"
│   ├── pinterest-refs.md       reference search terms
│   └── shaders.md              shader pipeline notes
├── research/
│   └── findings.md             Q&A research notes with sources
└── ios/
    ├── project.yml             XcodeGen config
    ├── setup.sh                installs xcodegen + generates project
    └── BinaryCam/
        ├── App/                BinaryCamApp, RootView
        ├── Camera/             CameraSession, FrameProvider
        ├── Render/             MetalRenderer, GlyphAtlas, CaptureController
        ├── Shaders/            BinaryGrain.metal, ShaderTypes.h
        ├── Capture/            PhotoSaver
        ├── UI/                 ViewfinderView, HUDOverlay, ShutterControls
        ├── Theme/              Theme, ThemeStore (5 presets)
        └── Resources/          Info.plist, Assets.xcassets
```

---

## Tuning the look

If the outline is too sparse or too dense for your environment:

| Knob | Where | Effect |
|---|---|---|
| `cellPx` (default `8.0`) | `MetalRenderer.swift` | smaller = more, smaller glyphs |
| `lo` / `hi` (default `0.55` / `1.35`) | `BinaryGrain.metal` `bc_binaryGrain` | lower = picks up softer edges |
| theme | tap `0/1` button in app | swaps theme bg/glyph/accent palette |

A sensitivity slider in the HUD is on the Phase 7 polish list.

---

## License

TBD. The XcodeGen tool is MIT.
