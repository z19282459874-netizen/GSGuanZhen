import React from "react";
import { AbsoluteFill, interpolate, useCurrentFrame } from "remotion";
import { COLORS, EASE_IN_OUT } from "../design";

interface StudioBackdropProps {
  /** 0 = Pure Silver Ceramic Gallery, 1 = Obsidian Optical Darkroom */
  darkness?: number;
  /** Subtle focal position for the whisper-quiet ice-blue optical caustic */
  causticX?: number;
  causticY?: number;
  /** Keep ice-blue caustic intensity restrained (0.04 to 0.22) */
  causticIntensity?: number;
  gridOpacity?: number;
}

export const StudioBackdrop: React.FC<StudioBackdropProps> = ({
  darkness = 0,
  causticX = 50,
  causticY = 46,
  causticIntensity = 0.12,
  gridOpacity = 0.032,
}) => {
  const frame = useCurrentFrame();
  const driftX = Math.sin(frame / 140) * 2.2;
  const driftY = Math.cos(frame / 170) * 1.6;
  const dark = Math.max(0, Math.min(1, darkness));
  const light = 1 - dark;

  const gridStroke = dark > 0.5
    ? `rgba(226, 232, 240, ${gridOpacity})`
    : `rgba(15, 23, 42, ${gridOpacity})`;

  return (
    <AbsoluteFill style={{ overflow: "hidden", backgroundColor: COLORS.galleryBgMid }}>
      {/* Silver Ceramic Gallery daylight layer */}
      <AbsoluteFill
        style={{
          opacity: light,
          background: `radial-gradient(120% 95% at ${36 + driftX}% ${18 + driftY}%, #FFFFFF 0%, #F4F7FA 38%, #E6ECF4 78%, #DCE3EE 100%)`,
        }}
      />

      {/* Obsidian Optical Darkroom layer */}
      <AbsoluteFill
        style={{
          opacity: dark,
          background: `radial-gradient(95% 85% at ${causticX + driftX}% ${causticY + driftY}%, #111927 0%, #070A10 58%, #030508 100%)`,
        }}
      />

      {/* Whisper-quiet Glacier Ice-Blue optical caustic (strictly restrained) */}
      <AbsoluteFill
        style={{
          background: `radial-gradient(42% 38% at ${causticX + driftX}% ${causticY + driftY}%, rgba(147, 197, 253, ${causticIntensity * (0.75 + dark * 0.45)}) 0%, rgba(186, 230, 253, ${causticIntensity * 0.25}) 42%, transparent 74%)`,
        }}
      />

      {/* Subtle architectural brushed-ceramic diagonal sheen (Gallery only) */}
      {light > 0.02 && (
        <AbsoluteFill
          style={{
            opacity: light * 0.55,
            background:
              "linear-gradient(128deg, rgba(255,255,255,0.65) 0%, rgba(255,255,255,0) 36%, rgba(15,23,42,0.03) 72%, rgba(255,255,255,0.35) 100%)",
          }}
        />
      )}

      {/* Ultra-fine optical calibration micro-grid */}
      {gridOpacity > 0 && (
        <AbsoluteFill
          style={{
            backgroundImage: `linear-gradient(${gridStroke} 1px, transparent 1px), linear-gradient(90deg, ${gridStroke} 1px, transparent 1px)`,
            backgroundSize: "96px 96px",
            maskImage:
              "radial-gradient(ellipse 78% 72% at 50% 50%, black 22%, transparent 94%)",
            WebkitMaskImage:
              "radial-gradient(ellipse 78% 72% at 50% 50%, black 22%, transparent 94%)",
          }}
        />
      )}

      {/* Soft optical vignette */}
      <AbsoluteFill
        style={{
          background:
            dark > 0.5
              ? "radial-gradient(ellipse 88% 84% at 50% 50%, transparent 56%, rgba(0,0,0,0.68) 100%)"
              : "radial-gradient(ellipse 92% 88% at 50% 50%, transparent 64%, rgba(15,23,42,0.07) 100%)",
        }}
      />
    </AbsoluteFill>
  );
};

/** Helper to compute smooth darkness curve inside transition scenes */
export function transitionDarkness(
  frame: number,
  startFrame: number,
  endFrame: number,
  fromDark: number,
  toDark: number
): number {
  return interpolate(frame, [startFrame, endFrame], [fromDark, toDark], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_IN_OUT,
  });
}
