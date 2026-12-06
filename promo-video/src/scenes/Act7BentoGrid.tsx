import React from "react";
import { AbsoluteFill, interpolate, spring, useCurrentFrame, useVideoConfig } from "remotion";
import {
  ACTS,
  COLORS,
  FONTS,
  cyanGradientTextStyle,
  metallicTextStyle,
  sceneEnvelope,
} from "../design";
import { StudioBackdrop } from "../components/StudioBackdrop";

const BENTO_TILES = [
  {
    big: "848 MB",
    title: "100% 离线端侧封装",
    sub: "零云端 API · 零订阅墙 · 零隐私上传",
    accent: "#34D399",
    span: 1,
  },
  {
    big: "12 模型",
    title: "Hyperion 三轨 CoreML",
    sub: "YOLO11x · DINOv2 · DepthV2-Base · DeepLabV3",
    accent: "#38BDF8",
    span: 1,
  },
  {
    big: "120 Hz",
    title: "ProMotion 液态玻璃",
    sub: "卡尔曼微预测 · 临界阻尼插值 · 绝不飞框",
    accent: "#7DD3FC",
    span: 1,
  },
  {
    big: "65³ LUT",
    title: "硬件 Metal 3D 色彩",
    sub: "48 套 16-bit Display P3 · 3072² 银盐颗粒母板",
    accent: "#FBBF24",
    span: 1,
  },
  {
    big: "五大模式",
    title: "旗舰计算摄影矩阵",
    sub: "照片 · Smart HDR · f/1.4 大光圈 · 手持慢门 · AI 连拍",
    accent: "#A5B4FC",
    span: 1,
  },
  {
    big: "0.1°",
    title: "原生横屏与无损胶卷",
    sub: "AI 副驾 · 拍后无损重调 · 二维码配方 · 完整 EXIF",
    accent: "#38BDF8",
    span: 1,
  },
];

export const Act7BentoGrid: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const dur = ACTS.act7.duration; // 390 frames (6.5s)
  const envelope = sceneEnvelope(frame, dur, 16, 26);

  return (
    <AbsoluteFill style={{ opacity: envelope, fontFamily: FONTS.sans }}>
      <StudioBackdrop
        accentX="50%"
        accentY="48%"
        accentColor="rgba(56, 189, 248, 0.18)"
        showGrid
      />

      <AbsoluteFill
        style={{
          padding: "74px 120px",
          display: "flex",
          flexDirection: "column",
          justifyContent: "space-between",
        }}
      >
        {/* Top Apple Keynote Summary Header */}
        <div
          style={{
            textAlign: "center",
            opacity: interpolate(frame, [0, 26], [0, 1], { extrapolateRight: "clamp" }),
          }}
        >
          <div
            style={{
              fontFamily: FONTS.mono,
              fontSize: 14,
              letterSpacing: "0.3em",
              color: COLORS.cyanBright,
              marginBottom: 10,
            }}
          >
            GS FRAME v8.0 · ARCHITECTURE AT A GLANCE
          </div>
          <div
            style={{
              fontSize: 58,
              fontWeight: 700,
              letterSpacing: "-0.03em",
              ...metallicTextStyle,
            }}
          >
            一切旗舰体验，
            <span style={cyanGradientTextStyle}>尽在本地掌中。</span>
          </div>
        </div>

        {/* Iconic Apple 3x2 Obsidian Glass Bento Grid (Synced to 6 haptic pop ticks!) */}
        <div
          style={{
            display: "grid",
            gridTemplateColumns: "repeat(3, 1fr)",
            gap: 26,
            marginTop: 12,
          }}
        >
          {BENTO_TILES.map((tile, idx) => {
            // Audio ticks fire at 43.20s + idx*0.22s => local frames: 12, 25, 38, 52, 65, 78
            const startFrame = Math.round(12 + idx * 13.2);
            const pop = spring({
              frame: frame - startFrame,
              fps,
              config: { damping: 22, stiffness: 150, mass: 0.9 },
            });
            const scale = interpolate(pop, [0, 1], [0.88, 1]);
            const ty = interpolate(pop, [0, 1], [34, 0]);
            const op = interpolate(pop, [0, 0.4], [0, 1], { extrapolateRight: "clamp" });

            return (
              <div
                key={tile.big}
                style={{
                  opacity: op,
                  transform: `translateY(${ty}px) scale(${scale})`,
                  height: 332,
                  borderRadius: 30,
                  padding: "36px 34px",
                  boxSizing: "border-box",
                  background:
                    "linear-gradient(155deg, rgba(22, 30, 44, 0.84) 0%, rgba(9, 13, 21, 0.92) 100%)",
                  border: "1px solid rgba(255, 255, 255, 0.13)",
                  boxShadow:
                    "0 26px 60px rgba(0,0,0,0.65), inset 0 1px 0 rgba(255,255,255,0.22)",
                  display: "flex",
                  flexDirection: "column",
                  justifyContent: "space-between",
                  position: "relative",
                  overflow: "hidden",
                }}
              >
                {/* Top corner ambient radial accent */}
                <div
                  style={{
                    position: "absolute",
                    top: -60,
                    right: -60,
                    width: 190,
                    height: 190,
                    borderRadius: "50%",
                    background: `radial-gradient(circle, ${tile.accent}28 0%, transparent 72%)`,
                    pointerEvents: "none",
                  }}
                />

                <div
                  style={{
                    fontFamily: FONTS.sans,
                    fontSize: 64,
                    fontWeight: 800,
                    letterSpacing: "-0.03em",
                    lineHeight: 1.05,
                    color: tile.accent,
                    textShadow: `0 0 36px ${tile.accent}44`,
                  }}
                >
                  {tile.big}
                </div>

                <div>
                  <div
                    style={{
                      fontSize: 28,
                      fontWeight: 700,
                      color: "#F8FAFC",
                      letterSpacing: "-0.02em",
                    }}
                  >
                    {tile.title}
                  </div>
                  <div
                    style={{
                      fontSize: 16,
                      color: COLORS.textSecondary,
                      marginTop: 10,
                      lineHeight: 1.5,
                    }}
                  >
                    {tile.sub}
                  </div>
                </div>
              </div>
            );
          })}
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};
