import React from "react";
import { THEME } from "../theme";

interface PhoneFrameProps {
  children: React.ReactNode;
  width?: number;
  height?: number;
}

export const PhoneFrame: React.FC<PhoneFrameProps> = ({
  children,
  width = 560,
  height = 1140,
}) => {
  return (
    <div
      style={{
        width,
        height,
        borderRadius: 68,
        padding: 14,
        background:
          "linear-gradient(145deg, #3A4440 0%, #161C1A 45%, #2B332F 100%)",
        boxShadow:
          "0 45px 110px rgba(0, 0, 0, 0.72), 0 0 0 1.5px rgba(232, 201, 135, 0.25), inset 0 0 0 2px rgba(255,255,255,0.06)",
        position: "relative",
        display: "flex",
        flexDirection: "column",
      }}
    >
      {/* Inner screen */}
      <div
        style={{
          flex: 1,
          borderRadius: 56,
          overflow: "hidden",
          position: "relative",
          backgroundColor: THEME.bgDeep,
          border: "1px solid rgba(255,255,255,0.08)",
        }}
      >
        {/* Dynamic Island */}
        <div
          style={{
            position: "absolute",
            top: 16,
            left: "50%",
            marginLeft: -72,
            width: 144,
            height: 36,
            borderRadius: 20,
            backgroundColor: "#000000",
            zIndex: 20,
            boxShadow: "0 2px 10px rgba(0,0,0,0.4)",
          }}
        />
        {children}
      </div>
    </div>
  );
};
