import React from "react";
import { AbsoluteFill, Img, interpolate, staticFile, useCurrentFrame } from "remotion";
import { IPhoneFrame } from "../components/IPhoneFrame";
import { StudioBackdrop, transitionDarkness } from "../components/StudioBackdrop";
import {
  ACTS,
  COLORS,
  EASE_APPLE,
  EASE_IN_OUT,
  FONTS,
  sceneEnvelope,
} from "../design";

/**
 * Act 8 (67.0s - 76.0s | 540 frames) — Smooth Dawn from Darkroom back into Silver Ceramic Gallery
 * Zero-flicker 90° counterclockwise rotation into Native Landscape 65:24 XPan + 0.0° gyroscopic level.
 */
export const Act8NativeLandscape: React.FC = () => {
  const frame = useCurrentFrame();
  const dur = ACTS.act8.duration;
  const env = sceneEnvelope(frame, dur, 26, 26);

  // Seamless lighting dawn: Darkroom (1) -> Silver Ceramic Gallery (0) during the 90° rotation
  const darkness = transitionDarkness(frame, 48, 200, 1, 0);
  const light = 1 - darkness;

  // Silky 90° counterclockwise rotation with zero black flash
  const rotDeg = interpolate(frame, [45, 185], [0, -90], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_IN_OUT,
  });
  const phoneScale = interpolate(frame, [45, 185], [0.84, 1.15], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_IN_OUT,
  });
  const phoneShiftY = interpolate(frame, [45, 185], [0, 38], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_IN_OUT,
  });

  // Live gyroscopic horizon bar settles smoothly from 3.4° -> 0.0° level lock
  const rollDeg = interpolate(frame, [160, 290], [3.4, 0.0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });
  const isLevel = Math.abs(rollDeg) < 0.15;

  // XPan 65:24 cinema letterbox mask gently engages once landscape stabilizes
  const xpanBar = interpolate(frame, [215, 290], [0, 44], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });

  // Adaptive header ink transitions smoothly with the Silver Dawn
  const titleColor = light > 0.5 ? COLORS.inkPrimary : COLORS.darkTextPrimary;
  const subColor = light > 0.5 ? COLORS.inkSecondary : COLORS.darkTextSecondary;
  const eyebrowColor = light > 0.5 ? COLORS.iceInk : COLORS.iceLight;

  const headerOpacity = interpolate(frame, [15, 68], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });

  return (
    <AbsoluteFill style={{ opacity: env }}>
      <StudioBackdrop
        darkness={darkness}
        causticX={50}
        causticY={56}
        causticIntensity={0.13}
        gridOpacity={0.026}
      />

      {/* Top Centered Apple Industrial Header */}
      <div
        style={{
          position: "absolute",
          top: 58,
          left: 0,
          right: 0,
          textAlign: "center",
          opacity: headerOpacity,
          zIndex: 20,
        }}
      >
        <div
          style={{
            display: "inline-flex",
            alignItems: "center",
            gap: 10,
            marginBottom: 12,
          }}
        >
          <div style={{ width: 24, height: 2, backgroundColor: eyebrowColor }} />
          <span
            style={{
              fontFamily: FONTS.mono,
              fontSize: 13.5,
              letterSpacing: "0.24em",
              color: eyebrowColor,
              fontWeight: 600,
            }}
          >
            07 · ZERO-FLICKER NATIVE LANDSCAPE · 65:24 XPAN
          </span>
          <div style={{ width: 24, height: 2, backgroundColor: eyebrowColor }} />
        </div>

        <div
          style={{
            fontFamily: FONTS.sans,
            fontSize: 58,
            fontWeight: 700,
            color: titleColor,
            letterSpacing: "-0.01em",
            lineHeight: 1.12,
          }}
        >
          原生横屏旋转 · 零黑屏无损切换
        </div>
        <div
          style={{
            marginTop: 10,
            fontFamily: FONTS.sans,
            fontSize: 22,
            color: subColor,
          }}
        >
          CoreMotion 0.1° 级三轴陀螺仪水平仪 × 哈苏宽幅 65:24 电影画幅
        </div>
      </div>

      {/* Center: Brushed Silver Titanium iPhone Rotating 90° Counterclockwise */}
      <AbsoluteFill
        style={{
          justifyContent: "center",
          alignItems: "center",
          paddingTop: 145,
        }}
      >
        <div style={{ transform: `translateY(${phoneShiftY}px)` }}>
          <IPhoneFrame
            width={384}
            height={804}
            rotationDeg={rotDeg}
            scale={phoneScale}
            onLightGallery={light > 0.45}
          >
            {/* Counter-rotated internal viewfinder canvas so Nordic coastline remains horizon-locked */}
            <div
              style={{
                position: "absolute",
                top: "50%",
                left: "50%",
                width: 804,
                height: 804,
                transform: `translate(-50%, -50%) rotate(${-rotDeg}deg)`,
                display: "flex",
                justifyContent: "center",
                alignItems: "center",
              }}
            >
              <Img
                src={staticFile("assets/scene-landscape.jpg")}
                style={{
                  width: 804,
                  height: 460,
                  objectFit: "cover",
                  transform: `scale(${interpolate(frame, [0, dur], [1.1, 1.02])})`,
                }}
              />

              {/* Smooth XPan 65:24 Top/Bottom Cinema Matte Bars inside 360px visible landscape screen */}
              <div
                style={{
                  position: "absolute",
                  top: 210,
                  left: 0,
                  right: 0,
                  height: xpanBar,
                  backgroundColor: "rgba(3, 5, 8, 0.94)",
                }}
              />
              <div
                style={{
                  position: "absolute",
                  bottom: 210,
                  left: 0,
                  right: 0,
                  height: xpanBar,
                  backgroundColor: "rgba(3, 5, 8, 0.94)",
                }}
              />

              {/* Live Gyroscopic Horizon Level Line */}
              <div
                style={{
                  position: "absolute",
                  width: 240,
                  height: 2,
                  transform: `rotate(${rollDeg}deg)`,
                  backgroundColor: isLevel ? COLORS.iceLight : "rgba(255,255,255,0.72)",
                  boxShadow: isLevel ? "0 0 16px rgba(186,230,253,0.95)" : "none",
                }}
              />

              {/* Center Level Readout Pill */}
              <div
                style={{
                  position: "absolute",
                  top: "50%",
                  left: "50%",
                  transform: "translate(-50%, -44px)",
                  padding: "4px 12px",
                  borderRadius: 999,
                  backgroundColor: "rgba(10,15,24,0.72)",
                  border: `1px solid ${isLevel ? COLORS.iceLight : "rgba(255,255,255,0.22)"}`,
                  fontFamily: FONTS.mono,
                  fontSize: 11.5,
                  fontWeight: 700,
                  color: isLevel ? COLORS.iceLight : "#FFFFFF",
                  letterSpacing: "0.1em",
                }}
              >
                {rollDeg.toFixed(1)}° {isLevel ? "LEVEL LOCK" : "ROLL"}
              </div>

              {/* Landscape Right-Edge Telemetry Bar (appears once rotated) */}
              <div
                style={{
                  position: "absolute",
                  right: 54,
                  top: "50%",
                  transform: "translateY(-50%)",
                  opacity: interpolate(frame, [150, 220], [0, 1], {
                    extrapolateLeft: "clamp",
                    extrapolateRight: "clamp",
                  }),
                  display: "flex",
                  flexDirection: "column",
                  alignItems: "center",
                  gap: 14,
                }}
              >
                <span
                  style={{
                    fontFamily: FONTS.mono,
                    fontSize: 10.5,
                    color: COLORS.iceLight,
                    letterSpacing: "0.1em",
                  }}
                >
                  65:24
                </span>
                <div
                  style={{
                    width: 52,
                    height: 52,
                    borderRadius: "50%",
                    border: "2.5px solid rgba(255,255,255,0.92)",
                    padding: 4,
                    boxSizing: "border-box",
                  }}
                >
                  <div
                    style={{
                      width: "100%",
                      height: "100%",
                      borderRadius: "50%",
                      backgroundColor: "#FFFFFF",
                    }}
                  />
                </div>
                <span
                  style={{
                    fontFamily: FONTS.mono,
                    fontSize: 10,
                    color: "rgba(255,255,255,0.75)",
                  }}
                >
                  24mm
                </span>
              </div>
            </div>
          </IPhoneFrame>
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};
