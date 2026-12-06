import React from "react";
import { AbsoluteFill, interpolate, useCurrentFrame } from "remotion";
import {
  ACTS,
  COLORS,
  EASE_APPLE,
  FONTS,
  cyanGradientTextStyle,
  metallicTextStyle,
  sceneEnvelope,
} from "../design";
import { StudioBackdrop } from "../components/StudioBackdrop";

const TRACKS = [
  {
    name: "ULTRA TRACK",
    cn: "极致满血轨 · 旗舰芯片常态启用",
    accent: "#38BDF8",
    bg: "rgba(12, 34, 58, 0.62)",
    models: [
      { title: "YOLO11x (640²)", spec: "FP16 · 54.7 mAP 旗舰检测" },
      { title: "DINOv2-Small Re-ID", spec: "384-D 双原型防遮挡锁焦" },
      { title: "DepthAnythingV2-Base", spec: "518² 级联大光圈深度图" },
      { title: "DeepLabV3-ResNet101", spec: "512² 发丝级精准语义分割" },
    ],
  },
  {
    name: "PRO TRACK",
    cn: "均衡旗舰轨 · 温控平滑接管",
    accent: "#A5B4FC",
    bg: "rgba(24, 26, 52, 0.58)",
    models: [
      { title: "YOLO11m (640²)", spec: "高精度中量级实时追踪" },
      { title: "AestheticSceneNet", spec: "GS 普世美学构图语义评判" },
      { title: "DarkroomSuperRes", spec: "端侧离线神经超分辨率" },
      { title: "DepthAnythingV2-Small", spec: "392² 低耗渐进景深回退" },
    ],
  },
  {
    name: "COOL LITE",
    cn: "冷静能效轨 · 长时间零掉帧",
    accent: "#34D399",
    bg: "rgba(6, 46, 38, 0.52)",
    models: [
      { title: "YOLO11n + DeepLabLite", spec: "毫秒级轻量推理 · 温控护航" },
      { title: "单重轨驻留纪律", spec: "切轨自动释放闲置大模型" },
      { title: "18s 深度内存自回收", spec: "杜绝 iOS Jetsam 闪退" },
      { title: "静止巡航节能", spec: "画面静止自动降频省电" },
    ],
  },
];

export const Act3HyperionEngine: React.FC = () => {
  const frame = useCurrentFrame();
  const dur = ACTS.act3.duration; // 450 frames (7.5s)
  const envelope = sceneEnvelope(frame, dur, 22, 26);

  const headerOpacity = interpolate(frame, [10, 48], [0, 1], { extrapolateRight: "clamp" });
  const headerY = interpolate(frame, [10, 56], [28, 0], {
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });

  // Pulsing energy ring for Hyperion Core badge
  const pulse = 0.72 + 0.28 * Math.sin(frame * 0.09);

  // Live animated telemetry bar width
  const thermalSweep = interpolate(frame, [60, dur - 40], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  return (
    <AbsoluteFill style={{ opacity: envelope, fontFamily: FONTS.sans }}>
      <StudioBackdrop
        accentX="50%"
        accentY="36%"
        accentColor="rgba(56, 189, 248, 0.20)"
        showGrid
      />

      <AbsoluteFill
        style={{
          padding: "74px 110px",
          display: "flex",
          flexDirection: "column",
          justifyContent: "space-between",
        }}
      >
        {/* Top Centered Apple Silicon Header */}
        <div
          style={{
            opacity: headerOpacity,
            transform: `translateY(${headerY}px)`,
            textAlign: "center",
            display: "flex",
            flexDirection: "column",
            alignItems: "center",
            gap: 14,
          }}
        >
          <div
            style={{
              fontFamily: FONTS.mono,
              fontSize: 15,
              letterSpacing: "0.3em",
              color: COLORS.cyanBright,
              textTransform: "uppercase",
            }}
          >
            02 · HYPERION NEURAL ENGINE · 12 ON-DEVICE COREML MODELS
          </div>
          <div
            style={{
              fontSize: 64,
              fontWeight: 700,
              letterSpacing: "-0.03em",
              ...metallicTextStyle,
            }}
          >
            12 模型三轨算力，
            <span style={cyanGradientTextStyle}>澎湃且冷静。</span>
          </div>
        </div>

        {/* Center 3-Track Architecture Cards */}
        <div style={{ display: "flex", gap: 28, alignItems: "stretch", marginTop: 10 }}>
          {TRACKS.map((track, idx) => {
            const delay = 40 + idx * 24;
            const cardOpacity = interpolate(frame, [delay, delay + 38], [0, 1], {
              extrapolateLeft: "clamp",
              extrapolateRight: "clamp",
            });
            const cardY = interpolate(frame, [delay, delay + 48], [46, 0], {
              extrapolateLeft: "clamp",
              extrapolateRight: "clamp",
              easing: EASE_APPLE,
            });
            const isActiveHighlight =
              (idx === 0 && frame < 230) ||
              (idx === 1 && frame >= 230 && frame < 330) ||
              (idx === 2 && frame >= 330);

            return (
              <div
                key={track.name}
                style={{
                  flex: 1,
                  opacity: cardOpacity,
                  transform: `translateY(${cardY}px)`,
                  borderRadius: 28,
                  padding: "30px 28px",
                  background: track.bg,
                  border: `1.5px solid ${
                    isActiveHighlight ? track.accent : "rgba(255,255,255,0.12)"
                  }`,
                  boxShadow: isActiveHighlight
                    ? `0 24px 60px rgba(0,0,0,0.6), 0 0 36px ${track.accent}33, inset 0 1px 0 rgba(255,255,255,0.28)`
                    : "0 20px 50px rgba(0,0,0,0.45), inset 0 1px 0 rgba(255,255,255,0.12)",
                  backdropFilter: "blur(24px)",
                  display: "flex",
                  flexDirection: "column",
                  gap: 18,
                }}
              >
                <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                  <div
                    style={{
                      fontFamily: FONTS.mono,
                      fontSize: 18,
                      fontWeight: 700,
                      letterSpacing: "0.14em",
                      color: track.accent,
                    }}
                  >
                    {track.name}
                  </div>
                  <div
                    style={{
                      width: 10,
                      height: 10,
                      borderRadius: "50%",
                      backgroundColor: track.accent,
                      opacity: isActiveHighlight ? pulse : 0.3,
                      boxShadow: isActiveHighlight ? `0 0 14px ${track.accent}` : "none",
                    }}
                  />
                </div>

                <div style={{ fontSize: 16, color: "#CBD5E1", marginTop: -8 }}>{track.cn}</div>

                <div style={{ height: 1, background: "rgba(255,255,255,0.10)" }} />

                <div style={{ display: "flex", flexDirection: "column", gap: 14 }}>
                  {track.models.map((m) => (
                    <div
                      key={m.title}
                      style={{
                        padding: "13px 16px",
                        borderRadius: 14,
                        background: "rgba(0, 0, 0, 0.34)",
                        border: "1px solid rgba(255,255,255,0.07)",
                      }}
                    >
                      <div
                        style={{
                          fontFamily: FONTS.mono,
                          fontSize: 16,
                          fontWeight: 600,
                          color: "#F8FAFC",
                        }}
                      >
                        {m.title}
                      </div>
                      <div style={{ fontSize: 13.5, color: COLORS.textSecondary, marginTop: 4 }}>
                        {m.spec}
                      </div>
                    </div>
                  ))}
                </div>
              </div>
            );
          })}
        </div>

        {/* Bottom Thermal Performance Governor Live Bar */}
        <div
          style={{
            opacity: interpolate(frame, [110, 155], [0, 1], { extrapolateRight: "clamp" }),
            padding: "20px 32px",
            borderRadius: 20,
            background: "rgba(12, 18, 28, 0.78)",
            border: "1px solid rgba(255,255,255,0.12)",
            display: "flex",
            alignItems: "center",
            justifyContent: "space-between",
            gap: 40,
          }}
        >
          <div>
            <div
              style={{
                fontFamily: FONTS.mono,
                fontSize: 12,
                letterSpacing: "0.2em",
                color: COLORS.cyanBright,
              }}
            >
              THERMAL PERFORMANCE GOVERNOR
            </div>
            <div style={{ fontSize: 18, color: "#F1F5F9", fontWeight: 500, marginTop: 4 }}>
              全自动温控与 RAM 自调度 · 全程零卡顿
            </div>
          </div>

          <div style={{ flex: 1, height: 10, borderRadius: 999, background: "rgba(255,255,255,0.08)", overflow: "hidden" }}>
            <div
              style={{
                width: `${18 + thermalSweep * 82}%`,
                height: "100%",
                borderRadius: 999,
                background: "linear-gradient(90deg, #38BDF8 0%, #818CF8 55%, #34D399 100%)",
                boxShadow: "0 0 18px rgba(56, 189, 248, 0.6)",
              }}
            />
          </div>

          <div style={{ fontFamily: FONTS.mono, fontSize: 16, color: COLORS.emerald, fontWeight: 600 }}>
            100% ON-DEVICE · ZERO CLOUD
          </div>
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};
