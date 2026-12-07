//
//  QiblaCalculator.swift
//  SalahTimes
//

import Foundation

enum QiblaCalculator {
    private static let kaabaLatDeg = 21.422487
    private static let kaabaLonDeg = 39.826206

    /// Returns Qibla bearing in degrees clockwise from True North in [0.0, 360.0).
    static func bearingDegrees(latitude: Double, longitude: Double) -> Double {
        let lat1 = latitude * .pi / 180.0
        let lat2 = kaabaLatDeg * .pi / 180.0
        let dLon = (kaabaLonDeg - longitude) * .pi / 180.0

        let y = sin(dLon) * cos(lat2)
        let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(dLon)
        let rawDeg = atan2(y, x) * 180.0 / .pi
        let wrapped = rawDeg.truncatingRemainder(dividingBy: 360.0)
        return wrapped < 0 ? wrapped + 360.0 : wrapped
    }

    /// Smallest signed angular difference in degrees in (-180, 180].
    static func shortestAngleDelta(from fromDeg: Double, to toDeg: Double) -> Double {
        var diff = (toDeg - fromDeg).truncatingRemainder(dividingBy: 360.0)
        if diff > 180.0 { diff -= 360.0 }
        if diff <= -180.0 { diff += 360.0 }
        return diff
    }

    static func isAlignedWithQibla(
        deviceHeadingDeg: Double,
        qiblaBearingDeg: Double,
        toleranceDeg: Double = 5.0
    ) -> Bool {
        abs(shortestAngleDelta(from: deviceHeadingDeg, to: qiblaBearingDeg)) <= toleranceDeg
    }
}
