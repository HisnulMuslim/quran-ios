//
//  QiblaView.swift
//  SalahTimes
//

import CoreLocation
import Observation
import SwiftUI
import UIKit

@Observable
final class CompassHeadingManager: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    var headingDegrees: Double = 0
    var hasHeading: Bool = CLLocationManager.headingAvailable()
    var isActive = false

    override init() {
        super.init()
        manager.delegate = self
        manager.headingFilter = 1
    }

    func start() {
        guard CLLocationManager.headingAvailable() else {
            hasHeading = false
            return
        }
        hasHeading = true
        isActive = true
        manager.startUpdatingHeading()
    }

    func stop() {
        isActive = false
        manager.stopUpdatingHeading()
    }

    func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        let raw = newHeading.trueHeading >= 0 ? newHeading.trueHeading : newHeading.magneticHeading
        guard raw >= 0 else { return }
        let delta = QiblaCalculator.shortestAngleDelta(from: headingDegrees, to: raw)
        let smoothed = ((headingDegrees + delta * 0.25).truncatingRemainder(dividingBy: 360.0) + 360.0)
            .truncatingRemainder(dividingBy: 360.0)
        headingDegrees = smoothed
    }
}

struct QiblaView: View {
    @Environment(\.colorScheme) private var colorScheme
    let store: PrayerSettingsStore

    @State private var headingManager = CompassHeadingManager()
    @State private var rotationEnabled = true
    @State private var wasAligned = false

    var body: some View {
        let colors = SalahColors.forTheme(store.settings.widgetTheme)
        let settings = store.settings
        let qiblaBearing = QiblaCalculator.bearingDegrees(
            latitude: settings.latitude,
            longitude: settings.longitude
        )

        let hasSensor = headingManager.hasHeading
        let effectiveAzimuth = (rotationEnabled && hasSensor) ? headingManager.headingDegrees : 0
        let isAligned = rotationEnabled && hasSensor &&
            QiblaCalculator.isAlignedWithQibla(deviceHeadingDeg: effectiveAzimuth, qiblaBearingDeg: qiblaBearing)

        let ringColor = isAligned ? colors.primary : colors.onBackground.opacity(0.88)
        let northColor = Color(hex: 0xE09F8F)
        let goldColor = Color(hex: 0xD9B24C)

        let labelN = store.localized("compass_n")
        let labelE = store.localized("compass_e")
        let labelS = store.localized("compass_s")
        let labelW = store.localized("compass_w")

        GeometryReader { proxy in
            let dialSize = min(
                290,
                max(210, proxy.size.width - 48),
                max(210, proxy.size.height - 190)
            )

            VStack {
                // Top Toggle
                Toggle(isOn: Binding(
                    get: { rotationEnabled && hasSensor },
                    set: { newValue in
                        rotationEnabled = newValue
                        if newValue { headingManager.start() } else { headingManager.stop() }
                    }
                )) {
                    Text(store.localized("qibla_enable_rotation"))
                        .font(.headline.weight(.regular))
                        .foregroundStyle(colors.onBackground)
                }
                .disabled(!hasSensor)
                .fixedSize()
                .padding(.top, 12)

                Spacer()

                // Center Compass Dial
                VStack(spacing: 12) {
                    ZStack {
                        Canvas { ctx, size in
                            let cx = size.width / 2
                            let cy = size.height / 2
                            let radius = min(size.width, size.height) * 0.39
                            let strokeWidth: CGFloat = 9

                            ctx.translateBy(x: cx, y: cy)
                            ctx.rotate(by: .degrees(-effectiveAzimuth))
                            ctx.translateBy(x: -cx, y: -cy)

                            // Outer Ring
                            let ringRect = CGRect(x: cx - radius, y: cy - radius, width: radius * 2, height: radius * 2)
                            ctx.stroke(Path(ellipseIn: ringRect), with: .color(ringColor), lineWidth: strokeWidth)

                            // North Pointer Triangle at 0°
                            var northTri = Path()
                            northTri.move(to: CGPoint(x: cx, y: cy - radius - strokeWidth * 1.45))
                            northTri.addLine(to: CGPoint(x: cx - 10, y: cy - radius - strokeWidth * 0.25))
                            northTri.addLine(to: CGPoint(x: cx + 10, y: cy - radius - strokeWidth * 0.25))
                            northTri.closeSubpath()
                            ctx.fill(northTri, with: .color(northColor))

                            // Cardinal Letters inside Ring
                            let textRadius = radius - 26
                            let cardinals: [(String, Double, Color)] = [
                                (labelN, 0, northColor),
                                (labelE, 90, colors.onBackground),
                                (labelS, 180, colors.onBackground),
                                (labelW, 270, colors.onBackground)
                            ]
                            for (label, deg, c) in cardinals {
                                let rad = (deg - 90) * .pi / 180.0
                                let pt = CGPoint(x: cx + cos(rad) * textRadius, y: cy + sin(rad) * textRadius)
                                let text = Text(label).font(.system(size: 20, weight: .bold)).foregroundColor(c)
                                ctx.draw(text, at: pt, anchor: .center)
                            }

                            // Qibla Tick on Outer Ring
                            let qRad = (qiblaBearing - 90) * .pi / 180.0
                            let tickStart = CGPoint(
                                x: cx + cos(qRad) * (radius + strokeWidth * 0.45),
                                y: cy + sin(qRad) * (radius + strokeWidth * 0.45)
                            )
                            let tickEnd = CGPoint(
                                x: cx + cos(qRad) * (radius + strokeWidth * 1.15),
                                y: cy + sin(qRad) * (radius + strokeWidth * 1.15)
                            )
                            var tickPath = Path()
                            tickPath.move(to: tickStart)
                            tickPath.addLine(to: tickEnd)
                            ctx.stroke(
                                tickPath,
                                with: .color(isAligned ? colors.primary : goldColor),
                                style: StrokeStyle(lineWidth: 3, lineCap: .round)
                            )

                            // Upright 3D Isometric Kaaba on Outer Rim
                            let markerDist = radius + 28
                            let kx = cx + cos(qRad) * markerDist
                            let ky = cy + sin(qRad) * markerDist

                            ctx.translateBy(x: kx, y: ky)
                            ctx.rotate(by: .degrees(effectiveAzimuth))
                            drawIsometricKaaba(
                                ctx: &ctx,
                                size: 28,
                                outlineColor: isAligned ? colors.primary : colors.onBackground,
                                goldColor: goldColor
                            )
                        }
                        .frame(width: dialSize, height: dialSize)

                        VStack(spacing: 4) {
                            Text("\(Int(qiblaBearing.rounded()))°")
                                .font(.system(size: 36, weight: .light))
                                .foregroundStyle(isAligned ? colors.primary : colors.onBackground)
                            if isAligned {
                                Text(store.localized("qibla_aligned"))
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(colors.primary)
                            }
                        }
                    }

                    Text(store.localizedFormat("qibla_bearing_from_north", Int(qiblaBearing.rounded())))
                        .font(.subheadline)
                        .foregroundStyle(colors.onSurfaceVariant)
                }

                Spacer()

                Text(hasSensor ? store.localized("qibla_compass_warning") : store.localized("qibla_no_sensor"))
                    .font(.caption)
                    .foregroundStyle(colors.onSurfaceVariant)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 12)
            }
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(colors.background)
        .onAppear {
            if rotationEnabled { headingManager.start() }
        }
        .onDisappear {
            headingManager.stop()
        }
        .onChange(of: isAligned) { _, aligned in
            if aligned && !wasAligned {
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            }
            wasAligned = aligned
        }
    }

    private func drawIsometricKaaba(
        ctx: inout GraphicsContext,
        size: CGFloat,
        outlineColor: Color,
        goldColor: Color
    ) {
        let rx = size * 0.48
        let ry = size * 0.25
        let h = size * 0.54

        let top = CGPoint(x: 0, y: -h * 0.55 - ry)
        let leftTop = CGPoint(x: -rx, y: -h * 0.55)
        let rightTop = CGPoint(x: rx, y: -h * 0.55)
        let frontTop = CGPoint(x: 0, y: -h * 0.55 + ry)

        let leftBottom = CGPoint(x: leftTop.x, y: leftTop.y + h)
        let rightBottom = CGPoint(x: rightTop.x, y: rightTop.y + h)
        let frontBottom = CGPoint(x: frontTop.x, y: frontTop.y + h)

        var roof = Path()
        roof.move(to: top)
        roof.addLine(to: rightTop)
        roof.addLine(to: frontTop)
        roof.addLine(to: leftTop)
        roof.closeSubpath()
        ctx.fill(roof, with: .color(Color(hex: 0x42454E)))

        var leftFace = Path()
        leftFace.move(to: leftTop)
        leftFace.addLine(to: frontTop)
        leftFace.addLine(to: frontBottom)
        leftFace.addLine(to: leftBottom)
        leftFace.closeSubpath()
        ctx.fill(leftFace, with: .color(Color(hex: 0x1A1B20)))

        var rightFace = Path()
        rightFace.move(to: frontTop)
        rightFace.addLine(to: rightTop)
        rightFace.addLine(to: rightBottom)
        rightFace.addLine(to: frontBottom)
        rightFace.closeSubpath()
        ctx.fill(rightFace, with: .color(Color(hex: 0x282A31)))

        // Golden Kiswah Hizam band
        let bandY = h * 0.28
        let bandStroke = size * 0.095
        var band = Path()
        band.move(to: CGPoint(x: leftTop.x, y: leftTop.y + bandY))
        band.addLine(to: CGPoint(x: frontTop.x, y: frontTop.y + bandY))
        band.addLine(to: CGPoint(x: rightTop.x, y: rightTop.y + bandY))
        ctx.stroke(band, with: .color(goldColor), lineWidth: bandStroke)

        // Golden Kaaba door on right face
        func pt(_ u: CGFloat, _ v: CGFloat) -> CGPoint {
            CGPoint(
                x: frontTop.x + (rightTop.x - frontTop.x) * u,
                y: frontTop.y + (rightTop.y - frontTop.y) * u + h * v
            )
        }
        var door = Path()
        door.move(to: pt(0.42, 0.48))
        door.addLine(to: pt(0.68, 0.48))
        door.addLine(to: pt(0.68, 0.88))
        door.addLine(to: pt(0.42, 0.88))
        door.closeSubpath()
        ctx.fill(door, with: .color(goldColor))

        var border = Path()
        border.move(to: top)
        border.addLine(to: rightTop)
        border.addLine(to: rightBottom)
        border.addLine(to: frontBottom)
        border.addLine(to: leftBottom)
        border.addLine(to: leftTop)
        border.closeSubpath()
        ctx.stroke(
            border,
            with: .color(outlineColor.opacity(0.85)),
            style: StrokeStyle(lineWidth: 1.4, lineJoin: .round)
        )
    }
}
