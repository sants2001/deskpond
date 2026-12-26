import AppKit

func pill(_ frame: NSRect, radius: CGFloat? = nil) -> NSBezierPath {
    let r = radius ?? frame.height / 2
    return NSBezierPath(roundedRect: frame, xRadius: r, yRadius: r)
}

func glass(_ frame: NSRect, radius: CGFloat) {
    let surface = pill(frame.insetBy(dx: 1, dy: 1), radius: radius)
    NSGradient(colors: [
        color(0x354e61).withAlphaComponent(0.59),
        color(0x112b3f).withAlphaComponent(0.74),
        color(0x14263d).withAlphaComponent(0.64)
    ])!.draw(in: surface, angle: 90)
    NSColor.white.withAlphaComponent(0.42).setStroke()
    surface.lineWidth = 1
    surface.stroke()
}

func caption(_ text: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat, _ tint: NSColor = .white,
             weight: NSFont.Weight = .medium) {
    text.draw(at: NSPoint(x: x, y: y), withAttributes: [
        .font: NSFont.systemFont(ofSize: size, weight: weight),
        .foregroundColor: tint
    ])
}

let pond = NSImage(contentsOf: Bundle.main.resourceURL!.appendingPathComponent("Pond.png"))!

extension NSView {
    func drawPond(_ time: Double) {
        pond.draw(in: bounds, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true,
                  hints: [.interpolation: NSImageInterpolation.none.rawValue])
        drawCurrent(time)
    }

    func drawCurrent(_ time: Double) {
        for i in 0..<26 {
            let speed = 7 + Double(i % 5) * 4
            let y = bounds.height - (Double(i * 73) + time * speed).truncatingRemainder(dividingBy: bounds.height)
            let x = Double(i * 157 % Int(bounds.width)) + sin(time + Double(i)) * 4
            let d = CGFloat(2 + i % 4)
            let bubble = NSBezierPath(ovalIn: NSRect(x: x, y: y, width: d, height: d))
            color(0xcaffff).withAlphaComponent(0.32).setStroke()
            bubble.lineWidth = 0.8
            bubble.stroke()
            if i % 3 == 0 {
                NSColor.white.withAlphaComponent(0.7).setFill()
                NSRect(x: x + d / 2, y: y, width: 1.5, height: 1.5).fill()
            }
        }
    }
}

extension Board {
    func drawFight() {
        let game = fight!
        let hooked = held && game.onTarget
        let edge = pill(bounds.insetBy(dx: 1, dy: 1), radius: 18)
        NSGraphicsContext.saveGraphicsState()
        edge.addClip()
        drawPond(time)
        let shade = color(0x03142e)
        NSGradient(colors: [shade.withAlphaComponent(0.52), .clear, .clear, shade.withAlphaComponent(0.86)])!
            .draw(in: bounds, angle: 90)
        if game.mode == .dial {
            color(0x080b24).withAlphaComponent(0.69).setFill()
            bounds.fill()
            drawDial(game)
        } else if game.mode == .chase {
            drawLine(to: game.lure, radius: game.radius)
            drawSwimmer(game, hooked: hooked)
            drawHoop(game, hooked: hooked)
        } else {
            drawTapGame(game)
        }
        drawScore(game, hooked: hooked)
        color(0x021830).withAlphaComponent(0.8).setFill()
        pill(NSRect(x: 372, y: 9, width: 26, height: 26)).fill()
        caption("×", 378, 9, 19, .white, weight: .semibold)
        NSGraphicsContext.restoreGraphicsState()

        NSColor.white.withAlphaComponent(0.46).setStroke()
        edge.lineWidth = 1
        edge.stroke()
        buttons.append((bounds, .reel))
        let badge = NSRect(x: 191, y: 10, width: 115, height: 25)
        color(0x021830).withAlphaComponent(0.84).setFill()
        pill(badge).fill()
        label(game.fish.grade.name + (game.practice ? " ›" : ""), 248, 14, 13, game.fish.grade.color, .center)
        if game.practice {
            buttons.append((badge, .nextTier))
            caption("PRACTICE", 20, 40, 10, color(mint), weight: .bold)
        }
        buttons.append((NSRect(x: 367, y: 3, width: 38, height: 36), .close))
    }

    private func drawDial(_ game: Fight) {
        let context = NSGraphicsContext.current!.cgContext
        let cyan = color(0x51edff)
        let amber = color(0xffc537)
        let bright = color(0xfff7bb)
        let locked = game.elapsed < 0 ? game.lastPoints == 100 : game.aligned
        if game.elapsed >= 0 { displayedOffset = game.ringOffset }
        context.saveGState()
        defer { context.restoreGState() }
        context.translateBy(x: 204, y: 104)
        func circle(_ radius: CGFloat) -> NSBezierPath {
            NSBezierPath(ovalIn: NSRect(x: -radius, y: -radius, width: 2 * radius, height: 2 * radius))
        }
        func glow(_ c: NSColor, _ blur: CGFloat) {
            context.setShadow(offset: .zero, blur: blur, color: c.cgColor)
        }
        func stroke(_ p: NSBezierPath, _ c: NSColor, _ width: CGFloat) {
            c.setStroke()
            p.lineWidth = width
            p.stroke()
        }
        glow(cyan.withAlphaComponent(0.66), 8)
        stroke(circle(63), cyan.withAlphaComponent(0.6), 0.8)
        color(0x0c122d).setFill()
        circle(58).fill()
        let track = circle(58)
        track.append(circle(49))
        track.windingRule = .evenOdd
        NSGradient(colors: [cyan, color(0x0081d8), cyan])!.draw(in: track, angle: 65)
        stroke(circle(58), color(0xb5fbff), 1)
        stroke(circle(49), cyan, 0.8)
        context.saveGState()
        context.rotate(by: game.zoneAngle)
        let arc = CGMutablePath()
        let a = game.zoneHalfWidth
        arc.addArc(center: .zero, radius: 58, startAngle: -a, endAngle: a, clockwise: false)
        arc.addArc(center: .zero, radius: 39, startAngle: a, endAngle: -a, clockwise: true)
        arc.closeSubpath()
        glow(amber, locked ? 14 : 7)
        context.addPath(arc)
        context.setFillColor((locked ? bright : amber).cgColor)
        context.setStrokeColor(bright.cgColor)
        context.setLineWidth(1.5)
        context.drawPath(using: .fillStroke)
        for i in 0..<18 {
            let phase = (time * 0.77 + Double(i) * 0.618).truncatingRemainder(dividingBy: 1)
            let theta = sin(Double(i) * 2.9) * a
            let radius = 56 + 12 * phase
            bright.withAlphaComponent(1 - phase).setFill()
            let size = CGFloat(i % 2 + 1)
            NSRect(x: cos(theta) * radius, y: sin(theta) * radius, width: size, height: size).fill()
        }
        context.restoreGState()
        glow(amber, 12)
        amber.setFill()
        circle(15).fill()
        stroke(circle(15), bright, 1.2)
        glow(.white, 4)
        for i in 0..<8 {
            context.rotate(by: .pi / 4)
            let ray = NSBezierPath()
            ray.move(to: CGPoint(x: -1.6, y: 0))
            ray.line(to: CGPoint(x: 0, y: i % 2 == 0 ? 20 : 9))
            ray.line(to: CGPoint(x: 1.6, y: 0))
            bright.setFill()
            ray.fill()
        }
        context.rotate(by: game.needleAngle)
        glow(locked ? amber : cyan, 6)
        let needle = NSBezierPath()
        needle.move(to: CGPoint(x: 23, y: 0))
        needle.line(to: CGPoint(x: 52, y: -3.5))
        needle.line(to: CGPoint(x: 66, y: 0))
        needle.line(to: CGPoint(x: 52, y: 3.5))
        needle.close()
        (locked ? color(0xff9316) : color(0x009dea)).setFill()
        needle.fill()
        stroke(needle, locked ? amber : cyan, 1)
        let core = NSBezierPath()
        core.move(to: CGPoint(x: 28, y: 0))
        core.line(to: CGPoint(x: 64, y: 0))
        stroke(core, .white, 1.6)
    }

    private func drawTapGame(_ game: Fight) {
        let rings = game.mode == .rings
        let feedback = game.elapsed < 0
        let success = game.hit
        let ready = rings && game.aligned
        let accent = color(feedback ? (success ? mint : 0xff947f) : (ready ? mint : gold))
        let p = !started && !rings ? CGPoint(x: 204, y: 104) : game.tapTarget
        if rings && !feedback { displayedOffset = game.ringOffset }
        let context = NSGraphicsContext.current!.cgContext
        context.saveGState()
        context.translateBy(x: p.x, y: p.y)
        func circle(_ radius: CGFloat) -> NSBezierPath {
            NSBezierPath(ovalIn: NSRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2))
        }
        func ring(_ r: CGFloat, _ width: CGFloat, _ tint: NSColor) {
            let path = circle(r)
            path.lineWidth = width
            tint.setStroke()
            path.stroke()
        }
        let r = rings ? game.ringRadius : game.bubbleRadius
        if feedback && (!rings || game.lastPoints == 100) {
            let t = 1 + game.elapsed / game.feedbackTime
            ring(r + 18 * t, 3 * (1 - t), accent.withAlphaComponent(1 - t))
            for i in 0..<12 {
                let a = Double(i) * .pi / 6
                let d = (r + 7) + 28 * t
                sparkle(Int(d * cos(a)), Int(d * sin(a)), 2, success ? mint : 0xff947f)
            }
            if !rings { context.setAlpha(1 - t) }
        }
        NSGradient(colors: [color(0xc3ffff).withAlphaComponent(0.58), color(0x083e6b).withAlphaComponent(0.64),
                            color(0x38e5de).withAlphaComponent(0.55)])!.draw(in: circle(r), angle: 75)
        if rings {
            ring(r, game.band * 2, color(mint).withAlphaComponent(ready ? 0.85 : 0.38))
            ring(r, 1.5, color(mint))
            if feedback, let offset = game.lastOffset {
                ring(r + offset, 2.5, game.lastPoints == 100 ? .white : color(gold))
            } else if !feedback {
                let moving = r + game.ringOffset
                context.setShadow(offset: .zero, blur: 6, color: accent.cgColor)
                ring(moving, ready ? 4 : 2.5, ready ? .white : accent)
                for _ in 0..<4 {
                    context.rotate(by: .pi / 2)
                    accent.setFill()
                    pill(NSRect(x: -2, y: -moving - 4, width: 4, height: 8)).fill()
                }
            }
        } else {
            if started && !feedback {
                displayedBubble = p
                displayedAge = game.elapsed
            }
            ring(r, 1.5, NSColor.white.withAlphaComponent(0.86))
            let arc = NSBezierPath()
            arc.appendArc(withCenter: .zero, radius: game.bubbleRim, startAngle: -90,
                          endAngle: -90 + 360 * (1 - max(0, game.elapsed) / game.lifetime))
            arc.lineWidth = 3
            arc.lineCapStyle = .round
            (game.elapsed > 0.74 * game.lifetime ? color(gold) : color(mint)).setStroke()
            arc.stroke()
            NSColor.white.withAlphaComponent(0.84).setFill()
            NSBezierPath(ovalIn: NSRect(x: -r * 0.57, y: -r * 0.77, width: 9, height: 5)).fill()
        }
        let scale = r / 21
        context.scaleBy(x: scale, y: scale)
        context.setShadow(offset: CGSize(width: 0, height: -2), blur: 3, color: color(ink).cgColor)
        pixels(-17, -11, 1) { drawFish(game.fish.species) }
        context.restoreGState()

    }

    private func drawScore(_ game: Fight, hooked: Bool) {
        let dark = color(0x021830).withAlphaComponent(0.88)
        dark.setFill()
        pill(NSRect(x: 11, y: 10, width: 174, height: 26)).fill()
        pill(NSRect(x: 310, y: 10, width: 55, height: 26)).fill()
        caption("Score", 23, 14, 14, .white, weight: .bold)
        label("\(game.points) / \(game.threshold)", 172, 14, 14, game.points >= game.threshold ? mint : gold, .right)
        let feedback = game.elapsed < 0
        let ready = game.mode.timing && game.aligned
        let hint: String
        var accent = NSColor.white
        if game.mode == .chase {
            label(String(format: "%.1fs", game.remaining), 337, 14, 13, light, .center)
            if game.time == 0 { hint = "Drag onto the fish to start" }
            else if hooked {
                hint = String(format: "%.2fs on target  ·  +100 per second", game.trackingTime)
                accent = color(mint)
            } else { hint = "Hold the ring over the fish" }
        } else {
            let attempt = min(Fight.attempts, game.attempt + (feedback ? 0 : 1))
            label("\(attempt)/\(Fight.attempts)", 337, 14, 14, light, .center)
            if feedback {
                hint = game.feedback
                accent = color(game.hit ? mint : 0xff947f)
            } else if ready {
                hint = "Tap for 100!"
                accent = color(game.mode == .dial ? gold : mint)
            } else if !started {
                hint = "Tap to start  ·  Pop 5 bubbles"
            } else if game.mode == .bubbles {
                hint = "Pop now   +\(game.bubbleValue(at: game.elapsed))"
            } else { hint = game.mode.hint }
        }
        let style: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 14, weight: .bold),
            .foregroundColor: accent
        ]
        let w = ceil(hint.size(withAttributes: style).width)
        dark.setFill()
        pill(NSRect(x: bounds.midX - w / 2 - 15, y: 172, width: w + 30, height: 28)).fill()
        hint.draw(at: CGPoint(x: bounds.midX - w / 2, y: 177), withAttributes: style)
    }

    private func drawLine(to center: CGPoint, radius: CGFloat) {
        let top = center.y - radius
        let line = NSBezierPath()
        line.move(to: CGPoint(x: center.x + sin(time * 1.5) * 16, y: 0))
        line.curve(to: CGPoint(x: center.x, y: top),
                   controlPoint1: CGPoint(x: center.x - 11, y: top * 0.5),
                   controlPoint2: CGPoint(x: center.x, y: top * 0.6))
        NSColor.white.withAlphaComponent(0.74).setStroke()
        line.lineWidth = 1.3
        line.stroke()
    }

    private func drawSwimmer(_ game: Fight, hooked: Bool) {
        let pos = game.target
        let context = NSGraphicsContext.current!.cgContext
        context.saveGState()
        context.translateBy(x: pos.x, y: pos.y)
        if game.facingRight { context.scaleBy(x: -1, y: 1) }
        let beat = time * (hooked ? 14 : 6)
        context.rotate(by: 0.055 * sin(beat))
        for i in 0..<7 {
            let drift = (time * 1.9 + Double(i) / 7).truncatingRemainder(dividingBy: 1)
            let x = 27 + drift * 42
            let y = sin(beat + Double(i)) * (3 + drift * 11)
            NSColor.white.withAlphaComponent((1 - drift) * 0.7).setFill()
            NSRect(x: x, y: y, width: 2 + drift * 5, height: 2).fill()
        }
        context.setShadow(offset: CGSize(width: 0, height: -3), blur: 5, color: color(ink).cgColor)
        pixels(-34, -22, 2) { drawFish(game.fish.species) }
        context.restoreGState()
    }

    private func drawHoop(_ game: Fight, hooked: Bool) {
        let p = game.lure
        let r = game.radius
        let tint = color(hooked ? 0x74ffbc : 0xffd263)
        let circle = NSBezierPath(ovalIn: NSRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r))
        tint.withAlphaComponent(hooked ? 0.11 : 0.06).setFill()
        circle.fill()
        let context = NSGraphicsContext.current!.cgContext
        context.saveGState()
        context.setShadow(offset: .zero, blur: 8, color: tint.cgColor)
        color(ink).withAlphaComponent(0.6).setStroke()
        circle.lineWidth = 5
        circle.stroke()
        tint.setStroke()
        circle.lineWidth = 2.5
        circle.stroke()
        context.restoreGState()
        for i in 0..<4 {
            let angle = CGFloat(i) * .pi / 2 + (hooked ? time * 2.8 : 0.0)
            let arc = NSBezierPath()
            arc.appendArc(withCenter: p, radius: r + 4, startAngle: angle * 180 / .pi - 10,
                          endAngle: angle * 180 / .pi + 10)
            arc.lineWidth = 2
            arc.lineCapStyle = .round
            arc.stroke()
            if hooked {
                let d = r + 11 + 5 * sin(time * 8 + Double(i))
                let x = Int(p.x + cos(angle) * d)
                let y = Int(p.y + sin(angle) * d)
                sparkle(x, y, 3, 0xf3fff0)
            }
        }
        pixels(Int(p.x) - 8, Int(p.y - r) - 13, 2) { bobber(4, 8, save.activeFloat.info.tint) }
        if !held {
            pixels(Int(p.x) - 9, Int(p.y) - 6, 2) {
                sprite(["..#...#..", ".##...##.", "#########", ".##...##.", "..#...#.."], ["#": 0xffe8a0])
            }
        }
    }

}

func ripple(_ t: Double) {
    let context = NSGraphicsContext.current!.cgContext
    let pool = NSBezierPath(ovalIn: NSRect(x: 5, y: 10, width: 134, height: 50))
    NSGradient(colors: [color(0xa8ffff).withAlphaComponent(0.015),
                        color(0x0487be).withAlphaComponent(0.10),
                        color(0xd2ffff).withAlphaComponent(0.02)])!.draw(in: pool, angle: 90)
    context.saveGState()
    context.translateBy(x: 72 + 23 * sin(t * 1.8), y: 35 + 4 * cos(t * 3.6))
    context.scaleBy(x: cos(t * 1.8), y: 1)
    let shadow = NSBezierPath(ovalIn: NSRect(x: -12, y: -4.5, width: 25, height: 9))
    shadow.move(to: NSPoint(x: -8, y: 0))
    shadow.line(to: NSPoint(x: -18, y: -5 + 2 * sin(9 * t)))
    shadow.line(to: NSPoint(x: -18, y: 5 + 2 * sin(9 * t)))
    shadow.close()
    color(0x001c38).withAlphaComponent(0.30).setFill()
    shadow.fill()
    context.restoreGState()
    for i in 0..<3 {
        let phase = (t / 2.2 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
        let r = 8 + phase * 62
        let h = r * 0.39
        let alpha = min(1, 3 * (1 - phase))
        let depth = 1 - phase * 0.52
        let edges: [(CGFloat, CGFloat, Int, CGFloat)] = [
            (3.5, 3.8, 0x053852, 0.15), (2.4, 1.5, 0x053452, 0.50),
            (0.9, 2.6, 0x5de5ff, 0.34), (0, 1.1, 0xe4ffff, 0.72),
            (-1.2, 0.8, 0x075f94, 0.23)
        ]
        for (offset, thickness, tint, opacity) in edges {
            let wave = NSBezierPath(ovalIn: NSRect(x: 72 - r, y: 34 - h + offset * depth, width: 2 * r, height: 2 * h))
            wave.lineWidth = thickness * depth
            color(tint).withAlphaComponent(opacity * alpha).setStroke()
            wave.stroke()
        }
        context.saveGState()
        context.translateBy(x: 72, y: 34)
        context.scaleBy(x: 1, y: 0.39)
        context.setStrokeColor(NSColor.white.withAlphaComponent(alpha).cgColor)
        context.setLineWidth(3.5 * depth)
        context.setLineCap(.round)
        let start = 0.55 + 0.25 * sin(t * 3 + Double(i))
        for angle in [start, start + .pi] {
            context.addArc(center: .zero, radius: r, startAngle: angle, endAngle: angle + 0.62, clockwise: false)
            context.strokePath()
        }
        context.restoreGState()
    }
    for i in 0..<5 {
        let p = (t * 0.94 + Double(i) * 0.23).truncatingRemainder(dividingBy: 1)
        let x = 72 + [12.0, -9, 6, -16, 0][i] * p
        let y = 30 - sin(p * .pi) * [18.0, 28, 24, 16, 14][i]
        let d = i == 1 ? 7.0 : 4.3
        let droplet = NSBezierPath(ovalIn: NSRect(x: x, y: y, width: d, height: d * 1.12))
        NSGradient(colors: [NSColor.white, color(0x5acbf0).withAlphaComponent(0.3),
                            color(0x024674).withAlphaComponent(0.7), color(0xb9ffff)])!
            .draw(in: droplet, angle: 70)
        NSColor.white.withAlphaComponent(0.7).setStroke()
        droplet.lineWidth = 0.7
        droplet.stroke()
        NSColor.white.setFill()
        NSBezierPath(ovalIn: NSRect(x: x + 1, y: y + 1, width: d * 0.34, height: d * 0.32)).fill()
    }
}
