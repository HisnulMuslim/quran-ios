import React from "react";
import { AbsoluteFill, Audio, interpolate, Sequence, staticFile } from "remotion";
import { AmbientBackground } from "./components/Background";
import { SceneOutro } from "./scenes/SceneOutro";

const FONT_CSS = `
@font-face {
  font-family: "UthmanicHafs";
  src: url("${staticFile("uthmanic-hafs.ttf")}") format("truetype");
  font-weight: normal;
  font-style: normal;
  font-display: block;
}
`;

export const OutroPreview: React.FC<{ soundFile: string }> = ({ soundFile }) => {
  return (
    <AbsoluteFill>
      <style>{FONT_CSS}</style>
      <AmbientBackground />

      {/* Last 2.0s of Sheikh Idrees Abkar finishing Surah Al-Asr (17.5s -> 19.49s) */}
      <Sequence from={0} durationInFrames={62}>
        <Audio
          src={staticFile("idrees_abkar_103.mp3")}
          startFrom={525}
          volume={(f) =>
            interpolate(f, [0, 8, 52, 62], [0, 0.94, 0.94, 0], {
              extrapolateLeft: "clamp",
              extrapolateRight: "clamp",
            })
          }
        />
      </Sequence>

      {/* 0.3s breath of silence, then Closing QR Screen + Closing Sound */}
      <Sequence from={54} durationInFrames={96}>
        <SceneOutro />
      </Sequence>
      <Sequence from={68} durationInFrames={60}>
        <Audio src={staticFile(soundFile)} volume={0.85} />
      </Sequence>
    </AbsoluteFill>
  );
};
