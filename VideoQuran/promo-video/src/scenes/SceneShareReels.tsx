import React from "react";
import {
  AbsoluteFill,
  interpolate,
  spring,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import { SURAH_94_AYAHS } from "../surah94Timings";
import { THEME } from "../theme";

// SceneShareReels starts at global frame 645 (21.50s) and runs 120 frames to 25.50s.
// Synced live word-by-word with Surah Ash-Sharh 94:6 (21,690ms – 25,120ms)!
const SCENE_GLOBAL_START_FRAME = 645;
const AYAH_6 = SURAH_94_AYAHS[6];

const LANGUAGES = [
  "English",
  "اردو",
  "മലയാളം",
  "தமிழ்",
  "हिन्दी",
  "বাংলা",
  "Bahasa",
  "Türkçe",
  "ಕನ್ನಡ",
];

const BACKDROPS = [
  {
    name: "Obsidian Emerald",
    gradient: "linear-gradient(155deg, #0D4B3B 0%, #07221B 60%, #05110E 100%)",
    swatch: "#0E5A47",
  },
  {
    name: "Midnight Sapphire",
    gradient: "linear-gradient(155deg, #162B4D 0%, #0D182C 60%, #070C16 100%)",
    swatch: "#264B82",
  },
  {
    name: "Smoked Espresso",
    gradient: "linear-gradient(155deg, #3D2B1F 0%, #201610 60%, #110C09 100%)",
    swatch: "#6E4D35",
  },
];

export const SceneShareReels: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const audioMs = ((SCENE_GLOBAL_START_FRAME + frame) / fps) * 1000;

  const enter = spring({
    frame,
    fps,
    config: { damping: 16, stiffness: 105 },
  });

  const fadeOut = interpolate(frame, [105, 120], [1, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  // Cycle backdrop theme smoothly during Ayah 6
  const activeBackdropIdx = frame < 36 ? 0 : frame < 72 ? 1 : 2;
  const activeBackdrop = BACKDROPS[activeBackdropIdx];

  // Export pill animates to Saved ✓ right as Ayah 6 finishes
  const exportProgress = interpolate(frame, [20, 72], [0, 100], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });
  const isSaved = frame >= 74;
  const savedSpring = spring({
    frame: frame - 74,
    fps,
    config: { damping: 12, stiffness: 150 },
  });

  return (
    <AbsoluteFill
      style={{
        alignItems: "center",
        justifyContent: "center",
        paddingLeft: 64,
        paddingRight: 64,
        opacity: enter * fadeOut,
      }}
    >
      {/* Eyebrow */}
      <div
        style={{
          padding: "12px 28px",
          borderRadius: 999,
          backgroundColor: "rgba(232, 201, 135, 0.14)",
          border: `1.5px solid rgba(232, 201, 135, 0.35)`,
          color: THEME.goldBright,
          fontFamily: THEME.fontSans,
          fontSize: 26,
          fontWeight: 700,
          letterSpacing: 2.5,
          textTransform: "uppercase",
          marginBottom: 24,
        }}
      >
        Share Studio
      </div>

      {/* Headline */}
      <div
        style={{
          fontFamily: THEME.fontSans,
          fontSize: 66,
          fontWeight: 800,
          color: THEME.cream,
          textAlign: "center",
          lineHeight: 1.12,
          letterSpacing: -1.5,
          marginBottom: 44,
        }}
      >
        Create & share{" "}
        <span style={{ color: THEME.bannerTeal }}>Quran Reels</span>
      </div>

      {/* Preview Reel Card — Word-by-Word Synced to Ayah 94:6 */}
      <div
        style={{
          width: 780,
          borderRadius: 44,
          background: activeBackdrop.gradient,
          border: `1.5px solid rgba(232, 201, 135, 0.35)`,
          boxShadow: "0 36px 90px rgba(0, 0, 0, 0.6)",
          padding: "54px 52px",
          display: "flex",
          flexDirection: "column",
          alignItems: "center",
          gap: 28,
          transform: `scale(${interpolate(enter, [0, 1], [0.9, 1])})`,
        }}
      >
        <div
          style={{
            fontFamily: THEME.fontSans,
            fontSize: 23,
            fontWeight: 700,
            color: THEME.gold,
            letterSpacing: 1.8,
            textTransform: "uppercase",
          }}
        >
          {AYAH_6.ref}
        </div>

        <div
          dir="rtl"
          style={{
            display: "flex",
            flexWrap: "wrap",
            justifyContent: "center",
            alignItems: "center",
            gap: "10px 18px",
            fontFamily: THEME.fontArabic,
            fontSize: 66,
            lineHeight: 1.65,
            textAlign: "center",
          }}
        >
          {AYAH_6.words.map((word, idx) => {
            const isCurrent = audioMs >= word.startMs && audioMs < word.endMs;
            const isSpoken = audioMs >= word.endMs;
            return (
              <span
                key={idx}
                style={{
                  color: isCurrent
                    ? THEME.goldBright
                    : isSpoken
                    ? THEME.cream
                    : "rgba(244, 247, 246, 0.45)",
                  textShadow: isCurrent
                    ? "0 0 26px rgba(246, 217, 107, 0.7)"
                    : "none",
                  transform: isCurrent ? "scale(1.07)" : "scale(1)",
                  display: "inline-block",
                }}
              >
                {word.text}
              </span>
            );
          })}
          <span
            style={{
              color:
                audioMs >= AYAH_6.endMs
                  ? THEME.gold
                  : "rgba(244, 247, 246, 0.48)",
              display: "inline-block",
            }}
          >
            {AYAH_6.rosette}
          </span>
        </div>

        <div
          style={{
            fontFamily: THEME.fontSerif,
            fontSize: 33,
            lineHeight: 1.45,
            color: "rgba(246, 244, 238, 0.9)",
            textAlign: "center",
          }}
        >
          {AYAH_6.translation}
        </div>

        {/* Backdrop Swatch Selector */}
        <div
          style={{
            display: "flex",
            alignItems: "center",
            gap: 18,
            marginTop: 10,
            padding: "12px 24px",
            borderRadius: 999,
            backgroundColor: "rgba(0,0,0,0.32)",
            border: "1px solid rgba(255,255,255,0.1)",
          }}
        >
          {BACKDROPS.map((b, i) => {
            const active = i === activeBackdropIdx;
            return (
              <div
                key={b.name}
                style={{
                  width: active ? 42 : 32,
                  height: active ? 42 : 32,
                  borderRadius: "50%",
                  backgroundColor: b.swatch,
                  border: active
                    ? `3px solid ${THEME.goldBright}`
                    : "2px solid rgba(255,255,255,0.28)",
                  boxShadow: active
                    ? `0 0 18px ${THEME.goldBright}`
                    : "none",
                }}
              />
            );
          })}
          <span
            style={{
              fontFamily: THEME.fontSans,
              fontSize: 22,
              fontWeight: 600,
              color: THEME.cream,
              marginLeft: 8,
            }}
          >
            {activeBackdrop.name}
          </span>
        </div>
      </div>

      {/* Export / Saved Pill */}
      <div
        style={{
          marginTop: 40,
          width: 660,
          height: 82,
          borderRadius: 999,
          backgroundColor: isSaved
            ? "rgba(28, 156, 123, 0.24)"
            : "rgba(18, 36, 30, 0.9)",
          border: `2px solid ${isSaved ? THEME.bannerTeal : THEME.stroke}`,
          position: "relative",
          overflow: "hidden",
          display: "flex",
          alignItems: "center",
          justifyContent: "center",
          transform: isSaved
            ? `scale(${interpolate(savedSpring, [0, 1], [0.95, 1.03])})`
            : "scale(1)",
        }}
      >
        {!isSaved && (
          <div
            style={{
              position: "absolute",
              left: 0,
              top: 0,
              bottom: 0,
              width: `${exportProgress}%`,
              background: `linear-gradient(90deg, rgba(14, 90, 71, 0.7), rgba(28, 156, 123, 0.75))`,
            }}
          />
        )}
        <span
          style={{
            position: "relative",
            zIndex: 2,
            fontFamily: THEME.fontSans,
            fontSize: 30,
            fontWeight: 700,
            color: isSaved ? THEME.bannerTeal : THEME.cream,
            letterSpacing: 0.3,
          }}
        >
          {isSaved
            ? "✓  Exported to My Videos — Ready to Share"
            : `Exporting Video Reel... ${Math.round(exportProgress)}%`}
        </span>
      </div>

      {/* 9+ Translations Pills */}
      <div
        style={{
          marginTop: 48,
          display: "flex",
          flexDirection: "column",
          alignItems: "center",
          gap: 18,
        }}
      >
        <div
          style={{
            fontFamily: THEME.fontSans,
            fontSize: 26,
            fontWeight: 600,
            color: THEME.textSecondary,
          }}
        >
          9+ Built-in Translations & Arabic Scripts
        </div>
        <div
          style={{
            display: "flex",
            flexWrap: "wrap",
            justifyContent: "center",
            gap: 14,
            maxWidth: 860,
          }}
        >
          {LANGUAGES.map((lang, i) => {
            const pillSpring = spring({
              frame: frame - 12 - i * 3,
              fps,
              config: { damping: 14, stiffness: 130 },
            });
            return (
              <div
                key={lang}
                style={{
                  padding: "12px 24px",
                  borderRadius: 999,
                  backgroundColor: "rgba(255, 255, 255, 0.06)",
                  border: `1px solid ${THEME.strokeSubtle}`,
                  color: THEME.cream,
                  fontFamily: THEME.fontSans,
                  fontSize: 25,
                  fontWeight: 600,
                  opacity: pillSpring,
                  transform: `translateY(${interpolate(pillSpring, [0, 1], [18, 0])}px)`,
                }}
              >
                {lang}
              </div>
            );
          })}
        </div>
      </div>
    </AbsoluteFill>
  );
};
