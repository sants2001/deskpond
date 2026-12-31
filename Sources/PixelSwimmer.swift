import AppKit

final class PixelSwimmer {
    private let id: Int
    private let scale: CGFloat
    private let body: CGImage
    private let shade: Int
    private let tone: Int
    private let glint: Int
    private let outline = 0x110d23

    private static func surface() -> CGContext {
        let c = CGContext(data: nil, width: 160, height: 120, bitsPerComponent: 8, bytesPerRow: 640,
                          space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.setShouldAntialias(false)
        c.scaleBy(x: 2, y: 2)
        c.translateBy(x: 40, y: 8)
        return c
    }

    init?(id: Int, art: Portrait, dressed: Bool) {
        self.id = id
        scale = art.scale
        let edge: [(Double, Double)]
        let colors = dressed ? Outfit.all[id].limbColors : nil
        switch id {
        case 12, 72:
            edge = [(0,24),(10,24),(16,21),(23,19),(32,16),(46,14),(46,0)]
            (shade,tone,glint) = colors ?? (id == 12 ? (0x9b285f,0xf77bad,0xffdfc7) : (0x5b69b8,0xb1caff,0xf9faff))
        case 18:
            edge = [(21,18),(23,22),(36,23),(41,20),(55,19),(55,0)]
            (shade,tone,glint) = colors ?? (0x763f91,0xca87ce,0xffdecd)
        case 30:
            edge = [(20,16),(26,20),(38,20),(42,17),(60,19),(60,0)]
            (shade,tone,glint) = colors ?? (0xbc5b08,0xffbc0a,0xffed86)
        case 86:
            edge = [(9,16),(20,17),(19,26),(26,30),(45,28),(50,18),(65,17),(65,0)]
            (shade,tone,glint) = colors ?? (0x7644ad,0xb887ed,0xffcfc5)
        case 27:
            edge = [(9,14),(23,19),(26,26),(29,36),(68,36),(68,0)]
            (shade,tone,glint) = colors ?? (0xad5324,0xffb957,0xffefbc)
        case 88:
            edge = [(28,9),(31,20),(36,25),(52,32),(68,30),(68,0)]
            (shade,tone,glint) = colors ?? (0x82153b,0xcd2840,0xff9164)
        case 97:
            edge = [(19,16),(20,18),(29,21),(30,28),(24,36),(28,42),(68,44),(68,0)]
            (shade,tone,glint) = colors ?? (0x9e5346,0xefaf80,0xffecc8)
        case 100:
            edge = [(25,12),(29,20),(42,22),(45,19),(68,20),(68,0)]
            (shade,tone,glint) = colors ?? (0x9f1c44,0xf54368,0xffb398)
        case 4:
            edge = [(0,17),(19,20),(25,22),(41,21),(51,31),(68,33),(68,0)]
            (shade,tone,glint) = colors ?? (0xa62010,0xfc5620,0xffca63)
        case 13, 61:
            edge = id == 13 ? [(15,11),(19,17),(29,23),(39,23),(50,17),(53,11)]
                            : [(24,11),(21,18),(29,25),(39,25),(47,18),(46,10)]
            if id == 13 {
                (shade,tone,glint) = dressed ? (0xa84727,0xff9242,0xffeba5) : (0x164196,0x348cf1,0xb7ebfc)
            } else {
                (shade,tone,glint) = colors ?? (0xa12219,0xff5420,0xffcf78)
            }
        case 82:
            edge = [(0,44),(46,44),(46,0)]
            (shade,tone,glint) = colors ?? (0x643721,0xb57838,0xffcf7b)
        default: return nil
        }
        let c = Self.surface()
        c.saveGState()
        c.scaleBy(x: scale, y: -scale)
        c.translateBy(x: -34, y: -44)
        c.move(to: CGPoint(x: edge[0].0, y: -22))
        for (x,y) in edge { c.addLine(to: CGPoint(x: x, y: y)) }
        c.addLine(to: CGPoint(x: edge.last!.0, y: -22))
        c.closePath()
        c.clip()
        c.translateBy(x: 34, y: 44)
        c.scaleBy(x: 1 / scale, y: -1 / scale)
        c.interpolationQuality = .none
        c.draw(art.image, in: CGRect(x: -34, y: 0, width: 68, height: 44))
        c.restoreGState()
        body = c.makeImage()!
    }

    func frame(_ index: Int, count: Int) -> NSImage {
        let phase = 2 * Double.pi * Double(index) / Double(count)
        let c = Self.surface()
        c.saveGState()
        c.scaleBy(x: scale, y: -scale)
        c.translateBy(x: -34, y: -44)
        switch id {
        case 12,72: jelly(c, phase)
        case 18,30,86: octopus(c, phase)
        case 4,13,61: crab(c, phase)
        case 82: limb(c, width: 1.7) { t in (40 + 26*t, 22 + 3*t*sin(phase)) }
        default: tendrils(c, phase)
        }
        c.restoreGState()
        c.draw(body, in: CGRect(x: -40, y: -8, width: 80, height: 60))
        return NSImage(cgImage: c.makeImage()!, size: NSSize(width: 160, height: 120))
    }

    private func dot(_ c: CGContext, _ x: Double, _ y: Double, _ r: Double, _ pigment: Int) {
        c.setFillColor(color(pigment).cgColor)
        c.fillEllipse(in: CGRect(x: x-r, y: y-r, width: 2*r, height: 2*r))
    }

    private func limb(_ c: CGContext, width: Double, end: Double = 0.55, rings: Bool = false,
                      path: (Double) -> (Double,Double)) {
        let steps = (0...42).map { i -> (Double,Double,Double) in
            let t = Double(i)/42
            let (x,y) = path(t)
            return (x,y,width*(1-t) + end*t)
        }
        for (x,y,r) in steps { dot(c,x,y,r+0.95,outline) }
        for (x,y,r) in steps { dot(c,x,y,r,shade) }
        for (x,y,r) in steps { dot(c,x-0.14*r,y-0.18*r,0.78*r,tone) }
        for (i,s) in steps.enumerated() where i % 9 < 4 {
            let (x,y,r) = s
            dot(c,x-0.32*r,y-0.5*r,max(0.38,0.21*r),glint)
        }
        if rings {
            for i in [12,24] {
                let (x,y,r) = steps[i]
                dot(c,x,y,0.85*r,0x2533a8)
                dot(c,x,y,0.39*r,tone)
            }
        }
    }

    private func jelly(_ c: CGContext, _ phase: Double) {
        for n in [0,7,1,6,2,5,3,4] {
            let lane = Double(n) - 3.5
            let length = 25 + 3*cos(lane*1.3) + 0.45*lane
            let frill = abs(lane) < 1
            limb(c,width:frill ? 3.4 : 1.36,end:frill ? 1.1 : 0.72) { t in
                let wave = phase - 7*t + lane*0.61
                let ripple = frill ? 1.1*sin(24*t + wave) : 0
                let drift = (6 + 3.4*lane)*t + (1.5+2*t)*sin(wave)
                return (24 + 3.5*lane + drift + ripple, 14 - 1.35*lane + t*(length+2.2*cos(wave)))
            }
        }
    }

    private func octopus(_ c: CGContext, _ phase: Double) {
        let dumbo = id == 86
        let lift = dumbo ? 7.0 : id == 30 ? -2.0 : 0
        for n in [0,7,3,5,1,6,2,4] {
            let lane = Double(n)-3.5
            let sign = lane < 0 ? -1.0 : 1.0
            let beat = phase + 1.4*lane
            let reach = (dumbo ? 4.4 : 6.05) * lane
            let drop = (dumbo ? 14.0 : 20.0) - 1.1*lane*lane
            let flip = n % 3 == 0 ? -sign : sign
            let r = (dumbo ? 2.6 : 3.65) + 0.7*cos(beat)
            limb(c,width:dumbo ? 3.7 : 4.1,end:0.72,rings:id == 30) { t in
                let extend = min(1,t/0.68)
                let turn = max(0,t-0.68)/0.32 * (2.4+1.2*sin(beat-2))
                let swing = (2.5*sin(beat-4*t) - 2*sign)*extend + sign*2*sin(.pi*extend)
                let x = 33 + lane*1.8 + reach*extend + swing
                let y = 18 + lift + (drop + 2.5*sin(beat-2*t))*extend + 2*sin(.pi*extend)
                let angle = atan2(drop,reach)
                let dx = r*(sin(angle+flip*turn)-sin(angle))*flip
                let dy = r*(cos(angle)-cos(angle+flip*turn))*flip
                return (x+dx,y+dy)
            }
        }
    }

    private func tendrils(_ c: CGContext, _ phase: Double) {
        let vampire = id == 88
        let root = id == 27 ? 23.0 : id == 97 ? 31 : 35
        let base = id == 97 ? 24.0 : 17.0
        for n in 0..<8 {
            let lane = Double(n)/7
            let reach = id == 97 ? root - 7 - 4*lane*lane : root - 7
            let length = reach + (id == 100 && n % 4 == 1 ? 6.0 : 2.3*cos(3*Double(n)))
            let angle = (vampire ? -0.34 : -0.2) + (vampire ? 1.35 : 1.6)*lane
            let width = vampire ? 7.2 : id == 97 ? 1.55 : 2.4
            limb(c,width:width,end:vampire ? 1.15 : 0.7) { t in
                let wave = phase - t*5 + 3*lane
                let drift = 3.1*t*sin(wave)
                let x = root - length*cos(angle)*t + drift*sin(angle)
                let y = base + 6*(lane-0.5) + length*sin(angle)*t + drift*cos(angle)
                return (x, y)
            }
        }
    }

    private func crab(_ c: CGContext, _ phase: Double) {
        let hermit = id == 4
        for sign in [-1.0,1.0] {
            if !hermit || sign > 0 {
                for i in 0..<3 {
                    let step = phase + (sign < 0 ? .pi : 0) + Double(i) * .pi
                    let row = Double(i)
                    let rise = max(0,cos(step))
                    let base = hermit ? 29.0 : 34
                    let knee = base + sign * (hermit ? 19-6*row : 24-2.4*row) + 0.9*sin(step)
                    let joint = (hermit ? 22.0 : 10) + 4*row - 2*rise
                    let foot = knee + sign * (hermit ? 6 : 7-row) + 1.7*sin(step)
                    let floor = (hermit ? 41.0 : 33+4*row) - 4*rise
                    limb(c,width:2.6,end:2.6) { t in
                        (base + sign*8 + (knee-base-sign*8)*t, 18+(joint-18)*t)
                    }
                    limb(c,width:2.85) { t in
                        (knee+(foot-knee)*t + sign*2.6*sin(.pi*t),joint+(floor-joint)*t)
                    }
                }
            }
            let wave = phase + sign*1.3
            let px = hermit ? 21 + 6*sign : 34 + 17*sign
            let py = (hermit ? 28.0 : 26.0) + 1.4*cos(wave)
            let open = 2.0+1.4*sin(wave)
            limb(c,width:2.6,end:3.6) { t in
                let start = hermit ? 28.0 : 34 + sign*9
                return (start+(px-start)*t, 17+(py-17)*t)
            }
            for side in [-1.0,1.0] {
                limb(c,width:3.4,end:0.85) { t in
                    let spread = side*(open*t+2*sin(.pi*t))
                    if hermit { return (px-5*t+spread,py+13*t) }
                    return (px-sign*11*t,py+9*t+spread)
                }
            }
            dot(c,px,py,5.8,outline)
            dot(c,px,py,4.9,shade)
            dot(c,px,py-1,4.0,tone)
            dot(c,px-1,py-2,1.5,glint)
            dot(c,px+1.6,py-2.5,0.7,glint)
        }
    }
}
