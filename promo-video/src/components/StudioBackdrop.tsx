import React from "react";
import { AbsoluteFill } from "remotion";
import { COLORS } from "../design";

interface StudioBackdropProps {
  accentX?: string;
  accentY?: string;
  accentColor?: string;
  accentOpacity?: number;
  secondaryColor?: string;
  showGrid?: boolean;
}

export const StudioBackdrop: React.FC<StudioBackdropProps> = ({
  accentX = "50%",
  accentY = "45%",
  accentColor = "rgba(56, 189, 248, 0.16)",
  accentOpacity = 1,
  secondaryColor = "rgba(15, 23, 42, 0.45)",
  showGrid = false,
}) => {
  return (
    <AbsoluteFill style={{ backgroundColor: COLORS.bg, overflow: "hidden" }}>
      {/* Volumetric studio glow */}
      <div
        style={{
          position: "absolute",
          inset: 0,
          opacity: accentOpacity,
          background: `radial-gradient(ellipse 68% 58% at ${accentX} ${accentY}, ${accentColor} 0%, ${secondaryColor} 45%, rgba(0,0,0,0) 78%)`,
        }}
      />
      {/* Subtle architectural optical grid (optional) */}
      {showGrid && (
        <div
          style={{
            position: "absolute",
            inset: 0,
            backgroundImage:
              "linear-gradient(rgba(255,255,255,0.03) 1px, transparent 1px), linear-gradient(90deg, rgba(255,255,255,0.03) 1px, transparent 1px)",
            backgroundSize: "96px 96px",
            maskImage: "radial-gradient(ellipse 70% 65% at 50% 50%, black 20%, transparent 80%)",
            WebkitMaskImage: "radial-gradient(ellipse 70% 65% at 50% 50%, black 20%, transparent 80%)",
          }}
        />
      )}
      {/* Studio vignette */}
      <div
        style={{
          position: "absolute",
          inset: 0,
          background:
            "radial-gradient(ellipse 92% 92% at 50% 50%, transparent 55%, rgba(0, 0, 0, 0.72) 100%)",
          pointerEvents: "none",
        }}
      />
    </AbsoluteFill>
  );
};
