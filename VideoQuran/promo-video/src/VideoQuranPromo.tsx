import React from "react";
import { AbsoluteFill, Audio, interpolate, Sequence, staticFile } from "remotion";
import { AmbientBackground } from "./components/Background";
import { SceneDailyHabit } from "./scenes/SceneDailyHabit";
import { SceneIntro } from "./scenes/SceneIntro";
import { SceneOutro } from "./scenes/SceneOutro";
import { SceneReader } from "./scenes/SceneReader";
import { SceneShareReels } from "./scenes/SceneShareReels";
import { SceneVideoMode } from "./scenes/SceneVideoMode";

const FONT_CSS = `
@font-face {
  font-family: "UthmanicHafs";
  src: url("${staticFile("uthmanic-hafs.ttf")}") format("truetype");
  font-weight: normal;
  font-style: normal;
  font-display: block;
}
`;

export const VideoQuranPromo: React.FC = () => {
  return (
    <AbsoluteFill>
      <style>{FONT_CSS}</style>
      <AmbientBackground />

      {/* Complete Surah Ash-Sharh (094.mp3, 0.00s – 31.87s) by Sheikh Idrees Abkar
          starting from Bismillah through Ayah 8 with smooth fade-in & natural ending */}
      <Audio
        src={staticFile("idrees_abkar_094.mp3")}
        startFrom={0}
        volume={(f) =>
          interpolate(f, [0, 12, 935, 956], [0, 0.94, 0.94, 0], {
            extrapolateLeft: "clamp",
            extrapolateRight: "clamp",
          })
        }
      />

      {/* Scene 1: Brand Hook + Bismillah (0.0s – 3.85s) */}
      <Sequence from={0} durationInFrames={116}>
        <SceneIntro />
      </Sequence>

      {/* Scene 2: Quran Reader — Live Word Sync on 94:1 & 94:2 (3.60s – 10.77s) */}
      <Sequence from={108} durationInFrames={215}>
        <SceneReader />
      </Sequence>

      {/* Scene 3: Video Mode — Live Word Sync on 94:3, 94:4 & 94:5 (10.50s – 21.80s) */}
      <Sequence from={315} durationInFrames={339}>
        <SceneVideoMode />
      </Sequence>

      {/* Scene 4: Share Studio Card — Live Word Sync on 94:6 (21.50s – 25.50s) */}
      <Sequence from={645} durationInFrames={120}>
        <SceneShareReels />
      </Sequence>

      {/* Scene 5: Daily Companion + Live Synced 94:7 Strip (25.20s – 28.80s) */}
      <Sequence from={756} durationInFrames={108}>
        <SceneDailyHabit />
      </Sequence>

      {/* Scene 6: Closing QR Code + Ar-Ra'd 13:28 + Full URL (28.50s – 33.50s) */}
      <Sequence from={855} durationInFrames={150}>
        <SceneOutro />
      </Sequence>
    </AbsoluteFill>
  );
};
