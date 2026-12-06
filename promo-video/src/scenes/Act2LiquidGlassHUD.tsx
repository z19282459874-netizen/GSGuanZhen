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
import { IPhoneFrame } from "../components/IPhoneFrame";
import { StudioBackdrop } from "../components/StudioBackdrop";
import {
  ACTS,
  COLORS,
  EASE_APPLE,
  FONTS,
  graphiteMetallicTextStyle,
  iceSubtleTextStyle,
  sceneEnvelope,
} from "../design";

/**
 * Act 2 (8.5s - 18.5s | 600 frames) — Silver Ceramic Gallery
 * Brushed Silver Titanium iPhone floating in daylight gallery with live 120Hz HUD & DINOv2 subject lock.
 */
export const Act2LiquidGlassHUD: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const dur = ACTS.act2.duration;
  const env = sceneEnvelope(frame, dur, 26, 26);

  // Smooth gallery entrance for Silver Titanium iPhone
  const phoneEnter = spring({
    frame,
    fps,
    config: { damping: 20, stiffness: 68, mass: 1.05 },
  });
  const phoneX = interpolate(phoneEnter, [0, 1], [-120, 0]);
  const phoneTiltY = interpolate(frame, [0, dur], [11, 4], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });
  const phoneFloatY = Math.sin(frame / 44) * 6;

  // Live viewfinder parallax drift as user composes the shot
  const imgPanX = interpolate(frame, [0, 320], [18, -4], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });
  const imgScale = interpolate(frame, [0, dur], [1.14, 1.06]);

  // DINOv2 tracking reticle glides smoothly onto subject & locks at frame 230 (12.33s)
  const lockProgress = interpolate(frame, [65, 225], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });
  const boxLeft = interpolate(lockProgress, [0, 1], [112, 84]);
  const boxTop = interpolate(lockProgress, [0, 1], [238, 250]);
  const boxWidth = interpolate(lockProgress, [0, 1], [150, 198]);
  const boxHeight = interpolate(lockProgress, [0, 1], [210, 294]);
  const isLocked = frame >= 225;

  // Alignment score ticks smoothly from 74.2 -> 99.4%
  const lockScore = interpolate(frame, [40, 230], [74.2, 99.4], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });

  // Optimal alignment capsule pops at frame 245
  const optimalSpring = spring({
    frame: Math.max(0, frame - 245),
    fps,
    config: { damping: 16, stiffness: 150 },
  });

  // Crisp optical shutter capture flash at frame 438 (15.8s global)
  const shutterFlash = interpolate(frame, [436, 441, 464], [0, 0.92, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });
  const captureToast = interpolate(frame, [450, 472, 560, 588], [0, 1, 1, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  // Right editorial panel staggered entrance
  const copyOpacity = interpolate(frame, [30, 88], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });
  const copyY = interpolate(frame, [30, 88], [26, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });

  const stats = [
    { label: "取景帧率", value: "120 Hz", sub: "ProMotion 零拖影" },
    { label: "主体追踪", value: "DINOv2", sub: "99.4% 语义锁定" },
    { label: "触觉反馈", value: "0.8 ms", sub: "CoreHaptics 精准对齐" },
  ];

  return (
    <AbsoluteFill style={{ opacity: env }}>
      <StudioBackdrop
        darkness={0}
        causticX={34}
        causticY={50}
        causticIntensity={0.13}
        gridOpacity={0.028}
      />

      <AbsoluteFill
        style={{
          flexDirection: "row",
          alignItems: "center",
          justifyContent: "space-between",
          padding: "0 130px",
        }}
      >
        {/* Left: Floating Brushed Silver Titanium iPhone */}
        <div
          style={{
            transform: `translateX(${phoneX}px) translateY(${phoneFloatY}px)`,
            display: "flex",
            justifyContent: "center",
            alignItems: "center",
          }}
        >
          <IPhoneFrame
            width={396}
            height={832}
            tiltY={phoneTiltY}
            tiltX={1.8}
            onLightGallery={true}
          >
            {/* Live Street Viewfinder Photo */}
            <Img
              src={staticFile("assets/scene-street.jpg")}
              style={{
                width: "100%",
                height: "100%",
                objectFit: "cover",
                transform: `scale(${imgScale}) translateX(${imgPanX}px)`,
              }}
            />

            {/* Subtle dark scrim at top/bottom for crystal HUD legibility */}
            <div
              style={{
                position: "absolute",
                inset: 0,
                background:
                  "linear-gradient(180deg, rgba(0,0,0,0.48) 0%, transparent 20%, transparent 74%, rgba(0,0,0,0.68) 100%)",
              }}
            />

            {/* Hairline Rule-of-Thirds Optical Grid */}
            {[33.33, 66.66].map((p) => (
              <React.Fragment key={p}>
                <div
                  style={{
                    position: "absolute",
                    left: `${p}%`,
                    top: 64,
                    bottom: 146,
                    width: 1,
                    backgroundColor: "rgba(255,255,255,0.16)",
                  }}
                />
                <div
                  style={{
                    position: "absolute",
                    top: `${p}%`,
                    left: 0,
                    right: 0,
                    height: 1,
                    backgroundColor: "rgba(255,255,255,0.16)",
                  }}
                />
              </React.Fragment>
            ))}

            {/* Top Liquid-Glass Telemetry Pill */}
            <div
              style={{
                position: "absolute",
                top: 56,
                left: 16,
                right: 16,
                display: "flex",
                justifyContent: "space-between",
                alignItems: "center",
              }}
            >
              <div
                style={{
                  display: "flex",
                  alignItems: "center",
                  gap: 6,
                  padding: "6px 11px",
                  borderRadius: 999,
                  backgroundColor: "rgba(15,23,42,0.52)",
                  backdropFilter: "blur(14px)",
                  border: "1px solid rgba(255,255,255,0.18)",
                }}
              >
                <div
                  style={{
                    width: 6,
                    height: 6,
                    borderRadius: "50%",
                    backgroundColor: COLORS.iceLight,
                    boxShadow: "0 0 8px rgba(186,230,253,0.95)",
                  }}
                />
                <span
                  style={{
                    fontFamily: FONTS.mono,
                    fontSize: 11,
                    color: "#F8FAFC",
                    letterSpacing: "0.08em",
                  }}
                >
                  RAW · 28mm · 120Hz
                </span>
              </div>

              <div
                style={{
                  padding: "6px 10px",
                  borderRadius: 999,
                  backgroundColor: "rgba(15,23,42,0.52)",
                  border: "1px solid rgba(255,255,255,0.16)",
                  fontFamily: FONTS.mono,
                  fontSize: 11,
                  color: COLORS.iceLight,
                }}
              >
                DINOv2 {lockScore.toFixed(1)}%
              </div>
            </div>

            {/* Restrained Ice-Blue Precision Subject Tracking Frame */}
            <div
              style={{
                position: "absolute",
                left: boxLeft,
                top: boxTop,
                width: boxWidth,
                height: boxHeight,
                borderRadius: 12,
                border: `1.5px solid ${isLocked ? COLORS.iceLight : "rgba(255,255,255,0.55)"}`,
                boxShadow: isLocked
                  ? "0 0 24px rgba(147,197,253,0.35), inset 0 0 18px rgba(186,230,253,0.12)"
                  : "none",
              }}
            >
              {/* Corner ticks */}
              {[
                { top: -2, left: -2, bt: 2.5, bl: 2.5 },
                { top: -2, right: -2, bt: 2.5, br: 2.5 },
                { bottom: -2, left: -2, bb: 2.5, bl: 2.5 },
                { bottom: -2, right: -2, bb: 2.5, br: 2.5 },
              ].map((t, i) => (
                <div
                  key={i}
                  style={{
                    position: "absolute",
                    width: 14,
                    height: 14,
                    top: t.top,
                    bottom: t.bottom,
                    left: t.left,
                    right: t.right,
                    borderTop: t.bt ? `${t.bt}px solid ${COLORS.iceLight}` : undefined,
                    borderBottom: t.bb ? `${t.bb}px solid ${COLORS.iceLight}` : undefined,
                    borderLeft: t.bl ? `${t.bl}px solid ${COLORS.iceLight}` : undefined,
                    borderRight: t.br ? `${t.br}px solid ${COLORS.iceLight}` : undefined,
                  }}
                />
              ))}

              {/* Subtle Golden-Ratio Focal Reticle */}
              <div
                style={{
                  position: "absolute",
                  top: "30%",
                  left: "52%",
                  width: 12,
                  height: 12,
                  marginLeft: -6,
                  marginTop: -6,
                  borderRadius: "50%",
                  border: `1.5px solid ${COLORS.iceLight}`,
                  display: "flex",
                  alignItems: "center",
                  justifyContent: "center",
                }}
              >
                <div
                  style={{
                    width: 4,
                    height: 4,
                    borderRadius: "50%",
                    backgroundColor: "#FFFFFF",
                  }}
                />
              </div>
            </div>

            {/* Optimal Composition Floating Pill */}
            <div
              style={{
                position: "absolute",
                bottom: 148,
                left: "50%",
                transform: `translateX(-50%) scale(${optimalSpring})`,
                opacity: optimalSpring,
                padding: "7px 16px",
                borderRadius: 999,
                backgroundColor: "rgba(15,23,42,0.72)",
                border: `1px solid ${COLORS.iceBorder}`,
                boxShadow: "0 10px 28px rgba(0,0,0,0.4)",
                display: "flex",
                alignItems: "center",
                gap: 8,
                whiteSpace: "nowrap",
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
                  fontSize: 13,
                  fontWeight: 600,
                  color: "#F8FAFC",
                  letterSpacing: "0.06em",
                }}
              >
                构图完美 · OPTIMAL
              </span>
            </div>

            {/* Bottom Shutter Deck */}
            <div
              style={{
                position: "absolute",
                bottom: 24,
                left: 0,
                right: 0,
                display: "flex",
                flexDirection: "column",
                alignItems: "center",
                gap: 14,
              }}
            >
              <div
                style={{
                  display: "flex",
                  gap: 18,
                  fontFamily: FONTS.mono,
                  fontSize: 11.5,
                  color: "rgba(255,255,255,0.68)",
                }}
              >
                <span>13</span>
                <span style={{ color: COLORS.iceLight, fontWeight: 700 }}>28mm</span>
                <span>50</span>
                <span>85</span>
              </div>
              <div
                style={{
                  width: 68,
                  height: 68,
                  borderRadius: "50%",
                  border: "3px solid rgba(255,255,255,0.92)",
                  padding: 4,
                  boxSizing: "border-box",
                  display: "flex",
                  alignItems: "center",
                  justifyContent: "center",
                }}
              >
                <div
                  style={{
                    width: "100%",
                    height: "100%",
                    borderRadius: "50%",
                    backgroundColor: shutterFlash > 0.2 ? COLORS.iceLight : "#FFFFFF",
                    transform: `scale(${shutterFlash > 0.2 ? 0.88 : 1})`,
                  }}
                />
              </div>
            </div>

            {/* Capture confirmation pill */}
            {captureToast > 0.01 && (
              <div
                style={{
                  position: "absolute",
                  top: 108,
                  left: "50%",
                  transform: "translateX(-50%)",
                  opacity: captureToast,
                  padding: "6px 14px",
                  borderRadius: 999,
                  backgroundColor: "rgba(255,255,255,0.92)",
                  color: COLORS.inkPrimary,
                  fontFamily: FONTS.mono,
                  fontSize: 11.5,
                  fontWeight: 600,
                  letterSpacing: "0.08em",
                  boxShadow: "0 10px 24px rgba(0,0,0,0.35)",
                  whiteSpace: "nowrap",
                }}
              >
                CAPTURED · 48MP DNG + P3
              </div>
            )}

            {/* Optical Shutter Flash */}
            {shutterFlash > 0.01 && (
              <AbsoluteFill
                style={{
                  backgroundColor: "#FFFFFF",
                  opacity: shutterFlash,
                }}
              />
            )}
          </IPhoneFrame>
        </div>

        {/* Right: Clean Apple Industrial Editorial Copy & Ceramic Telemetry Cards */}
        <div
          style={{
            width: 820,
            opacity: copyOpacity,
            transform: `translateY(${copyY}px)`,
            display: "flex",
            flexDirection: "column",
            gap: 28,
          }}
        >
          <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
            <div
              style={{
                width: 28,
                height: 2,
                backgroundColor: COLORS.iceCore,
              }}
            />
            <span
              style={{
                fontFamily: FONTS.mono,
                fontSize: 14,
                letterSpacing: "0.24em",
                color: COLORS.iceInk,
                fontWeight: 600,
              }}
            >
              01 · LIQUID GLASS VIEWFINDER
            </span>
          </div>

          <div
            style={{
              fontFamily: FONTS.sans,
              fontSize: 72,
              fontWeight: 700,
              lineHeight: 1.12,
              letterSpacing: "-0.01em",
              ...graphiteMetallicTextStyle,
            }}
          >
            120Hz 液态玻璃取景器
            <br />
            <span style={{ ...iceSubtleTextStyle }}>毫秒级</span> 语义构图锁定
          </div>

          <div
            style={{
              fontFamily: FONTS.sans,
              fontSize: 24,
              lineHeight: 1.65,
              color: COLORS.inkSecondary,
              maxWidth: 740,
            }}
          >
            由本地 DINOv2 视觉模型实时驱动，以近乎零延迟的冰蓝精密准星追踪主体姿态与黄金分割重心；当构图落入最佳瞬间，细腻触觉反馈轻触指尖。
          </div>

          {/* Three Pearl-Ceramic Architectural Metric Cards */}
          <div
            style={{
              display: "grid",
              gridTemplateColumns: "repeat(3, 1fr)",
              gap: 20,
              marginTop: 12,
            }}
          >
            {stats.map((s, idx) => {
              const cardAppear = spring({
                frame: Math.max(0, frame - 95 - idx * 24),
                fps,
                config: { damping: 18, stiffness: 110 },
              });
              return (
                <div
                  key={s.label}
                  style={{
                    opacity: cardAppear,
                    transform: `translateY(${(1 - cardAppear) * 20}px)`,
                    padding: "24px 24px",
                    borderRadius: 24,
                    backgroundColor: COLORS.gallerySurfaceStrong,
                    border: `1px solid ${COLORS.galleryBorder}`,
                    boxShadow:
                      "0 18px 42px rgba(15,23,42,0.06), inset 0 1px 0 rgba(255,255,255,0.95)",
                    display: "flex",
                    flexDirection: "column",
                    gap: 8,
                  }}
                >
                  <div
                    style={{
                      display: "flex",
                      alignItems: "center",
                      justifyContent: "space-between",
                    }}
                  >
                    <span
                      style={{
                        fontFamily: FONTS.sans,
                        fontSize: 14,
                        color: COLORS.inkMuted,
                        fontWeight: 500,
                      }}
                    >
                      {s.label}
                    </span>
                    <div
                      style={{
                        width: 6,
                        height: 6,
                        borderRadius: "50%",
                        backgroundColor: COLORS.iceCore,
                      }}
                    />
                  </div>
                  <div
                    style={{
                      fontFamily: FONTS.mono,
                      fontSize: 34,
                      fontWeight: 700,
                      color: COLORS.inkPrimary,
                      letterSpacing: "-0.02em",
                    }}
                  >
                    {s.value}
                  </div>
                  <div
                    style={{
                      fontFamily: FONTS.sans,
                      fontSize: 13.5,
                      color: COLORS.inkSecondary,
                    }}
                  >
                    {s.sub}
                  </div>
                </div>
              );
            })}
          </div>
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};
