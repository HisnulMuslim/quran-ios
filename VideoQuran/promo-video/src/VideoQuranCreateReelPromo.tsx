import React from "react";
import {
  AbsoluteFill,
  Audio,
  Img,
  interpolate,
  Sequence,
  spring,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import { PhoneFrame } from "./components/PhoneFrame";
import { Waveform } from "./components/Waveform";
import { SceneOutro } from "./scenes/SceneOutro";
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

// Fresh Midnight Sapphire & Warm Gold ambient background for Video #4
const SapphireBackground: React.FC = () => {
  const frame = useCurrentFrame();
  const glowScale = 1 + Math.sin(frame / 45) * 0.07;
  const latticeRotate = interpolate(frame, [0, 840], [0, 22]);

  return (
    <AbsoluteFill
      style={{
        background:
          "radial-gradient(ellipse 90% 60% at 50% 24%, #152B4A 0%, #0B1526 50%, #060B14 100%)",
        overflow: "hidden",
      }}
    >
      <div
        style={{
          position: "absolute",
          top: -200,
          left: "50%",
          width: 1100,
          height: 1100,
          marginLeft: -550,
          borderRadius: "50%",
          background:
            "radial-gradient(circle, rgba(64, 138, 224, 0.22) 0%, rgba(232, 201, 135, 0.09) 44%, transparent 70%)",
          transform: `scale(${glowScale})`,
        }}
      />
      <div
        style={{
          position: "absolute",
          bottom: -360,
          left: "50%",
          width: 1000,
          height: 900,
          marginLeft: -500,
          borderRadius: "50%",
          background:
            "radial-gradient(circle, rgba(232, 201, 135, 0.14) 0%, rgba(28, 156, 123, 0.08) 45%, transparent 72%)",
        }}
      />
      <svg
        width={1200}
        height={1200}
        viewBox="0 0 400 400"
        style={{
          position: "absolute",
          top: "50%",
          left: "50%",
          marginLeft: -600,
          marginTop: -600,
          opacity: 0.055,
          transform: `rotate(${latticeRotate}deg)`,
        }}
      >
        <g fill="none" stroke={THEME.gold} strokeWidth="0.9">
          <rect x="80" y="80" width="240" height="240" />
          <rect x="80" y="80" width="240" height="240" transform="rotate(45 200 200)" />
          <circle cx="200" cy="200" r="170" strokeDasharray="4 6" />
          <circle cx="200" cy="200" r="118" />
        </g>
      </svg>
    </AbsoluteFill>
  );
};

// Scene 1: Hook — "Create a Quran Video in 3 Easy Steps" (0.0s – 3.7s, 112 frames)
const SceneCreateIntro: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const iconSpring = spring({ frame: frame - 3, fps, config: { damping: 14, stiffness: 110 } });
  const titleSpring = spring({ frame: frame - 16, fps, config: { damping: 16, stiffness: 120 } });
  const subSpring = spring({ frame: frame - 30, fps, config: { damping: 18, stiffness: 110 } });
  const fadeOut = interpolate(frame, [96, 112], [1, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  return (
    <AbsoluteFill
      style={{
        alignItems: "center",
        justifyContent: "center",
        padding: "0 76px",
        opacity: fadeOut,
      }}
    >
      <div
        style={{
          width: 230,
          height: 230,
          borderRadius: 56,
          overflow: "hidden",
          boxShadow:
            "0 28px 84px rgba(0,0,0,0.65), 0 0 0 2.5px rgba(232, 201, 135, 0.4)",
          marginBottom: 44,
          opacity: iconSpring,
          transform: `scale(${interpolate(iconSpring, [0, 1], [0.7, 1])})`,
        }}
      >
        <Img
          src={staticFile("app-icon.png")}
          style={{ width: "100%", height: "100%", objectFit: "cover" }}
        />
      </div>

      <div
        style={{
          padding: "11px 26px",
          borderRadius: 999,
          backgroundColor: "rgba(232, 201, 135, 0.14)",
          border: `1.5px solid rgba(232, 201, 135, 0.38)`,
          color: THEME.goldBright,
          fontFamily: THEME.fontSans,
          fontSize: 25,
          fontWeight: 700,
          letterSpacing: 2.4,
          textTransform: "uppercase",
          marginBottom: 24,
          opacity: titleSpring,
        }}
      >
        Video Quran Studio
      </div>

      <div
        style={{
          fontFamily: THEME.fontSans,
          fontSize: 72,
          fontWeight: 800,
          color: THEME.cream,
          textAlign: "center",
          lineHeight: 1.12,
          letterSpacing: -1.8,
          opacity: titleSpring,
          transform: `translateY(${interpolate(titleSpring, [0, 1], [28, 0])}px)`,
        }}
      >
        Create a Quran Video in{" "}
        <span style={{ color: THEME.goldBright }}>3 Easy Steps</span>
      </div>

      <div
        style={{
          fontFamily: THEME.fontSans,
          fontSize: 34,
          color: THEME.textSecondary,
          textAlign: "center",
          marginTop: 22,
          opacity: subSpring,
        }}
      >
        No editing skills needed — ready in seconds
      </div>

      <div style={{ marginTop: 44, opacity: subSpring }}>
        <Waveform bars={9} height={44} barWidth={7} gap={9} />
      </div>
    </AbsoluteFill>
  );
};

// Scene 2: Step 1 — Tap Any Ayah & Hit "Share as Video" (3.5s – 9.8s, 190 frames)
const SceneStep1PickAyah: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const enter = spring({ frame, fps, config: { damping: 16, stiffness: 105 } });
  const phoneSpring = spring({ frame: frame - 6, fps, config: { damping: 15, stiffness: 95 } });
  const fadeOut = interpolate(frame, [174, 190], [1, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  // Animated selection pulse on Ayah 113:1 around frame 38, then "Share as Video" button tap around frame 108
  const isSelected = frame >= 34;
  const isButtonPressed = frame >= 108;
  const pressSpring = spring({
    frame: frame - 108,
    fps,
    config: { damping: 12, stiffness: 180 },
  });

  const ayahs = [
    {
      num: "113:1",
      ar: "قُلْ أَعُوذُ بِرَبِّ ٱلْفَلَقِ ١",
      en: "Say, “I seek refuge in the Lord of daybreak”",
    },
    {
      num: "113:2",
      ar: "مِن شَرِّ مَا خَلَقَ ٢",
      en: "From the evil of that which He created",
    },
    {
      num: "113:3",
      ar: "وَمِن شَرِّ غَاسِقٍ إِذَا وَقَبَ ٣",
      en: "And from the evil of darkness when it settles",
    },
  ];

  return (
    <AbsoluteFill
      style={{
        alignItems: "center",
        justifyContent: "flex-start",
        paddingTop: 130,
        opacity: enter * fadeOut,
      }}
    >
      <div
        style={{
          padding: "11px 28px",
          borderRadius: 999,
          backgroundColor: "rgba(64, 138, 224, 0.18)",
          border: "1.5px solid rgba(111, 211, 193, 0.4)",
          color: THEME.bannerTeal,
          fontFamily: THEME.fontSans,
          fontSize: 26,
          fontWeight: 800,
          letterSpacing: 2.4,
          textTransform: "uppercase",
          marginBottom: 20,
        }}
      >
        Step 1 of 3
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
          padding: "0 60px",
          marginBottom: 40,
        }}
      >
        Select any <span style={{ color: THEME.goldBright }}>Ayah</span> & tap
        Share
      </div>

      <div
        style={{
          transform: `translateY(${interpolate(phoneSpring, [0, 1], [120, 0])}px) scale(${interpolate(phoneSpring, [0, 1], [0.9, 1])})`,
          opacity: phoneSpring,
        }}
      >
        <PhoneFrame width={580} height={1190}>
          <div
            style={{
              width: "100%",
              height: "100%",
              backgroundColor: "#0D131D",
              display: "flex",
              flexDirection: "column",
              justifyContent: "space-between",
              paddingTop: 72,
              paddingBottom: 38,
            }}
          >
            <div>
              {/* Surah Header */}
              <div
                style={{
                  margin: "0 24px 18px",
                  borderRadius: 22,
                  padding: "18px 24px",
                  background:
                    "linear-gradient(135deg, rgba(22, 48, 86, 0.85) 0%, rgba(13, 28, 52, 0.95) 100%)",
                  border: "1.5px solid rgba(111, 211, 193, 0.28)",
                  display: "flex",
                  justifyContent: "space-between",
                  alignItems: "center",
                }}
              >
                <div>
                  <div
                    style={{
                      fontFamily: THEME.fontSans,
                      fontSize: 26,
                      fontWeight: 800,
                      color: THEME.cream,
                    }}
                  >
                    Surah Al-Falaq
                  </div>
                  <div
                    style={{
                      fontFamily: THEME.fontSans,
                      fontSize: 18,
                      color: THEME.bannerTeal,
                      marginTop: 4,
                    }}
                  >
                    Meccan · 5 Ayahs · Juz 30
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
                  الفلق
                </div>
              </div>

              {/* Ayah Bands — first 2 ayahs get selected */}
              {ayahs.map((a, idx) => {
                const selected = isSelected && idx < 2;
                return (
                  <div
                    key={a.num}
                    style={{
                      padding: "22px 30px",
                      backgroundColor: selected
                        ? "rgba(28, 156, 123, 0.2)"
                        : idx % 2 === 1
                        ? "rgba(255,255,255,0.035)"
                        : "transparent",
                      borderTop: "1px solid rgba(255,255,255,0.06)",
                      position: "relative",
                    }}
                  >
                    {selected && (
                      <div
                        style={{
                          position: "absolute",
                          left: 0,
                          top: 0,
                          bottom: 0,
                          width: 5,
                          backgroundColor: THEME.goldBright,
                        }}
                      />
                    )}
                    <div
                      style={{
                        display: "flex",
                        justifyContent: "space-between",
                        marginBottom: 10,
                      }}
                    >
                      <span
                        style={{
                          fontFamily: THEME.fontSans,
                          fontSize: 18,
                          fontWeight: 700,
                          color: selected ? THEME.goldBright : THEME.textSecondary,
                        }}
                      >
                        {a.num}
                      </span>
                      {selected && (
                        <span
                          style={{
                            fontFamily: THEME.fontSans,
                            fontSize: 16,
                            fontWeight: 700,
                            color: THEME.bannerTeal,
                          }}
                        >
                          ✓ Selected
                        </span>
                      )}
                    </div>
                    <div
                      dir="rtl"
                      style={{
                        fontFamily: THEME.fontArabic,
                        fontSize: 44,
                        lineHeight: 1.6,
                        color: selected ? THEME.cream : "rgba(244,247,246,0.7)",
                        marginBottom: 8,
                      }}
                    >
                      {a.ar}
                    </div>
                    <div
                      style={{
                        fontFamily: THEME.fontSans,
                        fontSize: 20,
                        color: selected ? "rgba(246,244,238,0.9)" : THEME.textSecondary,
                      }}
                    >
                      {a.en}
                    </div>
                  </div>
                );
              })}
            </div>

            {/* Bottom Action Bar highlighting "Share as Video" */}
            <div style={{ padding: "0 24px", display: "flex", gap: 14 }}>
              <div
                style={{
                  flex: 1,
                  padding: "20px 16px",
                  borderRadius: 18,
                  backgroundColor: "rgba(255,255,255,0.08)",
                  border: "1px solid rgba(255,255,255,0.12)",
                  textAlign: "center",
                  fontFamily: THEME.fontSans,
                  fontSize: 22,
                  fontWeight: 700,
                  color: THEME.cream,
                }}
              >
                Share as Image
              </div>
              <div
                style={{
                  flex: 1,
                  padding: "20px 16px",
                  borderRadius: 18,
                  background: `linear-gradient(135deg, ${THEME.emerald} 0%, #168567 100%)`,
                  border: isButtonPressed
                    ? `2.5px solid ${THEME.goldBright}`
                    : "1.5px solid rgba(111, 211, 193, 0.5)",
                  boxShadow: isButtonPressed
                    ? "0 0 32px rgba(246, 217, 107, 0.55)"
                    : "0 8px 24px rgba(14, 90, 71, 0.4)",
                  textAlign: "center",
                  fontFamily: THEME.fontSans,
                  fontSize: 22,
                  fontWeight: 800,
                  color: THEME.cream,
                  transform: isButtonPressed
                    ? `scale(${interpolate(pressSpring, [0, 1], [0.94, 1.05])})`
                    : "scale(1)",
                }}
              >
                ▶ Share as Video
              </div>
            </div>
          </div>
        </PhoneFrame>
      </div>
    </AbsoluteFill>
  );
};

// Scene 3: Step 2 — Customize Background, Theme, Reciter & Language (9.6s – 17.4s, 234 frames)
const STUDIO_THEMES = [
  {
    name: "Midnight Sapphire",
    bg: "linear-gradient(155deg, #16325C 0%, #0C1A33 60%, #070E1C 100%)",
    swatch: "#265599",
    reciter: "Sheikh Abdur-Rahman As-Sudais",
    lang: "English",
  },
  {
    name: "Obsidian Emerald",
    bg: "linear-gradient(155deg, #0D4B3B 0%, #07221B 60%, #05110E 100%)",
    swatch: "#0E5A47",
    reciter: "Sheikh Mishary Alafasy",
    lang: "اردو · Urdu",
  },
  {
    name: "Warm Desert Gold",
    bg: "linear-gradient(155deg, #4B3519 0%, #24190C 60%, #120C06 100%)",
    swatch: "#9E7032",
    reciter: "Sheikh Saud Al-Shuraim",
    lang: "മലയാളം · Malayalam",
  },
  {
    name: "Royal Dusk",
    bg: "linear-gradient(155deg, #321E4D 0%, #190E29 60%, #0C0714 100%)",
    swatch: "#633D99",
    reciter: "Sheikh Yasser Al-Dosari",
    lang: "Türkçe · Turkish",
  },
];

const SceneStep2Customize: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const enter = spring({ frame, fps, config: { damping: 16, stiffness: 105 } });
  const fadeOut = interpolate(frame, [218, 234], [1, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  // Cycle cleanly through all 4 studio themes!
  const idx = Math.min(3, Math.floor(frame / 56));
  const current = STUDIO_THEMES[idx];

  return (
    <AbsoluteFill
      style={{
        alignItems: "center",
        justifyContent: "center",
        padding: "0 60px",
        opacity: enter * fadeOut,
      }}
    >
      <div
        style={{
          padding: "11px 28px",
          borderRadius: 999,
          backgroundColor: "rgba(232, 201, 135, 0.14)",
          border: `1.5px solid rgba(232, 201, 135, 0.38)`,
          color: THEME.goldBright,
          fontFamily: THEME.fontSans,
          fontSize: 26,
          fontWeight: 800,
          letterSpacing: 2.4,
          textTransform: "uppercase",
          marginBottom: 20,
        }}
      >
        Step 2 of 3
      </div>

      <div
        style={{
          fontFamily: THEME.fontSans,
          fontSize: 62,
          fontWeight: 800,
          color: THEME.cream,
          textAlign: "center",
          lineHeight: 1.12,
          letterSpacing: -1.5,
          marginBottom: 42,
        }}
      >
        Pick your <span style={{ color: THEME.goldBright }}>theme</span>, Qari
        & language
      </div>

      {/* Live Preview Video Card */}
      <div
        style={{
          width: 820,
          borderRadius: 44,
          background: current.bg,
          border: `2px solid rgba(232, 201, 135, 0.38)`,
          boxShadow: "0 36px 90px rgba(0, 0, 0, 0.65)",
          padding: "56px 50px",
          display: "flex",
          flexDirection: "column",
          alignItems: "center",
          gap: 28,
        }}
      >
        <div
          style={{
            fontFamily: THEME.fontSans,
            fontSize: 22,
            fontWeight: 700,
            color: THEME.gold,
            letterSpacing: 2,
            textTransform: "uppercase",
          }}
        >
          Surah Al-Falaq · 113:1–2
        </div>

        <div
          dir="rtl"
          style={{
            fontFamily: THEME.fontArabic,
            fontSize: 60,
            lineHeight: 1.7,
            color: THEME.cream,
            textAlign: "center",
            textShadow: "0 4px 24px rgba(0,0,0,0.45)",
          }}
        >
          قُلْ أَعُوذُ بِرَبِّ ٱلْفَلَقِ ١ مِن شَرِّ مَا خَلَقَ ٢
        </div>

        <div
          style={{
            fontFamily: THEME.fontSerif,
            fontSize: 30,
            lineHeight: 1.45,
            color: "rgba(246, 244, 238, 0.9)",
            textAlign: "center",
          }}
        >
          “Say, I seek refuge in the Lord of daybreak, from the evil of that
          which He created.”
        </div>

        <Waveform bars={9} height={38} barWidth={6} gap={8} />
      </div>

      {/* Live Customization Controls Panel */}
      <div
        style={{
          width: 820,
          marginTop: 34,
          borderRadius: 34,
          backgroundColor: "rgba(13, 21, 36, 0.92)",
          border: "1.5px solid rgba(255,255,255,0.12)",
          padding: "30px 36px",
          display: "flex",
          flexDirection: "column",
          gap: 24,
        }}
      >
        {/* Background Swatch Row */}
        <div
          style={{
            display: "flex",
            alignItems: "center",
            justifyContent: "space-between",
          }}
        >
          <span
            style={{
              fontFamily: THEME.fontSans,
              fontSize: 24,
              fontWeight: 700,
              color: THEME.textSecondary,
            }}
          >
            Backdrop
          </span>
          <div style={{ display: "flex", alignItems: "center", gap: 16 }}>
            {STUDIO_THEMES.map((t, i) => (
              <div
                key={t.name}
                style={{
                  width: i === idx ? 44 : 34,
                  height: i === idx ? 44 : 34,
                  borderRadius: "50%",
                  backgroundColor: t.swatch,
                  border:
                    i === idx
                      ? `3px solid ${THEME.goldBright}`
                      : "2px solid rgba(255,255,255,0.28)",
                  boxShadow:
                    i === idx ? `0 0 18px ${THEME.goldBright}` : "none",
                }}
              />
            ))}
            <span
              style={{
                fontFamily: THEME.fontSans,
                fontSize: 23,
                fontWeight: 700,
                color: THEME.cream,
                minWidth: 210,
                textAlign: "right",
              }}
            >
              {current.name}
            </span>
          </div>
        </div>

        {/* Reciter & Language Row */}
        <div style={{ display: "flex", gap: 18 }}>
          <div
            style={{
              flex: 1,
              padding: "18px 22px",
              borderRadius: 20,
              backgroundColor: "rgba(255,255,255,0.06)",
              border: "1px solid rgba(111, 211, 193, 0.25)",
            }}
          >
            <div
              style={{
                fontFamily: THEME.fontSans,
                fontSize: 17,
                fontWeight: 700,
                color: THEME.bannerTeal,
                textTransform: "uppercase",
                letterSpacing: 1.2,
              }}
            >
              Reciter
            </div>
            <div
              style={{
                fontFamily: THEME.fontSans,
                fontSize: 24,
                fontWeight: 700,
                color: THEME.cream,
                marginTop: 6,
              }}
            >
              {current.reciter}
            </div>
          </div>

          <div
            style={{
              flex: 1,
              padding: "18px 22px",
              borderRadius: 20,
              backgroundColor: "rgba(255,255,255,0.06)",
              border: "1px solid rgba(232, 201, 135, 0.25)",
            }}
          >
            <div
              style={{
                fontFamily: THEME.fontSans,
                fontSize: 17,
                fontWeight: 700,
                color: THEME.gold,
                textTransform: "uppercase",
                letterSpacing: 1.2,
              }}
            >
              Translation
            </div>
            <div
              style={{
                fontFamily: THEME.fontSans,
                fontSize: 24,
                fontWeight: 700,
                color: THEME.cream,
                marginTop: 6,
              }}
            >
              {current.lang}
            </div>
          </div>
        </div>
      </div>
    </AbsoluteFill>
  );
};

// Scene 4: Step 3 — Export & Share Everywhere in One Tap (17.1s – 23.0s, 178 frames)
const SceneStep3Export: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const enter = spring({ frame, fps, config: { damping: 16, stiffness: 105 } });
  const fadeOut = interpolate(frame, [162, 178], [1, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  const progress = interpolate(frame, [10, 74], [0, 100], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });
  const done = frame >= 76;
  const doneSpring = spring({ frame: frame - 76, fps, config: { damping: 12, stiffness: 150 } });

  const radius = 110;
  const circumference = 2 * Math.PI * radius;
  const dashOffset = circumference * (1 - progress / 100);

  const platforms = [
    "Instagram Reels",
    "WhatsApp Status",
    "YouTube Shorts",
    "TikTok",
  ];

  return (
    <AbsoluteFill
      style={{
        alignItems: "center",
        justifyContent: "center",
        padding: "0 68px",
        opacity: enter * fadeOut,
      }}
    >
      <div
        style={{
          padding: "11px 28px",
          borderRadius: 999,
          backgroundColor: "rgba(28, 156, 123, 0.18)",
          border: `1.5px solid rgba(111, 211, 193, 0.4)`,
          color: THEME.bannerTeal,
          fontFamily: THEME.fontSans,
          fontSize: 26,
          fontWeight: 800,
          letterSpacing: 2.4,
          textTransform: "uppercase",
          marginBottom: 20,
        }}
      >
        Step 3 of 3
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
          marginBottom: 56,
        }}
      >
        Export & share <span style={{ color: THEME.bannerTeal }}>anywhere</span>
      </div>

      {/* Animated Export Progress Ring -> Checkmark */}
      <div
        style={{
          position: "relative",
          width: 260,
          height: 260,
          marginBottom: 46,
          transform: done
            ? `scale(${interpolate(doneSpring, [0, 1], [0.92, 1.06])})`
            : "scale(1)",
        }}
      >
        <svg width={260} height={260} viewBox="0 0 260 260">
          <circle
            cx={130}
            cy={130}
            r={radius}
            fill="rgba(14, 90, 71, 0.16)"
            stroke="rgba(255,255,255,0.1)"
            strokeWidth={14}
          />
          <circle
            cx={130}
            cy={130}
            r={radius}
            fill="none"
            stroke={done ? THEME.bannerTeal : THEME.goldBright}
            strokeWidth={14}
            strokeLinecap="round"
            strokeDasharray={circumference}
            strokeDashoffset={dashOffset}
            transform="rotate(-90 130 130)"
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
          <span
            style={{
              fontSize: done ? 82 : 56,
              fontWeight: 800,
              color: done ? THEME.bannerTeal : THEME.cream,
            }}
          >
            {done ? "✓" : `${Math.round(progress)}%`}
          </span>
          {!done && (
            <span style={{ fontSize: 22, color: THEME.textSecondary, marginTop: 4 }}>
              Rendering HD
            </span>
          )}
        </div>
      </div>

      <div
        style={{
          fontFamily: THEME.fontSans,
          fontSize: 38,
          fontWeight: 800,
          color: done ? THEME.goldBright : THEME.cream,
          textAlign: "center",
          marginBottom: 44,
        }}
      >
        {done ? "Saved to My Videos — Ready to Share!" : "Creating your Quran Reel..."}
      </div>

      {/* Share destination pills */}
      <div
        style={{
          display: "flex",
          flexWrap: "wrap",
          justifyContent: "center",
          gap: 18,
          maxWidth: 820,
        }}
      >
        {platforms.map((p, i) => {
          const s = spring({
            frame: frame - 78 - i * 6,
            fps,
            config: { damping: 14, stiffness: 130 },
          });
          return (
            <div
              key={p}
              style={{
                padding: "18px 34px",
                borderRadius: 999,
                backgroundColor: "rgba(255,255,255,0.08)",
                border: `1.5px solid ${i % 2 === 0 ? THEME.stroke : THEME.strokeSubtle}`,
                color: THEME.cream,
                fontFamily: THEME.fontSans,
                fontSize: 27,
                fontWeight: 700,
                opacity: s,
                transform: `translateY(${interpolate(s, [0, 1], [22, 0])}px)`,
              }}
            >
              ↗ {p}
            </div>
          );
        })}
      </div>
    </AbsoluteFill>
  );
};

export const VideoQuranCreateReelPromo: React.FC = () => {
  return (
    <AbsoluteFill>
      <style>{FONT_CSS}</style>
      <SapphireBackground />

      {/* Complete Surah Al-Falaq (113.mp3, 0.00s – 25.65s) by Sheikh Abdur-Rahman As-Sudais */}
      <Audio
        src={staticFile("sudais_113.mp3")}
        startFrom={0}
        volume={(f) =>
          interpolate(f, [0, 12, 748, 770], [0, 0.94, 0.94, 0], {
            extrapolateLeft: "clamp",
            extrapolateRight: "clamp",
          })
        }
      />

      {/* Scene 1: Hook (0.0s – 3.73s) */}
      <Sequence from={0} durationInFrames={112}>
        <SceneCreateIntro />
      </Sequence>

      {/* Scene 2: Step 1 — Pick Any Ayah & Tap Share as Video (3.50s – 9.83s) */}
      <Sequence from={105} durationInFrames={190}>
        <SceneStep1PickAyah />
      </Sequence>

      {/* Scene 3: Step 2 — Pick Theme, Backdrop, Reciter & Language (9.60s – 17.40s) */}
      <Sequence from={288} durationInFrames={234}>
        <SceneStep2Customize />
      </Sequence>

      {/* Scene 4: Step 3 — Export & Share Everywhere (17.10s – 23.03s) */}
      <Sequence from={513} durationInFrames={178}>
        <SceneStep3Export />
      </Sequence>

      {/* Scene 5: Closing QR Code + Ar-Ra'd 13:28 + Full URL (22.70s – 28.00s) */}
      <Sequence from={681} durationInFrames={159}>
        <SceneOutro />
      </Sequence>
    </AbsoluteFill>
  );
};
