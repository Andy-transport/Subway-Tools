import SwiftUI

// MARK: - 国标风格图形符号 (hand-drawn pictograms)
//
// The studio's material pictograms are drawn from scratch with
// SwiftUI paths, following the conventions of the GB public
// information symbols used on metro guide signs (GB/T 10001 /
// GB 2894 style): solid single-colour figures, thick guide
// arrows, stick-figure people. No SF Symbols and no artwork
// from the original site. Each symbol is drawn in a 100×100
// unit square and scaled to its frame, so canvas rendering and
// PNG export share the same drawing.

/// Keys for every pictogram the studio can place. Stored in
/// `CGoElement.glyph`; `resolve` also maps the SF Symbol names
/// used before this redraw so older saved designs still render.
enum CGoPictogram {
    static let allKeys: [String] = [
        "arrowRight", "arrowLeft", "arrowUp", "arrowDown",
        "arrowUpLeft", "arrowUpRight", "arrowDownLeft", "arrowDownRight",
        "turnLeft", "turnRight", "uturnLeft", "uturnRight",
        "exit", "emergencyExit", "entranceExit", "entry", "transfer",
        "toilet", "male", "female", "accessible",
        "elevator", "escalator", "stairs",
        "tickets", "info", "service", "police", "storage",
        "textBox", "divider", "solidRect", "outlineRect",
    ]

    /// Map a stored glyph (new key or legacy SF Symbol name) to a
    /// pictogram key.
    static func resolve(_ glyph: String) -> String {
        if allKeys.contains(glyph) { return glyph }
        switch glyph {
        case "arrow.right": return "arrowRight"
        case "arrow.left": return "arrowLeft"
        case "arrow.up": return "arrowUp"
        case "arrow.down": return "arrowDown"
        case "arrow.up.left": return "arrowUpLeft"
        case "arrow.up.right": return "arrowUpRight"
        case "arrow.down.left": return "arrowDownLeft"
        case "arrow.down.right": return "arrowDownRight"
        case "arrow.turn.up.left": return "turnLeft"
        case "arrow.turn.up.right": return "turnRight"
        case "arrow.uturn.left": return "uturnLeft"
        case "arrow.uturn.right": return "uturnRight"
        case "arrow.up.forward": return "exit"
        case "arrow.down.right": return "entry"
        case "arrow.left.arrow.right": return "transfer"
        case "figure.stand": return "toilet"
        case "accessibility": return "accessible"
        case "ticket.fill": return "tickets"
        case "person.crop.circle": return "service"
        case "arrow.up.arrow.down": return "elevator"
        case "stairs": return "escalator"
        case "shield.fill": return "police"
        case "bag.fill": return "storage"
        case "info.circle": return "info"
        case "textformat": return "textBox"
        case "minus": return "divider"
        case "rectangle.fill": return "solidRect"
        case "rectangle": return "outlineRect"
        default: return "info"
        }
    }
}

/// Draws one pictogram, filled/stroked in `color`, fitted to
/// the view's frame (square assumed).
struct CGoPictogramView: View {
    var kind: String
    var color: Color = .white

    var body: some View {
        Canvas { ctx, size in
            let u = min(size.width, size.height) / 100
            let ox = (size.width - 100 * u) / 2
            let oy = (size.height - 100 * u) / 2
            var c = ctx
            c.translateBy(x: ox, y: oy)
            c.scaleBy(x: u, y: u)
            draw(&c, kind: CGoPictogram.resolve(kind))
        }
    }

    // MARK: primitives (100×100 space, y down)

    private func poly(_ pts: [(CGFloat, CGFloat)]) -> Path {
        var p = Path()
        guard let first = pts.first else { return p }
        p.move(to: CGPoint(x: first.0, y: first.1))
        for pt in pts.dropFirst() { p.addLine(to: CGPoint(x: pt.0, y: pt.1)) }
        p.closeSubpath()
        return p
    }

    private func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> Path {
        Path(CGRect(x: x, y: y, width: w, height: h))
    }

    private func circle(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2))
    }

    private func line(_ pts: [(CGFloat, CGFloat)]) -> Path {
        var p = Path()
        guard let first = pts.first else { return p }
        p.move(to: CGPoint(x: first.0, y: first.1))
        for pt in pts.dropFirst() { p.addLine(to: CGPoint(x: pt.0, y: pt.1)) }
        return p
    }

    private func fill(_ ctx: inout GraphicsContext, _ p: Path) {
        ctx.fill(p, with: .color(color))
    }

    private func stroke(_ ctx: inout GraphicsContext, _ p: Path, _ w: CGFloat = 7) {
        ctx.stroke(p, with: .color(color),
                   style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round))
    }

    /// Thick guide-sign arrow pointing right.
    private func rightArrow() -> Path {
        poly([(14, 41), (56, 41), (56, 26), (88, 50), (56, 74), (56, 59), (14, 59)])
    }

    private func rotated(_ ctx: inout GraphicsContext, _ degrees: Double, _ body: (inout GraphicsContext) -> Void) {
        var c = ctx
        c.translateBy(x: 50, y: 50)
        c.rotate(by: Angle(degrees: degrees))
        c.translateBy(x: -50, y: -50)
        body(&c)
    }

    /// Standing person centred at x, total height ~64 (head top y0).
    private func person(_ ctx: inout GraphicsContext, cx: CGFloat, top: CGFloat, female: Bool = false) {
        fill(&ctx, circle(cx, top + 8, 8))
        if female {
            fill(&ctx, poly([(cx, top + 18), (cx + 13, top + 44), (cx - 13, top + 44)]))
            stroke(&ctx, line([(cx - 5, top + 44), (cx - 6, top + 62)]), 6)
            stroke(&ctx, line([(cx + 5, top + 44), (cx + 6, top + 62)]), 6)
            stroke(&ctx, line([(cx - 2, top + 22), (cx - 13, top + 34)]), 6)
            stroke(&ctx, line([(cx + 2, top + 22), (cx + 13, top + 34)]), 6)
        } else {
            stroke(&ctx, line([(cx, top + 17), (cx, top + 40)]), 7)
            stroke(&ctx, line([(cx, top + 22), (cx - 13, top + 35)]), 6)
            stroke(&ctx, line([(cx, top + 22), (cx + 13, top + 35)]), 6)
            stroke(&ctx, line([(cx, top + 40), (cx - 10, top + 62)]), 6.5)
            stroke(&ctx, line([(cx, top + 40), (cx + 10, top + 62)]), 6.5)
        }
    }

    /// Running person (emergency-exit style), facing right.
    private func runningMan(_ ctx: inout GraphicsContext, cx: CGFloat, top: CGFloat) {
        fill(&ctx, circle(cx + 8, top + 7, 7.5))
        stroke(&ctx, line([(cx + 4, top + 16), (cx - 4, top + 36)]), 7)          // torso lean
        stroke(&ctx, line([(cx + 2, top + 20), (cx + 15, top + 28)]), 6)         // front arm
        stroke(&ctx, line([(cx + 1, top + 21), (cx - 12, top + 26)]), 6)         // back arm
        stroke(&ctx, line([(cx - 4, top + 36), (cx + 8, top + 46), (cx + 7, top + 60)]), 6.5) // front leg
        stroke(&ctx, line([(cx - 4, top + 36), (cx - 14, top + 46), (cx - 20, top + 58)]), 6.5) // back leg
    }

    // MARK: symbols

    private func draw(_ ctx: inout GraphicsContext, kind: String) {
        switch kind {
        // -- direction arrows (thick, guide-sign style) --
        case "arrowRight": fill(&ctx, rightArrow())
        case "arrowLeft": rotated(&ctx, 180) { fill(&$0, rightArrow()) }
        case "arrowUp": rotated(&ctx, -90) { fill(&$0, rightArrow()) }
        case "arrowDown": rotated(&ctx, 90) { fill(&$0, rightArrow()) }
        case "arrowUpRight": rotated(&ctx, -45) { fill(&$0, rightArrow()) }
        case "arrowUpLeft": rotated(&ctx, -135) { fill(&$0, rightArrow()) }
        case "arrowDownRight": rotated(&ctx, 45) { fill(&$0, rightArrow()) }
        case "arrowDownLeft": rotated(&ctx, 135) { fill(&$0, rightArrow()) }
        case "turnLeft":
            // Up the shaft, then bend left with the head pointing left.
            fill(&ctx, rect(51, 40, 17, 48))
            fill(&ctx, rect(30, 32, 38, 17))
            fill(&ctx, poly([(32, 21), (32, 60), (10, 40.5)]))
        case "turnRight":
            fill(&ctx, rect(32, 40, 17, 48))
            fill(&ctx, rect(32, 32, 38, 17))
            fill(&ctx, poly([(68, 21), (68, 60), (90, 40.5)]))
        case "uturnLeft":
            var p = Path()
            p.move(to: CGPoint(x: 66, y: 88))
            p.addLine(to: CGPoint(x: 66, y: 44))
            p.addArc(center: CGPoint(x: 50, y: 44), radius: 16,
                     startAngle: Angle(degrees: 0), endAngle: Angle(degrees: 180), clockwise: false)
            p.addLine(to: CGPoint(x: 34, y: 58))
            stroke(&ctx, p, 15)
            fill(&ctx, poly([(21, 56), (47, 56), (34, 82)]))
        case "uturnRight":
            var p = Path()
            p.move(to: CGPoint(x: 34, y: 88))
            p.addLine(to: CGPoint(x: 34, y: 44))
            p.addArc(center: CGPoint(x: 50, y: 44), radius: 16,
                     startAngle: Angle(degrees: 180), endAngle: Angle(degrees: 0), clockwise: true)
            p.addLine(to: CGPoint(x: 66, y: 58))
            stroke(&ctx, p, 15)
            fill(&ctx, poly([(53, 56), (79, 56), (66, 82)]))

        // -- doors / flow --
        case "exit":
            stroke(&ctx, line([(24, 88), (24, 12), (62, 12), (62, 88)]), 7)   // door frame
            fill(&ctx, poly([(40, 44), (64, 44), (64, 34), (86, 50), (64, 66), (64, 56), (40, 56)]))
        case "entry":
            stroke(&ctx, line([(76, 88), (76, 12), (38, 12), (38, 88)]), 7)
            fill(&ctx, poly([(60, 44), (36, 44), (36, 34), (14, 50), (36, 66), (36, 56), (60, 56)]))
        case "entranceExit":
            stroke(&ctx, line([(18, 88), (18, 12), (82, 12), (82, 88)]), 7)
            fill(&ctx, poly([(30, 32), (54, 32), (54, 24), (72, 38), (54, 52), (54, 44), (30, 44)]))
            fill(&ctx, poly([(70, 56), (46, 56), (46, 48), (28, 62), (46, 76), (46, 68), (70, 68)]))
        case "emergencyExit":
            runningMan(&ctx, cx: 34, top: 16)
            stroke(&ctx, line([(72, 88), (72, 12), (90, 12), (90, 88)]), 7)
        case "transfer":
            fill(&ctx, poly([(16, 26), (58, 26), (58, 16), (84, 34), (58, 52), (58, 42), (16, 42)]))
            fill(&ctx, poly([(84, 58), (42, 58), (42, 48), (16, 66), (42, 84), (42, 74), (84, 74)]))

        // -- people / facilities --
        case "toilet":
            person(&ctx, cx: 32, top: 16)
            person(&ctx, cx: 68, top: 16, female: true)
        case "male":
            person(&ctx, cx: 50, top: 14)
        case "female":
            person(&ctx, cx: 50, top: 14, female: true)
        case "accessible":
            // Wheelchair symbol (simplified ISA figure).
            fill(&ctx, circle(54, 14, 8))
            stroke(&ctx, line([(52, 24), (46, 48)]), 7)                    // back
            stroke(&ctx, line([(46, 48), (66, 48)]), 7)                    // seat
            stroke(&ctx, line([(66, 48), (70, 66), (82, 66)]), 6.5)        // leg + footrest
            stroke(&ctx, line([(50, 30), (64, 42)]), 6)                    // arm
            var wheel = Path()
            wheel.addArc(center: CGPoint(x: 42, y: 64), radius: 21,
                         startAngle: Angle(degrees: -40), endAngle: Angle(degrees: 210), clockwise: false)
            stroke(&ctx, wheel, 6.5)
        case "elevator":
            stroke(&ctx, rect(16, 8, 68, 84), 6)
            person(&ctx, cx: 40, top: 22)
            fill(&ctx, poly([(68, 22), (78, 38), (58, 38)]))               // up
            fill(&ctx, poly([(68, 78), (78, 62), (58, 62)]))               // down
        case "escalator":
            // Diagonal steps + handrail + standing person.
            var steps = Path()
            steps.move(to: CGPoint(x: 10, y: 84))
            steps.addLine(to: CGPoint(x: 26, y: 84)); steps.addLine(to: CGPoint(x: 26, y: 72))
            steps.addLine(to: CGPoint(x: 42, y: 72)); steps.addLine(to: CGPoint(x: 42, y: 60))
            steps.addLine(to: CGPoint(x: 58, y: 60)); steps.addLine(to: CGPoint(x: 58, y: 48))
            steps.addLine(to: CGPoint(x: 74, y: 48)); steps.addLine(to: CGPoint(x: 74, y: 36))
            steps.addLine(to: CGPoint(x: 90, y: 36))
            stroke(&ctx, steps, 6)
            stroke(&ctx, line([(12, 62), (88, 14)]), 5)                    // handrail
            person(&ctx, cx: 50, top: 6)
        case "stairs":
            var steps = Path()
            steps.move(to: CGPoint(x: 8, y: 88))
            steps.addLine(to: CGPoint(x: 30, y: 88)); steps.addLine(to: CGPoint(x: 30, y: 70))
            steps.addLine(to: CGPoint(x: 52, y: 70)); steps.addLine(to: CGPoint(x: 52, y: 52))
            steps.addLine(to: CGPoint(x: 74, y: 52)); steps.addLine(to: CGPoint(x: 74, y: 34))
            steps.addLine(to: CGPoint(x: 94, y: 34))
            stroke(&ctx, steps, 6.5)
            person(&ctx, cx: 40, top: 8)
        case "tickets":
            stroke(&ctx, Path(roundedRect: CGRect(x: 10, y: 26, width: 80, height: 48), cornerRadius: 8), 6.5)
            var perf = Path()
            perf.move(to: CGPoint(x: 66, y: 28)); perf.addLine(to: CGPoint(x: 66, y: 72))
            ctx.stroke(perf, with: .color(color),
                       style: StrokeStyle(lineWidth: 4, dash: [6, 5]))
            fill(&ctx, circle(30, 50, 7))
            fill(&ctx, rect(44, 44, 14, 5))
            fill(&ctx, rect(44, 54, 14, 5))
        case "info":
            stroke(&ctx, circle(50, 50, 40), 7)
            fill(&ctx, circle(50, 30, 6))
            fill(&ctx, rect(45, 42, 10, 30))
        case "service":
            person(&ctx, cx: 50, top: 8)
            fill(&ctx, rect(14, 66, 72, 8))                                // counter
            stroke(&ctx, line([(20, 88), (20, 74), (80, 74), (80, 88)]), 6)
        case "police":
            var shield = Path()
            shield.move(to: CGPoint(x: 50, y: 8))
            shield.addLine(to: CGPoint(x: 82, y: 18))
            shield.addLine(to: CGPoint(x: 82, y: 50))
            shield.addCurve(to: CGPoint(x: 50, y: 90),
                            control1: CGPoint(x: 82, y: 74), control2: CGPoint(x: 66, y: 84))
            shield.addCurve(to: CGPoint(x: 18, y: 50),
                            control1: CGPoint(x: 34, y: 84), control2: CGPoint(x: 18, y: 74))
            shield.addLine(to: CGPoint(x: 18, y: 18))
            shield.closeSubpath()
            stroke(&ctx, shield, 6.5)
            fill(&ctx, poly([(50, 30), (55, 43), (69, 43), (58, 51), (62, 64), (50, 56), (38, 64), (42, 51), (31, 43), (45, 43)]))
        case "storage":
            stroke(&ctx, Path(roundedRect: CGRect(x: 16, y: 34, width: 68, height: 50), cornerRadius: 8), 6.5)
            stroke(&ctx, line([(38, 34), (38, 24), (62, 24), (62, 34)]), 6)  // handle
            fill(&ctx, rect(30, 34, 6, 50))
            fill(&ctx, rect(64, 34, 6, 50))

        // -- layout helpers --
        case "textBox":
            stroke(&ctx, rect(14, 18, 72, 64), 6)
            fill(&ctx, rect(26, 32, 48, 7))
            fill(&ctx, rect(26, 47, 48, 7))
            fill(&ctx, rect(26, 62, 30, 7))
        case "divider":
            fill(&ctx, rect(10, 46, 80, 8))
        case "solidRect":
            fill(&ctx, rect(14, 22, 72, 56))
        case "outlineRect":
            stroke(&ctx, rect(14, 22, 72, 56), 7)
        default:
            stroke(&ctx, circle(50, 50, 40), 7)
            fill(&ctx, circle(50, 30, 6))
            fill(&ctx, rect(45, 42, 10, 30))
        }
    }
}
