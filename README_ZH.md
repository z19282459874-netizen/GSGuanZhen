<div align="center">
  <img src="docs/assets/hero-banner.png" alt="GS 观帧 — 端侧计算摄影与实时神经构图引擎" width="100%" />

  <br />

  <img src="GSGuanZhen/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png" alt="GS 观帧应用图标" width="76" height="76" />

  <h1>GS Frame · GS 观帧 · GS 観フレーム</h1>

  <p><strong>专为 Apple Silicon 打造的零云端计算摄影与实时神经构图引擎（iOS）。</strong></p>

  <p>
    <a href="./README.md">English</a> &nbsp;·&nbsp;
    <strong>简体中文</strong>
  </p>

  <p>
    <a href="https://github.com/z19282459874-netizen/GSGuanZhen/releases/latest">
      <img src="https://img.shields.io/badge/版本-v8.1.0%20(Build%2017)-0F172A?style=flat-square&logo=apple&logoColor=93C5FD" alt="版本 v8.1.0" />
    </a>
    <img src="https://img.shields.io/badge/平台-iOS%2016.0%2B%20%7C%20120Hz%20ProMotion-111827?style=flat-square" alt="平台" />
    <img src="https://img.shields.io/badge/成像管线-16--bit%20Display%20P3%20%C2%B7%2065%C2%B3%20实时%20LUT-111827?style=flat-square" alt="16-bit Display P3" />
    <img src="https://img.shields.io/badge/神经引擎-12%20模型三轨%20%2B%20DINOv2-111827?style=flat-square" alt="12 模型三轨架构" />
    <img src="https://img.shields.io/badge/隐私-100%25%20本地离线%20(848%20MB)-064E3B?style=flat-square" alt="100% 本地离线" />
    <img src="https://img.shields.io/badge/协议-MIT-1F2937?style=flat-square" alt="MIT 协议" />
  </p>

  <p>
    <a href="https://github.com/z19282459874-netizen/GSGuanZhen/releases/latest"><strong>下载 v8.1.0 成品 IPA</strong></a>
    &nbsp;&nbsp;·&nbsp;&nbsp;
    <a href="#官方发布会演示片"><strong>观看 1080p60 宣传片</strong></a>
    &nbsp;&nbsp;·&nbsp;&nbsp;
    <a href="#旗舰核心能力"><strong>核心能力</strong></a>
    &nbsp;&nbsp;·&nbsp;&nbsp;
    <a href="#系统架构"><strong>系统架构</strong></a>
    &nbsp;&nbsp;·&nbsp;&nbsp;
    <a href="#快速上手"><strong>快速上手</strong></a>
  </p>
</div>

---

## 产品概述

**GS 观帧（GS Frame / `GSGuanZhen`）** 是一款从底层原生构建的 iOS 旗舰计算摄影与实时神经构图相机。所有核心神经网络权重、高精度 3D 色彩查找表、3K+ 物理银盐颗粒母板与机械快门声学包均在编译期完整封装于 **847.7 MB** 独立安装包内——无需云端 API、无订阅墙、无任何遥测上传，即可在 iPhone 本地释放影院级光学质感、120Hz 液态玻璃追踪引导与多帧计算摄影能力。

依托 **12 模型三轨 Hyperion CoreML 架构**（`YOLO11x` + `DINOv2-Small Re-ID` + `DepthAnythingV2-Base 518²` + `DeepLabV3-ResNet101`）、**120 Hz ProMotion 液态玻璃插值层**、**零拷贝硬件 `65³` Metal GPU 3D LUT 取景器**、**零闪烁原生横屏引擎** 与 **AI 智能摄影副驾**，GS 观帧将精密的手动相机操控与稳如磐石的端侧 AI 融为一体。

---

## 官方发布会演示片

<div align="center">
  <a href="https://github.com/z19282459874-netizen/GSGuanZhen/releases/download/v8.0.0/GSFrame-v8.0-Keynote-1080p60.mp4">
    <img src="docs/assets/keynote-preview.gif" alt="GS 观帧 v8.0 旗舰发布会宣传片预览 (1080p60)" width="96%" />
  </a>
  <p>
    <a href="https://github.com/z19282459874-netizen/GSGuanZhen/releases/download/v8.0.0/GSFrame-v8.0-Keynote-1080p60.mp4">
      <strong>▶ 下载 / 观看 1080p 60fps 完整有声发布会宣传片（90s 十幕银白画廊 × 光学暗房版 · 41.7 MB MP4）</strong>
    </a>
    <br />
    <sub>由仓库内置 <a href="./promo-video">Remotion 开源视频工程</a> 程控渲染，支持一键二次编辑与 1080p60 / 4K60 母版直出。</sub>
  </p>
</div>

---

## 旗舰核心能力

### 1. 五大旗舰计算摄影模式

| 拍摄模式 | 核心管线 | 能力亮点 |
| :--- | :--- | :--- |
| **照片（Photo）** | 16-bit 线性 Display P3 GPU + 完整 EXIF HEIF/JPEG | 支持 48MP / Apple ProRAW / 广色域 HEIF 与 JPEG，三档光学影调、人像肤色保护与高 ISO 暗部降噪 |
| **Smart HDR** | 亚像素配准三帧包围曝光（`-1.5 / 0 / +1.5 EV`） | Vision 亚像素位移对齐 + 双尺度抗光晕 16-bit Display P3 融合，彻底消除手持微抖重影与灰蒙感 |
| **光学大光圈** | `DepthAnythingV2-Base` (518²) + 发丝抠图 + 高光圆斑 | 真镜头级近实远虚渐进虚化（`f/1.0 – f/5.6`）+ 发丝/树叶精细深度边界 + 物理圆形高光光斑 + 18s 用完自动卸载 RAM |
| **手持慢门** | 多帧视觉配准（`Vision` 位移对齐融合） | 无需三脚架即可拍摄 **丝绸流水**、**车流光轨** 与 **夜景多帧堆栈** |
| **AI 智能连拍** | 高速连拍 + 多维画质评分器 | 自动综合拉普拉斯清晰度、睁眼状态与构图对齐度，一键挑出最佳成片 |

### 2. 零闪烁原生横屏拍摄引擎
- **60 Hz CoreMotion 重力迟滞感知**：精准识别竖屏、左横屏、右横屏与倒置状态，UI 控件平滑旋转且绝不重启相机预览会话，告别黑屏闪烁。
- **0.1° 全姿态水平仪**：自适应横竖屏重力滚转角，融合视觉地平线辅助校准。
- **真·横屏成像全链路**：横屏构图锚点重映射、原生横向画幅裁切（`3:2`、`16:9`、`65:24 XPan`、`2.39:1`）、标准横向 EXIF 方向写入及自适应横幅画廊水印。

### 3. AI 智能摄影副驾与专业光学遥测
- **上下文感知 AI 副驾**：实时融合场景语义、主体运动速度、32 分区直方图过曝/欠曝截断、手部抖动率与焦段信息，以防抖冷却机制给出克制的一键决策胶囊（`Smart HDR`、`-0.7 EV`、`+0.7 EV`、`AI 连拍`、`f/1.4 大光圈`、`2× 焦段`、`慢门`、`16:9 电影`、`保持稳定`）。
- **AI 全托管护航（Auto-Pilot）**：可选阻尼式高光保护，在大光比环境下悄然压制高光溢出。
- **专业光学遥测与 M 档抽屉**：实时显示 `焦段 mm · ISO · 快门 · EV` 光学参数与过曝/抖动预警；滑出专业抽屉即可精调 `ISO / 快门 / 色温 / 手动对焦 / 曝光补偿`，配齐 **峰值对焦**、**斑马纹过曝警示**、**32 分区实时直方图** 与原生 **iOS 18 相机控制键** 支持。

### 4. 大师光学质感、16-bit Display P3 色彩与零阻尼操控
- **16-bit 线性 Display P3 与三档光学影调**：告别手机生硬数码锐化，内置 **光学自然 / 通透鲜明 / 纯净底片** 三档可切影调、浓郁电影 LUT 下自动守护健康肤色的 **人像肤色保护**、**高 ISO 暗部彩噪抑制**，并在 HEIF / JPEG 导出时 100% 保留原始相机 EXIF/GPS/镜头信息。
- **分块拍摄风格中心与 34 套实拍模板指引（`v8.1` 全新重构）**：彻底取消黄金分割线、九宫格等一切遮挡视野的静态构图线，取景器仅保留极简 **0.1° 水平仪 + AI 主体追踪角标与目标引导点**；全新推出 **6 大题材分块（风景 / 人像 / 街拍 / 建筑与夜景 / 静物与美食 / 生态与萌宠）共 34 套全能实拍模板**，每套自带极简矢量示意图、机位/光线/构图三步实时指引卡与可选一键焦段/画幅/胶片联动，并全面统一为 **克制冰川浅蓝（`#7CC4FA / #BAE6FD`）× 银灰液态玻璃** 视觉美学。
- **GS 普世美学引擎与 DINOv2 神经 Re-ID 防跳死锁**：融合全球摄影美学语法，结合 **ByteTrack** 持久 ID、**DINOv2-Small 384D 双原型外观指纹**（不可变初始原型 + 慢速光影自适应原型）、全画幅遮挡智能重寻、**120 Hz ProMotion 卡尔曼+临界阻尼插值**、跨镜头防飞框保护与锚点防跳迟滞。
- **硬件 `65³` 实时影院色彩与旗舰手感**：Display P3 零拷贝 Metal 着色器直接绑定 **48 套 `65³` 硬件 3D LUT 实时取景**（8× 色阶精度消除天空渐变断层，温控自动平滑回退 `33³`），支持长按收藏置顶、内联强度微调、**一键纯净取景模式**、**非阻塞后台渲染快门队列**、**3072×3072 超细物理银盐颗粒母板**、高光光晕、**4 款自适应画廊水印** 与 **6 套机械快门触感**。

### 5. 真·无损离线影像生态
- **无损观帧胶卷工作室**：每拍一张自动保留广色域原底片与 EXIF——拍后可直接在胶卷内无损重换 48 套 LUT、强度、光学影调、`DepthAnythingV2` 大光圈 f 值、画幅与水印，支持双指缩放与丝滑滑动对比帘，并以 Display P3 完整 EXIF 重导出至相册。
- **AI 离线暗房**：导入照片进行智能水平校正、构图重构、`DarkroomSuperRes` 神经超分与无损导出。
- **无服务器二维码配方协议（`GSFRAME://R1/`）**：将完整调色与光学参数编码为 1080×1440 瑞士网格二维码卡片，完全离线分享与扫码导入。
- **原生三语界面**：内置 **简体中文 / English / 日本語**，采用克制冰川浅蓝 × 银灰 Liquid Glass 极简交互语言。

---

## 系统架构

```mermaid
flowchart LR
    subgraph Hardware["1. 硬件与传感器层"]
        CAM["AVCaptureSession\n48MP · ProRAW · 60fps 视频流"]
        IMU["CMMotionManager (60 Hz)\n重力姿态 · 0.1° 水平 · 手抖检测"]
        CTRL["iOS 18 相机控制键\n实体快门与触感引擎"]
    end

    subgraph Perception["2. 12 模型三轨 Hyperion 感知与温控中枢"]
        GOV["ThermalPerformanceGovernor\nUltra · Pro · 轻轨 · 静止巡航 · RAM 回收"]
        ULTRA["Ultra / Pro 轨（9 模型）\nYOLO11x · YOLO11m · DINOv2 Re-ID\nDeepLabV3-R101/R50 · DepthAnythingV2 Base/Small\nAestheticSceneNet · DarkroomSuperRes"]
        LITE["冷静 Lite 轨（3 模型）\nYOLO11n · DeepLabV3Lite\nAestheticSceneNetLite"]
        TRACK["SubjectTracker + 120Hz HUD\nByteTrack · DINOv2 双原型 · 陀螺仪\n120Hz 卡尔曼临界阻尼插值"]
    end

    subgraph Reasoning["3. 构图美学与 AI 副驾决策"]
        COMP["CompositionEngine\nGS 普世美学语法\n规则/锚点迟滞 · 横竖屏重映射"]
        COPILOT["AISmartSuiteDirector\n一键副驾决策胶囊\nAI 全托管高光保护"]
    end

    subgraph Imaging["4. 硬件 65³ Metal GPU 与五大成像模式"]
        PREVIEW["MetalLUTPreviewView\n单 Pass 65³/33³ Display P3 3D LUT"]
        MODES["五大旗舰模式\n照片 · Smart HDR · 大光圈\n手持慢门 · AI 连拍"]
        EXPORT["MasterToneProcessor\n16-bit P3 · 65³ LUT · 3K 颗粒\n肤色保护 · 完整 EXIF"]
    end

    subgraph Ecosystem["5. 离线影像生态"]
        ECO["无损胶卷工作室 · AI 暗房\nGSFRAME://R1/ 二维码配方"]
    end

    CAM --> ULTRA & LITE & PREVIEW & MODES
    GOV -.-> ULTRA & LITE
    ULTRA & LITE --> TRACK --> COMP
    IMU --> TRACK & COMP & COPILOT
    COMP --> COPILOT
    CTRL --> CAM
    MODES --> EXPORT --> ECO
```

---

## 端侧模型与离线资产规格

所有神经网络模型、色彩立方体、胶片颗粒与快门声学包均在 CI 阶段编译打包进 `GSGuanZhen.app`，运行时**零联网下载**。

| 离线资产模块 | 规格组成 | 精度 / 格式 | 管线职责 |
| :--- | :--- | :--- | :--- |
| **Hyperion 超旗舰轨（4 模型）** | `YOLO11x` (mAP 54.7)、`SubjectReID` (DINOv2-Small 384D)、`DepthAnythingV2Base` (518×518)、`DeepLabV3Ultra` (ResNet-101 512×512) | FP16 `.mlmodelc`（Apple 神经引擎） | 旗舰清凉态最高检测精度、不可劫持神经 Re-ID 死锁、发丝级 3D 景深（懒加载自动释放）与高精度场景分割 |
| **旗舰均衡 Pro 轨（5 模型）** | `YOLO11m`、`DeepLabV3` (ResNet-50)、`DepthAnythingV2` (Small 392²)、`AestheticSceneNet` (1000 类)、`DarkroomSuperRes` (Real-ESRGAN x2+) | FP16 `.mlmodelc`（Apple 神经引擎） | 机身轻温时无感承接算力、快速深度预览、千类场景氛围识别与暗房 2× 神经超分 |
| **冷静 Lite 轨（3 模型）** | `YOLO11n`、`DeepLabV3Lite` (MobileNetV3-L)、`AestheticSceneNetLite` (MobileNetV3-L) | FP16 `.mlmodelc`（Apple 神经引擎） | 户外高温或低电量时自动切轨护航，稳守顺滑取景与低发热 |
| **双精度 3D LUT 矩阵** | `48 × 65³` 实时预览与成片 + `48 × 33³` 省电回退 | 连续二进制 `.gslut65` / `.gslut` | 零拷贝硬件 `65³` Display P3 实时预览（8× 精度零断层）与 16-bit 影院成片 |
| **3K+ 光学颗粒与机械声学** | `4 × 3072×3072` 物理银盐颗粒母板 + 6 套无损机械快门音效 | 无损内置纹理与 48 kHz PCM 音频 | 48MP 放大零拼接感银盐颗粒与同步 `CoreHaptics` 双帘快门反馈 |
| **已验证发布包** | `GSGuanZhen-v8.0.0-unsigned.ipa` (Build 16) | 通用 ARM64 iOS IPA（**847.7 MB**） | 100% 离线独立部署，内置严格单重轨驻留与自动 RAM 卸载保护 |

---

## 深度技术细节

<details>
<summary><strong>动态温控性能调度器（ThermalPerformanceGovernor）</strong></summary>

<br />

系统持续监测 `ProcessInfo.processInfo.thermalState`、电池状态与渲染帧耗，自动在四档运行态间平滑切换：

| 调度档位 | 启用模型轨 | 渲染与 HUD | 运行策略 |
| :--- | :--- | :--- | :--- |
| **极致 / 旗舰清凉态** | Ultra（`YOLO11x` + `DINOv2 Re-ID` + `ResNet-101/50`） | `65³` Metal LUT · **120 Hz** HUD | 开箱即满血释放旗舰精度；185 MB 景深模型严格按需懒加载、静置 18 秒自动卸载归还 RAM |
| **温控护航（`.fair`）** | Pro（`YOLO11m` + `DINOv2 Re-ID` + `DeepLabV3Lite`） | `65³` Metal LUT · **120 Hz** HUD | 无感卸载 `YOLO11x` 稳住体温，同时保留 DINOv2 防跳锁与 120 Hz 丝滑体验 |
| **冷静 / 较热降温** | Lite 3 模型轻量轨（`YOLO11n` + 轻轨） | `33³` Metal LUT · 60 Hz HUD | 广播 `memoryReliefNotification` 立即清空重型权重，防止屏幕变暗或系统硬降频 |
| **静止巡航（Idle Cruise）** | 低功耗保活 | 极低频巡航 | 手机静止超过 2.6 秒自动回落算力；手部微动或触屏 16 ms 内满血唤醒 |

</details>

<details>
<summary><strong>抗闯入稳态追踪与精确视口投影</strong></summary>

<br />

- **可见视口等比灰边裁切**：`VisionAnalyzer` 严格按 `visibleSensorRect` 裁切并进行无畸变 `114/255` 灰边 Letterbox 缩放后再送入三轨 `YOLO11x / m / n`，彻底消除画面比例导致的坐标偏移。
- **DINOv2-Small 双原型神经 Re-ID 防夺舍**：`VisualReIDEngine` 提取 384 维 L2 归一化外观向量（锁定首帧不可变原型 + 慢速光影自适应原型），被柱子或路人完全遮挡后即便目标从画面另一侧走出也能凭借余弦相似度精准接回，逆光环境下同样杜绝误切。
- **120 Hz ProMotion 液态玻璃插值**：`OverlayDisplayInterpolator` 通过局部轻量 `TimelineView` 运行限幅卡尔曼速度微预测 + 临界阻尼指数平滑，彻底消灭 30 Hz 离散步进感，且不触发主界面重绘。
- **跨镜头防飞框与构图迟滞锁**：切换 `0.5× / 1× / 2× / 3×` 焦段瞬间清空旧光流金字塔避免追踪框乱飞；构图流派、黄金锚点与最佳对齐态均采用严格迟滞门控，杜绝临界区闪跳。

</details>

<details>
<summary><strong>仓库目录结构</strong></summary>

```text
GSGuanZhen/
├── project.yml                         # XcodeGen 工程配置（iOS 16.0+, Swift 5.9, v8.0.0 / Build 16）
├── .github/workflows/build-ipa.yml     # 带资产缓存的 macOS-15 云端自动打包流水线（12 模型 + 96 LUT + IPA）
├── docs/assets/                        # 旗舰 Hero 横幅与文档视觉资源
├── scripts/
│   ├── export_coreml_models.py         # 导出 12 套三轨 FP16 CoreML 模型包（含 YOLO11x / DINOv2 / DepthV2-Base）
│   ├── generate_luts.py                # 生成 48 × 33³ + 48 × 65³ 二进制 3D LUT
│   └── generate_film_assets.py         # 生成 3072×3072 银盐颗粒母板与 6 套机械快门音效
└── GSGuanZhen/
    ├── App/                            # 应用入口与三语 Info.plist（中 / 英 / 日）
    ├── Core/                           # 设置持久化、内置胶卷库、主题系统、多语言、二维码配方引擎
    ├── AI/                             # VisionAnalyzer、VisualReIDEngine、SubjectTracker、CompositionEngine、
    │                                   # 12 模型三轨推理封装、人像姿态引导、光影边缘分析、60 Hz 姿态传感器
    ├── Camera/                         # CameraManager、MetalLUTPreviewView、SmartHDREngine、ApertureBokehEngine、
    │                                   # LongExposureEngine、BurstSelectorEngine、ThermalPerformanceGovernor、
    │                                   # 色彩与水印处理管线、机械快门与触感引擎
    ├── Views/                          # 主取景器、AI 副驾与遥测 HUD、构图叠加层、专业手动抽屉、变焦轮盘、
    │                                   # AI 暗房、内置胶卷相册、配方弹窗、设置面板与启动光学快门帘
    └── Resources/                      # 应用图标及 CI 自动生成的 Models / LUTs / FilmTextures / Sounds
```

</details>

---

## 快速上手

### 方式一：直接下载安装（推荐）
1. 前往 [**GitHub Releases**](https://github.com/z19282459874-netizen/GSGuanZhen/releases/latest) 下载最新成品包 **`GSGuanZhen-v8.0.0-unsigned.ipa`**。
2. 使用 **AltStore**、**SideStore**、**Sideloadly** 或 **TrollStore** 签名安装至运行 **iOS 16.0+** 的 iPhone 真机。

### 方式二：无 Mac 云端编译（GitHub Actions）
1. Fork 本仓库后进入 **Actions → `Build Unsigned IPA` → Run workflow**。
2. `macos-15-intel` 流水线会自动缓存全部 12 个 CoreML 模型、96 组 LUT、3K 胶片母板与快门音效。
3. 构建完成后直接下载 `GSGuanZhen-unsigned-ipa` 产物即可。

### 方式三：macOS 本地编译

```bash
# 1. 生成 48 套 33³/65³ LUT、3K 胶片资源并导出 12 个三轨 CoreML 模型
python3 -m pip install "numpy<2.0" "torch==2.2.2" "torchvision==0.17.2" "coremltools>=7.2,<9.0" "ultralytics>=8.3.0" "transformers>=4.42.0,<5.0"
python3 scripts/generate_luts.py GSGuanZhen/Resources/LUTs
python3 scripts/generate_film_assets.py GSGuanZhen/Resources
python3 scripts/export_coreml_models.py GSGuanZhen/Resources/Models

# 2. 通过 XcodeGen 生成工程并编译 Release 无签名包
brew install xcodegen
xcodegen generate
xcodebuild clean build \
  -project GSGuanZhen.xcodeproj \
  -scheme GSGuanZhen \
  -configuration Release \
  -sdk iphoneos \
  CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO
```

> **自定义 Bundle ID**：编译前可在 [`project.yml`](./project.yml) 中修改 `PRODUCT_BUNDLE_IDENTIFIER`（默认 `com.gs.guanzhen`），或在自签工具中直接覆写。

---

## 隐私承诺与开源协议

- **100% 端侧隐私**：GS 观帧在推理、调色与资产加载全流程不发起任何网络请求，每一帧影像仅保留于你的 iPhone 本地。
- **开源协议**：本项目基于 [**MIT License**](./LICENSE) 开源。内置第三方上游模型架构（`YOLO11`、`DINOv2`、`DeepLabV3`、`DepthAnythingV2`、`MobileNetV3`、`Real-ESRGAN`）均遵循其各自原始开源协议。
