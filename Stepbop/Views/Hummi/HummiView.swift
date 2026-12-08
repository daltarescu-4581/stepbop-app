import SwiftUI
import StepbopCore

/// Official W9 Hummi, drawn from the brand SVG paths (`02-motion/frame-rest-day.svg`) so the wing and head
/// can move on the beat. One coral bird; night is the same bird, dimmed. The beak never opens.
struct HummiView: View {
    var pose: HummiPose = .rest
    var night: Bool = false
    /// Closed eyes: bedtime at night only ("asleep").
    var eyesClosed: Bool = false
    /// Sparkle colour multiplier: night uses 60 percent.
    var showSparkle: Bool = true

    var body: some View {
        Canvas { ctx, size in
            HummiArt.draw(in: &ctx, size: size, pose: pose, night: night, eyesClosed: eyesClosed, showSparkle: showSparkle)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

enum HummiArt {
    /// Canvas viewport in the SVG's own units. Hummi spans about x 14 to 196, y 24 to 186; the sparkle sits above the beak.
    static let viewport = CGRect(x: -6, y: -14, width: 214, height: 214)
    /// The motion spec measures amplitudes at a 160 px Hummi, which is the 200-unit master at 0.8.
    static let unitsPerSpecPoint = 1 / 0.8

    static let hopAnchor = CGPoint(x: 105, y: 162)
    static let wingJoint = CGPoint(x: 70, y: 108)
    static let headPivot = CGPoint(x: 141, y: 89)

    struct Colors {
        let tail, body, belly, wing, blush, beak, beakStroke, ink, eyeLight, legs: Color
        static let day = Colors(tail: Color(hex: 0xB8432A), body: Color(hex: 0xE2603D), belly: Color(hex: 0xFBDACD),
                                wing: Color(hex: 0xB8432A), blush: Color(hex: 0xF7B7A3), beak: Color(hex: 0xFFC94D),
                                beakStroke: Color(hex: 0xB8432A), ink: Color(hex: 0x2A2238), eyeLight: Color(hex: 0xFBF6EE),
                                legs: Color(hex: 0x2A2238))
        static let night = Colors(tail: Color(hex: 0x8E3A28), body: Color(hex: 0xC45A3C), belly: Color(hex: 0xE6C8BA),
                                  wing: Color(hex: 0x8E3A28), blush: Color(hex: 0xC98B7A), beak: Color(hex: 0xE8B44A),
                                  beakStroke: Color(hex: 0x8E3A28), ink: Color(hex: 0x2A2238), eyeLight: Color(hex: 0xFBF6EE),
                                  // Legs lightened on navy so they read (as the dark icon does).
                                  legs: Color(hex: 0xB4ADD6))
    }

    static let tail1 = SVGPath.parse("M70 124 L58 126 L44 34 C 44 30, 50 28, 52 32 Z")
    static let tail2 = SVGPath.parse("M46 29 C 34 42, 14 54, 16 90 C 22 70, 34 62, 50 54 Z")
    static let legs = SVGPath.parse("M92 152 L88 178 M88 178 L78 182 M88 178 L94 184 M88 178 L84 186 M122 150 L132 166 L146 164 M132 166 L140 174 M132 166 L128 176")
    static let body = SVGPath.parse("M60 120 C 56 92, 74 62, 102 52 C 108 34, 124 24, 142 26 C 166 28, 180 48, 178 72 C 177 84, 172 92, 170 100 C 176 128, 158 158, 118 160 C 84 162, 62 146, 60 120 Z")
    static let belly = SVGPath.parse("M168 70 C 174 86, 172 100, 170 112 C 164 142, 146 156, 118 156 C 102 156, 92 150, 88 142 C 114 140, 130 126, 134 104 C 137 88, 142 74, 152 68 C 158 64, 165 65, 168 70 Z")
    static let wing = SVGPath.parse("M70 108 C 78 82, 104 74, 122 86 C 132 94, 128 118, 108 130 C 94 138, 76 140, 64 134 C 62 124, 66 114, 70 108 Z")
    static let feather1 = SVGPath.parse("M84 110 C 94 104, 106 104, 114 108")
    static let feather2 = SVGPath.parse("M80 122 C 90 117, 100 117, 108 120")
    static let blush = Path(ellipseIn: CGRect(x: 138, y: 78.5, width: 20, height: 15))
    static let eye = Path(ellipseIn: CGRect(x: 151, y: 57, width: 14, height: 14))
    static let eyeLight = Path(ellipseIn: CGRect(x: 158.3, y: 59.3, width: 4.4, height: 4.4))
    static let eyeClosed = SVGPath.parse("M151 64 Q158 70 165 64")
    static let beak = SVGPath.parse("M176 62 L196 70 L176 78 C 179 73, 179 67, 176 62 Z")
    /// Four-point star, centred about 12 pt above and in front of the beak tip.
    static let sparkle: Path = {
        let c = CGPoint(x: 186, y: 22), r = 26.0, w = 5.3
        var p = Path()
        p.move(to: CGPoint(x: c.x, y: c.y - r))
        p.addLine(to: CGPoint(x: c.x + w, y: c.y - w))
        p.addLine(to: CGPoint(x: c.x + r, y: c.y))
        p.addLine(to: CGPoint(x: c.x + w, y: c.y + w))
        p.addLine(to: CGPoint(x: c.x, y: c.y + r))
        p.addLine(to: CGPoint(x: c.x - w, y: c.y + w))
        p.addLine(to: CGPoint(x: c.x - r, y: c.y))
        p.addLine(to: CGPoint(x: c.x - w, y: c.y - w))
        p.closeSubpath()
        return p
    }()
    static let sparkleCenter = CGPoint(x: 186, y: 22)

    static func rotate(_ ctx: inout GraphicsContext, degrees: Double, around p: CGPoint) {
        guard degrees != 0 else { return }
        ctx.translateBy(x: p.x, y: p.y)
        ctx.rotate(by: .degrees(degrees))
        ctx.translateBy(x: -p.x, y: -p.y)
    }

    static func draw(in ctx: inout GraphicsContext, size: CGSize, pose: HummiPose, night: Bool, eyesClosed: Bool, showSparkle: Bool) {
        let scale = min(size.width / viewport.width, size.height / viewport.height)
        ctx.translateBy(x: (size.width - viewport.width * scale) / 2, y: (size.height - viewport.height * scale) / 2)
        ctx.scaleBy(x: scale, y: scale)
        ctx.translateBy(x: -viewport.minX, y: -viewport.minY)

        let c = night ? Colors.night : Colors.day
        let u = unitsPerSpecPoint

        // Sparkle is not part of the bird's transform: it appears in place as Hummi lands.
        if showSparkle && pose.sparkleOpacity > 0 {
            var s = ctx
            s.opacity = pose.sparkleOpacity * (night ? 0.6 : 1)
            s.translateBy(x: sparkleCenter.x, y: sparkleCenter.y)
            s.scaleBy(x: pose.sparkleScale * (night ? 0.86 : 1), y: pose.sparkleScale * (night ? 0.86 : 1))
            s.translateBy(x: -sparkleCenter.x, y: -sparkleCenter.y)
            s.fill(sparkle, with: .color(night ? Color(hex: 0xF6D98B) : Color(hex: 0xFFC94D)))
        }

        var bird = ctx
        bird.translateBy(x: pose.dx * u, y: pose.dy * u)
        rotate(&bird, degrees: pose.bodyRotation, around: hopAnchor)

        bird.fill(tail1, with: .color(c.tail))
        bird.fill(tail2, with: .color(c.tail))
        bird.stroke(legs, with: .color(c.legs), style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
        bird.fill(body, with: .color(c.body))
        bird.fill(belly, with: .color(c.belly))

        var w = bird
        rotate(&w, degrees: pose.wingRotation, around: wingJoint)
        w.fill(wing, with: .color(c.wing))
        let featherStyle = StrokeStyle(lineWidth: 4, lineCap: .round)
        w.stroke(feather1, with: .color(c.body), style: featherStyle)
        w.stroke(feather2, with: .color(c.body), style: featherStyle)

        var head = bird
        rotate(&head, degrees: pose.headRotation, around: headPivot)
        head.fill(blush, with: .color(c.blush))
        if eyesClosed {
            head.stroke(eyeClosed, with: .color(c.ink), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
        } else {
            head.fill(eye, with: .color(c.ink))
            head.fill(eyeLight, with: .color(c.eyeLight))
        }
        head.fill(beak, with: .color(c.beak))
        head.stroke(beak, with: .color(c.beakStroke), style: StrokeStyle(lineWidth: 2, lineJoin: .round))
    }
}

/// Minimal SVG path parser for the absolute commands the brand art uses (M, L, C, Q, Z).
enum SVGPath {
    static func parse(_ d: String) -> Path {
        var tokens: [String] = []
        var number = ""
        func flush() { if !number.isEmpty { tokens.append(number); number = "" } }
        for ch in d {
            if ch.isLetter {
                flush()
                tokens.append(String(ch))
            } else if ch == "," || ch == " " || ch == "\n" {
                flush()
            } else if ch == "-" && !number.isEmpty {
                flush()
                number.append(ch)
            } else {
                number.append(ch)
            }
        }
        flush()

        var path = Path()
        var i = 0
        var command = "M"
        func next() -> CGFloat {
            defer { i += 1 }
            return CGFloat(Double(tokens[i]) ?? 0)
        }
        while i < tokens.count {
            if let first = tokens[i].first, first.isLetter {
                command = tokens[i]
                i += 1
                if command == "Z" || command == "z" {
                    path.closeSubpath()
                    continue
                }
            }
            switch command {
            case "M":
                path.move(to: CGPoint(x: next(), y: next()))
                command = "L"
            case "L":
                path.addLine(to: CGPoint(x: next(), y: next()))
            case "C":
                let c1 = CGPoint(x: next(), y: next())
                let c2 = CGPoint(x: next(), y: next())
                path.addCurve(to: CGPoint(x: next(), y: next()), control1: c1, control2: c2)
            case "Q":
                let c = CGPoint(x: next(), y: next())
                path.addQuadCurve(to: CGPoint(x: next(), y: next()), control: c)
            default:
                i += 1
            }
        }
        return path
    }
}
