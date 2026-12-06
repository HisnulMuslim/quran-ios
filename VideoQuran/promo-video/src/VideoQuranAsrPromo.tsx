import React from "react";
import {
  AbsoluteFill,
  Audio,
  interpolate,
  Sequence,
  spring,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import { AmbientBackground } from "./components/Background";
import { PhoneFrame } from "./components/PhoneFrame";
import { Waveform } from "./components/Waveform";
import { SceneIntro } from "./scenes/SceneIntro";
import { SceneOutro } from "./scenes/SceneOutro";
import { SURAH_103_AYAHS } from "./surah103Timings";
import { THEME } from "./theme";

const FONT_CSS = `
@font-face {
  font-family: "UthmanicHafs";
  src: url("${staticFile("uthmanic-hafs.ttf")}") format("truetype");
  font-weight: normal;
  font-style: normal;
  font-display: block;
}
`;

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

// Scene 2: Video Mode synced to Surah Al-Asr 103:1 & 103:2 (frames 102–266)
const SceneAsrVideoMode: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const audioMs = ((102 + frame) / fps) * 1000;

  const enter = spring({ frame, fps, config: { damping: 16, stiffness: 105 } });
  const phoneSpring = spring({
    frame: frame - 5,
    fps,
    config: { damping: 15, stiffness: 95 },
  });
  const fadeOut = interpolate(frame, [148, 164], [1, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  const isAyah2 = audioMs >= SURAH_103_AYAHS[2].startMs;
  const currentAyah = isAyah2 ? SURAH_103_AYAHS[2] : SURAH_103_AYAHS[1];
  const ayah2LocalStart = (SURAH_103_AYAHS[2].startMs / 1000) * fps - 102;
  const switchSpring = isAyah2
    ? spring({ frame: frame - ayah2LocalStart, fps, config: { damping: 16, stiffness: 145 } })
    : 1;

  const floatY = Math.sin(frame / 22) * 8;
  const tilt = interpolate(phoneSpring, [0, 1], [5, -1.5]);
  const progressPct = interpolate(audioMs, [0, 19490], [0, 100], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  return (
    <AbsoluteFill
      style={{
        alignItems: "center",
        justifyContent: "flex-start",
        paddingTop: 145,
        opacity: enter * fadeOut,
      }}
    >
      <div
        style={{
          padding: "12px 28px",
          borderRadius: 999,
          backgroundColor: "rgba(28, 156, 123, 0.16)",
          border: `1.5px solid rgba(111, 211, 193, 0.35)`,
          color: THEME.bannerTeal,
          fontFamily: THEME.fontSans,
          fontSize: 26,
          fontWeight: 700,
          letterSpacing: 2.5,
          textTransform: "uppercase",
          marginBottom: 24,
        }}
      >
        Immersive Video Mode
      </div>

      <div
        style={{
          fontFamily: THEME.fontSans,
          fontSize: 66,
          fontWeight: 800,
          color: THEME.cream,
          textAlign: "center",
          lineHeight: 1.12,
          letterSpacing: -1.5,
          padding: "0 70px",
          marginBottom: 46,
        }}
      >
        Word-by-word <span style={{ color: THEME.goldBright }}>synced</span>{" "}
        recitation
      </div>

      <div
        style={{
          transform: `translateY(${interpolate(phoneSpring, [0, 1], [130, 0]) + floatY}px) scale(${interpolate(phoneSpring, [0, 1], [0.89, 1])}) rotate(${tilt}deg)`,
          opacity: phoneSpring,
        }}
      >
        <PhoneFrame width={600} height={1220}>
          <div
            style={{
              width: "100%",
              height: "100%",
              background:
                "linear-gradient(168deg, #092B22 0%, #0D3F31 36%, #071914 78%, #040C0A 100%)",
              display: "flex",
              flexDirection: "column",
              justifyContent: "space-between",
              padding: "84px 40px 56px",
              position: "relative",
            }}
          >
            <div
              style={{
                display: "flex",
                justifyContent: "space-between",
                alignItems: "center",
                zIndex: 2,
              }}
            >
              <div
                style={{
                  padding: "10px 20px",
                  borderRadius: 999,
                  backgroundColor: "rgba(255,255,255,0.08)",
                  border: "1px solid rgba(255,255,255,0.12)",
                  color: THEME.cream,
                  fontFamily: THEME.fontSans,
                  fontSize: 22,
                  fontWeight: 600,
                }}
              >
                {currentAyah.ref}
              </div>
              <div
                style={{
                  padding: "8px 16px",
                  borderRadius: 999,
                  backgroundColor: "rgba(232, 201, 135, 0.16)",
                  color: THEME.goldBright,
                  fontFamily: THEME.fontSans,
                  fontSize: 20,
                  fontWeight: 700,
                }}
              >
                HD Reel
              </div>
            </div>

            <div
              style={{
                display: "flex",
                flexDirection: "column",
                alignItems: "center",
                gap: 34,
                zIndex: 2,
                opacity: switchSpring,
                transform: `translateY(${interpolate(switchSpring, [0, 1], [18, 0])}px)`,
              }}
            >
              <div
                dir="rtl"
                style={{
                  display: "flex",
                  flexWrap: "wrap",
                  justifyContent: "center",
                  alignItems: "center",
                  gap: "12px 18px",
                  fontFamily: THEME.fontArabic,
                  fontSize: isAyah2 ? 72 : 90,
                  lineHeight: 1.65,
                  textAlign: "center",
                }}
              >
                {currentAyah.words.map((word, idx) => {
                  const isCurrent = audioMs >= word.startMs && audioMs < word.endMs;
                  const isSpoken = audioMs >= word.endMs;
                  return (
                    <span
                      key={`${currentAyah.ref}-${idx}`}
                      style={{
                        color: isCurrent
                          ? THEME.goldBright
                          : isSpoken
                          ? THEME.cream
                          : "rgba(244, 247, 246, 0.42)",
                        textShadow: isCurrent
                          ? "0 0 28px rgba(246, 217, 107, 0.68)"
                          : "none",
                        transform: isCurrent ? "scale(1.08)" : "scale(1)",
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
                      audioMs >= currentAyah.endMs
                        ? THEME.gold
                        : "rgba(244, 247, 246, 0.45)",
                  }}
                >
                  {currentAyah.rosette}
                </span>
              </div>

              <div
                style={{
                  width: 120,
                  height: 2,
                  background: `linear-gradient(90deg, transparent, ${THEME.gold}, transparent)`,
                  opacity: 0.75,
                }}
              />

              <div
                style={{
                  fontFamily: THEME.fontSerif,
                  fontSize: 35,
                  lineHeight: 1.45,
                  color: "rgba(246, 244, 238, 0.92)",
                  textAlign: "center",
                  padding: "0 16px",
                }}
              >
                {currentAyah.translation}
              </div>
            </div>

            <div
              style={{
                display: "flex",
                flexDirection: "column",
                gap: 20,
                zIndex: 2,
                backgroundColor: "rgba(6, 17, 14, 0.52)",
                border: "1px solid rgba(255,255,255,0.1)",
                borderRadius: 30,
                padding: "24px 26px",
              }}
            >
              <div
                style={{
                  display: "flex",
                  alignItems: "center",
                  justifyContent: "space-between",
                }}
              >
                <div>
                  <div
                    style={{
                      fontFamily: THEME.fontSans,
                      fontSize: 24,
                      fontWeight: 700,
                      color: THEME.cream,
                    }}
                  >
                    Sheikh Idrees Abkar
                  </div>
                  <div
                    style={{
                      fontFamily: THEME.fontSans,
                      fontSize: 19,
                      color: THEME.bannerTeal,
                      marginTop: 4,
                    }}
                  >
                    Word Sync Active · 1.0×
                  </div>
                </div>
                <Waveform bars={7} height={38} barWidth={6} gap={6} />
              </div>

              <div
                style={{
                  height: 7,
                  borderRadius: 99,
                  backgroundColor: "rgba(255,255,255,0.12)",
                  overflow: "hidden",
                }}
              >
                <div
                  style={{
                    width: `${progressPct}%`,
                    height: "100%",
                    borderRadius: 99,
                    background: `linear-gradient(90deg, ${THEME.bannerTeal}, ${THEME.goldBright})`,
                  }}
                />
              </div>
            </div>
          </div>
        </PhoneFrame>
      </div>
    </AbsoluteFill>
  );
};

// Scene 3: Share Studio Card synced live word-by-word to Surah Al-Asr 103:3 (frames 260–468)
const SceneAsrShareCard: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const audioMs = ((260 + frame) / fps) * 1000;
  const ayah3 = SURAH_103_AYAHS[3];

  const enter = spring({ frame, fps, config: { damping: 16, stiffness: 105 } });
  const fadeOut = interpolate(frame, [192, 208], [1, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  const activeBackdropIdx = frame < 68 ? 0 : frame < 136 ? 1 : 2;
  const activeBackdrop = BACKDROPS[activeBackdropIdx];

  const exportProgress = interpolate(frame, [30, 128], [0, 100], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });
  const isSaved = frame >= 130;
  const savedSpring = spring({
    frame: frame - 130,
    fps,
    config: { damping: 12, stiffness: 150 },
  });

  return (
    <AbsoluteFill
      style={{
        alignItems: "center",
        justifyContent: "center",
        paddingLeft: 60,
        paddingRight: 60,
        opacity: enter * fadeOut,
      }}
    >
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
          marginBottom: 22,
        }}
      >
        Share Studio
      </div>

      <div
        style={{
          fontFamily: THEME.fontSans,
          fontSize: 64,
          fontWeight: 800,
          color: THEME.cream,
          textAlign: "center",
          lineHeight: 1.12,
          letterSpacing: -1.5,
          marginBottom: 40,
        }}
      >
        Create & share{" "}
        <span style={{ color: THEME.bannerTeal }}>Quran Reels</span>
      </div>

      {/* Share Card synced live to 103:3 */}
      <div
        style={{
          width: 840,
          borderRadius: 44,
          background: activeBackdrop.gradient,
          border: `1.5px solid rgba(232, 201, 135, 0.35)`,
          boxShadow: "0 36px 90px rgba(0, 0, 0, 0.6)",
          padding: "48px 46px",
          display: "flex",
          flexDirection: "column",
          alignItems: "center",
          gap: 24,
          transform: `scale(${interpolate(enter, [0, 1], [0.9, 1])})`,
        }}
      >
        <div
          style={{
            fontFamily: THEME.fontSans,
            fontSize: 22,
            fontWeight: 700,
            color: THEME.gold,
            letterSpacing: 1.8,
            textTransform: "uppercase",
          }}
        >
          {ayah3.ref}
        </div>

        <div
          dir="rtl"
          style={{
            display: "flex",
            flexWrap: "wrap",
            justifyContent: "center",
            alignItems: "center",
            gap: "8px 16px",
            fontFamily: THEME.fontArabic,
            fontSize: 54,
            lineHeight: 1.65,
            textAlign: "center",
          }}
        >
          {ayah3.words.map((word, idx) => {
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
                    : "rgba(244, 247, 246, 0.44)",
                  textShadow: isCurrent
                    ? "0 0 26px rgba(246, 217, 107, 0.7)"
                    : "none",
                  transform: isCurrent ? "scale(1.06)" : "scale(1)",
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
                audioMs >= ayah3.endMs
                  ? THEME.gold
                  : "rgba(244, 247, 246, 0.45)",
            }}
          >
            {ayah3.rosette}
          </span>
        </div>

        <div
          style={{
            fontFamily: THEME.fontSerif,
            fontSize: 27,
            lineHeight: 1.45,
            color: "rgba(246, 244, 238, 0.9)",
            textAlign: "center",
          }}
        >
          {ayah3.translation}
        </div>

        <div
          style={{
            display: "flex",
            alignItems: "center",
            gap: 18,
            marginTop: 6,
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
                  width: active ? 40 : 30,
                  height: active ? 40 : 30,
                  borderRadius: "50%",
                  backgroundColor: b.swatch,
                  border: active
                    ? `3px solid ${THEME.goldBright}`
                    : "2px solid rgba(255,255,255,0.28)",
                  boxShadow: active ? `0 0 18px ${THEME.goldBright}` : "none",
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

      {/* Export pill */}
      <div
        style={{
          marginTop: 36,
          width: 660,
          height: 80,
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
            fontSize: 29,
            fontWeight: 700,
            color: isSaved ? THEME.bannerTeal : THEME.cream,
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
          marginTop: 42,
          display: "flex",
          flexDirection: "column",
          alignItems: "center",
          gap: 16,
        }}
      >
        <div
          style={{
            fontFamily: THEME.fontSans,
            fontSize: 25,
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
            gap: 12,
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
                  padding: "11px 22px",
                  borderRadius: 999,
                  backgroundColor: "rgba(255, 255, 255, 0.06)",
                  border: `1px solid ${THEME.strokeSubtle}`,
                  color: THEME.cream,
                  fontFamily: THEME.fontSans,
                  fontSize: 24,
                  fontWeight: 600,
                  opacity: pillSpring,
                  transform: `translateY(${interpolate(pillSpring, [0, 1], [16, 0])}px)`,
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

// Scene 4: Daily Companion with live synced closing phrase of 103:3 (frames 459–588)
const SceneAsrDailyHabit: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const audioMs = ((459 + frame) / fps) * 1000;
  const closingWords = SURAH_103_AYAHS[3].words.slice(5); // وَتَوَاصَوْا۟ بِٱلْحَقِّ وَتَوَاصَوْا۟ بِٱلصَّبْرِ

  const enter = spring({ frame, fps, config: { damping: 16, stiffness: 105 } });
  const fadeOut = interpolate(frame, [113, 129], [1, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  const card1 = spring({ frame: frame - 6, fps, config: { damping: 15, stiffness: 115 } });
  const card2 = spring({ frame: frame - 16, fps, config: { damping: 15, stiffness: 115 } });
  const card3 = spring({ frame: frame - 26, fps, config: { damping: 15, stiffness: 115 } });
  const card4 = spring({ frame: frame - 34, fps, config: { damping: 15, stiffness: 115 } });

  const ringPct = interpolate(frame, [14, 92], [0, 0.78], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });
  const radius = 58;
  const circumference = 2 * Math.PI * radius;
  const strokeDashoffset = circumference * (1 - ringPct);

  return (
    <AbsoluteFill
      style={{
        alignItems: "center",
        justifyContent: "center",
        paddingLeft: 68,
        paddingRight: 68,
        opacity: enter * fadeOut,
      }}
    >
      <div
        style={{
          padding: "12px 28px",
          borderRadius: 999,
          backgroundColor: "rgba(28, 156, 123, 0.16)",
          border: `1.5px solid rgba(111, 211, 193, 0.35)`,
          color: THEME.bannerTeal,
          fontFamily: THEME.fontSans,
          fontSize: 26,
          fontWeight: 700,
          letterSpacing: 2.5,
          textTransform: "uppercase",
          marginBottom: 24,
        }}
      >
        Daily Companion
      </div>

      <div
        style={{
          fontFamily: THEME.fontSans,
          fontSize: 66,
          fontWeight: 800,
          color: THEME.cream,
          textAlign: "center",
          lineHeight: 1.12,
          letterSpacing: -1.5,
          marginBottom: 48,
        }}
      >
        Make every <span style={{ color: THEME.goldBright }}>moment count</span>
      </div>

      <div
        style={{
          width: "100%",
          maxWidth: 900,
          display: "flex",
          flexDirection: "column",
          gap: 26,
        }}
      >
        <div
          style={{
            background:
              "linear-gradient(135deg, rgba(18, 42, 34, 0.94) 0%, rgba(12, 26, 22, 0.96) 100%)",
            border: `1.5px solid ${THEME.stroke}`,
            borderRadius: 36,
            padding: "38px 42px",
            display: "flex",
            alignItems: "center",
            justifyContent: "space-between",
            boxShadow: "0 24px 60px rgba(0,0,0,0.45)",
            opacity: card1,
            transform: `translateY(${interpolate(card1, [0, 1], [44, 0])}px)`,
          }}
        >
          <div style={{ flex: 1, paddingRight: 28 }}>
            <div
              style={{
                fontFamily: THEME.fontSans,
                fontSize: 24,
                fontWeight: 700,
                color: THEME.gold,
                textTransform: "uppercase",
                letterSpacing: 1.6,
                marginBottom: 10,
              }}
            >
              Khatmah Plan
            </div>
            <div
              style={{
                fontFamily: THEME.fontSans,
                fontSize: 42,
                fontWeight: 800,
                color: THEME.cream,
                lineHeight: 1.18,
              }}
            >
              4 Pages After Every Salah
            </div>
            <div
              style={{
                fontFamily: THEME.fontSans,
                fontSize: 25,
                color: THEME.textSecondary,
                marginTop: 10,
              }}
            >
              Finish the entire Quran in 30 days with gentle reminders
            </div>
          </div>

          <div style={{ position: "relative", width: 144, height: 144, flexShrink: 0 }}>
            <svg width={144} height={144} viewBox="0 0 144 144">
              <circle
                cx={72}
                cy={72}
                r={radius}
                fill="none"
                stroke="rgba(255,255,255,0.09)"
                strokeWidth={12}
              />
              <circle
                cx={72}
                cy={72}
                r={radius}
                fill="none"
                stroke={THEME.goldBright}
                strokeWidth={12}
                strokeLinecap="round"
                strokeDasharray={circumference}
                strokeDashoffset={strokeDashoffset}
                transform="rotate(-90 72 72)"
              />
            </svg>
            <div
              style={{
                position: "absolute",
                inset: 0,
                display: "flex",
                flexDirection: "column",
                alignItems: "center",
                justifyContent: "center",
                fontFamily: THEME.fontSans,
              }}
            >
              <span style={{ fontSize: 34, fontWeight: 800, color: THEME.cream }}>
                {Math.round(ringPct * 100)}%
              </span>
              <span style={{ fontSize: 16, fontWeight: 600, color: THEME.bannerTeal }}>
                Juz 24
              </span>
            </div>
          </div>
        </div>

        <div style={{ display: "flex", gap: 26 }}>
          <div
            style={{
              flex: 1,
              background: "rgba(18, 36, 30, 0.92)",
              border: `1.5px solid ${THEME.strokeSubtle}`,
              borderRadius: 34,
              padding: "34px 32px",
              opacity: card2,
              transform: `translateY(${interpolate(card2, [0, 1], [44, 0])}px)`,
            }}
          >
            <div
              style={{
                width: 56,
                height: 56,
                borderRadius: 16,
                backgroundColor: "rgba(111, 211, 193, 0.14)",
                border: `1px solid rgba(111, 211, 193, 0.35)`,
                display: "flex",
                alignItems: "center",
                justifyContent: "center",
                fontSize: 28,
                marginBottom: 18,
                color: THEME.bannerTeal,
              }}
            >
              ✦
            </div>
            <div
              style={{
                fontFamily: THEME.fontSans,
                fontSize: 33,
                fontWeight: 800,
                color: THEME.cream,
                marginBottom: 8,
              }}
            >
              Daily Verse Reels
            </div>
            <div
              style={{
                fontFamily: THEME.fontSans,
                fontSize: 23,
                lineHeight: 1.4,
                color: THEME.textSecondary,
              }}
            >
              Curated For You feed with inspiring daily notifications
            </div>
          </div>

          <div
            style={{
              flex: 1,
              background: "rgba(18, 36, 30, 0.92)",
              border: `1.5px solid ${THEME.stroke}`,
              borderRadius: 34,
              padding: "34px 32px",
              opacity: card3,
              transform: `translateY(${interpolate(card3, [0, 1], [44, 0])}px)`,
            }}
          >
            <div
              style={{
                width: 56,
                height: 56,
                borderRadius: 16,
                backgroundColor: "rgba(232, 201, 135, 0.14)",
                border: `1px solid rgba(232, 201, 135, 0.35)`,
                display: "flex",
                alignItems: "center",
                justifyContent: "center",
                fontSize: 28,
                marginBottom: 18,
                color: THEME.goldBright,
              }}
            >
              ☾
            </div>
            <div
              style={{
                fontFamily: THEME.fontSans,
                fontSize: 33,
                fontWeight: 800,
                color: THEME.cream,
                marginBottom: 8,
              }}
            >
              Night Playlist
            </div>
            <div
              style={{
                fontFamily: THEME.fontSans,
                fontSize: 23,
                lineHeight: 1.4,
                color: THEME.textSecondary,
              }}
            >
              Al-Mulk, As-Sajdah, Ayat al-Kursi & the Three Quls
            </div>
          </div>
        </div>

        <div
          style={{
            background: "rgba(14, 90, 71, 0.2)",
            border: `1.5px solid rgba(111, 211, 193, 0.25)`,
            borderRadius: 28,
            padding: "26px 38px",
            display: "flex",
            justifyContent: "space-between",
            alignItems: "center",
            opacity: card4,
            transform: `translateY(${interpolate(card4, [0, 1], [36, 0])}px)`,
          }}
        >
          {["Mushaf Reader", "Prayer Times", "Offline Reciters"].map((label, i) => (
            <div
              key={label}
              style={{
                display: "flex",
                alignItems: "center",
                gap: 12,
                fontFamily: THEME.fontSans,
                fontSize: 26,
                fontWeight: 700,
                color: THEME.cream,
              }}
            >
              <span style={{ color: i === 1 ? THEME.goldBright : THEME.bannerTeal }}>
                ●
              </span>
              {label}
            </div>
          ))}
        </div>

        {/* Live synced closing phrase of Surah Al-Asr 103:3 */}
        <div
          style={{
            marginTop: 10,
            background: "rgba(6, 17, 14, 0.65)",
            border: `1px solid ${THEME.stroke}`,
            borderRadius: 28,
            padding: "22px 34px",
            display: "flex",
            flexDirection: "column",
            alignItems: "center",
            gap: 8,
            opacity: card2,
          }}
        >
          <div
            dir="rtl"
            style={{
              display: "flex",
              alignItems: "center",
              justifyContent: "center",
              gap: 14,
              fontFamily: THEME.fontArabic,
              fontSize: 42,
              lineHeight: 1.5,
            }}
          >
            {closingWords.map((w, idx) => {
              const isCurrent = audioMs >= w.startMs && audioMs < w.endMs;
              const isSpoken = audioMs >= w.endMs;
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
                      ? "0 0 22px rgba(246, 217, 107, 0.65)"
                      : "none",
                  }}
                >
                  {w.text}
                </span>
              );
            })}
            <span style={{ color: THEME.gold }}>{SURAH_103_AYAHS[3].rosette}</span>
          </div>
          <div
            style={{
              fontFamily: THEME.fontSerif,
              fontSize: 22,
              color: THEME.textSecondary,
              textAlign: "center",
            }}
          >
            “…and advised each other to truth and advised each other to patience.” ·{" "}
            <span style={{ color: THEME.bannerTeal }}>103:3</span>
          </div>
        </div>
      </div>
    </AbsoluteFill>
  );
};

export const VideoQuranAsrPromo: React.FC = () => {
  return (
    <AbsoluteFill>
      <style>{FONT_CSS}</style>
      <AmbientBackground />

      {/* Complete Surah Al-Asr (103.mp3, 0.00s – 19.49s) by Sheikh Idrees Abkar */}
      <Audio
        src={staticFile("idrees_abkar_103.mp3")}
        startFrom={0}
        volume={(f) =>
          interpolate(f, [0, 12, 565, 585], [0, 0.94, 0.94, 0], {
            extrapolateLeft: "clamp",
            extrapolateRight: "clamp",
          })
        }
      />

      {/* Scene 1: Brand Hook + Bismillah (0.0s – 3.60s) */}
      <Sequence from={0} durationInFrames={108}>
        <SceneIntro />
      </Sequence>

      {/* Scene 2: Video Mode — Live Word Sync on 103:1 & 103:2 (3.40s – 8.87s) */}
      <Sequence from={102} durationInFrames={164}>
        <SceneAsrVideoMode />
      </Sequence>

      {/* Scene 3: Share Studio Card — Live Word Sync on 103:3 (8.67s – 15.60s) */}
      <Sequence from={260} durationInFrames={208}>
        <SceneAsrShareCard />
      </Sequence>

      {/* Scene 4: Daily Companion + Synced 103:3 Closing Strip (15.30s – 19.60s) */}
      <Sequence from={459} durationInFrames={129}>
        <SceneAsrDailyHabit />
      </Sequence>

      {/* Scene 5: Closing QR Code + Ar-Ra'd 13:28 + Full URL (19.30s – 24.00s) */}
      <Sequence from={579} durationInFrames={141}>
        <SceneOutro />
      </Sequence>
    </AbsoluteFill>
  );
};
