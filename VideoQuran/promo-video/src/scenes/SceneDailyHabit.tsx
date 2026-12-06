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

// SceneDailyHabit starts at global frame 756 (25.20s) and runs 108 frames to 28.80s.
// Includes a live synced mini-ayah strip for Surah Ash-Sharh 94:7 (25,280ms – 28,590ms).
const SCENE_GLOBAL_START_FRAME = 756;
const AYAH_7 = SURAH_94_AYAHS[7];

export const SceneDailyHabit: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const audioMs = ((SCENE_GLOBAL_START_FRAME + frame) / fps) * 1000;

  const enter = spring({
    frame,
    fps,
    config: { damping: 16, stiffness: 105 },
  });

  const fadeOut = interpolate(frame, [93, 108], [1, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  const card1 = spring({ frame: frame - 6, fps, config: { damping: 15, stiffness: 115 } });
  const card2 = spring({ frame: frame - 16, fps, config: { damping: 15, stiffness: 115 } });
  const card3 = spring({ frame: frame - 26, fps, config: { damping: 15, stiffness: 115 } });
  const card4 = spring({ frame: frame - 34, fps, config: { damping: 15, stiffness: 115 } });

  // Khatmah ring progress
  const ringPct = interpolate(frame, [14, 76], [0, 0.78], {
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
      {/* Eyebrow */}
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
          marginBottom: 48,
        }}
      >
        Build a lasting{" "}
        <span style={{ color: THEME.goldBright }}>Quran habit</span>
      </div>

      {/* Bento Card Grid */}
      <div
        style={{
          width: "100%",
          maxWidth: 900,
          display: "flex",
          flexDirection: "column",
          gap: 26,
        }}
      >
        {/* Card 1: Khatmah Plan with Animated Ring */}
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

          {/* Progress Ring */}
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

        {/* Row of 2 Cards */}
        <div style={{ display: "flex", gap: 26 }}>
          {/* Card 2: Daily Verse Feed */}
          <div
            style={{
              flex: 1,
              background: "rgba(18, 36, 30, 0.92)",
              border: `1.5px solid ${THEME.strokeSubtle}`,
              borderRadius: 34,
              padding: "34px 32px",
              boxShadow: "0 20px 50px rgba(0,0,0,0.4)",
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

          {/* Card 3: Night Recitation */}
          <div
            style={{
              flex: 1,
              background: "rgba(18, 36, 30, 0.92)",
              border: `1.5px solid ${THEME.stroke}`,
              borderRadius: 34,
              padding: "34px 32px",
              boxShadow: "0 20px 50px rgba(0,0,0,0.4)",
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

        {/* Card 4: Bottom Strip — Mushaf, Prayer Times & Offline Audio */}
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

        {/* Live Synced Mini-Ayah Strip for Surah Ash-Sharh 94:7 */}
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
              fontSize: 44,
              lineHeight: 1.5,
            }}
          >
            {AYAH_7.words.map((w, idx) => {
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
            <span style={{ color: THEME.gold }}>{AYAH_7.rosette}</span>
          </div>
          <div
            style={{
              fontFamily: THEME.fontSerif,
              fontSize: 22,
              color: THEME.textSecondary,
              textAlign: "center",
            }}
          >
            {AYAH_7.translation} · <span style={{ color: THEME.bannerTeal }}>94:7</span>
          </div>
        </div>
      </div>
    </AbsoluteFill>
  );
};
