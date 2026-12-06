import React from "react";
import {
  AbsoluteFill,
  Img,
  interpolate,
  spring,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import { StudioBackdrop } from "../components/StudioBackdrop";
import {
  ACTS,
  COLORS,
  EASE_APPLE,
  FONTS,
  graphiteMetallicTextStyle,
  iceSubtleTextStyle,
} from "../design";

/**
 * Act 10 (84.0s - 90.0s | 360 frames) — Pure Silver Ceramic Gallery Grand Finale
 * Showcases the brand-new Variant C Flagship App Icon in architectural studio light + final mechanical shutter blink.
 */
export const Act10Finale: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const dur = ACTS.act10.duration;

  const fadeIn = interpolate(frame, [0, 32], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });
  const fadeOut = interpolate(frame, [dur - 36, dur], [1, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  // App Icon majestic spring entrance
  const iconSpring = spring({
    frame: Math.max(0, frame - 14),
    fps,
    config: { damping: 18, stiffness: 88, mass: 1.0 },
  });
  const iconScale = interpolate(iconSpring, [0, 1], [0.84, 1]);
  const iconY = interpolate(iconSpring, [0, 1], [34, 0]);

  // Specular glass glint gliding diagonally across the Variant C App Icon
  const glintX = interpolate(frame, [78, 175], [-160, 380], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });

  // Typography reveal
  const titleOpacity = interpolate(frame, [52, 108], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });
  const titleY = interpolate(frame, [52, 108], [22, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });
  const metaOpacity = interpolate(frame, [105, 160], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });

  // Final delicate optical shutter blink at frame 252 (88.2s global)
  const shutterBlink = interpolate(frame, [250, 254, 268], [0, 0.42, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  return (
    <AbsoluteFill style={{ opacity: fadeIn * fadeOut }}>
      <StudioBackdrop
        darkness={0}
        causticX={50}
        causticY={40}
        causticIntensity={0.16}
        gridOpacity={0.022}
      />

      <AbsoluteFill
        style={{
          justifyContent: "center",
          alignItems: "center",
          gap: 36,
        }}
      >
        {/* Flagship Variant C App Icon inside iOS Squircle Sculpture */}
        <div
          style={{
            position: "relative",
            transform: `translateY(${iconY}px) scale(${iconScale})`,
            display: "flex",
            justifyContent: "center",
            alignItems: "center",
          }}
        >
          {/* Whisper-soft glacier-blue optical aura behind the squircle */}
          <div
            style={{
              position: "absolute",
              width: 340,
              height: 340,
              borderRadius: "50%",
              background:
                "radial-gradient(circle, rgba(147,197,253,0.34) 0%, rgba(186,230,253,0.12) 48%, transparent 74%)",
              filter: "blur(26px)",
            }}
          />

          {/* iOS Squircle Container */}
          <div
            style={{
              width: 264,
              height: 264,
              borderRadius: 62,
              overflow: "hidden",
              position: "relative",
              boxShadow:
                "0 36px 86px rgba(15,23,42,0.20), 0 12px 28px rgba(15,23,42,0.10), 0 0 0 1px rgba(255,255,255,0.92)",
            }}
          >
            <Img
              src={staticFile("assets/app-icon.png")}
              style={{
                width: "100%",
                height: "100%",
                objectFit: "cover",
              }}
            />

            {/* Diagonal specular glass glint sweep */}
            <div
              style={{
                position: "absolute",
                top: -60,
                left: glintX,
                width: 90,
                height: 390,
                transform: "rotate(24deg)",
                background:
                  "linear-gradient(90deg, transparent 0%, rgba(255,255,255,0.52) 50%, transparent 100%)",
                pointerEvents: "none",
              }}
            />
          </div>
        </div>

        {/* Brand Lockup */}
        <div
          style={{
            textAlign: "center",
            opacity: titleOpacity,
            transform: `translateY(${titleY}px)`,
          }}
        >
          <div
            style={{
              fontFamily: FONTS.sans,
              fontSize: 84,
              fontWeight: 700,
              letterSpacing: "0.06em",
              lineHeight: 1.06,
              ...graphiteMetallicTextStyle,
            }}
          >
            GS 观帧{" "}
            <span
              style={{
                fontWeight: 300,
                color: COLORS.inkMuted,
                WebkitTextFillColor: COLORS.inkMuted,
              }}
            >
              ·
            </span>{" "}
            <span style={{ ...iceSubtleTextStyle }}>GS Frame</span>
          </div>

          <div
            style={{
              marginTop: 18,
              fontFamily: FONTS.sans,
              fontSize: 28,
              fontWeight: 500,
              letterSpacing: "0.1em",
              color: COLORS.inkSecondary,
            }}
          >
            凝视光影，定格直觉
          </div>
        </div>

        {/* Bottom Precision Metadata Pill */}
        <div
          style={{
            opacity: metaOpacity,
            display: "flex",
            alignItems: "center",
            gap: 18,
            padding: "13px 30px",
            borderRadius: 999,
            backgroundColor: COLORS.gallerySurfaceStrong,
            border: `1px solid ${COLORS.galleryBorder}`,
            boxShadow: "0 14px 36px rgba(15,23,42,0.06)",
          }}
        >
          <div
            style={{
              width: 8,
              height: 8,
              borderRadius: "50%",
              backgroundColor: COLORS.iceGlow,
              boxShadow: "0 0 12px rgba(125,211,252,0.95)",
            }}
          />
          <span
            style={{
              fontFamily: FONTS.mono,
              fontSize: 14.5,
              letterSpacing: "0.18em",
              color: COLORS.inkPrimary,
              fontWeight: 600,
            }}
          >
            v8.0 FLAGSHIP · 100% ON-DEVICE · MIT OPEN SOURCE
          </span>
        </div>
      </AbsoluteFill>

      {/* Final Optical Shutter Blink */}
      {shutterBlink > 0.01 && (
        <AbsoluteFill
          style={{
            backgroundColor: "#FFFFFF",
            opacity: shutterBlink,
          }}
        />
      )}
    </AbsoluteFill>
  );
};
