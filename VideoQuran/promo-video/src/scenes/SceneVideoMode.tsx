import React from "react";
import {
  AbsoluteFill,
  interpolate,
  spring,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import { PhoneFrame } from "../components/PhoneFrame";
import { Waveform } from "../components/Waveform";
import { SURAH_94_AYAHS } from "../surah94Timings";
import { THEME } from "../theme";

// SceneVideoMode starts at global frame 315 (10.50s) and runs 339 frames to 21.80s.
// Exact millisecond word-by-word sync for Ayahs 94:3, 94:4, and 94:5.
const SCENE_GLOBAL_START_FRAME = 315;
const AYAHS = [SURAH_94_AYAHS[3], SURAH_94_AYAHS[4], SURAH_94_AYAHS[5]];

export const SceneVideoMode: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const audioMs = ((SCENE_GLOBAL_START_FRAME + frame) / fps) * 1000;

  const enter = spring({
    frame,
    fps,
    config: { damping: 16, stiffness: 105 },
  });

  const phoneSpring = spring({
    frame: frame - 5,
    fps,
    config: { damping: 15, stiffness: 92, mass: 1.02 },
  });

  const fadeOut = interpolate(frame, [322, 339], [1, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  const floatY = Math.sin(frame / 22) * 8;
  const tilt = interpolate(phoneSpring, [0, 1], [5, -1.5]);

  // Select active ayah (94:3 -> 94:4 -> 94:5)
  const activeIdx =
    audioMs >= AYAHS[2].startMs ? 2 : audioMs >= AYAHS[1].startMs ? 1 : 0;
  const currentAyah = AYAHS[activeIdx];

  // Smooth spring entrance whenever ayah advances
  const ayahStartLocalFrame =
    activeIdx === 0
      ? 0
      : (currentAyah.startMs / 1000) * fps - SCENE_GLOBAL_START_FRAME;
  const ayahSwitchSpring =
    activeIdx === 0
      ? 1
      : spring({
          frame: frame - ayahStartLocalFrame,
          fps,
          config: { damping: 16, stiffness: 145 },
        });

  const progressPct = interpolate(audioMs, [0, 31870], [0, 100], {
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
      {/* Top eyebrow pill */}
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
          transform: `translateY(${interpolate(enter, [0, 1], [24, 0])}px)`,
        }}
      >
        Immersive Video Mode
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
          padding: "0 70px",
          marginBottom: 46,
          transform: `translateY(${interpolate(enter, [0, 1], [32, 0])}px)`,
        }}
      >
        Word-by-word{" "}
        <span style={{ color: THEME.goldBright }}>synced</span> recitation
      </div>

      {/* Phone Mockup */}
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
            {/* Subtle radial shimmer inside phone */}
            <div
              style={{
                position: "absolute",
                top: "28%",
                left: "50%",
                width: 460,
                height: 460,
                marginLeft: -230,
                borderRadius: "50%",
                background:
                  "radial-gradient(circle, rgba(232, 201, 135, 0.16) 0%, rgba(111, 211, 193, 0.05) 50%, transparent 72%)",
              }}
            />

            {/* Top Surah header bar */}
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

            {/* Centerpiece Arabic Ayah with exact audio-synced word-by-word highlight */}
            <div
              style={{
                display: "flex",
                flexDirection: "column",
                alignItems: "center",
                gap: 34,
                zIndex: 2,
                opacity: ayahSwitchSpring,
                transform: `translateY(${interpolate(ayahSwitchSpring, [0, 1], [18, 0])}px)`,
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
                  fontSize: 74,
                  lineHeight: 1.65,
                  textAlign: "center",
                }}
              >
                {currentAyah.words.map((word, idx) => {
                  const isCurrent =
                    audioMs >= word.startMs && audioMs < word.endMs;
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
                    display: "inline-block",
                  }}
                >
                  {currentAyah.rosette}
                </span>
              </div>

              {/* Ornamental divider */}
              <div
                style={{
                  width: 120,
                  height: 2,
                  background: `linear-gradient(90deg, transparent, ${THEME.gold}, transparent)`,
                  opacity: 0.75,
                }}
              />

              {/* English Translation */}
              <div
                style={{
                  fontFamily: THEME.fontSerif,
                  fontSize: 33,
                  lineHeight: 1.45,
                  color: "rgba(246, 244, 238, 0.9)",
                  textAlign: "center",
                  padding: "0 16px",
                }}
              >
                {currentAyah.translation}
              </div>
            </div>

            {/* Bottom Reciter & Audio Controls */}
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

              {/* Progress bar */}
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
