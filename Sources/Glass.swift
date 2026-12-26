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

extension Board {
    func drawFight() {
        let game = fight!
        glass(bounds, radius: 26)
        let ring = NSBezierPath(ovalIn: NSRect(x: 16, y: 17, width: 36, height: 36))
        ring.lineWidth = 3
        NSColor.white.withAlphaComponent(0.2).setStroke()
        ring.stroke()
        let progress = NSBezierPath()
        progress.appendArc(withCenter: NSPoint(x: 34, y: 35), radius: 18, startAngle: -90,
                           endAngle: -90 + 360 * game.progress)
        progress.lineCapStyle = .round
        progress.lineWidth = 3
        color(mint).setStroke()
        progress.stroke()
        let symbol = NSImage(systemSymbolName: "fish.fill", accessibilityDescription: "Catch progress")!
        symbol.withSymbolConfiguration(.init(paletteColors: [.white]))?.draw(
            in: NSRect(x: 24, y: 25, width: 20, height: 20),
            from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        caption(held ? "Release to ease off" : "Hold to reel", 67, 11, 13, weight: .semibold)
        if started { caption("\(Int(ceil(16 - game.time)))s", 242, 12, 12, color(muted)) }
        let track = pill(NSRect(x: 66, y: 37, width: 204, height: 14))
        color(0x031321).withAlphaComponent(0.62).setFill()
        track.fill()
        let left = 66 + (game.target - game.width / 2) * 204
        let zone = pill(NSRect(x: left, y: 37, width: game.width * 204, height: 14))
        NSGradient(starting: color(0x92ffd4), ending: color(0x24be90))!.draw(in: zone, angle: 90)
        NSColor.white.withAlphaComponent(0.32).setStroke()
        track.stroke()
        let needle = pill(NSRect(x: 63 + 204 * game.tension, y: 32, width: 6, height: 24))
        color(ink).withAlphaComponent(0.4).setStroke()
        needle.lineWidth = 3
        needle.stroke()
        (game.onTarget ? NSColor.white : color(gold)).setFill()
        needle.fill()
        caption("×", 285, 20, 21, NSColor.white.withAlphaComponent(0.8))
        buttons.append((bounds, .reel))
        buttons.append((NSRect(x: 277, y: 10, width: 32, height: 48), .close))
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
