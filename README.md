<div align="center">
  <img src="docs/assets/hero-banner.png" alt="GS Frame — On-Device Computational Photography Engine" width="100%" />

  <br />

  <img src="GSGuanZhen/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png" alt="GS Frame App Icon" width="76" height="76" />

  <h1>GS Frame · GS 观帧 · GS 観フレーム</h1>

  <p><strong>Zero-Cloud Computational Photography &amp; Real-Time Neural Composition Engine for iOS.</strong></p>

  <p>
    <strong>English</strong> &nbsp;·&nbsp;
    <a href="./README_ZH.md">简体中文</a>
  </p>

  <p>
    <a href="https://github.com/z19282459874-netizen/GSGuanZhen/releases/latest">
      <img src="https://img.shields.io/badge/Release-v7.0.0%20(Build%2015)-0F172A?style=flat-square&logo=apple&logoColor=38BDF8" alt="Release v7.0.0" />
    </a>
    <img src="https://img.shields.io/badge/Platform-iOS%2016.0%2B%20%7C%20Camera%20Control-111827?style=flat-square" alt="Platform" />
    <img src="https://img.shields.io/badge/Color%20Pipeline-16--bit%20Display%20P3%20%C2%B7%20EXIF-111827?style=flat-square" alt="16-bit Display P3" />
    <img src="https://img.shields.io/badge/Neural%20Engine-8--Model%20Dual--Track-111827?style=flat-square" alt="8-Model Dual-Track CoreML" />
    <img src="https://img.shields.io/badge/Color-48%20%C3%97%2033%C2%B3%20%2F%2065%C2%B3%203D%20LUTs-111827?style=flat-square" alt="48 3D LUTs" />
    <img src="https://img.shields.io/badge/Privacy-100%25%20Offline%20(383%20MB)-064E3B?style=flat-square" alt="100% Offline" />
    <img src="https://img.shields.io/badge/License-MIT-1F2937?style=flat-square" alt="MIT License" />
  </p>

  <p>
    <a href="https://github.com/z19282459874-netizen/GSGuanZhen/releases/latest"><strong>Download v7.0.0 IPA</strong></a>
    &nbsp;&nbsp;·&nbsp;&nbsp;
    <a href="#flagship-capabilities"><strong>Capabilities</strong></a>
    &nbsp;&nbsp;·&nbsp;&nbsp;
    <a href="#system-architecture"><strong>Architecture</strong></a>
    &nbsp;&nbsp;·&nbsp;&nbsp;
    <a href="#quick-start"><strong>Quick Start</strong></a>
  </p>
</div>

---

## Overview

**GS Frame (`GSGuanZhen`)** is a native iOS computational photography camera engineered from first principles for Apple Silicon. Every neural network, 3D color lattice, physical film grain texture, and mechanical shutter profile is compiled directly into the self-contained **383 MB** application bundle—delivering studio-grade optics, real-time aesthetic guidance, and multi-frame computational imaging with **zero cloud APIs, zero subscriptions, and zero telemetry**.

Built on a **Dual-Track 8-Model CoreML architecture**, a **zero-copy 60 Hz Metal GPU 3D LUT viewfinder**, a **Zero-Glitch Native Landscape Engine**, and an **AI Smart Suite Copilot**, GS Frame bridges precision manual camera hardware with quiet, intelligent on-device assistance.

---

## Flagship Capabilities

### 1. Five Computational Shooting Modes

| Mode | Core Pipeline | Key Capabilities |
| :--- | :--- | :--- |
| **Photo** | 16-bit Linear Display P3 GPU + Full EXIF HEIF/JPEG | 48MP / Apple ProRAW / wide-gamut HEIF & JPEG, 3 optical rendering profiles, skin-tone protection & high-ISO shadow denoise |
| **Smart HDR** | Sub-Pixel Registered 3-Frame Bracket (`-1.5 / 0 / +1.5 EV`) | Vision translational alignment + dual-scale anti-halo 16-bit Display P3 fusion with zero handheld ghosting |
| **Aperture Bokeh** | `DepthAnythingV2` Metric Depth + Instance Mask + Specular Orbs | True front-to-back progressive optical bokeh (`f/1.0 – f/5.6`) with circular specular bokeh bloom & crisp foreground edges |
| **Slow Shutter** | Handheld Multi-Frame Registration (`Vision` Alignment) | Tripod-free **Silky Water**, **Light Trails**, and **Night Stack** computational long exposures |
| **AI Burst** | High-Speed Burst + Multi-Metric Quality Scorer | Automatic best-shot selection scoring Laplacian sharpness, eye-openness, and compositional alignment |

### 2. Zero-Glitch Native Landscape Engine
- **60 Hz CoreMotion Gravity Hysteresis**: Detects `.portrait`, `.landscapeLeft`, `.landscapeRight`, and `.portraitUpsideDown` smoothly without jitter or preview session reloads.
- **0.1° Multi-Orientation Horizon Level**: Orientation-adaptive roll computation fused with visual horizon cues.
- **True Landscape Imaging Pipeline**: Remaps composition anchors, aspect-ratio crops (e.g., horizontal `3:2`, `16:9`, `65:24 XPan`, `2.39:1`), EXIF orientation metadata, and gallery watermark frames natively for landscape capture.

### 3. AI Smart Suite Copilot & Pro Optical Telemetry
- **Contextual Copilot Director**: Fuses scene semantics, subject motion velocity, live 32-bin histogram highlight/shadow clipping, hand-shake rate, and focal length into debounced one-tap action pills (`Smart HDR`, `-0.7 EV`, `+0.7 EV`, `AI Burst`, `f/1.4`, `2× Lens`, `Slow Shutter`, `16:9 Cinema`, `Hold Steady`).
- **AI Auto-Pilot**: Optional damped EV highlight protection that quietly prevents blown highlights in high-contrast scenes.
- **Live Optical Telemetry & Pro Manual Drawer**: Real-time `Focal mm · ISO · Shutter · EV` HUD with clip/shake alerts, full manual `ISO / S / WB / MF / EV` controls, **Focus Peaking**, **Zebra Overexposure Warnings**, **32-Bin Live Histogram**, and native **iOS 18 Camera Control** integration.

### 4. Master Optics, 16-bit Display P3 Color Science & Zero-Friction Ergonomics
- **16-bit Linear Display P3 & Three Optical Profiles**: Eliminates harsh smartphone digital oversharpening with three switchable optical finishing profiles (**Organic Optical**, **Crisp Vivid**, **Pure Negative**), intelligent face **skin-tone protection** under stylized LUTs, **high-ISO shadow chroma denoise**, and full **EXIF/GPS/Lens preservation** in HEIF & JPEG exports.
- **GS Universal Aesthetic Engine & Anti-Jump Lock**: Synthesizes global photographic grammar across 7 compositional paradigms with **ByteTrack** persistent IDs, 60 Hz IMU gyro prediction, and **Casiez One-Euro** adaptive filtering so moving intruders never hijack your locked subject.
- **Dual-Resolution Cinema Color & Tactile Ergonomics**: Single-pass zero-copy Display P3 Metal shader driving **48 × `33³` live LUTs at 60 fps** (with long-press favorites pinning, inline mix slider, and **Zen Clean Viewfinder Mode**), non-blocking rapid-fire background render queue, **48 × `65³` export LUTs**, **2048×2048 physical silver-halide grain**, optical halation, **4 adaptive watermarks**, and **6 mechanical shutters** with `CoreHaptics`.

### 5. True Non-Destructive Offline Ecosystem
- **Non-Destructive GS Film Roll Studio**: Saves wide-gamut negatives + EXIF alongside every capture—re-develop any photo after shooting by swapping 48 LUTs, mix intensity, optical rendering profile, `DepthAnythingV2` bokeh `f/1.0–f/5.6`, aspect ratio, and watermarks, inspect with pinch-zoom & interactive split-curtain compare, and re-export Display P3 + EXIF to Photos.
- **AI Darkroom**: Post-capture horizon leveling, smart re-composition, `DarkroomSuperRes` neural upscaling, and lossless export.
- **Serverless QR Recipe Protocol (`GSFRAME://R1/`)**: Export and import complete look recipes as 1080×1440 Swiss-grid QR cards completely offline.
- **Trilingual Native UI**: Full `English`, `简体中文`, and `日本語` localization inside an Aqua Glacier × Liquid Glass interface.

---

## System Architecture

```mermaid
flowchart LR
    subgraph Hardware["1. Hardware & Sensor Layer"]
        CAM["AVCaptureSession\n48MP · ProRAW · 60fps Video"]
        IMU["CMMotionManager (60 Hz)\nGravity Orientation · 0.1° Roll · Shake"]
        CTRL["iOS 18 Camera Control\nHardware Shutter & Haptics"]
    end

    subgraph Perception["2. Dual-Track Neural Perception & Thermal Governor"]
        GOV["ThermalPerformanceGovernor\nExtreme · Balanced · Cool · Idle Cruise"]
        PRO["Pro Track (5 Models)\nYOLO11m · DeepLabV3 · DepthAnythingV2\nAestheticSceneNet · DarkroomSuperRes"]
        LITE["Cool Lite Track (3 Models)\nYOLO11n · DeepLabV3Lite\nAestheticSceneNetLite"]
        TRACK["SubjectTracker\nByteTrack · Gyro Predict · One-Euro"]
    end

    subgraph Reasoning["3. Aesthetic & Copilot Engine"]
        COMP["CompositionEngine\nUniversal Aesthetic Grammar\nPortrait & Landscape Remap"]
        COPILOT["AISmartSuiteDirector\nOne-Tap Copilot Pills\nAI Auto-Pilot EV Guard"]
    end

    subgraph Imaging["4. 60 Hz Metal GPU & 5-Mode Capture"]
        PREVIEW["MetalLUTPreviewView\nSingle-Pass 33³ 3D LUT @ 60fps"]
        MODES["5 Flagship Modes\nPhoto · Smart HDR · Bokeh\nSlow Shutter · AI Burst"]
        EXPORT["MasterToneProcessor\n65³ Cinema LUT · 2K Grain\nHalation · Adaptive Watermark"]
    end

    subgraph Ecosystem["5. Offline Ecosystem"]
        ECO["AI Darkroom · Film Roll\nGSFRAME://R1/ QR Recipes"]
    end

    CAM --> PRO & LITE & PREVIEW & MODES
    GOV -.-> PRO & LITE
    PRO & LITE --> TRACK --> COMP
    IMU --> TRACK & COMP & COPILOT
    COMP --> COPILOT
    CTRL --> CAM
    MODES --> EXPORT --> ECO
```

---

## On-Device Neural Stack & Asset Footprint

All neural weights, color cubes, textures, and acoustics are compiled into `GSGuanZhen.app` during CI. Zero external downloads at runtime.

| Component | Specification | Precision / Format | Role |
| :--- | :--- | :--- | :--- |
| **Pro Track (5 Models)** | `YOLO11m`, `DeepLabV3` (ResNet-50), `DepthAnythingV2`, `AestheticSceneNet` (1000-class), `DarkroomSuperRes` | FP16 `.mlmodelc` (Apple Neural Engine) | High-precision detection, semantic segmentation, metric depth bokeh, scene aesthetics, and darkroom super-resolution |
| **Cool Lite Track (3 Models)** | `YOLO11n`, `DeepLabV3Lite` (MobileNetV3-L), `AestheticSceneNetLite` (MobileNetV3-L) | FP16 `.mlmodelc` (Apple Neural Engine) | Seamless thermal fallback under sustained outdoor/summer shooting without dropping viewfinder fluidity |
| **Real-Time & Export LUTs** | `48 × 33³` live + `48 × 65³` export | Contiguous binary `Float32` `.gslut` / `.gslut65` | Zero-copy 60 Hz Metal preview & cinema-grade full-resolution export |
| **Optical & Acoustic Assets** | `2048×2048` silver-halide grain textures + 6 mechanical shutter packs | Lossless bundled textures & PCM audio | Luminance-aware analog grain & dual-curtain `CoreHaptics` shutter acoustics |
| **Verified Release Bundle** | `GSGuanZhen-v7.0.0-unsigned.ipa` (Build 15) | Universal ARM64 iOS IPA (**383.5 MB**) | 100% self-contained offline deployment |

---

## Technical Deep-Dives

<details>
<summary><strong>Thermal Performance Governor &amp; Adaptive Hardware Tiers</strong></summary>

<br />

`ThermalPerformanceGovernor` continuously monitors `ProcessInfo.processInfo.thermalState`, battery level, and frame cadence, dynamically transitioning across four states:

| Governor State | Active Model Track | Inference Cadence | Behavior |
| :--- | :--- | :--- | :--- |
| **Extreme** | Pro 5-Model Track | Full flagship budget (up to 60 Hz tracking) | Maximum depth, segmentation, and detection precision on nominal thermals |
| **Balanced** | Pro Track (throttled Tier 2/3) | Adaptive mid-frequency cadence | Smooth battery/thermal equilibrium for extended sessions |
| **Cool** | Cool Lite 3-Model Track | Lightweight ANE scheduling | Prevents screen dimming and thermal throttling while preserving 60 fps Metal viewfinder |
| **Idle Cruise** | Minimal keep-alive | Low-power standby | Automatically lowers inference load when the camera is stationary and unengaged |

</details>

<details>
<summary><strong>Anti-Jump Tracking Stabilization &amp; Exact Sensor Projection</strong></summary>

<br />

- **Visible-Viewport Letterboxing**: `VisionAnalyzer` crops frames strictly to `visibleSensorRect` with distortion-free `114/255` gray letterboxing before `YOLO11` inference, eliminating aspect-ratio coordinate skew.
- **Persistent Identity & Intruder Immunity**: `SubjectTracker` pairs `ByteTrack` ID association with 60 Hz IMU gyro pan prediction and optical-flow spike gating—rejecting sudden cross-frame intruders so locked targets stay rock-steady.
- **Casiez One-Euro Adaptive Filtering**: Suppresses micro hand-tremor inside the dead zone while remaining instantly responsive during deliberate camera pans.
- **Hysteresis Anchor Locking**: Rule-of-Thirds intersections and Golden Spiral quadrants require a strict hysteresis margin before flipping, eliminating midline flicker in both portrait and landscape orientations.

</details>

<details>
<summary><strong>Repository Structure</strong></summary>

```text
GSGuanZhen/
├── project.yml                         # XcodeGen spec (iOS 16.0+, Swift 5.9, v7.0.0 / Build 15)
├── .github/workflows/build-ipa.yml     # Cached macOS-15 CI pipeline (8 CoreML models + 48x2 LUTs + IPA)
├── docs/assets/                        # Hero banner & documentation visuals
├── scripts/
│   ├── export_coreml_models.py         # Exports 8 dual-track FP16 CoreML packages
│   ├── generate_luts.py                # Synthesizes 48 x 33³ + 48 x 65³ binary 3D LUTs
│   └── generate_film_assets.py         # Generates 2K film grain textures & 6 shutter audio packs
└── GSGuanZhen/
    ├── App/                            # Entry point & trilingual Info.plist (EN / ZH / JA)
    ├── Core/                           # AppSettingsStore, FilmRollStore, GSTheme, LocalizationManager, RecipeManager
    ├── AI/                             # VisionAnalyzer, SubjectTracker, CompositionEngine, AISmartSuiteDirector,
    │                                   # CoreMLDetector, CoreMLSegmenter, DepthAnythingEngine, AestheticSceneAnalyzer,
    │                                   # DarkroomSuperResEngine, ForegroundSubjectDetector, PortraitPoseDirector,
    │                                   # LightAndEdgeAnalyzer, MasterPhotographyLibrary, SemanticClassifier,
    │                                   # MotionManager, TrackingOverlayStore, CompositionModels
    ├── Camera/                         # CameraManager, MetalLUTPreviewView, SmartHDREngine, ApertureBokehEngine,
    │                                   # LongExposureEngine, BurstSelectorEngine, ThermalPerformanceGovernor,
    │                                   # DeviceCapabilityManager, FilmLUTLibrary, MasterToneProcessor,
    │                                   # WatermarkRenderer, AcousticHapticEngine, CameraPreviewView
    ├── Views/                          # ContentView, GuidanceHUDView, CompositionOverlayView, ProControlsDrawerView,
    │                                   # ZoomWheelView, AIDarkroomView, FilmRollGalleryView, RecipeSheetView,
    │                                   # SettingsSheetView, MasterLibrarySheet, PhotoPreviewSheet, GSLaunchCurtainView
    └── Resources/                      # AppIcon & CI-generated Models / LUTs / FilmTextures / Sounds
```

</details>

---

## Quick Start

### Option 1 — Direct Sideload (Recommended)
1. Download **`GSGuanZhen-v7.0.0-unsigned.ipa`** from [**GitHub Releases**](https://github.com/z19282459874-netizen/GSGuanZhen/releases/latest).
2. Sign and install onto any physical iPhone running **iOS 16.0+** via **AltStore**, **SideStore**, **Sideloadly**, or **TrollStore**.

### Option 2 — Zero-Mac Cloud Build (GitHub Actions)
1. Fork this repository and trigger **Actions → `Build Unsigned IPA` → Run workflow**.
2. The `macos-15-intel` pipeline caches all 8 CoreML models, 96 LUT volumes, 2K film textures, and shutter packs automatically (**~4.5 min** warm build).
3. Download the `GSGuanZhen-unsigned-ipa` artifact directly from the completed workflow run.

### Option 3 — Local Build on macOS

```bash
# 1. Generate 48x 33³/65³ LUTs, 2K film assets & export 8 dual-track CoreML models
python3 -m pip install "numpy<2.0" "torch==2.2.2" "torchvision==0.17.2" "coremltools>=7.2,<9.0" "ultralytics>=8.3.0" "transformers>=4.42.0,<5.0"
python3 scripts/generate_luts.py GSGuanZhen/Resources/LUTs
python3 scripts/generate_film_assets.py GSGuanZhen/Resources
python3 scripts/export_coreml_models.py GSGuanZhen/Resources/Models

# 2. Generate Xcode project and build unsigned Release bundle
brew install xcodegen
xcodegen generate
xcodebuild clean build \
  -project GSGuanZhen.xcodeproj \
  -scheme GSGuanZhen \
  -configuration Release \
  -sdk iphoneos \
  CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO
```

> **Bundle ID Customization**: Update `PRODUCT_BUNDLE_IDENTIFIER` (`com.gs.guanzhen`) in [`project.yml`](./project.yml) before building, or override it in your signing tool.

---

## Privacy & License

- **100% On-Device Privacy**: GS Frame performs zero network calls for inference, analytics, or asset loading. Every frame stays exclusively on your iPhone.
- **License**: Released under the [**MIT License**](./LICENSE). Bundled upstream neural architectures (`YOLO11`, `DeepLabV3`, `DepthAnythingV2`, `MobileNetV3`) remain subject to their respective upstream licenses.
