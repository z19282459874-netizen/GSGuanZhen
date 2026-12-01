<div align="center">
  <img src="GSGuanZhen/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png" alt="GS 观帧 App Icon" width="112" height="112" style="border-radius: 24px;" />
  <h1>GS 观帧 · GS Frame · GS 観フレーム</h1>
  <p><strong>面向 iOS 端侧的实时计算摄影与多层级神经美学构图引擎</strong></p>

  <p>
    <a href="./README.md">English</a> &nbsp;|&nbsp;
    <strong>简体中文</strong>
  </p>

  <p>
    <img src="https://img.shields.io/badge/Platform-iOS%2016.0%2B%20%7C%20iOS%2018%20Camera%20Control-0A84FF?style=flat-square" alt="Platform" />
    <img src="https://img.shields.io/badge/Swift-5.9%20%7C%20SwiftUI%20%2B%20AVFoundation-F05138?style=flat-square" alt="Swift" />
    <img src="https://img.shields.io/badge/CoreML-YOLO11m%20%2B%20DeepLabV3%20(FP16)-111111?style=flat-square" alt="CoreML" />
    <img src="https://img.shields.io/badge/Color%20Engine-32%20%C3%97%2033%C2%B3%203D%20LUTs-38BDF8?style=flat-square" alt="3D LUTs" />
    <img src="https://img.shields.io/badge/Runtime-100%25%20%E7%A6%BB%E7%BA%BF%20(~118%20MB)-10B981?style=flat-square" alt="Offline" />
    <img src="https://img.shields.io/badge/Version-v4.0.0%20(Build%206)-64748B?style=flat-square" alt="Version" />
  </p>
</div>

---

## 摘要（Abstract）

移动端实时美学构图引导面临四个强耦合的算法与系统瓶颈：**（1）多模型并行推理延迟与功耗约束**、**（2）跨帧语义锚点的视觉抖动与离群瞬移**、**（3）传感器元数据空间与 `aspectFill` 裁切视口之间的几何投影偏移**，以及 **（4）移动 GPU 上胶片光学色彩仿真的保真度与吞吐效率权衡**。

**GS 观帧（GS Frame / `GSGuanZhen`）** 是一套 100% 离线运行的原生 iOS 计算摄影系统（全离线打包体积约 `117.90 MB`），针对 Apple Silicon 端侧架构端到端解决了上述四大问题。系统构建了**三速分层异构感知管线**——融合最高 60 Hz 硬件加速光流追踪（`VNTrackObjectRequest`）、中频 `YOLO11m` FP16 目标检测与人体骨骼姿态导演（`VNDetectHumanBodyPoseRequest`），以及低频 `DeepLabV3` ResNet-50 语义场景分割；推理结果送入**云台级速度自适应阻尼与滞回状态机**（`CompositionEngine`），并通过与主视图树解耦的高频渲染通道（`TrackingOverlayStore`）结合 `AVCaptureVideoPreviewLayer` 精确投影变换实现零偏移实时引导。在影像渲染端，系统内置 **32 × 33³ 二进制浮点 3D LUT 光学胶片管线**（含高光红橙晕影 Halation、银盐颗粒与 6 种电影/中画幅裁切）、原生 **iPhone 16/17 系列 Camera Control 硬件控制面**、离线 **AI 暗房** 以及无服务器 **二维码摄影配方协议（`GSFRAME://R1/`）**。

---

## 核心技术贡献（Key Contributions）

- **芯片分级三速异构感知管线（`VisionAnalyzer` + `DeviceCapabilityManager`）**：基于 `utsname` 硬件标识自动分级 Apple Silicon 算力，按不同节拍异步调度光流追踪（30–60 fps）、`YOLO11m` + 人脸偏航角 + 人体骨骼姿态（3.0–5.5 fps）及 `DeepLabV3` 语义分割 + 32 通道亮度分析（1.1–2.0 fps），杜绝主线程卡顿。
- **零偏移传感器—视口双射投影（`CameraPreviewView`）**：通过建立竖屏归一化空间与 AVFoundation 传感器元数据空间的双射变换，并直接调用 `AVCaptureVideoPreviewLayer.layerRectConverted(fromMetadataOutputRect:)` 及其逆变换 `captureDevicePointConverted(fromLayerPoint:)`，彻底消除 `aspectFill` 裁切下的指示框偏移并支持点击精准锁物。
- **云台级轨迹防抖与滞回锁定（`CompositionEngine`）**：联合 6 帧丢检保持缓冲、连续 3 帧离群跳变门限（$\Delta > 0.20$）、类 One-Euro 速度自适应阻尼滤波以及黄金螺旋/目标锚点滞回锁，彻底消除提示点跳变与中线振荡。
- **计算摄影大师美学知识图谱（`MasterPhotographyLibrary`）**：结构化建模 24 位世界摄影大师流派与 7 大当代构图范式（三分法、黄金螺旋、负空间、框中框、对角线、对称、引导线），结合人脸视线留白（Lead Room）、防关节误裁（`PortraitPoseDirector`）与视觉—IMU 融合地平线校正。
- **预编译二进制 33³ 3D LUT 光学胶片引擎（`MasterToneProcessor`）**：绕过端侧 `.cube` 文本解析开销，内置 32 套 33×33×33 `Float32` RGBA 二进制 `.gslut` 色彩立方体（加载耗时 $< 0.5\text{ ms}$），直连 `CIColorCubeWithColorSpace`，并串联高光 Halation 扩散、银盐颗粒、光学暗角与 4 套画廊级水印画框。
- **旗舰硬件深度联动与全离线生态**：原生支持 iOS 18 `AVCaptureSystemZoomSlider`、`AVCaptureSystemExposureBiasSlider`、`AVCaptureIndexPicker`（大师与 LUT 切换）与 `AVCaptureEventInteraction` 实体快门；内置 4 套程序化 PCM WAV 机械快门声学引擎与 `CoreHaptics` 双帘幕触觉反馈、离线 AI 暗房及中/英/日三语瞬时切换。

---

## 系统架构（System Architecture）

```mermaid
flowchart LR
    subgraph Hardware["硬件与传感器层"]
        CAM["AVCaptureSession\n(48MP / ProRAW / 实时视频帧)"]
        IMU["CMMotionManager\n(重力倾角与俯拍姿态)"]
        CTRL["iOS 18 Camera Control\n& 物理硬件快门事件"]
    end

    subgraph Perception["三速异步端侧感知管线 (VisionAnalyzer)"]
        L1["高频层: 30-60 Hz\nVNTrackObjectRequest\n(硬件光流 + 点击锁物)"]
        L2["中频层: 3.0-5.5 Hz\nYOLO11m FP16 (640x640)\n人脸 Yaw + 人像骨骼姿态导演"]
        L3["低频层: 1.1-2.0 Hz\nDeepLabV3 FP16 (384x384)\n32通道直方图 + 地平线 + 语义分类"]
    end

    subgraph Reasoning["美学构图状态机 (CompositionEngine)"]
        MATCH["大师流派与范式匹配器\n(24位大师 / 7大规则 / 150+词库)"]
        STAB["速度自适应阻尼滤波\n离群门限拦截 & 滞回锁"]
        SCORE["多目标综合美学评分\n(构图对齐 + 水平姿态 + 画面工艺)"]
    end

    subgraph Presentation["解耦渲染与光学成片管线"]
        STORE["TrackingOverlayStore (60 Hz)\n精确 aspectFill 几何投影"]
        HUD["HUD 与 PRO 专业抽屉 (~7 Hz)\n手动 ISO/快门/白平衡/MF + 峰值/斑马纹"]
        LUT["MasterToneProcessor (CoreImage GPU)\n32 x 33^3 二进制 3D LUT + Halation + 银盐颗粒"]
        ECO["AI 暗房 & 离线配方协议\n(GSFRAME://R1/ 瑞士二维码配方卡)"]
    end

    CAM --> L1
    CAM --> L2
    CAM --> L3
    L1 --> MATCH
    L2 --> MATCH
    L3 --> MATCH
    IMU --> SCORE
    MATCH --> STAB --> SCORE
    STAB --> STORE
    SCORE --> HUD
    CTRL --> CAM
    CAM --> LUT --> ECO
```

---

## 算法建模与方法论（Methodology）

### 1. 芯片分级三速异构调度

启动时，`DeviceCapabilityManager` 解析 `utsname().machine` 精确识别机型，并动态分配三层视觉推理预算，兼顾老机型流畅度与旗舰芯片的满帧上限：

| 算力档位 | 代表芯片与机型 | 高频层：硬件光流 | 中频层：`YOLO11m` + 姿态 | 低频层：`DeepLabV3` + 亮度 | 硬件特性解锁 |
| :--- | :--- | :---: | :---: | :---: | :--- |
| **Flagship** | A17 Pro – A19+（iPhone 15 Pro – 17 系列） | `16.7 ms` (60.0 Hz) | `180 ms` (~5.5 Hz) | `500 ms` (2.0 Hz) | 48MP + ProRAW（Pro）+ Camera Control（16/17） |
| **High** | A15 – A16（iPhone 13 – 15、SE 3） | `22.2 ms` (45.0 Hz) | `240 ms` (~4.2 Hz) | `650 ms` (~1.5 Hz) | 48MP（14 Pro / 15）+ ProRAW（Pro） |
| **Standard** | A13 – A14（iPhone 11 – 12 系列） | `33.3 ms` (30.0 Hz) | `340 ms` (~3.0 Hz) | `900 ms` (~1.1 Hz) | ProRAW（12 Pro） |

当用户轻点取景画面时，`VisionAnalyzer.lockObject(atNormalizedPoint:)` 优先吸附面积最贴合的 `YOLO11m` 边界框（依次回退至人脸/宠物框或 $18\% \times 18\%$ 局部锁框），以 `.accurate` 精度驱动 `VNTrackObjectRequest`；中频 `YOLO11m` 在满足 $\text{IoU}(B_{\text{YOLO}}, B_{\text{track}}) > 0.45$ 时自动温和修正长时追踪漂移。

---

### 2. `aspectFill` 精确传感器—视口双射投影

iOS 相机传感器原生输出为横向坐标，而全屏预览层采用 `.resizeAspectFill` 裁切。若直接将竖屏归一化坐标 $(u_x, u_y) \in [0,1]^2$ 线性乘以视图宽高，会在水平方向产生显著视觉偏移。系统定义竖屏空间至 AVFoundation 元数据空间 $(m_x, m_y)$ 的双射映射 $\Phi$：

$$
(m_x, m_y) = \Phi(u_x, u_y) =
\begin{cases}
(u_y,\; 1 - u_x), & \text{后置镜头} \\
(u_y,\; u_x), & \text{前置镜像镜头}
\end{cases}
$$

$$
\mathbf{p}_{\text{layer}} = \mathcal{P}_{\text{layer}}\!\left(\Phi(u_x, u_y)\right), \qquad
(u_x, u_y) = \Phi^{-1}\!\left(\mathcal{P}_{\text{layer}}^{-1}(\mathbf{p}_{\text{tap}})\right)
$$

其中 $\mathcal{P}_{\text{layer}}$ 对应 `layerPointConverted(fromCaptureDevicePoint:)`，$\mathcal{P}_{\text{layer}}^{-1}$ 对应 `captureDevicePointConverted(fromLayerPoint:)`；主体检测框则对应调用 `layerRectConverted(fromMetadataOutputRect:)`，确保指示框与屏幕像素严格贴合。

---

### 3. 速度自适应阻尼滤波、离群拦截与滞回锁定

设第 $t$ 帧原始主体锚点为 $\mathbf{a}_t^{\text{raw}} \in [0,1]^2$，上一帧平滑锚点为 $\hat{\mathbf{a}}_{t-1}$，瞬时位移 $d_t = \|\mathbf{a}_t^{\text{raw}} - \hat{\mathbf{a}}_{t-1}\|_2$：

1. **丢检保持与离群门限**：偶发漏检时维持上一帧平滑主体至多 $K_{\text{hold}} = 6$ 帧；自动模式下，若发生 $d_t > 0.20$ 的瞬时跳变，系统先挂起隔离，直到连续 $3$ 帧在空间半径 $0.11$ 内一致确认后才切换（用户手动点击锁物时则主动绕过该门限以实现瞬时吸附）。
2. **类 One-Euro 速度自适应阻尼**：微抖死区内近乎冻结，大幅运镜时平滑跟随：

$$
\alpha(d_t) =
\begin{cases}
0.04, & d_t < 0.012 \\
0.11, & 0.012 \le d_t < 0.045 \\
\min\!\bigl(0.24,\; 0.11 + 0.90\,(d_t - 0.045)\bigr), & d_t \ge 0.045
\end{cases}
$$

$$
\hat{\mathbf{a}}_t = \hat{\mathbf{a}}_{t-1} + \alpha(d_t)\bigl(\mathbf{a}_t^{\text{raw}} - \hat{\mathbf{a}}_{t-1}\bigr), \qquad \alpha_{\text{rect}} = 0.85\,\alpha(d_t)
$$

3. **滞回象限与目标锚点锁**：为避免主体处于画面中线附近时，三分点或黄金螺旋象限反复横跳，仅当新候选锚点 $\mathbf{g}_{\text{cand}}$ 连续小幅移动（$\|\mathbf{g}_{\text{cand}} - \mathbf{g}_{\text{locked}}\|_2 < 0.08$）或比当前锁定锚点具备显著距离优势时才触发切换：

$$
\|\mathbf{g}_{\text{cand}} - \hat{\mathbf{a}}_t\|_2 + \delta_{\text{hyst}} < \|\mathbf{g}_{\text{locked}} - \hat{\mathbf{a}}_t\|_2
$$

其中常规目标锚点滞回余量 $\delta_{\text{hyst}} = 0.085$，黄金螺旋象限翻转滞回余量 $\delta_{\text{spiral}} = 0.090$。

---

### 4. 多目标美学评分函数与多传感器融合

在风光与建筑场景下，系统将 Apple Vision 视觉地平线估计角 $\theta_{\text{vision}}$ 与 `CoreMotion` 重力滚转角 $\theta_{\text{IMU}}$ 加权融合：

$$
\theta_{\text{eff}} = 0.4\,\theta_{\text{vision}} + 0.6\,\theta_{\text{IMU}}
$$

综合构图评分采用 100 分制有界目标函数，由构图几何对齐分（$S_{\text{align}} \in [0,46]$）、水平/俯拍姿态分（$S_{\text{level}} \in [0,22]$）与画面工艺扣分项（$S_{\text{craft}} \in [0,32]$）共同决定：

$$
S_{\text{align}} = 46\left(1 - \min\!\left(\frac{\|\mathbf{g}_t - \hat{\mathbf{a}}_t\|_2}{0.30},\; 1\right)\right), \qquad
S_{\text{level}} = 22\left(1 - \min\!\left(\frac{|\theta_{\text{eff}}|}{14^\circ},\; 1\right)\right)
$$

$$
S_{\text{craft}} = 32 - 10\,\mathbb{I}_{\text{zoom}} - 7\,\mathbb{I}_{\text{headroom}} - 8\,\mathbb{I}_{\text{clutter}} - 6\,\mathbb{I}_{\text{overexp}>0.14}
$$

$$
S_t = 0.82\,S_{t-1} + 0.18\,\operatorname{clip}\!\left(S_{\text{align}} + S_{\text{level}} + S_{\text{craft}},\; 0,\; 100\right)
$$

当满足对齐阈值 $\|\mathbf{g}_t - \hat{\mathbf{a}}_t\|_2 < 0.068$ 且无阻断性穿帮警告时，开启**自动快门（Auto-Shutter）**将在稳定保持 `0.60 s` 后自动平稳触发拍摄。

---

### 5. 预编译 33³ 二进制 3D LUT 与光学胶片渲染管线

项目内置的 32 套胶片、电影、黑白与大师色彩风格由 `scripts/generate_luts.py` 在编译阶段预生成为连续 `Float32` RGBA 二进制立方体（维度 $N = 33$，单文件 `574,992 bytes`）。成片时 `MasterToneProcessor` 在 GPU CoreImage 管线中依次执行：

1. **硬件 3D 色彩查找表**：免解析直接内存加载（$< 0.5\text{ ms}$，配合 `NSCache` 缓存）送入 `CIColorCubeWithColorSpace`，支持 $[0, 1]$ 强度平滑混合。
2. **电影高光红橙晕影（Halation）**：通过高光色偏矩阵提取强高光区域，按图像短边比例施加高斯散射（$r = \max(8, 0.014 \min(W, H))$），模拟钨丝灯电影卷（如 CineStill 800T）防光晕层反射效果。
3. **银盐颗粒、镜头暗角与画幅/画廊水印**：依次合成真实银盐颗粒、径向光学暗角、6 种经典画幅裁切（`4:3`、`3:2`、`16:9`、`1:1`、哈苏 XPan `65:24`、宽银幕电影 `2.39:1`）以及 4 款画廊级水印边框（`Swiss White`、`Darkroom Black`、`Polaroid`、`XPan Cinema`）。

---

## 内置离线模型与资产规格

所有神经网络权重与 3D 色彩立方体均在 CI 阶段编译打包进 `GSGuanZhen.app`，真机运行**零网络请求、零二次下载、零隐私上报**。

| 内置资产 | 模型架构与规格 | 输入 / 格式 | 量化与编译优化 | 管线职责 |
| :--- | :--- | :--- | :--- | :--- |
| `YOLO11m.mlmodelc` | Ultralytics YOLO11m（80 类 COCO 物体） | `640 × 640` RGB | FP16 + 端内 CoreML NMS | 中频全场景物体检测与点击锁物锚定 |
| `DeepLabV3.mlmodelc` | TorchVision DeepLabV3 ResNet-50 | `384 × 384` RGB | FP16 + 图内 ImageNet 归一化 + `Int32` argmax | 天空/地面/植被/主体语义占比与地平线辅助估计 |
| `32 × *.gslut` | 胶片 / 电影 / 黑白 / 大师 3D LUT | `33 × 33 × 33` RGBA | 连续 `Float32` 二进制（总计约 18.4 MB） | `CIColorCubeWithColorSpace` 硬件级色彩渲染 |
| **最终 `.ipa` 产物** | 未签名原生 ARM64 iOS 安装包 | `GSGuanZhen-unsigned.ipa` | **117.90 MB**（`123,624,339 bytes`） | 100% 离线旗舰版交付产物 |

---

## 硬件生态与专业功能矩阵

- **iPhone 16 / 17 原生 Camera Control 控制面**：基于 iOS 18 `AVCaptureControl` 注册系统级变焦滑块（`AVCaptureSystemZoomSlider`）、曝光补偿滑块（`AVCaptureSystemExposureBiasSlider`）以及自定义大师流派与 32 款 LUT 选择器（`AVCaptureIndexPicker`）；配合 `AVCaptureEventInteraction` 支持侧边按钮重按快门，并在旧机型自动回退为物理音量键快门。
- **双层极简界面与 PRO 专业抽屉**：默认采用冰川浅蓝瑞士极简取景器，侧滑展开 **PRO 抽屉** 解锁全手动 M 档（ISO、快门速度、色温白平衡、手动对焦 MF、曝光补偿）、实时**峰值对焦（Focus Peaking）**、**斑马纹过曝提示（Zebra）**、**32 通道实时直方图**、48MP / Apple ProRAW 开关、自动快门与 3s/10s 倒计时自拍。
- **声学快门与双帘幕触觉反馈（`AcousticHapticEngine`）**：程序化合成 4 套机械快门 PCM WAV 声学波形（徕卡 M 布帘、哈苏镜间快门、康泰时清脆快门、静音模式），并与 `CHHapticEngine` 前后帘双瞬态触觉及变焦轮盘机械阻尼刻度联动。
- **无服务器摄影配方协议（`RecipeManager`）**：将 LUT、大师风格、画幅、水印与胶片光学参数序列化为 Base64URL 协议码（`GSFRAME://R1/<payload>`），支持离线渲染 1080×1440 瑞士网格二维码配方卡 PNG，并可通过系统相册导入二维码（`CIDetectorTypeQRCode`）或粘贴短码零网络复用。
- **离线 AI 暗房（`AIDarkroomView`）**：支持导入相册已有照片，一键执行 AI 水平校正、大师智能重裁、32 款 LUT 与光学参数二次调色、拖拽式前后对比预览及无损导出。

---

## 代码仓库拓扑

```text
GSGuanZhen/
├── project.yml                         # XcodeGen 工程描述（iOS 16.0+, Swift 5.9, v4.0.0）
├── .github/workflows/build-ipa.yml     # macOS-15 缓存加速 CI（CoreML 导出 + LUT 生成 + 未签名 IPA）
├── scripts/
│   ├── export_coreml_models.py         # 导出 YOLO11m 与 DeepLabV3 ResNet-50 FP16 .mlpackage
│   └── generate_luts.py                # 离线生成 32 套 33x33x33 Float32 二进制 .gslut 文件
└── GSGuanZhen/
    ├── App/                            # 应用入口与 Info.plist（中/英/日多语言声明）
    ├── Core/                           # LocalizationManager, RecipeManager（二维码与 GSFRAME://R1/）
    ├── AI/                             # VisionAnalyzer, CoreMLDetector, CoreMLSegmenter,
    │                                   # PortraitPoseDirector, LightAndEdgeAnalyzer,
    │                                   # CompositionEngine, MasterPhotographyLibrary,
    │                                   # SemanticClassifier, MotionManager, TrackingOverlayStore
    ├── Camera/                         # CameraManager, CameraPreviewView, DeviceCapabilityManager,
    │                                   # AcousticHapticEngine, FilmLUTLibrary,
    │                                   # MasterToneProcessor, WatermarkRenderer
    ├── Views/                          # ContentView, CompositionOverlayView, GuidanceHUDView,
    │                                   # ProControlsDrawerView, ZoomWheelView, AIDarkroomView,
    │                                   # RecipeSheetView, MasterLibrarySheet, PhotoPreviewSheet
    └── Resources/                      # 瑞士黑白冰蓝极简 AppIcon 及 CI 生成的 Models / LUTs
```

---

## 可复现构建与云端编译打包指南

本项目内置 **XcodeGen**（`project.yml`）与 **GitHub Actions**（`.github/workflows/build-ipa.yml`，运行于 `macos-15-intel` + Xcode 16 / iOS 18 SDK），无需本地 Mac 即可一键复现完整离线 `.ipa` 构建：

### 方式一：GitHub Actions 云端自动构建（Windows / Linux 推荐）

1. 推送代码至 `main` 分支，或在仓库顶部进入 **Actions → `Build Unsigned IPA (GS 观帧)` → Run workflow**。
2. 工作流自动以 `scripts/export_coreml_models.py` 和 `scripts/generate_luts.py` 哈希为键缓存 `Models/` 与 `LUTs/`（首次冷构建导出模型约 **9.5 分钟**，命中缓存后仅需约 **2 分钟**）。
3. 在构建详情页底部 **Artifacts** 下载 `GSGuanZhen-unsigned-ipa`，解压获取 `GSGuanZhen-unsigned.ipa`。
4. 使用个人 iOS 签名工具（如 AltStore、SideStore、Sideloadly、TrollStore 等）重签名并安装至 iOS 16.0+ 真机。

### 方式二：macOS 本地编译

```bash
# 1. 生成 32 套二进制 3D LUT 并导出 FP16 CoreML 模型包
python3 -m pip install torch torchvision ultralytics coremltools numpy
python3 scripts/generate_luts.py
python3 scripts/export_coreml_models.py

# 2. 使用 XcodeGen 生成工程并编译 Release 未签名产物
brew install xcodegen
xcodegen generate
xcodebuild clean build \
  -project GSGuanZhen.xcodeproj \
  -scheme GSGuanZhen \
  -configuration Release \
  -sdk iphoneos \
  CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO
```

> **提示**：如需使用自定义 Bundle ID 进行签名，可在 [`project.yml`](./project.yml) 中修改 `PRODUCT_BUNDLE_IDENTIFIER`（默认 `com.gs.guanzhen`），或在签名工具内直接覆盖。

---

## 学术引用（Citation）

若你在计算摄影研究、技术报告或衍生移动视觉项目中参考了 **GS 观帧（GS Frame）** 的系统架构、三速端侧感知调度或构图轨迹稳定算法，欢迎使用以下 BibTeX 引用：

```bibtex
@software{gsframe2026,
  title   = {{GS Frame (GS 观帧)}: An On-Device Real-Time Computational Photography and Multi-Tier Neural Aesthetic Composition Engine for iOS},
  author  = {{GS Frame Research \& Engineering Team}},
  version = {4.0.0},
  year    = {2026},
  url     = {https://github.com/z19282459874-netizen/GSGuanZhen}
}
```

## 研究与使用说明

本仓库用于计算摄影技术研究、原生端侧 AI 工程参考与个人设备评估；内嵌的第三方神经网络架构（`YOLO11m`、`DeepLabV3 ResNet-50`）遵循其各自上游项目的开源许可协议。
