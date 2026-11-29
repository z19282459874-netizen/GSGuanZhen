# GS 观帧（AICompositionCamera）

一款基于 iOS 原生 **SwiftUI + AVFoundation + Apple Vision + CoreMotion** 打造的实时 AI 构图拍照工具。

## 核心特性

- **端侧零延迟实时分析**：完全运行于 iPhone 本地，无需联网或额外下载大模型权重。
- **全场景自动识别**：
  - **人像**：自动识别人脸与人体，优先对齐上方三分焦点，并检测头顶留白是否合理。
  - **静物 / 俯拍美食**：基于视觉显著性自动锁定主体，手机朝下俯拍时自动切换双十字俯拍水平仪。
  - **风景 / 建筑**：融合视觉地平线与陀螺仪重力倾角，实时校正画面水平度。
- **动态取景引导**：
  - 四角主体追踪框 + 目标构图锚点圆环 + 从主体指向锚点的动态对齐箭头。
  - 实时 0–100 构图评分、简洁中文方向提示（左移/右移/上抬/下压/拉近/退远）。
  - 构图达标时快门外圈亮起翡翠绿光环并触发柔和触觉反馈。
- **专业拍照体验**：支持点击对焦测光、双指捏合平滑变焦、快捷焦段切换（`0.5x / 1x / 2x`）、闪光灯、网格开关、前后摄切换及一键保存到系统相册。

---

## Windows 环境下免费打包未签名 IPA 指南

本项目已内置 **XcodeGen** 配置（`project.yml`）和 **GitHub Actions** 工作流（`.github/workflows/build-ipa.yml`），无需 Mac 即可云端自动编译出未签名 `.ipa`：

1. **创建 GitHub 仓库并推送代码**（在 `D:\Antigravity\GSGuanZhen` 目录运行）：
   ```powershell
   git init
   git add .
   git commit -m "feat: initial GS 观帧 iOS AI composition camera"
   git branch -M main
   git remote add origin https://github.com/<你的用户名>/<仓库名>.git
   git push -u origin main
   ```
2. **等待云端自动编译**：
   - 打开 GitHub 仓库页面 → 点击顶部的 **Actions** 标签。
   - 可以看到 `Build Unsigned IPA (GS 观帧)` 正在运行（约 2–4 分钟）。
   - 也可以随时在该页面手动点击 **Run workflow** 触发重新编译。
3. **下载 `.ipa` 并自签安装**：
   - 编译完成后，点进该次运行记录，在底部 **Artifacts** 区域下载 `GSGuanZhen-unsigned-ipa` 压缩包，解压得到 `GSGuanZhen-unsigned.ipa`。
   - 使用你常用的 iOS 签名工具（如 AltStore / SideStore / Sideloadly / 爱思助手 / 轻松签 / TrollStore 等）重签名并安装到 iPhone 真机即可体验。

> 提示：若你使用个人签名工具并需要自定义 Bundle ID，可修改 `project.yml` 中的 `PRODUCT_BUNDLE_IDENTIFIER: com.gs.guanzhen`，或在签名工具中直接覆盖修改。
