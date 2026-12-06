import React from "react";
import { AbsoluteFill, Img, interpolate, staticFile, useCurrentFrame } from "remotion";
import {
  ACTS,
  COLORS,
  EASE_APPLE,
  EASE_IN_OUT,
  FONTS,
  cyanGradientTextStyle,
  metallicTextStyle,
  sceneEnvelope,
} from "../design";
import { StudioBackdrop } from "../components/StudioBackdrop";
import { IPhoneFrame } from "../components/IPhoneFrame";

export const Act6NativeLandscape: React.FC = () => {
  const frame = useCurrentFrame();
  const dur = ACTS.act6.duration; // 390 frames (6.5s)
  const envelope = sceneEnvelope(frame, dur, 20, 24);

  // Signature Apple Keynote move: Titanium iPhone smoothly rotates 0° -> -90° into Native Landscape with ZERO black flash!
  const rotDeg = interpolate(frame, [26, 130], [0, -90], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_IN_OUT,
  });
  const phoneScale = interpolate(frame, [26, 140], [0.84, 1.06], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });
  const glint = interpolate(frame, [40, 250], [0.1, 0.95], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  // Horizon levels from +1.6° -> 0.0° right as landscape settles (frame ~162 synced to chime!)
  const horizonTilt = interpolate(frame, [105, 168], [1.6, 0.0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });
  const isLevel = Math.abs(horizonTilt) < 0.08;

  const landscapeZoom = interpolate(frame, [120, dur], [1.0, 1.08], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  return (
    <AbsoluteFill style={{ opacity: envelope, fontFamily: FONTS.sans }}>
      <StudioBackdrop
        accentX="50%"
        accentY="54%"
        accentColor="rgba(56, 189, 248, 0.22)"
      />

      <AbsoluteFill
        style={{
          display: "flex",
          flexDirection: "column",
          alignItems: "center",
          justifyContent: "space-between",
          padding: "54px 100px 58px",
        }}
      >
        {/* Top Centered Header */}
        <div
          style={{
            textAlign: "center",
            opacity: interpolate(frame, [8, 42], [0, 1], { extrapolateRight: "clamp" }),
          }}
        >
          <div
            style={{
              fontFamily: FONTS.mono,
              fontSize: 14,
              letterSpacing: "0.28em",
              color: COLORS.cyanBright,
              marginBottom: 10,
            }}
          >
            05 · ZERO-FLICKER NATIVE LANDSCAPE ENGINE
          </div>
          <div
            style={{
              fontSize: 58,
              fontWeight: 700,
              letterSpacing: "-0.03em",
              ...metallicTextStyle,
            }}
          >
            横屏一瞬切换，
            <span style={cyanGradientTextStyle}>零黑屏 · 零重启。</span>
          </div>
        </div>

        {/* Center Rotating Titanium iPhone 16 Pro (0° -> -90° Native Landscape) */}
        <div
          style={{
            height: 620,
            display: "flex",
            alignItems: "center",
            justifyContent: "center",
          }}
        >
          <div
            style={{
              transform: `scale(${phoneScale}) rotate(${rotDeg}deg)`,
              transformOrigin: "center center",
            }}
          >
            <IPhoneFrame width={430} height={896} glintProgress={glint}>
              {/* Counter-rotated Viewport so Landscape Vista & 0.1° Horizon stay naturally upright! */}
              <div
                style={{
                  position: "absolute",
                  top: "50%",
                  left: "50%",
                  width: 900,
                  height: 900,
                  transform: `translate(-50%, -50%) rotate(${-rotDeg}deg)`,
                  display: "flex",
                  alignItems: "center",
                  justifyContent: "center",
                }}
              >
                {/* Ultra-Wide Nordic Black Sand Twilight Coastline */}
                <Img
                  src={staticFile("assets/scene-landscape.jpg")}
                  style={{
                    width: 896,
                    height: 504,
                    objectFit: "cover",
                    transform: `scale(${landscapeZoom})`,
                  }}
                />

                {/* 65:24 XPan Cinema Letterbox Guides */}
                <div
                  style={{
                    position: "absolute",
                    width: 840,
                    height: 368,
                    border: "1px solid rgba(255,255,255,0.22)",
                    boxShadow: "0 0 0 120px rgba(0,0,0,0.44)",
                    pointerEvents: "none",
                  }}
                />

                {/* 0.1° CoreMotion Gyroscope Horizon Level Bar */}
                <div
                  style={{
                    position: "absolute",
                    display: "flex",
                    alignItems: "center",
                    gap: 14,
                    transform: `rotate(${horizonTilt}deg)`,
                  }}
                >
                  <div
                    style={{
                      width: 110,
                      height: 2,
                      background: isLevel ? COLORS.emerald : "rgba(255,255,255,0.75)",
                      boxShadow: isLevel ? "0 0 12px #34D399" : "none",
                    }}
                  />
                  <div
                    style={{
                      padding: "4px 12px",
                      borderRadius: 999,
                      background: isLevel ? "rgba(6,78,59,0.85)" : "rgba(10,16,28,0.72)",
                      border: `1px solid ${isLevel ? COLORS.emerald : "rgba(255,255,255,0.28)"}`,
                      fontFamily: FONTS.mono,
                      fontSize: 12,
                      fontWeight: 700,
                      color: isLevel ? "#ECFDF5" : "#FFFFFF",
                    }}
                  >
                    {isLevel ? "0.0° LEVEL" : `+${horizonTilt.toFixed(1)}°`}
                  </div>
                  <div
                    style={{
                      width: 110,
                      height: 2,
                      background: isLevel ? COLORS.emerald : "rgba(255,255,255,0.75)",
                      boxShadow: isLevel ? "0 0 12px #34D399" : "none",
                    }}
                  />
                </div>

                {/* Native Landscape HUD Bar (Appears crisply once rotated!) */}
                <div
                  style={{
                    position: "absolute",
                    width: 790,
                    bottom: 262,
                    display: "flex",
                    justifyContent: "space-between",
                    alignItems: "center",
                    opacity: interpolate(frame, [100, 145], [0, 1], {
                      extrapolateLeft: "clamp",
                      extrapolateRight: "clamp",
                    }),
                    padding: "0 18px",
                  }}
                >
                  <div
                    style={{
                      padding: "6px 14px",
                      borderRadius: 999,
                      background: "rgba(8,14,24,0.72)",
                      border: "1px solid rgba(56,189,248,0.45)",
                      fontFamily: FONTS.mono,
                      fontSize: 11.5,
                      color: COLORS.cyanBright,
                    }}
                  >
                    65:24 XPAN · NATIVE EXIF
                  </div>
                  <div
                    style={{
                      padding: "6px 14px",
                      borderRadius: 999,
                      background: "rgba(8,14,24,0.72)",
                      border: "1px solid rgba(255,255,255,0.16)",
                      fontFamily: FONTS.mono,
                      fontSize: 11.5,
                      color: "#E2E8F0",
                    }}
                  >
                    24mm · f/1.8 · 1/125s · ISO 64
                  </div>
                </div>
              </div>
            </IPhoneFrame>
          </div>
        </div>

        {/* Bottom Precision Spec Caption */}
        <div
          style={{
            display: "flex",
            gap: 44,
            fontFamily: FONTS.mono,
            fontSize: 15,
            color: COLORS.textSecondary,
            opacity: interpolate(frame, [95, 140], [0, 1], { extrapolateRight: "clamp" }),
          }}
        >
          <span>
            <strong style={{ color: "#FFFFFF" }}>60Hz CoreMotion</strong> 重力迟滞感知
          </span>
          <span>·</span>
          <span>
            <strong style={{ color: "#FFFFFF" }}>0.1°</strong> 全姿态陀螺仪水平仪
          </span>
          <span>·</span>
          <span>
            <strong style={{ color: "#FFFFFF" }}>3:2 / 16:9 / 65:24 / 2.39:1</strong> 真横屏画幅
          </span>
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};
