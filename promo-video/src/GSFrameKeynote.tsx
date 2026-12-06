import React from "react";
import { AbsoluteFill, Audio, Sequence, staticFile } from "remotion";
import { ACTS, COLORS } from "./design";
import { Act1Awakening } from "./scenes/Act1Awakening";
import { Act2LiquidGlassHUD } from "./scenes/Act2LiquidGlassHUD";
import { Act3AestheticEngine } from "./scenes/Act3AestheticEngine";
import { Act4HyperionEngine } from "./scenes/Act4HyperionEngine";
import { Act5MetalLUT65 } from "./scenes/Act5MetalLUT65";
import { Act6BokehCopilot } from "./scenes/Act6BokehCopilot";
import { Act7FiveModes } from "./scenes/Act7FiveModes";
import { Act8NativeLandscape } from "./scenes/Act8NativeLandscape";
import { Act9BentoGrid } from "./scenes/Act9BentoGrid";
import { Act10Finale } from "./scenes/Act10Finale";

export const GSFrameKeynote: React.FC = () => {
  return (
    <AbsoluteFill style={{ backgroundColor: COLORS.galleryBgMid }}>
      {/* Bespoke 90.0s 48kHz Stereo Apple Gallery x Optical Darkroom Score + Mechanical Foley */}
      <Audio src={staticFile("assets/keynote-score.wav")} volume={1} />

      <Sequence from={ACTS.act1.start} durationInFrames={ACTS.act1.duration} name="Act 1: Crystal Prism Awakening">
        <Act1Awakening />
      </Sequence>

      <Sequence from={ACTS.act2.start} durationInFrames={ACTS.act2.duration} name="Act 2: 120Hz Liquid Glass HUD">
        <Act2LiquidGlassHUD />
      </Sequence>

      <Sequence from={ACTS.act3.start} durationInFrames={ACTS.act3.duration} name="Act 3: Universal Aesthetic Engine">
        <Act3AestheticEngine />
      </Sequence>

      <Sequence from={ACTS.act4.start} durationInFrames={ACTS.act4.duration} name="Act 4: Hyperion 12-Model Core">
        <Act4HyperionEngine />
      </Sequence>

      <Sequence from={ACTS.act5.start} durationInFrames={ACTS.act5.duration} name="Act 5: 65^3 Metal LUT Darkroom">
        <Act5MetalLUT65 />
      </Sequence>

      <Sequence from={ACTS.act6.start} durationInFrames={ACTS.act6.duration} name="Act 6: DepthAnythingV2 Bokeh & Copilot">
        <Act6BokehCopilot />
      </Sequence>

      <Sequence from={ACTS.act7.start} durationInFrames={ACTS.act7.duration} name="Act 7: Five Flagship Modes & Night Arch">
        <Act7FiveModes />
      </Sequence>

      <Sequence from={ACTS.act8.start} durationInFrames={ACTS.act8.duration} name="Act 8: Native 90° Landscape XPan">
        <Act8NativeLandscape />
      </Sequence>

      <Sequence from={ACTS.act9.start} durationInFrames={ACTS.act9.duration} name="Act 9: Ceramic & Glass Bento Grid">
        <Act9BentoGrid />
      </Sequence>

      <Sequence from={ACTS.act10.start} durationInFrames={ACTS.act10.duration} name="Act 10: Variant C Flagship Icon Finale">
        <Act10Finale />
      </Sequence>
    </AbsoluteFill>
  );
};
