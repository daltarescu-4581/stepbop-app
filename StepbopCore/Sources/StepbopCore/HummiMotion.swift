import Foundation

/// Hummi's pose. Distances are in points at a 160 pt Hummi (scale linearly); angles in degrees.
/// Negative `dy` is up. Transform and opacity only, per the motion spec.
public struct HummiPose: Equatable, Sendable {
    public var dx: Double = 0
    public var dy: Double = 0
    public var bodyRotation: Double = 0
    public var wingRotation: Double = 0
    public var headRotation: Double = 0
    public var sparkleOpacity: Double = 0
    public var sparkleScale: Double = 0.6

    public init(dx: Double = 0, dy: Double = 0, bodyRotation: Double = 0, wingRotation: Double = 0,
                headRotation: Double = 0, sparkleOpacity: Double = 0, sparkleScale: Double = 0.6) {
        self.dx = dx
        self.dy = dy
        self.bodyRotation = bodyRotation
        self.wingRotation = wingRotation
        self.headRotation = headRotation
        self.sparkleOpacity = sparkleOpacity
        self.sparkleScale = sparkleScale
    }

    public static let rest = HummiPose()
}

/// CSS-style cubic-bezier easing.
public struct CubicBezier: Sendable {
    let x1, y1, x2, y2: Double
    public init(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double) {
        self.x1 = x1; self.y1 = y1; self.x2 = x2; self.y2 = y2
    }

    public func callAsFunction(_ x: Double) -> Double {
        let x = min(max(x, 0), 1)
        var t = x
        for _ in 0..<8 {
            let err = sample(t, x1, x2) - x
            let d = slope(t, x1, x2)
            if abs(err) < 1e-6 || abs(d) < 1e-6 { break }
            t -= err / d
        }
        t = min(max(t, 0), 1)
        return sample(t, y1, y2)
    }

    private func sample(_ t: Double, _ a: Double, _ b: Double) -> Double {
        let u = 1 - t
        return 3 * u * u * t * a + 3 * u * t * t * b + t * t * t
    }

    private func slope(_ t: Double, _ a: Double, _ b: Double) -> Double {
        let u = 1 - t
        return 3 * u * u * a + 6 * u * t * (b - a) + 3 * t * t * (1 - b)
    }

    public static let easeOutTo = CubicBezier(0.22, 1, 0.32, 1)
    public static let easeBack = CubicBezier(0.4, 0, 0.7, 1)
    public static let hopUp = CubicBezier(0.22, 1, 0.36, 1)
}

public enum HummiMotion {
    /// One move on one beat.
    struct Move {
        var dx = 0.0, dy = 0.0, wing = 0.0, head = 0.0
        static let none = Move()
    }

    /// Beats 1 to 4 of a bar for each routine (motion spec table).
    static func bar(for routine: RoutineKey) -> [Move] {
        switch routine {
        case .bedtime: [Move(dy: -3), Move(wing: 6), Move(dy: -3), .none]
        case .bath: [Move(dy: -6), Move(wing: 10), Move(dy: -6), .none]
        case .hands: [Move(dy: -2, wing: 12), Move(wing: -8), Move(dy: -2, wing: 12), Move(wing: -8)]
        case .teeth: [Move(wing: 8, head: -6), Move(wing: 4, head: -3), Move(wing: 8, head: 6), Move(wing: 4, head: 3)]
        case .shoes, .dressed, .cleanup: [Move(dx: -6, dy: -4), .none, Move(dx: 6, dy: -4), .none]
        case .wake: [] // handled as a whole-bar curve
        }
    }

    /// In-song pose at `time` seconds into the song.
    public static func songPose(routine: RoutineKey, time: Double, night: Bool, reducedMotion: Bool) -> HummiPose {
        let beat = 60.0 / routine.bpm
        let barLength = beat * 4
        if reducedMotion {
            if night { return .rest }
            let phase = (time.truncatingRemainder(dividingBy: barLength)) / barLength
            return HummiPose(dy: -2 * (0.5 - 0.5 * cos(phase * 2 * .pi)))
        }
        let scale = (night && routine == .bedtime) ? 0.5 : 1.0
        var pose = HummiPose()
        if routine == .wake {
            // Stretch on 1, rest on 2 to 4: reach -14°, hold, ease back halfway on 3, home on 4.
            let b = (time.truncatingRemainder(dividingBy: barLength)) / beat
            let wing: Double
            switch b {
            case ..<0.6: wing = -14 * CubicBezier.easeOutTo(b / 0.6)
            case ..<2: wing = -14
            case ..<2.6: wing = -14 + 7 * CubicBezier.easeBack((b - 2) / 0.6)
            case ..<3: wing = -7
            case ..<3.6: wing = -7 + 7 * CubicBezier.easeBack((b - 3) / 0.6)
            default: wing = 0
            }
            pose.wingRotation = wing * scale
            return pose
        }
        let moves = bar(for: routine)
        guard !moves.isEmpty else { return pose }
        // A move rises in the last 20% of the previous beat, peaks on its beat, and settles by 75% of it.
        let beatPos = time / beat
        let k = Int(floor(beatPos))
        for candidate in [k, k + 1] where candidate >= 0 {
            let dt = beatPos - Double(candidate)
            let env: Double
            if dt >= -0.2 && dt < 0 {
                env = CubicBezier.easeOutTo((dt + 0.2) / 0.2)
            } else if dt >= 0 && dt < 0.75 {
                env = 1 - CubicBezier.easeBack(dt / 0.75)
            } else {
                continue
            }
            let m = moves[candidate % moves.count]
            pose.dx += m.dx * env * scale
            pose.dy += m.dy * env * scale
            pose.wingRotation += m.wing * env * scale
            pose.headRotation += m.head * env * scale
        }
        return pose
    }

    /// Total length of the end card motion. After this, everything is still.
    public static let endCardDuration = 1.0

    /// End card: one hop and one sparkle, under one second (motion spec "End card").
    public static func endCardPose(elapsed: Double, night: Bool, reducedMotion: Bool) -> HummiPose {
        let ms = elapsed * 1000
        var pose = HummiPose()
        if ms >= 1000 { return pose }

        if reducedMotion {
            // No hop. Sparkle fades in over 150 ms and out over 400 ms. No scale.
            pose.sparkleScale = 1
            if ms < 150 { pose.sparkleOpacity = ms / 150 }
            else if ms < 500 { pose.sparkleOpacity = 1 }
            else if ms < 900 { pose.sparkleOpacity = 1 - (ms - 500) / 400 }
            return pose
        }

        let height = night ? 10.0 : 14.0
        let tilt = night ? -4.0 : -6.0
        if ms < 220 {
            let p = CubicBezier.hopUp(ms / 220)
            pose.dy = -height * p
            pose.bodyRotation = tilt * p
        } else if ms < 520 {
            if night {
                let p = CubicBezier.easeOutTo((ms - 220) / 300)
                pose.dy = -height * (1 - p)
                pose.bodyRotation = tilt * (1 - p)
            } else if ms < 400 {
                // Land, overshooting 2 pt below rest at 400 ms.
                let p = CubicBezier(0.34, 1.3, 0.64, 1)((ms - 220) / 180)
                pose.dy = -height + (height + 2) * p
                pose.bodyRotation = tilt * (1 - min(p, 1))
            } else {
                let p = CubicBezier.easeOutTo((ms - 400) / 120)
                pose.dy = 2 * (1 - p)
            }
        }

        if night {
            // Moon-butter star, 0.7 to 1.0, fades 500 to 900 ms. Opacity is relative; the view applies 60%.
            if ms >= 360 {
                let p = CubicBezier.easeOutTo(min((ms - 360) / 160, 1))
                pose.sparkleScale = 0.7 + 0.3 * p
                pose.sparkleOpacity = ms < 500 ? p : max(0, 1 - (ms - 500) / 400)
            }
        } else if ms >= 360 {
            if ms < 520 {
                let p = CubicBezier.easeOutTo((ms - 360) / 160)
                pose.sparkleOpacity = p
                pose.sparkleScale = 0.6 + 0.5 * p
            } else if ms < 700 {
                pose.sparkleOpacity = 1
                pose.sparkleScale = 1.1 - 0.1 * CubicBezier.easeOutTo((ms - 520) / 180)
            } else if ms < 900 {
                pose.sparkleScale = 1
                pose.sparkleOpacity = 1 - (ms - 700) / 200
            }
        }
        return pose
    }
}
