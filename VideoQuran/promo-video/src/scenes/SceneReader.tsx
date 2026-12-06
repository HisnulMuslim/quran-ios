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

// SceneReader starts at global frame 108 (3.60s) and runs through 10.75s (215 frames).
// Uses Video Quran's authentic full-width edge-to-edge `.bands` reader layout (VQReaderView.swift)
// with live synced highlight on Ayah 1 (3.75s) -> Ayah 2 (6.85s).
const SCENE_GLOBAL_START_FRAME = 108;

export const SceneReader: React.FC = () => {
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
    config: { damping: 15, stiffness: 95, mass: 1.0 },
  });

  const fadeOut = interpolate(frame, [198, 215], [1, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  const floatY = Math.sin(frame / 24) * 6;
  const activeAyahNum = audioMs >= SURAH_94_AYAHS[2].startMs ? 2 : 1;

  // Show 3 ayahs edge-to-edge so the alternating band rhythm is immediately clear
  const readerAyahs = [SURAH_94_AYAHS[1], SURAH_94_AYAHS[2], SURAH_94_AYAHS[3]];

  return (
    <AbsoluteFill
      style={{
        alignItems: "center",
        justifyContent: "flex-start",
        paddingTop: 145,
        opacity: enter * fadeOut,
      }}
    >
      {/* Eyebrow pill */}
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
          transform: `translateY(${interpolate(enter, [0, 1], [22, 0])}px)`,
        }}
      >
        Clean Quran Reader
      </div>

      {/* Headline */}
      <div
        style={{
          fontFamily: THEME.fontSans,
          fontSize: 64,
          fontWeight: 800,
          color: THEME.cream,
          textAlign: "center",
          lineHeight: 1.12,
          letterSpacing: -1.5,
          padding: "0 70px",
          marginBottom: 44,
          transform: `translateY(${interpolate(enter, [0, 1], [28, 0])}px)`,
        }}
      >
        Read, listen &{" "}
        <span style={{ color: THEME.bannerTeal }}>follow along</span>
      </div>

      {/* Phone Mockup — Surah Reader (.bands layout) */}
      <div
        style={{
          transform: `translateY(${interpolate(phoneSpring, [0, 1], [120, 0]) + floatY}px) scale(${interpolate(phoneSpring, [0, 1], [0.9, 1])})`,
          opacity: phoneSpring,
        }}
      >
        <PhoneFrame width={600} height={1220}>
          <div
            style={{
              width: "100%",
              height: "100%",
              backgroundColor: "#101212",
              display: "flex",
              flexDirection: "column",
              justifyContent: "space-between",
              paddingTop: 72,
              paddingBottom: 38,
            }}
          >
            <div>
              {/* Ornamental Surah Header */}
              <div
                style={{
                  margin: "0 24px 18px",
                  borderRadius: 24,
                  padding: "20px 24px",
                  background:
                    "linear-gradient(135deg, rgba(14, 90, 71, 0.55) 0%, rgba(16, 40, 34, 0.9) 100%)",
                  border: `1.5px solid rgba(111, 211, 193, 0.3)`,
                  display: "flex",
                  alignItems: "center",
                  justifyContent: "space-between",
                }}
              >
                <div>
                  <div
                    style={{
                      fontFamily: THEME.fontSans,
                      fontSize: 27,
                      fontWeight: 800,
                      color: THEME.cream,
                    }}
                  >
                    Surah Ash-Sharh
                  </div>
                  <div
                    style={{
                      fontFamily: THEME.fontSans,
                      fontSize: 18,
                      color: THEME.bannerTeal,
                      marginTop: 4,
                    }}
                  >
                    Meccan · 8 Ayahs · Juz 30
                  </div>
                </div>
                <div
                  dir="rtl"
                  style={{
                    fontFamily: THEME.fontArabic,
                    fontSize: 40,
                    color: THEME.goldBright,
                  }}
                >
                  الشرح
                </div>
              </div>

              {/* Edge-to-Edge Horizontal Bands (VQReaderView `.bands` layout) */}
              <div style={{ display: "flex", flexDirection: "column" }}>
                {readerAyahs.map((ayah, idx) => {
                  const isActive = ayah.ayah === activeAyahNum;
                  const isAlternatingBand = idx % 2 === 1;
                  const bandBg = isActive
                    ? "rgba(28, 156, 123, 0.16)"
                    : isAlternatingBand
                    ? "rgba(255, 255, 255, 0.04)"
                    : "transparent";

                  return (
                    <div
                      key={ayah.ayah}
                      style={{
                        width: "100%",
                        padding: "24px 32px",
                        backgroundColor: bandBg,
                        borderTop: "1px solid rgba(255, 255, 255, 0.05)",
                        borderBottom:
                          idx === readerAyahs.length - 1
                            ? "1px solid rgba(255, 255, 255, 0.05)"
                            : "none",
                        position: "relative",
                      }}
                    >
                      {/* Subtle left accent bar on active band */}
                      {isActive && (
                        <div
                          style={{
                            position: "absolute",
                            left: 0,
                            top: 0,
                            bottom: 0,
                            width: 5,
                            background: `linear-gradient(180deg, ${THEME.bannerTeal}, ${THEME.goldBright})`,
                          }}
                        />
                      )}

                      {/* Ayah number & live status */}
                      <div
                        style={{
                          display: "flex",
                          justifyContent: "space-between",
                          alignItems: "center",
                          marginBottom: 12,
                        }}
                      >
                        <span
                          style={{
                            fontFamily: THEME.fontSans,
                            fontSize: 18,
                            fontWeight: 700,
                            color: isActive ? THEME.goldBright : THEME.textSecondary,
                          }}
                        >
                          94:{ayah.ayah}
                        </span>
                        {isActive && (
                          <span
                            style={{
                              fontFamily: THEME.fontSans,
                              fontSize: 17,
                              fontWeight: 700,
                              color: THEME.bannerTeal,
                            }}
                          >
                            ● Reciting
                          </span>
                        )}
                      </div>

                      {/* Arabic text with exact word-by-word highlight */}
                      <div
                        dir="rtl"
                        style={{
                          display: "flex",
                          flexWrap: "wrap",
                          justifyContent: "flex-start",
                          alignItems: "center",
                          gap: "4px 14px",
                          fontFamily: THEME.fontArabic,
                          fontSize: 48,
                          lineHeight: 1.65,
                          marginBottom: 10,
                        }}
                      >
                        {ayah.words.map((w, wIdx) => {
                          const isWordCurrent =
                            audioMs >= w.startMs && audioMs < w.endMs;
                          const isWordDone = audioMs >= w.endMs;
                          return (
                            <span
                              key={wIdx}
                              style={{
                                color: isWordCurrent
                                  ? THEME.goldBright
                                  : isWordDone
                                  ? THEME.cream
                                  : isActive
                                  ? "rgba(244, 247, 246, 0.62)"
                                  : "rgba(244, 247, 246, 0.45)",
                                textShadow: isWordCurrent
                                  ? "0 0 22px rgba(246, 217, 107, 0.65)"
                                  : "none",
                              }}
                            >
                              {w.text}
                            </span>
                          );
                        })}
                        <span style={{ color: THEME.gold, fontSize: 42 }}>
                          {ayah.rosette}
                        </span>
                      </div>

                      {/* English translation */}
                      <div
                        style={{
                          fontFamily: THEME.fontSans,
                          fontSize: 21,
                          lineHeight: 1.4,
                          color: isActive
                            ? "rgba(246, 244, 238, 0.92)"
                            : THEME.textSecondary,
                        }}
                      >
                        {ayah.translation}
                      </div>
                    </div>
                  );
                })}
              </div>
            </div>

            {/* Bottom Reader Playback Dock */}
            <div
              style={{
                margin: "0 24px",
                display: "flex",
                alignItems: "center",
                justifyContent: "space-between",
                backgroundColor: "#181B1B",
                border: "1px solid rgba(255,255,255,0.1)",
                borderRadius: 24,
                padding: "16px 22px",
              }}
            >
              <div>
                <div
                  style={{
                    fontFamily: THEME.fontSans,
                    fontSize: 21,
                    fontWeight: 700,
                    color: THEME.cream,
                  }}
                >
                  Sheikh Idrees Abkar
                </div>
                <div
                  style={{
                    fontFamily: THEME.fontSans,
                    fontSize: 17,
                    color: THEME.bannerTeal,
                    marginTop: 2,
                  }}
                >
                  Tap Video Mode for Full-Screen Reels
                </div>
              </div>
              <Waveform bars={6} height={32} barWidth={5} gap={5} />
            </div>
          </div>
        </PhoneFrame>
      </div>
    </AbsoluteFill>
  );
};
