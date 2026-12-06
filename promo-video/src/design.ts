import { Easing, interpolate } from "remotion";

export const FPS = 60;
export const WIDTH = 1920;
export const HEIGHT = 1080;
export const TOTAL_FRAMES = 5400; // 90.0s @ 60fps

export const ACTS = {
  act1: { start: 0, duration: 510 },      // 0.0s  - 8.5s   Silver Gallery: Crystal Prism Awakening
  act2: { start: 510, duration: 600 },    // 8.5s  - 18.5s  Silver Gallery: 120Hz Liquid Glass HUD + DINOv2
  act3: { start: 1110, duration: 570 },   // 18.5s - 28.0s  Silver Gallery: GS Universal Aesthetic Engine
  act4: { start: 1680, duration: 570 },   // 28.0s - 37.5s  Silver Gallery -> Eclipse: Hyperion 12-Model Core
  act5: { start: 2250, duration: 630 },   // 37.5s - 48.0s  Optical Darkroom: 65^3 Hardware Metal P3 LUT Wipe
  act6: { start: 2880, duration: 600 },   // 48.0s - 58.0s  Optical Darkroom: DepthAnythingV2 Bokeh + Copilot
  act7: { start: 3480, duration: 540 },   // 58.0s - 67.0s  Optical Darkroom: Five Flagship Modes + Night Arch
  act8: { start: 4020, duration: 540 },   // 67.0s - 76.0s  Darkroom -> Silver Dawn: Native 90° Landscape XPan
  act9: { start: 4560, duration: 480 },   // 76.0s - 84.0s  Silver Gallery: Ceramic & Glass Bento Grid
  act10: { start: 5040, duration: 360 },  // 84.0s - 90.0s  Silver Gallery: Grand Icon Lockup Finale
} as const;

/**
 * Color Discipline:
 * - Silver Ceramic Gallery + Obsidian Optical Darkroom dual-tone identity
 * - Restrained Glacier Ice Light Blue (~6%–12% area) ONLY as optical refraction,
 *   delicate edge caustics, micro-reticle hairlines, and focal pearls.
 */
export const COLORS = {
  // Silver Ceramic Gallery palette
  galleryBgTop: "#F8FAFC",
  galleryBgMid: "#EEF2F7",
  galleryBgBottom: "#E2E8F0",
  gallerySurface: "rgba(255, 255, 255, 0.76)",
  gallerySurfaceStrong: "rgba(255, 255, 255, 0.90)",
  galleryBorder: "rgba(15, 23, 42, 0.08)",
  galleryHighlight: "rgba(255, 255, 255, 0.96)",
  inkPrimary: "#0F172A",
  inkSecondary: "#475569",
  inkMuted: "#64748B",

  // Optical Darkroom palette
  darkBg: "#05070B",
  darkBgMid: "#0B1018",
  darkSurface: "rgba(15, 21, 32, 0.72)",
  darkBorder: "rgba(255, 255, 255, 0.13)",
  darkHighlight: "rgba(255, 255, 255, 0.28)",
  darkTextPrimary: "#F8FAFC",
  darkTextSecondary: "#94A3B8",
  darkTextMuted: "#64748B",

  // Restrained Glacier Ice Light Blue accents (NEVER large filled surfaces)
  iceLight: "#BAE6FD",
  iceCore: "#93C5FD",
  iceGlow: "#7DD3FC",
  iceInk: "#0284C7", // High-contrast ice-sapphire only for micro text/ticks on bright ceramic
  iceSoftBg: "rgba(147, 197, 253, 0.14)",
  iceBorder: "rgba(125, 211, 252, 0.42)",

  // Silver Titanium metallic stops
  silverLight: "#F8FAFC",
  silverMid: "#CBD5E1",
  silverDark: "#64748B",

  // Utility micro indicators
  emerald: "#10B981",
  amber: "#F59E0B",
};

export const FONTS = {
  sans: `"SF Pro Display", "PingFang SC", "Microsoft YaHei UI", "Segoe UI", -apple-system, BlinkMacSystemFont, sans-serif`,
  mono: `"SF Mono", "JetBrains Mono", "Cascadia Mono", "Consolas", "Microsoft YaHei UI", sans-serif`,
};

export const EASE_APPLE = Easing.bezier(0.16, 1, 0.3, 1);
export const EASE_SMOOTH = Easing.bezier(0.25, 0.1, 0.25, 1);
export const EASE_IN_OUT = Easing.bezier(0.65, 0, 0.35, 1);

export const graphiteMetallicTextStyle = {
  background: "linear-gradient(180deg, #0F172A 0%, #1E293B 62%, #475569 100%)",
  WebkitBackgroundClip: "text" as const,
  WebkitTextFillColor: "transparent",
};

export const silverMetallicTextStyle = {
  background: "linear-gradient(180deg, #FFFFFF 0%, #E2E8F0 60%, #94A3B8 100%)",
  WebkitBackgroundClip: "text" as const,
  WebkitTextFillColor: "transparent",
};

export const iceSubtleTextStyle = {
  background: "linear-gradient(135deg, #0369A1 0%, #0EA5E9 55%, #38BDF8 100%)",
  WebkitBackgroundClip: "text" as const,
  WebkitTextFillColor: "transparent",
};

export const iceDarkroomTextStyle = {
  background: "linear-gradient(135deg, #E0F2FE 0%, #93C5FD 55%, #7DD3FC 100%)",
  WebkitBackgroundClip: "text" as const,
  WebkitTextFillColor: "transparent",
};

export function sceneEnvelope(
  frame: number,
  duration: number,
  fadeIn = 24,
  fadeOut = 26
): number {
  const inOpacity = interpolate(frame, [0, fadeIn], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_APPLE,
  });
  const outOpacity = interpolate(frame, [duration - fadeOut, duration], [1, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_SMOOTH,
  });
  return inOpacity * outOpacity;
}
