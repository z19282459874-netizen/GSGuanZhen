import React from "react";
import { AbsoluteFill, Img, interpolate, spring, staticFile, useCurrentFrame, useVideoConfig } from "remotion";
import {
  ACTS,
  COLORS,
  EASE_APPLE,
  FONTS,
  metallicTextStyle,
} from "../design";
import { StudioBackdrop } from "../components/StudioBackdrop";

export const Act8Finale: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const dur = ACTS.act8.duration; // 330 frames (5.5s: 49.5s -> 55.0s)

  const fadeIn = interpolate(frame, [0, 32], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });

  // Final crisp shutter close at frame 231 (53.35s absolute -> exact sync with final mechanical shutter click!)
  const shutterClose = interpolate(frame, [229, 233, 245], [0, 0.55, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });
  const fadeOut = interpolate(frame, [252, dur - 8], [1, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  const iconSpring = spring({
    frame: frame - 14,
    fps,
    config: { damping: 24, stiffness: 110, mass: 1.1 },
  });
  const iconScale = interpolate(iconSpring, [0, 1], [0.82, 1.0]);
  const iconOpacity = interpolate(iconSpring, [0, 0.5], [0, 1], { extrapolateRight: "clamp" });

  const textOpacity = interpolate(frame, [42, 85], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });
  const textY = interpolate(frame, [42, 92], [28, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });

  const badgeOpacity = interpolate(frame, [88, 130], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  const haloPulse = 0.85 + 0.15 * Math.sin(frame * 0.06);

  return (
    <AbsoluteFill style={{ opacity: fadeIn * fadeOut, fontFamily: FONTS.sans }}>
      <StudioBackdrop
        accentX="50%"
        accentY="44%"
        accentColor="rgba(56, 189, 248, 0.24)"
        accentOpacity={haloPulse}
      />

      <AbsoluteFill
        style={{
          justifyContent: "center",
          alignItems: "center",
          flexDirection: "column",
          gap: 30,
        }}
      >
        {/* App Icon with Titanium Squircle Frame & Halo */}
        <div
          style={{
            opacity: iconOpacity,
            transform: `scale(${iconScale})`,
            position: "relative",
            padding: 4,
            borderRadius: 48,
            background: "linear-gradient(135deg, rgba(255,255,255,0.45), rgba(56,189,248,0.45), rgba(255,255,255,0.12))",
            boxShadow:
              "0 34px 90px rgba(0, 0, 0, 0.9), 0 0 80px rgba(56, 189, 248, 0.28)",
          }}
        >
          <Img
            src={staticFile("assets/app-icon.png")}
            style={{
              width: 196,
              height: 196,
              borderRadius: 44,
              display: "block",
            }}
          />
        </div>

        {/* Title Lockup */}
        <div
          style={{
            opacity: textOpacity,
            transform: `translateY(${textY}px)`,
            textAlign: "center",
            display: "flex",
            flexDirection: "column",
            alignItems: "center",
            gap: 14,
          }}
        >
          <div
            style={{
              fontSize: 82,
              fontWeight: 700,
              letterSpacing: "-0.04em",
              lineHeight: 1.05,
              ...metallicTextStyle,
            }}
          >
            GS 观帧 · GS Frame
          </div>
          <div
            style={{
              fontSize: 30,
              fontWeight: 500,
              letterSpacing: "0.14em",
              color: "#CBD5E1",
            }}
          >
            为极致光学而生
          </div>
        </div>

        {/* Bottom Specification Pill */}
        <div
          style={{
            opacity: badgeOpacity,
            marginTop: 18,
            padding: "12px 28px",
            borderRadius: 999,
            background: "rgba(12, 20, 32, 0.72)",
            border: "1px solid rgba(56, 189, 248, 0.30)",
            fontFamily: FONTS.mono,
            fontSize: 15,
            letterSpacing: "0.22em",
            color: COLORS.cyanBright,
          }}
        >
          v8.0 HYPERION · iOS 16.0+ · MIT OPEN SOURCE · ZERO CLOUD
        </div>
      </AbsoluteFill>

      {/* Final Subtle Optical Shutter Flash */}
      <AbsoluteFill
        style={{
          backgroundColor: "#FFFFFF",
          opacity: shutterClose,
          pointerEvents: "none",
        }}
      />
    </AbsoluteFill>
  );
};
