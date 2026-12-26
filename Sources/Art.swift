import AppKit

let ink = 0x0e182f
let panelColor = 0x192944
let slate = 0x263d5c
let light = 0xfff2d4
let muted = 0xa5beda
let mint = 0x77efbc
let gold = 0xffcb60

private var palette: [Int: NSColor] = [:]
func color(_ hex: Int) -> NSColor {
    if let value = palette[hex] { return value }
    let value = NSColor(srgbRed: Double(hex >> 16 & 255) / 255,
                        green: Double(hex >> 8 & 255) / 255,
                        blue: Double(hex & 255) / 255, alpha: 1)
    palette[hex] = value
    return value
}

func mix(_ a: Int, _ b: Int, _ ratio: Double) -> Int {
    var result = 0
    for shift in [0, 8, 16] {
        let value = Double(a >> shift & 255) * (1 - ratio) + Double(b >> shift & 255) * ratio
        result |= Int(value) << shift
    }
    return result
}

func tile(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: Int) {
    guard w > 0 && h > 0 else { return }
    color(c).setFill()
    NSRect(x: x, y: y, width: w, height: h).fill()
}

func bevel(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: Int, _ cut: Int = 4) {
    tile(x + cut, y, w - 2 * cut, h, c)
    tile(x, y + cut, w, h - cut * 2, c)
}

func pixels(_ x: Int, _ y: Int, _ scale: Int, _ draw: () -> Void) {
    NSGraphicsContext.saveGraphicsState()
    let context = NSGraphicsContext.current!.cgContext
    context.translateBy(x: CGFloat(x), y: CGFloat(y))
    context.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
    context.setShouldAntialias(false)
    draw()
    NSGraphicsContext.restoreGraphicsState()
}

func line(_ x: Int, _ y: Int, _ endX: Int, _ endY: Int, _ c: Int) {
    let length = max(abs(endX - x), abs(endY - y), 1)
    for i in 0...length {
        tile(x + i * (endX - x) / length, y + i * (endY - y) / length, 1, 1, c)
    }
}

func oval(_ x: Int, _ y: Int, _ rx: Int, _ ry: Int, _ c: Int) {
    for dy in -ry...ry {
        let half = Int((Double(rx) * sqrt(1 - pow(Double(dy) / (Double(ry) + 0.3), 2))).rounded())
        tile(x - half, y + dy, 2 * half + 1, 1, c)
    }
}

func ring(_ x: Int, _ y: Int, _ r: Int, _ c: Int) {
    let h = max(2, r / 3)
    for i in -r...r {
        let dy = Int((Double(h) * sqrt(1 - pow(Double(i) / Double(r), 2))).rounded())
        if abs(i + r / 2) < 2 || i == r / 3 { continue }
        tile(x + i, y + dy, 1, 1, c)
        tile(x - i, y - dy, 1, 1, c)
    }
}

func sparkle(_ x: Int, _ y: Int, _ r: Int, _ c: Int) {
    tile(x - r, y, 2 * r + 1, 1, c)
    tile(x, y - r, 1, 2 * r + 1, c)
}

func sprite(_ rows: [String], _ colors: [Character: Int]) {
    for (y, row) in rows.enumerated() {
        for (x, symbol) in row.enumerated() {
            if let c = colors[symbol] { tile(x, y, 1, 1, c) }
        }
    }
}

func logo() {
    let letters = [
        [30,17,17,17,17,17,30], [31,16,16,30,16,16,31],
        [15,16,16,14,1,1,30], [17,18,20,24,20,18,17],
        [30,17,17,30,16,16,16], [14,17,17,17,17,17,14],
        [17,25,25,21,19,19,17], [30,17,17,17,17,17,30]
    ]
    for shadow in [true, false] {
        for (index, rows) in letters.enumerated() {
            for (y, bits) in rows.enumerated() {
                for x in 0..<5 where bits & (16 >> x) != 0 {
                    tile(index * 6 + x, y + (shadow ? 1 : 0), 1, 1, shadow ? 0x9a503c : (y < 4 ? light : gold))
                }
            }
        }
    }
}

func coin(_ x: Int, _ y: Int) {
    pixels(x, y, 2) {
        oval(4, 5, 4, 4, 0xb86534)
        oval(4, 4, 4, 4, 0xffd554)
        oval(4, 4, 2, 2, 0xee9331)
        tile(4, 2, 1, 5, 0xffda6a)
        tile(2, 1, 3, 1, light)
    }
}

private let atlas: CGImage = {
    let url = Bundle.main.resourceURL!.appendingPathComponent("Creatures.png")
    return NSImage(contentsOf: url)!.cgImage(forProposedRect: nil, context: nil, hints: nil)!
}()

private var fishCache: [String: NSImage] = [:]

func drawFish(_ fish: Species, hidden: Bool = false) {
    let key = fish.name + (hidden ? "-hidden" : "")
    if fishCache[key] == nil {
        let image = atlas.cropping(to: fish.crop)!
        let source = NSImage(cgImage: image, size: fish.crop.size)
        if hidden {
            fishCache[key] = NSImage(size: source.size, flipped: false) { bounds in
                source.draw(in: bounds)
                color(0x516b89).setFill()
                bounds.fill(using: .sourceAtop)
                return true
            }
        } else {
            fishCache[key] = source
        }
    }
    let scale = min(34 / fish.crop.width, 22 / fish.crop.height)
    let width = fish.crop.width * scale
    let height = fish.crop.height * scale
    let bounds = NSRect(x: 17 - width / 2, y: 11 - height / 2, width: width, height: height)
    fishCache[key]!.draw(in: bounds, from: .zero, operation: .sourceOver, fraction: 1,
                         respectFlipped: true, hints: [.interpolation: NSImageInterpolation.high.rawValue])
}

func bobber(_ x: Int, _ y: Int, _ c: Int) {
    pixels(x - 4, y - 8, 1) {
        sprite(["....#....","...#r#...","...#r#...","..#####..",".#rrwrr#.","#rrrrrrr#","#wwwwwww#",".#wwwww#.","..#####.."],
               ["#": ink, "r": c, "w": light])
    }
}

func lake(_ tide: Tide, _ t: Double, _ save: Save, _ tension: Double? = nil) {
    let sky = [
        [0x7871b4, 0xee8f92, 0xffd68b, 0xa16f90, 0x644f80, 0xd58781, 0x523e78],
        [0x369de4, 0x74d7ee, 0xffebae, 0x549baf, 0x276580, 0x36c6cc, 0x175480],
        [0x18193f, 0x443580, 0xe38098, 0x4e427d, 0x29295f, 0x5966b1, 0x17234d]
    ][tide.rawValue]
    let frame = Int(t * 5)
    let night = tide == .night
    for y in 0..<48 {
        let step = y / 3 * 3
        let c = step < 24 ? mix(sky[0], sky[1], Double(step) / 24) : mix(sky[1], sky[2], Double(step - 24) / 21)
        tile(0, y, 208, 1, c)
    }
    let sun = night ? 0xfff0c1 : 0xfff4be
    let sy = tide == .morning ? 30 : 17
    oval(145, sy, 13, 13, mix(sky[1], sun, 0.2))
    oval(145, sy, 10, 10, sun)
    if night {
        tile(139, 14, 3, 2, 0xf6d9a4)
        tile(147, 20, 4, 3, 0xf6d9a4)
        tile(145, 23, 2, 1, 0xf6d9a4)
        for i in 1...48 {
            let x = (i * 71) % 208
            let y = (i * i * 31 + 3 * i) % 32 + 2
            if abs(x - 145) > 12 { sparkle(x, y, (frame / 4 + i) % 9 == 0 ? 1 : 0, i % 3 == 0 ? gold : light) }
        }
    }
    for (x, y) in [(10, 11), (63, 23), (95, 9), (155, 28), (182, 14)] {
        let c = night ? 0x5a447f : mix(sky[2], light, 0.66)
        tile(x, y, 27, 2, c)
        tile(x + 5, y - 2, 16, 2, c)
        tile(x + 10, y - 4, 7, 2, c)
        tile(x - 4, y + 3, 14, 1, c)
        tile(x + 22, y + 3, 12, 1, c)
    }
    for x in 0..<208 {
        let h = abs(x - 126) / 8 + Int(6 + 5 * sin(Double(x) * 0.12) + 2 * cos(Double(x) * 0.23))
        tile(x, 47 - h, 1, h + 1, sky[3])
        let bank = abs(x - 133) / 10 + (x * 17 % 7) / 2
        tile(x, 48 - bank, 1, bank, sky[4])
    }
    for y in 48..<88 {
        tile(0, y, 208, 1, mix(sky[5], sky[6], Double(y - 48) / 39))
    }
    for i in 0..<99 {
        let y = 48 + (i * 17) % 39
        let x = (i * 67 + Int(3 * sin(t + Double(i)))) % 208
        tile(x, y, i % 10 + 2, 1, mix(sky[5], i % 3 == 0 ? light : sky[6], 0.33))
    }
    for i in 0..<20 {
        let width = (i * 7 + frame / 3) % 19 + 3
        let shift = Int(5 * sin(Double(i) * 4 + t * 2))
        tile(145 + shift - width / 2, 48 + i * 2, width, 1, mix(sun, sky[6], Double(i) / 22))
    }
    for (x, bottom, h) in [(4,57,54), (17,58,39), (29,57,27), (192,54,29), (204,59,49), (179,52,17)] {
        tile(x - 1, bottom - h, 3, h, ink)
        for j in 0..<(h - 5) {
            let w = j / 5 + (j % 7) / 2
            tile(x - w, bottom - h + j, w * 2 + 1, 1, ink)
            if j % 7 < 4 { tile(x + (x < 50 ? w - 2 : -w), bottom - h + j, 3, 1, 0x30516a) }
        }
    }
    for x in [6, 42, 72] {
        tile(x, 64, 6, 20, ink)
        tile(x + 1, 66, 2, 15, 0x885046)
        tile(x - 3, 83, 13, 1, sky[5])
    }
    tile(0, 64, 82, 6, ink)
    for x in stride(from: 0, to: 82, by: 12) {
        tile(x, 62, 11, 5, 0x9a5643)
        tile(x, 62, 11, 2, 0xf4ab62)
        tile(x + 3, 65, 7, 1, 0x683e42)
    }
    let fx = 106 + Int(5 * sin(t * 1.6)) + Int((tension ?? 0) * 22)
    let fy = 73 + Int(1.6 * sin(t * 4))
    let tip = 30 - Int((tension ?? 0) * 9)
    line(62, 55, 80, tip + 5, ink)
    line(63, 55, 81, tip + 5, Save.colors[save.rod])
    line(80, tip + 5, 91, tip, Save.colors[save.rod])
    line(91, tip, fx, fy - 6, 0xffdfa2)
    ring(fx, fy, 9 + frame % 5, light)
    ring(fx, fy + 1, 15 + frame % 5, sky[5])
    bobber(fx, fy, Save.colors[save.float + 3])
    pixels(34, 32, 2) {
        sprite([".......##...##...", "......#oo###oo#..", ".....#yyyyyyyy#..",
                ".....#yyyyyyyy#..", "....#rrrrrrrrrr#.", "...#yyyyyyyyyyyy#",
                "....##oowwooo#...", "....#ooowwowo#...", "....#ooowwokw#...",
                ".##..#owwwwww#...", "#oo#..#rrrrrrr##.", "#ow#.#bbbbbowwoo#",
                ".#o##bbbbbbow###.", "..#oo#bbbbbooo#..", "...###wwww#www#.."],
               ["#": ink, "o": 0xf9954e, "w": light, "y": gold, "r": 0xc4513e,
                "k": frame % 23 == 22 ? light : ink, "b": 0x3686a3])
    }
    for x in [0, 4, 8, 11, 16, 21, 186, 191, 195, 200, 205] {
        let h = x * 31 % 13 + 6
        line(x, 87, x - 3, 87 - h, ink)
        line(x + 1, 87, x + 5, 89 - h, 0x245066)
        tile(x - 3, 87 - h, 2, 5, 0xa06049)
        oval(x, 88, 6, 3, ink)
    }
}

func appIcon(_ dimension: Int) {
    let context = NSGraphicsContext.current!.cgContext
    context.scaleBy(x: CGFloat(dimension) / 64, y: CGFloat(dimension) / 64)
    context.setShouldAntialias(false)
    bevel(4, 4, 56, 56, ink, 7)
    bevel(7, 7, 50, 50, 0x23698c, 5)
    bevel(9, 9, 46, 46, 0x194669, 4)
    ring(32, 42, 22, 0x48dbdf)
    ring(32, 42, 15, 0xadfff2)
    pixels(16, 11, 4) { bobber(4, 8, 0xff664a) }
    sparkle(16, 18, 3, light)
    sparkle(49, 27, 2, gold)
}
