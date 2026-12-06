import React from "react";
import { AbsoluteFill, Img, interpolate, staticFile, useCurrentFrame } from "remotion";
import { StudioBackdrop } from "../components/StudioBackdrop";
import {
  ACTS,
  COLORS,
  EASE_APPLE,
  EASE_IN_OUT,
  FONTS,
  iceDarkroomTextStyle,
  sceneEnvelope,
  silverMetallicTextStyle,
} from "../design";

/**
 * Act 5 (37.5s - 48.0s | 630 frames) — Obsidian Optical Darkroom
 * 65^3 Hardware Metal P3 LUT + 3072px Organic Silver Grain + Skin-Tone Protect curtain wipe.
 */
export const Act5MetalLUT65: React.FC = () => {
  const frame = useCurrentFrame();
  const dur = ACTS.act5.duration;
  const env = sceneEnvelope(frame, dur, 28, 28);

  // Graceful luminous ice-blue light-blade curtain sweep:
  // Enters at 24% -> glides smoothly to 84% -> settles gently at 66% for crisp side-by-side comparison
  const wipePct =
    frame < 340
      ? interpolate(frame, [45, 310], [18, 86], {
          extrapolateLeft: "clamp",
          extrapolateRight: "clamp",
          easing: EASE_IN_OUT,
        })
      : interpolate(frame, [340, 490], [86, 62], {
          extrapolateLeft: "clamp",
          extrapolateRight: "clamp",
          easing: EASE_IN_OUT,
        });

  const imgScale = interpolate(frame, [0, dur], [1.05, 1.0]);
  const headerOpacity = interpolate(frame, [14, 65], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });

  const looks = [
    { name: "胶片柔光", spec: "65³ P3 · Warm Highlights", active: frame < 230 },
    { name: "德味微反差", spec: "65³ P3 · Micro Contrast", active: frame >= 230 && frame < 430 },
    { name: "银盐纪实", spec: "3072px Organic Grain", active: frame >= 430 },
  ];

  return (
    <AbsoluteFill style={{ opacity: env }}>
      <StudioBackdrop
        darkness={1}
        causticX={wipePct}
        causticY={52}
        causticIntensity={0.14}
        gridOpacity={0.024}
      />

      <AbsoluteFill
        style={{
          padding: "56px 96px",
          justifyContent: "space-between",
        }}
      >
        {/* Top Darkroom Editorial Header */}
        <div
          style={{
            display: "flex",
            justifyContent: "space-between",
            alignItems: "flex-end",
            opacity: headerOpacity,
          }}
        >
          <div>
            <div style={{ display: "flex", alignItems: "center", gap: 12, marginBottom: 10 }}>
              <div style={{ width: 26, height: 2, backgroundColor: COLORS.iceLight }} />
              <span
                style={{
                  fontFamily: FONTS.mono,
                  fontSize: 13.5,
                  letterSpacing: "0.24em",
                  color: COLORS.iceLight,
                  fontWeight: 600,
                }}
              >
                04 · OPTICAL DARKROOM · 65³ METAL LUT ENGINE
              </span>
            </div>
            <div
              style={{
                fontFamily: FONTS.sans,
                fontSize: 54,
                fontWeight: 700,
                lineHeight: 1.1,
                ...silverMetallicTextStyle,
              }}
            >
              65³ 硬件级色彩科学 ·{" "}
              <span style={{ ...iceDarkroomTextStyle }}>48 套</span> 16-bit 精密查找表
            </div>
          </div>

          <div
            style={{
              padding: "11px 20px",
              borderRadius: 999,
              backgroundColor: COLORS.darkSurface,
              border: `1px solid ${COLORS.darkBorder}`,
              fontFamily: FONTS.mono,
              fontSize: 13,
              color: COLORS.darkTextSecondary,
              letterSpacing: "0.1em",
            }}
          >
            DISPLAY P3 · 3072PX SILVER GRAIN · SKIN PROTECT
          </div>
        </div>

        {/* Center: Expansive Darkroom Cinema Comparison Frame */}
        <div
          style={{
            width: "100%",
            height: 678,
            borderRadius: 30,
            overflow: "hidden",
            position: "relative",
            border: "1px solid rgba(255,255,255,0.14)",
            boxShadow: "0 40px 100px rgba(0,0,0,0.8)",
          }}
        >
          {/* RIGHT LAYER: Standard Linear Un-graded RAW */}
          <AbsoluteFill>
            <Img
              src={staticFile("assets/scene-lut.jpg")}
              style={{
                width: "100%",
                height: "100%",
                objectFit: "cover",
                transform: `scale(${imgScale})`,
                filter: "saturate(0.46) contrast(0.84) brightness(0.95) sepia(0.05)",
              }}
            />
          </AbsoluteFill>

          {/* LEFT LAYER (Clipped): 65^3 Hardware Metal P3 LUT + Organic Grain */}
          <AbsoluteFill
            style={{
              clipPath: `inset(0 ${100 - wipePct}% 0 0)`,
            }}
          >
            <Img
              src={staticFile("assets/scene-lut.jpg")}
              style={{
                width: "100%",
                height: "100%",
                objectFit: "cover",
                transform: `scale(${imgScale})`,
                filter: "contrast(1.08) saturate(1.14) brightness(1.02)",
              }}
            />
            {/* Delicate filmic highlight rolloff */}
            <AbsoluteFill
              style={{
                background:
                  "radial-gradient(ellipse 85% 80% at 50% 45%, transparent 48%, rgba(0,0,0,0.22) 100%)",
              }}
            />
          </AbsoluteFill>

          {/* Razor-Fine Glacier Ice-Blue Luminous Comparison Curtain Blade */}
          <div
            style={{
              position: "absolute",
              top: 0,
              bottom: 0,
              left: `${wipePct}%`,
              width: 2.5,
              transform: "translateX(-50%)",
              background: `linear-gradient(180deg, rgba(255,255,255,0.1) 0%, ${COLORS.iceLight} 28%, #FFFFFF 50%, ${COLORS.iceLight} 72%, rgba(255,255,255,0.1) 100%)`,
              boxShadow: "0 0 28px rgba(147,197,253,0.95), 0 0 60px rgba(125,211,252,0.4)",
            }}
          />

          {/* Glass handle bead on the curtain */}
          <div
            style={{
              position: "absolute",
              top: "50%",
              left: `${wipePct}%`,
              transform: "translate(-50%, -50%)",
              width: 34,
              height: 54,
              borderRadius: 999,
              backgroundColor: "rgba(15,23,42,0.68)",
              border: `1.5px solid ${COLORS.iceLight}`,
              boxShadow: "0 8px 28px rgba(0,0,0,0.6), 0 0 20px rgba(147,197,253,0.5)",
              display: "flex",
              alignItems: "center",
              justifyContent: "center",
              gap: 5,
            }}
          >
            <div style={{ width: 2, height: 14, borderRadius: 2, backgroundColor: "#FFFFFF" }} />
            <div style={{ width: 2, height: 14, borderRadius: 2, backgroundColor: COLORS.iceLight }} />
          </div>

          {/* Left Badge: Metal 65^3 LUT */}
          <div
            style={{
              position: "absolute",
              top: 24,
              left: 26,
              padding: "9px 18px",
              borderRadius: 999,
              backgroundColor: "rgba(10,15,24,0.72)",
              border: `1px solid ${COLORS.iceBorder}`,
              display: "flex",
              alignItems: "center",
              gap: 9,
            }}
          >
            <div
              style={{
                width: 7,
                height: 7,
                borderRadius: "50%",
                backgroundColor: COLORS.iceLight,
                boxShadow: "0 0 10px rgba(186,230,253,0.95)",
              }}
            />
            <span
              style={{
                fontFamily: FONTS.sans,
                fontSize: 14,
                fontWeight: 600,
                color: "#F8FAFC",
              }}
            >
              65³ Metal LUT + 3072px 银盐颗粒 + 肤色保护
            </span>
          </div>

          {/* Right Badge: Standard Linear RAW */}
          <div
            style={{
              position: "absolute",
              top: 24,
              right: 26,
              padding: "9px 18px",
              borderRadius: 999,
              backgroundColor: "rgba(10,15,24,0.62)",
              border: "1px solid rgba(255,255,255,0.16)",
              fontFamily: FONTS.mono,
              fontSize: 13,
              color: COLORS.darkTextSecondary,
              letterSpacing: "0.08em",
            }}
          >
            STANDARD LINEAR RAW
          </div>
        </div>

        {/* Bottom: Clean 3-Look Metal LUT Telemetry Strip */}
        <div
          style={{
            display: "grid",
            gridTemplateColumns: "repeat(3, 1fr)",
            gap: 18,
          }}
        >
          {looks.map((lk) => (
            <div
              key={lk.name}
              style={{
                padding: "16px 24px",
                borderRadius: 18,
                backgroundColor: lk.active ? "rgba(255,255,255,0.08)" : COLORS.darkSurface,
                border: lk.active
                  ? `1px solid ${COLORS.iceBorder}`
                  : `1px solid ${COLORS.darkBorder}`,
                display: "flex",
                alignItems: "center",
                justifyContent: "space-between",
              }}
            >
              <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
                <div
                  style={{
                    width: 7,
                    height: 7,
                    borderRadius: "50%",
                    backgroundColor: lk.active ? COLORS.iceLight : "#475569",
                    boxShadow: lk.active ? "0 0 10px rgba(186,230,253,0.9)" : "none",
                  }}
                />
                <span
                  style={{
                    fontFamily: FONTS.sans,
                    fontSize: 18,
                    fontWeight: 600,
                    color: lk.active ? "#F8FAFC" : COLORS.darkTextSecondary,
                  }}
                >
                  {lk.name}
                </span>
              </div>
              <span
                style={{
                  fontFamily: FONTS.mono,
                  fontSize: 12.5,
                  color: lk.active ? COLORS.iceLight : COLORS.darkTextMuted,
                }}
              >
                {lk.spec}
              </span>
            </div>
          ))}
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};
