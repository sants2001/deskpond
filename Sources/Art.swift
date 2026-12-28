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

private func fishImage(_ fish: Species, hidden: Bool) -> NSImage {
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
    return fishCache[key]!
}

final class SwimCycle {
    private static let mesh = [UInt8](try! Data(contentsOf: Bundle.main.url(forResource: "Swim", withExtension: "bin")!))
    private let source: CGContext
    private let rig: Int
    private var frames: [Int: NSImage] = [:]
    private static let count = 40

    private static func bitmap(_ width: Int, _ height: Int) -> CGContext {
        CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    }

    init(_ fish: Species) {
        rig = Int(Self.mesh[fish.sprite])
        source = Self.bitmap(204, 132)
        source.draw(atlas.cropping(to: fish.crop)!, in: CGRect(origin: .zero, size: fish.crop.size))
    }

    private func frame(_ index: Int) -> NSImage {
        if let image = frames[index] { return image }
        let result = Self.bitmap(240, 180)
        let input = source.data!.assumingMemoryBound(to: UInt32.self)
        let output = result.data!.assumingMemoryBound(to: UInt32.self)
        let mesh = Self.mesh
        let start = Species.count + (rig * Self.count + index) * 41 * 31 * 2
        // Inverse maps use quarter-pixel offsets on a 6 px grid, with an 18 x 24 px margin.
        for y in 0..<180 {
            let row = start + y / 6 * 82
            let v = y % 6
            for x in 0..<240 {
                let cell = row + x / 6 * 2
                let u = x % 6
                func offset(_ i: Int) -> Int {
                    let a = Int(mesh[i]) * (6-u) + Int(mesh[i+2]) * u
                    let b = Int(mesh[i+82]) * (6-u) + Int(mesh[i+84]) * u
                    return (a * (6-v) + b * v + 72) / 144 - 32
                }
                let sx = x - 18 + offset(cell)
                let sy = y - 24 + offset(cell+1)
                if (0..<204).contains(sx), (0..<132).contains(sy) {
                    output[y * 240 + x] = input[sy * 204 + sx]
                }
            }
        }
        let image = NSImage(cgImage: result.makeImage()!, size: CGSize(width: 240, height: 180))
        frames[index] = image
        return image
    }

    func draw(_ phase: Double) {
        let i = Int((phase * Double(Self.count) / (2 * .pi)).rounded()) % Self.count
        let index = i < 0 ? i + Self.count : i
        frame(index).draw(in: NSRect(x: -20, y: -15, width: 40, height: 30), from: .zero,
                          operation: .sourceOver, fraction: 1, respectFlipped: true,
                          hints: [.interpolation: NSImageInterpolation.high.rawValue])
    }
}

func drawFish(_ fish: Species, hidden: Bool = false) {
    let scale = min(34 / fish.crop.width, 22 / fish.crop.height)
    let width = fish.crop.width * scale
    let height = fish.crop.height * scale
    let bounds = NSRect(x: 17 - width / 2, y: 11 - height / 2, width: width, height: height)
    fishImage(fish, hidden: hidden).draw(in: bounds, from: .zero, operation: .sourceOver, fraction: 1,
                         respectFlipped: true, hints: [.interpolation: NSImageInterpolation.high.rawValue])
}

func bobber(_ x: Int, _ y: Int, _ c: Int) {
    pixels(x - 4, y - 8, 1) {
        sprite(["....#....","...#r#...","...#r#...","..#####..",".#rrwrr#.","#rrrrrrr#","#wwwwwww#",".#wwwww#.","..#####.."],
               ["#": ink, "r": c, "w": light])
    }
}

func fishingCat(_ frame: Int) {
    sprite([".......##...##...", "......#oo###oo#..", ".....#yyyyyyyy#..",
            ".....#yyyyyyyy#..", "....#rrrrrrrrrr#.", "...#yyyyyyyyyyyy#",
            "....##oowwooo#...", "....#ooowwowo#...", "....#ooowwokw#...",
            ".##..#owwwwww#...", "#oo#..#rrrrrrr##.", "#ow#.#bbbbbowwoo#",
            ".#o##bbbbbbow###.", "..#oo#bbbbbooo#..", "...###wwww#www#.."],
           ["#": ink, "o": 0xf9954e, "w": light, "y": gold, "r": 0xc4513e,
            "k": frame % 23 == 22 ? light : ink, "b": 0x3686a3])
}

func dockCat(_ frame: Int, greeting: Int?) {
    guard let greeting else {
        pixels(34, 32, 2) { fishingCat(frame) }
        return
    }
    let tick = greeting % 16, mood = greeting / 16
    let pose = min(tick, 15 - tick)
    let hop = [0, 1, 3, 2, 1, 0, 0, 0][pose]
    let lift = mood == 2 ? [0, 0, 1, 2, 3, 3, 2, 2][pose] : 0
    let wink = mood == 1 && (4...10).contains(tick)
    let happy = mood == 0 && pose >= 2
    let colors: [Character: Int] = ["#": ink, "o": 0xf9954e, "w": light, "r": 0xc4513e,
        "p": 0xff8682, "b": 0x3686a3, "y": gold, "s": 0xe47942, "h": 0xff4567]
    pixels(34, 32, 2) {
        let wag = (tick / 2) % 3
        pixels(0, 9, 1) {
            let tails = [
                [".##...", "#oo#..", "#ow#..", ".#o##.", "..#oo#", "...###"],
                ["......", "##....", "#w#...", "#oo##.", ".##oo#", "...###"],
                ["......", "......", "###...", "#wo##.", ".##oo#", "...###"]
            ]
            sprite(tails[wag], colors)
        }
        pixels(4, 10, 1) {
            sprite(["..#rrrrrrr##.", ".#bbbbbowwoo#", "#bbbbbbow###.", ".#bbbbbooo#..", ".#wwww#www#.."],colors)
        }
        pixels(4, 3 - hop / 2, 1) {
            sprite([".##.....##.", "#oo#####oo#", "#oooowwooo#", "#ooooooooo#",
                    "#oowwwwwoo#", "#ppwwwwwpp#", ".#wwwwwww#.", "..#rrrrrr#."],colors)
            for eye in [2, 8] {
                if happy || (wink && eye == 8) {
                    tile(eye,3,1,1,ink)
                    tile(eye-1,4,1,1,ink)
                    tile(eye+1,4,1,1,ink)
                } else {
                    tile(eye,3,1,2,ink)
                }
            }
            tile(5,5,1,1,ink)
            if happy || lift > 0 { tile(5,6,1,1,0xed6375) }
        }
        pixels(3, -1 - hop / 2 - lift, 1) {
            sprite([lift > 0 ? "....######...." : "....##...##...",
                    lift > 0 ? "...#yyyyyy#..." : "...#oo###oo#..", "..#yyyyyyyy#..",
                    "..#yyyyyyyy#..", ".#rrrrrrrrrr#.", "#yyyyyyyyyyyy#"],colors)
        }
        if mood == 1 && pose > 0 {
            let swing = [0,1,2,1,0,0,1,2][tick % 8]
            pixels(swing,6 + (pose == 1 ? 2 : 0),1) {
                sprite([".##..","#ww#.","#wp#.",".#o#.",".#bo#","..#bb"],colors)
            }
        }
    }
    guard pose >= 1 else { return }
    if mood == 0 {
        let large = (3...11).contains(tick)
        let heart = large ? [".###.###.", "#wwh#hhh#", "#whhhhhh#", "#hhhhhhr#", ".#hhhhr#.", "..#hhr#..", "...#r#...", "....#...."] :
            [".#.#.","#whh#","#hhh#",".#h#.","..#.."]
        let x = 86 + (tick / 4) % 2
        pixels(x - (large ? 9 : 5), 17 - tick / 2, 2) { sprite(heart,colors) }
        if pose > 3 { sparkle(x+6,26,1,light); sparkle(x-13,24,2,gold) }
    } else if mood == 1 {
        let x = 28 - tick / 4
        line(x,44,x-4,42,light)
        line(x,48,x-5,49,mint)
        if tick % 4 < 2 { sparkle(72,35,2,gold) }
    } else {
        sparkle(37,32-hop-lift,pose % 3 + 1,light)
        sparkle(69,27-hop,pose % 4,gold)
        sparkle(77,23,pose % 3,light)
    }
}

func lake(_ tide: Tide, _ t: Double, _ save: Save, _ tension: Double? = nil, greeting: Int? = nil, backdrop: Bool = false) {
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
    line(63, 55, 81, tip + 5, save.activeRod.info.tint)
    line(80, tip + 5, 91, tip, save.activeRod.info.tint)
    line(91, tip, fx, fy - 6, 0xffdfa2)
    ring(fx, fy, 9 + frame % 5, light)
    ring(fx, fy + 1, 15 + frame % 5, sky[5])
    if !backdrop {
        bobber(fx, fy, save.activeFloat.info.tint)
        dockCat(frame, greeting: greeting)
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

func shopSprite(_ item: ShopItem, time: Double) {
    let c = item.info.tint
    let shade = mix(c, ink, 0.55)
    let shimmer = mix(c, light, 0.5)
    let shine = Int(time * 2) % 3
    switch item.tab {
    case .rods:
        for i in 0..<3 { line(2 + i, 21, 14 + i, 5, i == 1 ? c : shade) }
        line(15, 5, 21, 2, c)
        line(21, 2, 21, 13, muted)
        for i in 0...2 { line(1 + i, 22, 6 + i, 16, i == 1 ? 0xec9d58 : 0x854730) }
        for i in 0..<3 {
            let y = 7 + i * 4
            tile(13 - i * 3, y, 3, 1, light)
        }
        oval(10, 17, 4, 4, ink)
        oval(10, 17, 3, 3, shade)
        oval(10, 17, 2, 2, c)
        tile(9, 16, 2, 1, light)
        tile(11, 18, 3, 1, gold)
        oval(21, 14, 1, 2, c)
        tile(20, 14, 3, 1, light)
        switch item {
        case .tempo:
            oval(5, 6, 4, 4, c)
            oval(5, 6, 3, 3, ink)
            tile(5, 4, 1, 3, light)
            line(5, 6, 7, 5 + shine, c)
        case .trawler:
            oval(5, 6, 3, 3, c)
            oval(5, 6, 2, 2, ink)
            for i in [1, 8] { tile(i, 6, 2, 1, shimmer); tile(5, i + 1, 1, 2, shimmer) }
            tile(5, 6, 1, 1, gold)
        case .foam:
            for (x, y, r) in [(4, 8, 3), (8, 3, 2)] {
                oval(x, y, r, r, c)
                oval(x, y, r - 1, r - 1, shade)
                tile(x - 1, y - 1, 2, 1, light)
            }
        case .bounty:
            oval(5, 6, 4, 4, shade)
            oval(5, 5, 4, 4, c)
            oval(5, 5, 3, 3, 0xf79333)
            tile(4, 3, 2, 5, light)
            sparkle(8, 3, 1 + shine, light)
        case .scout:
            oval(5, 6, 4, 4, c)
            oval(5, 6, 3, 3, shade)
            line(5, 6, 7, 3, 0xff7458)
            line(5, 6, 3, 9, light)
            tile(5, 6, 1, 1, gold)
        default: break
        }
        return
    case .floats: pixels(3, 3, 2) { bobber(4, 8, c) }; return
    case .scenes: return
    case .decor:
        decorImages[item]!.draw(in: NSRect(x: 0, y: 0, width: 24, height: 24), from: .zero,
                                operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
    }
}

let decorImages: [ShopItem: NSImage] = {
    let source = NSImage(contentsOf: Bundle.main.resourceURL!.appendingPathComponent("Decor.png"))!
    let atlas = source.cgImage(forProposedRect: nil, context: nil, hints: nil)!
    var images: [ShopItem: NSImage] = [:]
    for (i, item) in ShopTab.decor.items.enumerated() {
        let edges = i < 4 ? [0, 448, 887, 1330, atlas.width] : [0, 409, 893, 1330, atlas.width]
        let x = edges[i % 4]
        let y = i < 4 ? 0 : 429
        let cell = CGRect(x: x, y: y, width: edges[i % 4 + 1] - x, height: i < 4 ? 429 : atlas.height - y)
        let crop = atlas.cropping(to: cell)!
        images[item] = NSImage(cgImage: crop, size: NSSize(width: crop.width, height: crop.height))
    }
    return images
}()
