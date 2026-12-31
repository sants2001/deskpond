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
            let context = NSGraphicsContext.current!.cgContext
            context.saveGState()
            context.translateBy(x: 312 + round(3*sin(time*1.7)), y: 144 + round(2*cos(time*2.3)))
            context.scaleBy(x: -1.8, y: 1.8)
            pixels(-17,-11,1) { drawFish(game.fish.species) }
            context.restoreGState()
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
        }
        let current = game.current == .calm ? "" : game.current.name.uppercased()
        let badgeText = game.practice ? "PRACTICE  " + current : current
        if !badgeText.isEmpty { caption(badgeText, 20, 40, 10, color(mint), weight: .bold) }
        buttons.append((NSRect(x: 367, y: 3, width: 38, height: 36), .close))
    }

    private func drawDial(_ game: Fight) {
        if game.elapsed >= 0 { displayedOffset = game.ringOffset }
        let locked = game.elapsed < 0 ? game.lastPoints == 100 : game.aligned
        let ctx = NSGraphicsContext.current!.cgContext
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.setShouldAntialias(true)
        ctx.translateBy(x: 204, y: 104)
        let edge = 0x041127
        let steel = [0xc9f5fa, 0x558ba3, 0x234462, 0x0c2238, 0x74afbe]
        let brass = [0xffefae, 0xeca357, 0x9a4e26, 0x6a341d, 0xedab69]
        let cork = [0x98532e, 0xfac483, 0xe49856, 0xac5732, 0x632f26]

        func circle(_ r: CGFloat, x: CGFloat = 0, y: CGFloat = 0) -> NSBezierPath {
            NSBezierPath(ovalIn: CGRect(x: x - r, y: y - r, width: 2*r, height: 2*r))
        }
        func stroke(_ path: NSBezierPath, _ tint: Int, _ width: CGFloat) {
            color(tint).setStroke()
            path.lineWidth = width
            path.stroke()
        }
        func finish(_ path: NSBezierPath, _ colors: [Int], _ angle: CGFloat = 90, rim: CGFloat = 1) {
            NSGradient(colors: colors.map(color))!.draw(in: path, angle: angle)
            stroke(path, edge, rim)
        }
        func bar(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ colors: [Int], radius: CGFloat = 2) {
            finish(pill(CGRect(x: x, y: y, width: w, height: h), radius: radius), colors)
        }

        ctx.saveGState()
        ctx.rotate(by: -0.26)
        ctx.translateBy(x: 0, y: -17)
        let shaft = NSBezierPath()
        shaft.move(to: CGPoint(x: 40, y: -5))
        shaft.line(to: CGPoint(x: 162, y: -2))
        shaft.line(to: CGPoint(x: 162, y: 2))
        shaft.line(to: CGPoint(x: 40, y: 5))
        shaft.close()
        finish(shaft, steel)
        for x: CGFloat in [92, 147] {
            let guide = NSBezierPath()
            guide.move(to: CGPoint(x: x - 10, y: 3))
            guide.line(to: CGPoint(x: x - 2, y: 12))
            guide.line(to: CGPoint(x: x + 10, y: 3))
            stroke(guide, edge, 4)
            stroke(guide, 0x7497ae, 2)
            stroke(circle(4, x: x, y: 14), edge, 3)
            stroke(circle(4, x: x, y: 14), 0xb3d7de, 1.5)
            for offset: CGFloat in [-13, 8] {
                bar(x + offset, -4, 6, 8, brass, radius: 1)
            }
        }
        let line = NSBezierPath()
        line.move(to: CGPoint(x: 12, y: 68))
        line.curve(to: CGPoint(x: 92, y: 14), controlPoint1: CGPoint(x: 47, y: 59 + sin(time * 4) * 2),
                   controlPoint2: CGPoint(x: 74, y: 25))
        line.curve(to: CGPoint(x: 147, y: 14), controlPoint1: CGPoint(x: 106, y: 9), controlPoint2: CGPoint(x: 132, y: 12))
        let sway = sin(time * 2.3) * 0.08
        line.curve(to: CGPoint(x: 147 + sin(0.26 + sway) * 58, y: 14 + cos(0.26 + sway) * 58),
                      controlPoint1: CGPoint(x: 156, y: 20), controlPoint2: CGPoint(x: 154, y: 38))
        stroke(line, 0x78e1da, 1.2)
        ctx.saveGState()
        ctx.translateBy(x: 147, y: 14)
        ctx.rotate(by: -0.26 - sway)
        ctx.translateBy(x: 0, y: 68)
        bar(-1.5, -12, 3, 27, steel)
        finish(circle(7), [0xe6ffff, 0x83bccd], 60)
        let cap = NSBezierPath()
        cap.appendArc(withCenter: .zero, radius: 7, startAngle: 180, endAngle: 360)
        cap.close()
        finish(cap, [0xffad85, 0xfc583f, 0xc52e2a], 60)
        tile(-4, -4, 3, 1, 0xfff8cd)
        ctx.restoreGState()
        bar(-155, -9, 115, 18, steel, radius: 6)
        bar(-143, -10, 73, 20, cork, radius: 5)
        for i in 0..<7 {
            let x = -138 + i * 10
            tile(x, -9, 1, 18, 0x9f593a)
            tile(x + 1, -7, 1, 9, 0xfcc788)
            tile(x + 3, i * 7 % 12 - 6, 3, 1, 0x9b5434)
            tile(x + 6, i * 9 % 11 - 5, 2, 1, 0xffda95)
        }
        bar(-148, -10, 6, 20, brass)
        bar(-78, -11, 8, 22, brass)
        bar(-70, -10, 19, 20, steel)
        for i in 0..<4 { tile(-67 + i * 4, -9, 2, 18, 0x0a223a) }
        bar(40, -8, 25, 16, steel)
        bar(61, -8, 6, 16, brass)
        ctx.restoreGState()

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -3), blur: 7, color: color(edge).cgColor)
        finish(circle(62), steel, 62, rim: 2)
        ctx.restoreGState()
        stroke(circle(60), 0x87b6c5, 0.8)
        finish(circle(57), [0x146482, 0x041a34, 0x0c4766], 60, rim: 2)
        for i in 0..<6 {
            stroke(circle(45 + CGFloat(i) * 1.9), i.isMultiple(of: 2) ? 0x2daebf : 0x68efea, 1.1)
        }
        finish(circle(43), steel, 62, rim: 1.5)
        finish(circle(40), [0x244d69, 0x10243d, 0x29607b], 75)
        stroke(circle(38), 0x82abbd, 0.6)
        ctx.saveGState()
        ctx.rotate(by: game.needleAngle)
        for _ in 0..<10 {
            ctx.rotate(by: .pi / 5)
            let vent = pill(CGRect(x: 19, y: -5.5, width: 16, height: 11), radius: 5)
            stroke(vent, 0x518da2, 1.8)
            color(edge).setFill()
            vent.fill()
            for x in [25, 28, 31] { tile(x, -3, 1, 6, 0x19546c) }
        }
        ctx.restoreGState()

        ctx.saveGState()
        ctx.rotate(by: game.zoneAngle)
        func band(_ limit: Double, _ tint: Int, outer: CGFloat = 58) {
            let a = limit * Fight.radiansPerOffset
            ctx.beginPath()
            ctx.addArc(center: .zero, radius: outer, startAngle: -a, endAngle: a, clockwise: false)
            ctx.addArc(center: .zero, radius: 41, startAngle: a, endAngle: -a, clockwise: true)
            ctx.closePath()
            ctx.setFillColor(color(tint).cgColor)
            ctx.fillPath()
        }
        ctx.saveGState()
        ctx.setShadow(offset: .zero, blur: locked ? 12 : 5, color: color(0xffad21).cgColor)
        band(game.timingWindow, 0xffaa20)
        ctx.restoreGState()
        band(game.timingGreat, 0xffdf52)
        band(game.timingPerfect + 0.20, 0x935018, outer: 62)
        band(game.timingPerfect, 0xffffff, outer: 62)
        if locked {
            for i in 0..<10 {
                let phase = (time * 2 + Double(i) * 0.618).truncatingRemainder(dividingBy: 1)
                let theta = sin(Double(i) * 2.9) * game.timingGreat * Fight.radiansPerOffset
                let r = 58 + 11 * phase
                ctx.setAlpha(1 - phase)
                sparkle(Int(cos(theta)*r), Int(sin(theta)*r), 1, 0xfff8bf)
            }
        }
        ctx.restoreGState()

        ctx.rotate(by: game.needleAngle)
        bar(-33, -5, 70, 10, steel, radius: 5)
        bar(-37, -10, 17, 20, brass, radius: 7)
        bar(-38, -9, 16, 18, cork, radius: 7)
        finish(circle(3.5, x: -30), steel)
        let pointer = NSBezierPath()
        pointer.move(to: CGPoint(x: 8, y: -3))
        pointer.line(to: CGPoint(x: 38, y: -6))
        pointer.line(to: CGPoint(x: 61, y: 0))
        pointer.line(to: CGPoint(x: 38, y: 6))
        pointer.line(to: CGPoint(x: 8, y: 3))
        pointer.close()
        finish(pointer, [0xffffff, 0x30f9ff, 0x007eac], 90, rim: 1.6)
        tile(15, -1, 39, 2, 0xffffff)
        finish(circle(15), brass, 65, rim: 1.6)
        finish(circle(11.5), steel, 55)
        stroke(circle(9), 0x8fd7db, 0.8)
        finish(circle(6), brass, 62)
        tile(-4, -1, 8, 2, edge)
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
            ring(r, game.timingWindow * 2, color(0x148961))
            ring(r, game.timingGreat * 2, color(mint))
            ring(r, game.timingPerfect * 2, .white)
            if feedback, let offset = game.lastOffset {
                ring(r + offset, 2, game.lastPoints == 100 ? .white : color(success ? gold : 0xff947f))
            } else if !feedback {
                let moving = r + game.ringOffset
                context.setShadow(offset: .zero, blur: 6, color: accent.cgColor)
                ring(moving, ready ? 3 : 2, ready ? .white : accent)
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
        let ready = game.mode == .rings && game.aligned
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
                accent = color(mint)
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
        pixels(Int(p.x) - 10, Int(p.y - r) - 16, 2) { lineFloat(5,10,save.activeFloat) }
        if !held {
            pixels(Int(p.x) - 9, Int(p.y) - 6, 2) {
                sprite(["..#...#..", ".##...##.", "#########", ".##...##.", "..#...#.."], ["#": 0xffe8a0])
            }
        }
    }

}

func ripple(_ t: Double, boss: Tide? = nil) {
    let accent = boss.map { [0xff538a, 0xff9a24, 0x48ffbf][$0.rawValue] }
    let context = NSGraphicsContext.current!.cgContext
    let pool = NSBezierPath(ovalIn: NSRect(x: 5, y: 10, width: 134, height: 50))
    NSGradient(colors: [color(0xa8ffff).withAlphaComponent(0.015),
                        color(accent ?? 0x0487be).withAlphaComponent(boss == nil ? 0.10 : 0.23),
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
            (0.9, 2.6, accent ?? 0x5de5ff, boss == nil ? 0.34 : 0.97), (0, 1.1, 0xe4ffff, 0.72),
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
    if let boss, t<2.2 {
        let u = t/2.2
        context.saveGState()
        context.setAlpha(min(1,(1-u)*4))
        switch boss {
        case .morning:
            for i in 0...9 {
                let a=Double(i)*2.4+u
                let x=72+Int(43*u*cos(a)),y=35+Int(12*u*sin(a))
                let r=Int(3+u*Double(i+6))
                oval(x,y,r,r/2,0x352045)
                oval(x-2,y-1,r/2,r/4,0x6c386e)
            }
        case .afternoon:
            let x=125-Int(103*u), y=40+Int(3*cos(7*u))
            let h=Int(22*sin(.pi*u))
            shape(ink,[(x-14,y),(x-4,y-h+3),(x+6,y-h),(x+4,y-h/3),(x+10,y)])
            shape(0x628baa,[(x-11,y-1),(x-3,y-h+5),(x+3,y-h+2),(x,y-1)])
            line(x-12,y,x+15,y,light)
            for j in 0...4 { tile(x+8+j*4,y+Int(sin(t*7+Double(j))*3),3,1,gold) }
        case .night:
            for i in 0...2 {
                let x=54+i*20
                oval(x,14-i%2*6,16,8,0x364365)
                oval(x-3,11-i%2*6,12,6,0x546592)
            }
            if (0.34...0.74).contains(u) {
                for d in -1...1 {
                    let c=d==0 ? light:mint
                    line(79+d,14,66+d,30,c);line(66+d,30,75+d,30,c);line(75+d,30,63+d,45,c)
                }
                sparkle(63,44,3,light)
            }
        }
        context.restoreGState()
        if t<1.75 {return}
    }
    if let accent {
        let y = 8 + Int(sin(t * 3) * 2)
        pixels(59, y, 2) {
            sprite(["......#......", ".....#*#.....", ".#..#*+*#..#.", "#*##*+++*##*#", "#+*+++*+++*+#",
                    ".#***+++***#.", ".#+++++++++#.", "..#########.."], ["#": 0x141432, "*": accent, "+": 0xffedac])
        }
        return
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
