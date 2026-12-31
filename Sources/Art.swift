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

func shape(_ c:Int, _ v:[(Int,Int)]) {
    for y in v.map(\.1).min()!..<v.map(\.1).max()! {
        var edges = [Int]()
        for i in v.indices {
            let (x1,y1) = v[i], (x2,y2) = v[(i+1)%v.count]
            if (y1<=y) != (y2<=y) {
                edges.append(x1+(x2-x1)*(y-y1)/(y2-y1))
            }
        }
        edges.sort()
        for i in stride(from:0,to:edges.count,by:2) {
            tile(edges[i],y,edges[i+1]-edges[i]+1,1,c)
        }
    }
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

struct Portrait {
    let image: CGImage
    let scale: CGFloat
}

private func reefSheet(_ id: Int, _ dressed: Bool) -> CGImage {
    let name = "Reef\(id)" + (dressed ? "Outfit" : "")
    let url = Bundle.main.url(forResource:name,withExtension:"png")!
    return NSImage(contentsOf:url)!.cgImage(forProposedRect:nil,context:nil,hints:nil)!
}

private var costumeCache: [Int: Portrait] = [:]
private func portrait(_ fish: Species, dressed: Bool) -> Portrait {
    if fish.sprite >= Species.atlasCount {
        let frame = reefSheet(fish.sprite,dressed).cropping(to:CGRect(x:18,y:24,width:204,height:132))!
        return Portrait(image:frame,scale:1)
    }
    if !dressed { return Portrait(image: atlas.cropping(to: fish.crop)!, scale: 1) }
    if let image = costumeCache[fish.sprite] { return image }
    let image = CostumeScene(rawValue:fish.sprite).map { Portrait(image:$0.render(fish),scale:1) }
        ?? Outfit.all[fish.sprite].dressed(atlas.cropping(to:fish.crop)!, id:fish.sprite)
    costumeCache[fish.sprite] = image
    return image
}

private var fishCache: [String: NSImage] = [:]

private func fishImage(_ fish: Species, hidden: Bool, dressed: Bool) -> NSImage {
    let key = fish.name + (hidden ? "-hidden" : dressed ? "-dress" : "")
    if fishCache[key] == nil {
        let image = portrait(fish, dressed: dressed && !hidden).image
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
    private let pixelSwimmer: PixelSwimmer?
    private let scene: (CostumeScene, Species, SwimCycle)?
    private let source: CGContext
    private let reef: CGImage?
    private let rig: Int
    private var frames: [Int: NSImage] = [:]
    private static let count = 40

    private static func bitmap(_ width: Int, _ height: Int) -> CGContext {
        CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    }

    init(_ fish: Species, dressed: Bool = false) {
        reef = fish.sprite >= Species.atlasCount ? reefSheet(fish.sprite,dressed) : nil
        rig = reef == nil ? Int(Self.mesh[fish.sprite]) : 0
        source = Self.bitmap(204, 132)
        if reef != nil { scene = nil; pixelSwimmer = nil; return }
        if dressed, let costume = CostumeScene(rawValue:fish.sprite) {
            scene = (costume,fish,SwimCycle(fish))
            pixelSwimmer = nil
            return
        }
        scene = nil
        let art = portrait(fish, dressed: dressed)
        source.draw(art.image, in: CGRect(origin: .zero, size: fish.crop.size))
        pixelSwimmer = PixelSwimmer(id: fish.sprite, art: art, dressed: dressed)
    }

    private func frame(_ index: Int) -> NSImage {
        if let image = frames[index] { return image }
        if let reef {
            let frame = reef.cropping(to:CGRect(x:index%8*240,y:index/8*180,width:240,height:180))!
            let image = NSImage(cgImage:frame,size:CGSize(width:240,height:180))
            frames[index] = image
            return image
        }
        if let (costume,fish,base) = scene {
            let frame = costume.render(fish,swimmer:base,phase:Double(index)*2 * .pi/Double(Self.count))
            let image = NSImage(cgImage:frame,size:NSSize(width:240,height:180))
            frames[index] = image
            return image
        }
        if let pixelSwimmer {
            let image = pixelSwimmer.frame(index, count: Self.count)
            frames[index] = image
            return image
        }
        let result = Self.bitmap(240, 180)
        let input = source.data!.assumingMemoryBound(to: UInt32.self)
        let output = result.data!.assumingMemoryBound(to: UInt32.self)
        let mesh = Self.mesh
        let start = Species.atlasCount + (rig * Self.count + index) * 41 * 31 * 2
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

    var pixelAligned: Bool { reef != nil || scene != nil || pixelSwimmer != nil }

    func draw(_ phase: Double, crisp: Bool = false) {
        let i = Int((phase * Double(Self.count) / (2 * .pi)).rounded()) % Self.count
        let index = i < 0 ? i + Self.count : i
        frame(index).draw(in: NSRect(x: -20, y: -15, width: 40, height: 30), from: .zero,
                          operation: .sourceOver, fraction: 1, respectFlipped: true,
                          hints: [.interpolation: (crisp || pixelAligned ? NSImageInterpolation.none : .high).rawValue])
    }
}

func drawFish(_ fish: Species, hidden: Bool = false, dressed: Bool = false) {
    let scale = min(34 / fish.crop.width, 22 / fish.crop.height)
    let width = fish.crop.width * scale
    let height = fish.crop.height * scale
    let bounds = NSRect(x: 17 - width / 2, y: 11 - height / 2, width: width, height: height)
    let transform = NSGraphicsContext.current!.cgContext.ctm
    let sharp = hypot(transform.a,transform.b) >= 3
    fishImage(fish, hidden: hidden, dressed: dressed).draw(in: bounds, from: .zero, operation: .sourceOver, fraction: 1,
                         respectFlipped: true, hints: [.interpolation: (sharp ? NSImageInterpolation.none : .high).rawValue])
}

func pierBorder(_ id: Int) {
    let tint = [0xd99452,0x47d8aa,0xff6968,0x29b9f5,0xba79ff,0xff8133,0x56ecff,0xffc237][id]
    let low = [0x794135,0x146973,0x993557,0x2d509c,0x602eb4,0xb72b40,0x6b48ce,0xa34c1a][id]
    let hi = [0xffda8a,0xcaffdf,0xffc08c,0xafffff,0xffcbff,0xffec70,0xbbffe5,0xffffac][id]
    let fill = [0x342436,0x0c3b45,0x4e2440,0x103365,0x331955,0x501c34,0x192558,0x451c43][id]
    let night = 0x080d23
    bevel(0,2,41,29,night,3)
    bevel(1,3,39,27,low,2)
    bevel(2,4,37,25,tint,2)
    bevel(3,5,35,23,night,2)
    bevel(4,6,33,21,ink,2)
    for y in 7...25 {
        let inset = y == 7 || y == 25 ? 1 : 0
        tile(4+inset,y,33-2*inset,1,mix(fill,ink,Double(y-7)/20))
    }
    tile(5,3,31,1,hi)
    tile(7,28,27,1,low)
    tile(5,28,8,1,hi)
    tile(2,7,1,10,hi)
    let colors: [Character:Int] = ["#":night,"s":low,"m":tint,"h":hi,"w":0xffffff,"r":0xff4564,"a":0xffac3f,"g":0xffea89,"b":0x40ebdc,"v":0xc173ff]
    func mark(_ x:Int, _ y:Int, _ rows:[String]) {
        pixels(x,y,1) { sprite(rows,colors) }
    }
    for side in 0...1 {
        let cg = NSGraphicsContext.current!.cgContext
        cg.saveGState()
        if side == 1 { cg.translateBy(x:41,y:0); cg.scaleBy(x:-1,y:1) }
        switch id {
        case 0:
            for y in [2,24] {
                mark(0,y,[".####..","#hmms##","#mhhsms","#ms#sh#","#ssmhh#",".#shh#.","..###.."])
            }
            for y in [10,18] { tile(1,y,2,1,low); tile(2,y+1,1,1,tint) }
            tile(10,4,5,1,low)
        case 1:
            for (x,y,r) in [(4,5,3),(9,3,2),(2,10,1),(2,21,2),(9,28,2)] {
                oval(x,y,r+1,r+1,night); oval(x,y,r,r,low)
                oval(x,y-1,max(0,r-1),max(0,r-1),tint); tile(x-1,y-1,1,1,0xffffff)
            }
            mark(0,23,["..####..",".#hwwh#.","#hmmshw#","#mh##.h#","#smhh#..",".#smhhmm","..##ssmm"])
        case 2:
            mark(0,17,["..h.....","..m.....","..m.h...","h.m.m...","m.mmm..h","mmmms..m",".sm..h.m","..m..mmm","..mm.m..","...mmm..","..msmmhh",".hmmssmm",".msmmssh"])
            mark(1,1,["..h..h..",".hmhmm..","hmmmmmh.",".mmgmmmh","hmmsmm..",".mhmhm..","...m...."])
            tile(11,2,3,2,hi)
        case 3:
            mark(0,20,[".....###.","...##hwh#","..#hwmmh#",".#hmm##m#",".#hm#..#.","#wmm#....","#hmsm##..","#mmsshmhh",".#mmssmmm","..#ssmmss"])
            mark(1,1,["...h...",".hhwhh.",".hwbmh.", "hwbbsmh",".hmsmh.","..hmh..","...m..."])
            tile(8,4,8,1,low)
            tile(2,13,1,4,low)
        case 4:
            for y in [0,21] {
                mark(0,y,["...#...","..#h#..",".#whm#.","#hwmmm#","#hmmms#","#hmmss#",".#mss#.","..#s#..","...#..."])
            }
            mark(5,24,["....#.", "...#h#","..#wm#",".#hms#","#mss#.","###..."])
            tile(1,13,3,3,hi)
            tile(2,14,1,2,tint)
        case 5:
            mark(0,18,["...h....","...m....","..ms....",".hm..m..",".hm.m...","hammms..","mhammsh.","mhhamm..","shghamm.",".shghamm","..sshgha","...sssms"])
            mark(0,0,["..h......","..ma..h..",".smahm...","smmhmaahh","smghhmm..",".shams...","..ss....."])
            tile(11,4,5,1,hi)
        case 6:
            for x in 1...19 {
                let t = Double(x-1)/18
                let c = t<0.5 ? mix(0xa36aff,0x45dcff,2*t) : mix(0x45dcff,0x9affb9,2*t-1)
                let top = 3+Int(1.6*sin(Double(x)*0.47))
                tile(x,top,1,3,c); tile(x,top,1,1,mix(c,light,0.55))
                tile(x,29-(top-2),1,2,mix(c,low,0.33))
            }
            mark(0,2,["...w...","..hhh..","whhwhhw","..hhh..","...w..."])
            mark(1,23,["..b..","..w..","bwwwb","..w..","..b.."])
            tile(7,10,1,1,0x82fdef)
        default:
            mark(0,0,["..###....",".#hwh#..#","#hmms##ha","#hmhmmmmh","#smrsmms.",".#sms##..","..#m#....","..#h#...."])
            mark(0,21,["..h.....",".hmh....",".hmm....","..hm..h.",".hmh.hmh","#mghmmmh","#hmrmmss",".shmshhm","..sssmms"])
            tile(1,12,3,9,low)
            tile(2,13,1,6,hi)
        }
        cg.restoreGState()
    }
    switch id {
    case 3:
        mark(17,0,["..###..",".#hwh#.","#hwbbm#","#hbbms#",".#mss#.","..#s#..","...#..."])
    case 4:
        mark(15,0,["..#..h..#..",".#h#hwh#h#.","#hmmhwhmmh#",".#mmhmhmm#.","..#mmsmm#..","...#mss#...","....###...."])
    case 5:
        mark(14,0,["..h...g...h..","...maagaam...",".hmhggggghmh.","..mhgwwwghm..","hhmhggggghmhh","..msahhhasm..","....sssss...."])
    case 6:
        mark(18,1,["..h..",".hwh.","hwwwh",".hwh.","..h.."])
    case 7:
        mark(13,0,[".g.....w.....g.",".h#...#h#...#h.",".hm#.#hgh#.#mh.",".hghhhgrghhhgh.",".#hmmmrrrmmmh#.","..hgggggggggh..","..#smmmmmmms#..","...#########..."])
        mark(16,26,["hmhhhhhmm","mhmmrmmhm","shmrwrmhs",".ssmrmss.","...sms...","....s...."])
    default: break
    }
}

func pierLock() {
    sprite(["..#####..",".#wwwww#.",".#w###w#.",".#w#.#w#.","#########","#yyyyyyy#","#yyysyyy#","#yys#syy#","#yyysyyy#","#sssssss#","#########"],["#":0x090f27,"w":light,"y":gold,"s":0xb16532])
}

func bobber(_ x: Int, _ y: Int, _ c: Int) {
    pixels(x - 4, y - 8, 1) {
        sprite(["....#....","...#r#...","...#r#...","..#####..",".#rrwrr#.","#rrrrrrr#","#wwwwwww#",".#wwwww#.","..#####.."],
               ["#": ink, "r": c, "w": light])
    }
}

func floatArt(_ item: ShopItem, small: Bool) {
    let rows: [String]
    let palette: [Character:Int]
    switch item {
    case .mint:
        palette = ["#":0x09152e,"s":0x116269,"m":0x11b991,"h":0x68ffbc,"w":0xf1ffff,"b":0x71ebff,"a":0x319abb,"p":0xff90b3,"r":0xb93c7a,"g":gold]
        rows = small ? [
            ".....p.....","...prwrp...","...rpgpr...","...#####...","..#hwwbm#..","..#wbbma#..",
            "##hmbmasm##","#mhhmhmhhm#",".#smhhmms#.","..#ssmss#..","...#####..."
        ] : [
            ".........#.........",
            "........#p#........",
            "....##.#pwp#.##....",
            "....#p#pwwwp#p#....",
            "....#wppwgwppw#....",
            ".....#rppgppr#.....",
            "......#######......",
            ".....#bhwwwbb#.....",
            "....#hwwbbbbhm#....",
            "....#wwbbbhhhm#....",
            "....#wbbhwhmma#....",
            ".##.#bhhhmmmaa#.##.",
            "#hh##mammmmaas##hh#",
            "#mwhh#saaaass#hhwm#",
            ".#mhwm#######mwhm#.",
            ".#smhhmhhmhhmhhms#.",
            "..##smmhh#hhmms##..",
            "....##ssm#mss##....",
            "......###.###......"
        ]
    case .honey:
        palette = ["#":0x140f29,"d":0x44203a,"s":0xbc531e,"m":0xffa51c,"h":0xffdf43,"w":0xfffbe1,"b":0x9cecff,"a":0x429aba,"p":0xf7713f]
        rows = small ? [
            ".##.....##.","#wb#.h.#bw#","#bb#hhh#bb#",".#ahwwhma#.","..#hhhmh#..","..#d###d#..",
            ".#hmhhhmh#.",".#h#hhh#h#.",".#mpmdmpm#.","..#smmms#..","...#####..."
        ] : [
            "....##.......##....",
            ".##.#d#.....#d#.##.",
            "#ww#..#.....#..#ww#",
            "#wbw#..#####..#wbw#",
            "#wbbb##hwwwh##bbbw#",
            ".#bbahhwhhhhmhabb#.",
            "..#a#mhwhhhmmm#a#..",
            "...#dddmhmmmdmdd#..",
            "...#dwd#######dd#..",
            "..#hhhhdddddmmmmh#.",
            "..#hwhhhhhhhhhmmm#.",
            "..#hh##hhhhhh##mm#.",
            "..#hh#w#hhhh#w#mm#.",
            "..#mh##hhddhh##mm#.",
            "...#pphhmddmhhpp#..",
            "...#mmhhmmmmmmms#..",
            "....#ssmmmmmsss#...",
            ".....##sssss##.....",
            ".......######......"
        ]
    default:
        palette = ["#":0x140f29,"s":0x871b46,"m":0xe42647,"h":0xff5945,"w":0xfff5cf,"p":0xffada0,"b":0x99b1ce,"g":0xffbc49,"v":0x14775d,"l":0x7cdb41,"a":0xd4fa6c]
        rows = small ? [
            ".....#..##.",".....g#llv#","..##.glvv#.","..#g#g###..","..#hhhhm#..",".#hwphhmm#.",
            "#hwphhmmms#","#hhmmmmsms#","#wwwwwwwwb#",".#bbbbbbb#.","..#######.."
        ] : [
            ".........##........",
            ".........#g#..####.",
            ".........#g###allv#",
            ".........#g#alllv#.",
            "....####.#glvvvv#..",
            ".....#vg#g#####....",
            "......##ggg##......",
            "....##hhhhhhm##....",
            "...#hhpwwhhhhhm#...",
            "..#hhpwwphhhhmms#..",
            "..#hpwwhhhhmmmms#..",
            ".#hhpphhhhmmmmsss#.",
            ".#hhhhhmmmmmmssms#.",
            ".#mhmmmmmmsssssms#.",
            "..#wwwwwwwwwwwbb#..",
            "..#wwwwwwwwbbbbb#..",
            "...#bbbbbbbbbbb#...",
            "....##sssssss##....",
            "......#######......"
        ]
    }
    sprite(rows, palette)
}

func lineFloat(_ x:Int,_ y:Int,_ item:ShopItem) {
    pixels(x-5,y-10,1) { floatArt(item,small:true) }
}

struct PierLift {
    let age: Double
    let x, y, tip: Int
    let scale, angle: Double

    init(_ seconds: Double) {
        age = seconds
        let t = min(1, seconds / 0.72)
        let settle = max(0, seconds - 0.72)
        let swing = sin(settle * .pi)
        let u = 1 - (1 - t) * (1 - t)
        x = Int((106 + 34*u + 4*swing).rounded())
        y = Int((78 - 34*t - 92*t*(1-t) + 2*sin(settle * 2 * .pi) + 4*sin(settle * 15)*exp(-6*settle)).rounded())
        scale = 0.48 + 1.86*u
        angle = 0.19 + 0.61*(1-u) + 0.17*sin(t * 2 * .pi) + 0.07*swing
        tip = 30 - Int(20 * sin(min(1, t*2) * .pi/2)) + Int(2*swing)
    }

    func drawLine(_ place: (Int,Int) -> Void) {
        let hookX = x - Int(16 * scale * cos(angle)), hookY = y - Int(16 * scale * sin(angle))
        line(91,tip,hookX,hookY,light)
        line(hookX,hookY,x,y,light)
        place(91 + (hookX-91)/3, tip + (hookY-tip)/3)
        if age < 1 {
            let r = 6 + Int(32*age)
            ring(108,73,r,0x9deaff)
            ring(108,74,r/2,light)
            for i in 0..<16 {
                let t = age * (1.25 + Double(i%5)*0.24)
                if t >= 1 { continue }
                let dx = Double(16 + i*7%27) * t * (i%2 == 0 ? -1 : 1)
                let dy = Double(54 + i*31%76) * t * (1-t)
                let px = 108 + Int(dx), py = 73 - Int(dy)
                tile(px,py,2,3,0x48c6eb)
                tile(px,py,2,1,light)
            }
        }
        for i in 0..<7 {
            let phase = age * .pi + Double(i)*2.7
            let size = Int(2.9 * max(0, sin(phase)))
            if size == 0 { continue }
            let a = Double(i)*2 * .pi/7
            sparkle(x + Int(45*cos(a)),y + Int(29*sin(a)),size,i%2 == 0 ? gold : light)
        }
    }

    func drawFishOnLine(_ fish: Species, cycle: SwimCycle?) {
        let ctx = NSGraphicsContext.current!.cgContext
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.clip(to: CGRect(x:0,y:0,width:208,height:74))
        ctx.translateBy(x:CGFloat(x),y:CGFloat(y))
        ctx.rotate(by:angle)
        ctx.scaleBy(x:scale,y:scale)
        if let cycle {
            cycle.draw(age*4 + 5*(1-exp(-4*age)), crisp:true)
        } else {
            ctx.translateBy(x:-17,y:-11)
            drawFish(fish)
        }
    }
}

func timberPier(_ tide:Tide, _ frame:Int, variant:Int = 0, miniature:Bool = false, furnished:Bool = false) {
    let night = tide == .night
    let board, rim, shade: Int
    switch variant {
    case 1:
        board = night ? 0x55916a : 0x89b54f
        rim = night ? 0xc8db88 : 0xffdf83
        shade = night ? 0x244359 : 0x30564c
    case 2:
        board = night ? 0xc33953 : 0xe34a36
        rim = night ? 0xffb760 : 0xffd778
        shade = night ? 0x562044 : 0x852139
    case 3:
        board = night ? 0x6668ad : 0x8089be
        rim = night ? 0x8defff : 0xc9f9ff
        shade = night ? 0x292956 : 0x404576
    default:
        board = night ? 0x945564 : 0xb66649
        rim = night ? 0xd69b85 : 0xffc37b
        shade = night ? 0x402944 : 0x673449
    }
    for x in [7,41,73] {
        tile(x-2,63,8,20,ink)
        tile(x,69,4,13,shade)
        tile(x+2,72,2,9,board)
        switch variant {
        case 1:
            tile(x+3,71,1,9,rim)
            for y in [72,78] {
                tile(x-1,y,6,2,shade)
                tile(x,y,4,1,board)
            }
        case 2:
            tile(x,72,4,6,board)
            tile(x+3,72,1,6,0xff8051)
            tile(x-1,78,6,3,ink)
            tile(x-1,78,6,1,rim)
        case 3:
            for y in [70,75] {
                tile(x-2,y,9,6,ink)
                tile(x-1,y,7,5,shade)
                tile(x+3,y,3,4,board)
            }
            tile(x-3,79,11,3,ink)
            tile(x-2,80,9,1,board)
        default: break
        }
        tile(x-4,81,13,2,ink)
        tile(x-7+frame%3,83,9,1,0x75c3d1)
        tile(x+4,82,5,1,light)
    }
    for x in [7,41] {
        if variant == 3 {
            for y in 0...8 {
                let w = [14,11,9,8,7,6,6,5,5][y]
                tile(x,70+y,w,1,ink)
                tile(x+36-w,70+y,w,1,ink)
                tile(x+1,70+y,w-3,1,shade)
                tile(x+37-w,70+y,w-3,1,shade)
                tile(x+w-3,70+y,1,1,board)
            }
            continue
        }
        for a in 0...8 {
            tile(x+a,76-a,3,3,ink);tile(x+a+1,76-a,1,1,board)
            tile(x+27-a,76-a,3,3,ink);tile(x+28-a,76-a,1,1,board)
        }
    }
    tile(0,61,84,9,ink)
    tile(0,67,82,2,shade)
    switch variant {
    case 1:
        for x in stride(from:0,to:82,by:7) {
            bevel(x,61,6,7,shade,1)
            tile(x,62,6,3,board)
            tile(x+1,61,4,2,rim)
            tile(x+1,63,1,3,0xb4d769)
            tile(x+3,65,2,1,board)
        }
        for x in [6,40,72] {
            tile(x,62,6,8,0x593337)
            for i in [0,3] { line(x+i,62,x+i+2,69,rim) }
        }
    case 2:
        tile(0,61,82,5,board)
        tile(0,61,82,1,rim)
        tile(0,65,82,1,shade)
        tile(0,68,82,1,rim)
        for x in [9,43,75] {
            tile(x-5,63,11,8,ink)
            tile(x-4,64,9,5,shade)
            tile(x-6,70,13,1,rim)
            for (dx,dy) in [(-2,-1),(1,-1),(-1,-2),(-2,1),(1,1)] {
                tile(x+dx,66+dy,2,2,rim)
            }
            tile(x,66,1,1,shade)
        }
        for x in [25,59] {
            tile(x,69,1,5,rim)
            bevel(x-2,73,5,5,ink,1)
            tile(x-1,74,3,3,board)
            tile(x,74,1,2,rim)
            tile(x,78,1,2,board)
        }
    case 3:
        for x in stride(from:-1,to:82,by:14) {
            bevel(x,61,13,8,shade,1)
            tile(x+1,61,11,5,board)
            tile(x+1,61,11,1,rim)
            tile(x+10,62,2,2,0xb7bef2)
            tile(x+2,65,3,1,shade)
        }
        for x in [9,43,75] {
            oval(x,66,5,5,ink)
            oval(x,66,4,4,shade)
            oval(x,66,3,3,rim)
            oval(x+1,65,2,2,shade)
        }
        for x in [25,59] { sparkle(x,65,1,rim) }
    default:
        for x in stride(from:-1,to:82,by:14) {
            tile(x,61,13,6,board)
            tile(x,61,13,2,rim)
            tile(x,63,1,4,0xde9465)
            tile(x+1,66,12,1,shade)
            tile(x+4,64,5,1,shade)
            tile(x+10,64,1,1,ink)
            tile(x+1,61,7,1,light)
        }
    }
    func post(_ x:Int, _ y:Int){
        bevel(x-4,y,9,63-y,ink,2)
        tile(x-2,y+2,5,60-y,shade)
        tile(x+1,y+3,2,58-y,board)
        tile(x-3,y+1,7,2,rim)
        if variant == 3 {
            tile(x-4,y+5,9,2,ink)
            tile(x-4,y+6,9,1,board)
            tile(x-4,59,9,2,board)
        } else {
            for i in [0,3] {
                tile(x-4,y+5+i,9,2,variant == 0 ? 0xa06150 : ink)
                tile(x-4,y+5+i,7,1,variant == 0 ? 0xffce83 : rim)
            }
        }
    }
    for i in 0...32 {
        let y = 49 + Int(7*sin(Double(i)*Double.pi/32))
        tile(i,y,2,3,ink);tile(i,y,1,1,rim)
    }
    post(7,43)
    if !furnished { post(27,44) }
    for x in [1,18,62,67] where variant == 0 || variant == 1 {
        for i in 0...3 {
            let h = (i*7+x)%5
            tile(x+i,67,1,h+1,0x225260)
            tile(x+i,66,1,1+h/2,0x46a38c)
        }
    }
    let x = 7
    if night && !miniature {
        NSGraphicsContext.saveGraphicsState()
        let context = NSGraphicsContext.current!.cgContext
        context.setAlpha(0.09)
        for r in [22,16,11] {oval(x+1,36,r,r,variant == 3 ? 0x75eaff : 0xffaf43)}
        NSGraphicsContext.restoreGraphicsState()
    }
    if variant == 3 {
        pixels(1,26,1) {
            sprite([
                ".......#.......",
                "......#w#......",
                ".....#wwr#.....",
                "....#wwrrr#....",
                "...#wwrrrbb#...",
                "..#wrrrrbbbb#..",
                "..#wrrrbbbbr#..",
                "...#rrrbbbr#...",
                ".#.#rrbbbr#..#.",
                ".#b.#rbbb#..b#.",
                ".#bb.#rb#..bb#.",
                "..#bb.##..bb#..",
                "..#sbbrrrbbs#..",
                "...#ssbbbss#...",
                "...#########...",
                "..#brrrrrrrb#..",
                "..###########.."
            ],["#":ink,"w":light,"r":rim,"b":board,"s":shade])
            sparkle(6+frame/4%3,5,1,0xffffff)
        }
    } else {
        bevel(x-2,27,7,8,ink,2);tile(x,29,3,4,board)
        bevel(x-4,31,11,13,ink,2);tile(x-3,32,9,1,rim)
        tile(x-3,34,9,7,0xde6330);tile(x-2,34,7,7,gold)
        tile(x-1,35+frame%2,5,5,light);tile(x-4,42,11,1,rim)
        tile(x-3,34,1,7,shade);tile(x+5,34,1,7,shade)
        tile(x,34,1,7,0xffb24f);tile(x+2,34,1,7,0xffb24f)
        if variant == 1 {
            shape(ink,[(0,34),(8,26),(16,34)])
            shape(board,[(2,33),(8,28),(14,33)])
            line(8,28,12,32,rim)
            tile(1,33,15,1,shade)
            if miniature {
                shape(shade,[(2,25),(7,25),(9,29),(4,28)])
                shape(board,[(2,25),(7,25),(8,28)])
                shape(shade,[(8,29),(12,25),(17,24),(14,28)])
                line(9,28,14,25,board)
            } else {
                shape(shade,[(1,23),(7,24),(9,29),(4,28)])
                shape(board,[(1,23),(7,24),(8,28)])
                shape(shade,[(8,29),(11,22),(17,20),(14,26)])
                shape(board,[(8,29),(11,22),(17,20)])
                shape(shade,[(9,28),(16,25),(21,29),(15,30)])
                line(10,28,16,26,board)
                line(16,26,20,28,board)
                line(9,27,13,23,0xd7ef88)
            }
        } else if variant == 2 {
            shape(ink,[(0,29),(4,30),(8,26),(12,30),(16,29),(14,34),(2,34)])
            tile(2,31,13,2,board)
            tile(3,31,11,1,rim)
            tile(7,26,3,2,rim)
            tile(3,35,2,6,board)
            tile(12,35,2,6,board)
            tile(2,42,13,2,board)
        }
    }
    if furnished { return }
    bevel(13,52,12,10,ink,2);tile(15,54,8,7,0x497a8e)
    tile(16,55,2,4,0x89bbbd);tile(13,53,12,1,light)
    tile(20,50,2,3,0xff7253);tile(20,49,2,1,light)
}

func dockCat(_ frame: Int, greeting: Int?, reaction: Int = 0) {
    pixels(34, 32, 2) { fishingCat(frame, greeting: greeting, reaction: reaction) }
}

func lake(_ tide: Tide, _ t: Double, _ save: Save, _ tension: Double? = nil, lift: PierLift? = nil, emptyHook: Bool = false, castAge: Double? = nil, floatAt: ((Int,Int) -> Void)? = nil, greeting: Int? = nil, showCat: Bool = true, showPier: Bool = true, day: Date? = nil, event: Int? = nil, pose: Int? = nil) {
    let visit = day.map { PierMoment(tide,t,save.pierStyle ?? PierStyle(),date:$0,event:event,pose:pose) }
    let place = floatAt ?? { (x:Int,y:Int) in
        if visit?.style.bossGear.contains(1) == true {
            pixels(x-5,y-9,1) {
                sprite([".......##..",".....##w#..","....#ws#...","...#wss#...","..#wssw#...",".#wwwssw#..","#rrrrrrrr#.",".#wwwwww#..","..######..."],["#":ink,"w":light,"s":0x5e91ba,"r":0xff6544])
            }
            return
        }
        lineFloat(x,y,save.activeFloat)
    }
    var sky = [
        [0x7871b4, 0xee8f92, 0xffd68b, 0xa16f90, 0x644f80, 0xd58781, 0x523e78],
        [0x369de4, 0x74d7ee, 0xffebae, 0x549baf, 0x276580, 0x36c6cc, 0x175480],
        [0x18193f, 0x443580, 0xe38098, 0x4e427d, 0x29295f, 0x5966b1, 0x17234d]
    ][tide.rawValue]
    var sunX = 145
    if let cove = visit?.style.cove {
        if cove == 1 || cove == 2 { sunX = 108 }
        if cove == 3 {
            sky = [
                [0x343669,0x976da0,0xf7ab88,0x60588b,0x333458,0x457f99,0x21274e],
                [0x15316a,0x4166a3,0x92dbd1,0x356590,0x20395a,0x198b9f,0x152654],
                [0x101634,0x283464,0x8780a8,0x363a65,0x1b2546,0x296889,0x101838]
            ][tide.rawValue]
        }
    }
    let frame = Int(t * 5)
    let night = tide == .night
    for y in 0..<48 {
        let step = y / 2 * 2
        let c = step < 26 ? mix(sky[0], sky[1], Double(step) / 26) : mix(sky[1], sky[2], Double(step - 26) / 22)
        tile(0, y, 208, 1, c)
    }
    let sun = night ? 0xfff0c1 : 0xfff4be
    let sy = tide == .morning ? 30 : 17
    oval(sunX, sy, 13, 13, mix(sky[1], sun, 0.2))
    oval(sunX, sy, 10, 10, sun)
    if night {
        tile(sunX-6, 14, 3, 2, 0xf6d9a4)
        tile(sunX+2, 20, 4, 3, 0xf6d9a4)
        tile(sunX, 23, 2, 1, 0xf6d9a4)
        for i in 1...48 {
            let x = (i * 71) % 208
            let y = (i * i * 31 + 3 * i) % 32 + 2
            if abs(x - sunX) > 12 { sparkle(x, y, (frame / 4 + i) % 9 == 0 ? 1 : 0, i % 3 == 0 ? gold : light) }
        }
    }
    if !night {
        let c = mix(sky[2], light, tide == .morning ? 0.36 : 0.74)
        for (x,y,w) in [(12,12,26),(63,24,19),(98,9,27),(157,27,17),(182,14,23)] {
            tile(x,y,w,2,c)
            tile(x+4,y-2,w-9,2,c)
            tile(x+w/3,y-4,7,2,c)
            tile(x-4,y+3,w/2,1,c)
            tile(x+w-6,y+3,11,1,c)
        }
    }
    visit?.skyDetail(sunX)
    for y in 48..<88 {
        tile(0, y, 208, 1, mix(sky[5], sky[6], Double(y - 48) / 39))
    }
    let haze = mix(sky[3],sky[2],night ? 0.12 : 0.32)
    for x in 0..<208 {
        let u = Double(x)
        let edge = abs(x-115)
        let far = 39 + Int(4*sin(u*0.084)+2*cos(u*0.21)) - edge/12
        let near = 40 + Int(4*cos((u-97)*0.12)+cos(u*0.33)) - edge/15
        tile(x,far,1,48-far,haze)
        tile(x,near,1,48-near,sky[3])
        let bank = edge/15 + 2 + Int(1.5*sin(u*0.16))
        let fir = (x*17%11)/4 + (x%9 == 1 ? 2 : 0)
        tile(x,48-bank-fir,1,bank+fir,sky[4])
        tile(x,48,1,1+bank/2,mix(sky[5],sky[4],0.32))
    }
    for i in 0..<90 {
        let y = 49 + (i * 17) % 38
        let x = (i * 67 + i*i*3 + Int(3 * sin(t + Double(i)))) % 208
        let water = mix(sky[5],sky[6],Double(y-48)/39)
        tile(x,y,i%9+2,1,mix(water,i%3 == 0 ? ink : light,i%7 == 2 ? 0.42 : 0.18))
    }
    for i in 0..<20 {
        let width = 6+i*7%10+Int(3*cos(Double(i)+t*1.6))
        let shift = Int(4 * sin(Double(i) * 4 + t * 1.3))
        let shine = mix(sun, sky[6], Double(i) / 22)
        tile(sunX + shift - width / 2, 48 + i * 2, width, 1, shine)
        if i%3 == 1 { tile(sunX-shift,49+i*2,4,1,shine) }
    }
    visit?.horizon()
    for (x,bottom,h) in [(30,53,23),(18,56,36),(4,59,57),(181,53,13),(193,56,29),(205,61,50)] {
        let shade = mix(ink,sky[4],h<30 ? 0.35 : 0.08)
        let rim = mix(shade,sky[3],0.4)
        let top = bottom-h
        tile(x-1,top+2,3,h-2,shade)
        tile(x,top,1,3,shade)
        let step = max(4,h/7)
        for j in stride(from:2,to:h-5,by:step) {
            let w = 2+j/5
            let y = top+j
            for k in 0..<step {
                let span = w*(k+2)/(step+1)
                let tip = (x+j+k)%4 == 1 ? 1 : 0
                tile(x-span-tip,y+k,2*span+1,1,shade)
                if k<step-1 { tile(x+(x<50 ? span-1 : -span-tip),y+k,1+k%2,1,rim) }
            }
            tile(x-w+1,y+step,2,1,shade)
            tile(x+w-2,y+step,2,1,shade)
        }
        for j in 0..<5 {
            let drift = Int(2*sin(t+Double(j)))
            tile(x-2-j+drift,bottom+j*2,4+j*2,1,mix(shade,sky[5],0.35))
        }
    }
    let pierID = save.pierStyle?.pier ?? 0
    let furnished = (visit?.style.furniture ?? 0) != 0
    if showPier { pixels(0,2,1) { timberPier(tide,frame,variant:pierID,furnished:furnished) } }
    var rodTint = save.activeRod.info.tint
    visit?.pier()
    if visit?.style.bossGear.contains(0) == true {
        rodTint=0xea8cff
        for i in 0..<4 {sparkle(93+i*3,34+i*6,frame%4==i ? 1 : 0,0xb765ff)}
    }
    let fx = 106 + Int(5 * sin(t * 1.6)) + Int((tension ?? 0) * 22)
    let fy = 73 + Int(1.6 * sin(t * 4))
    let toss = min(1, (castAge ?? 1) / 0.55)
    let tip = lift?.tip ?? (35 - Int((tension ?? 0) * 9) - Int(18*(1-toss)))
    let endX = 91 - Int(24*pow(1-toss,3))
    let midX = endX - 6 + Int(5*(1-toss))
    let age = lift?.age ?? 0
    let hop = !emptyHook && (0.4..<0.8).contains(age) ? Int(round(2 * sin((age - 0.4) * .pi / 0.4))) : 0
    let gripY = 57 - hop
    line(69,gripY,midX-1,tip+5,ink)
    line(70,gripY,midX,tip+5,rodTint)
    line(midX-1,tip+5,endX,tip-1,ink)
    line(midX,tip+5,endX,tip,rodTint)
    if let lift {
        if emptyHook {
            let progress = min(1, lift.age / 0.65)
            let swing = max(0, lift.age - 0.35)
            let x = 106 + Int(10 * sin(swing * 7) * exp(-2 * swing))
            let y = 73 - Int(31 * progress * (2 - progress))
            line(91,tip,x,y-7,light)
            place(91+(x-91)/2,tip+(y-tip)/2)
            pixels(x-8,y-8,1) {
                sprite([".......###..","......#wws#.","......#w#s#.",".......#s#..",
                        ".......#g#..",".......#g#..",".......#w#..",".##....#w#..",
                        ".#w#...#w#..",".#ww#..#w#..",".#s##..#w#..",".#s#...#s#..",
                        "..#w###ws#..","..#swwws#...","...#sss#....","....###....."],
                       ["#":ink,"w":0xf4ffff,"s":0x84c6e3,"g":gold])
            }
            if lift.age < 0.55 {
                ring(106,73,4+Int(lift.age*35),light)
            }
            if (0.42..<0.75).contains(lift.age) {
                tile(x-4,y+8+Int(180*pow(lift.age-0.42,2)),2,3,0xa0edff)
            }
        } else {
            lift.drawLine(place)
        }
    } else if toss < 1 {
        let bx = 69 + Int(Double(fx-69)*toss)
        let by = Int(23 + 50*toss - 126*toss*(1-toss))
        line(endX,tip,bx,by-4,light)
        place(bx,by)
    } else {
        if let castAge, castAge < 0.8 {
            let u = (castAge - 0.55)*4
            for i in 0..<10 {
                let dx = Int(Double(10+i*2)*u)
                let dy = Int(Double(18+i*4)*u*(1-u))
                tile(fx+(i%2==0 ? dx : -dx),fy-dy,2,3,light)
            }
        }
        line(91, tip, fx, fy - 6, 0xffdfa2)
        ring(fx, fy, 9 + frame % 5, light)
        ring(fx, fy + 1, 15 + frame % 5, sky[5])
        place(fx,fy)
    }
    if showPier { oval(60,64,15,1,0x582c37) }
    if showCat {
        let expression = emptyHook ? 3 : age>1.1 ? 8 : 1
        let reacts = age >= (emptyHook ? 0.55 : 0.4)
        let response = reacts ? expression : (tension ?? 0)>0.4 ? 4 : age>0 ? 2 : 0
        pixels(6, 4-hop, 1) {
            if visit != nil || save.pierStyle != nil {
                let style=save.pierStyle ?? PierStyle()
                pixels(34,32,2) {
                    fishingCat(frame, greeting:greeting, reaction:response,
                               outfit:style.outfit, idle:greeting == nil && lift == nil ? visit:nil)
                }
                return
            }
            dockCat(frame, greeting: greeting, reaction: response)
        }
    }
    for x in [0, 4, 8, 11, 16, 21, 186, 191, 195, 200, 205] {
        let h = x * 31 % 13 + 6
        line(x, 87, x - 3, 87 - h, ink)
        line(x + 1, 87, x + 5, 89 - h, 0x245066)
        tile(x - 3, 87 - h, 2, 5, 0xa06049)
        tile(x - 3, 87 - h, 1, 3, 0xf8ab65)
        oval(x, 88, 6, 3, ink)
    }
    visit?.air()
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
    case .floats:
        let bob = [0,1,0][shine]
        tile(4,21,15,1,shade)
        tile(2,20,4,1,shimmer)
        tile(17,20,5,1,c)
        pixels(2,1+bob,1) { floatArt(item,small:false) }
        return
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

func drawAnglerFrame(_ i: Int, _ outfit: Int) {
    let frame = i>=63 ? (i-63)%10 : i == 1 ? 22 : i >= 50 ? i-50 : i
    pixels(18,24,2) {
        fishingCat(frame,greeting:(2..<50).contains(i) ? i-2 : nil,
                   reaction:i>=63 ? 1+(i-63)/10 : max(0,i-59),outfit:outfit)
    }
}

func fishingCat(_ frame: Int, greeting: Int? = nil, reaction: Int = 0, outfit: Int = 0, idle: PierMoment? = nil, effects: Bool = true) {
    let mood = (greeting ?? -16) / 16, tick = (greeting ?? 0) % 16
    let pose = min(tick, 15 - tick)
    let happy = (mood == 0 && pose > 1) || reaction == 1
    let wink = mood == 1 && (4...10).contains(tick)
    let tip = mood == 2 ? min(2, pose / 2) : 0
    var sleeping=false, eating=false, surprise=false, gust=0.0
    sleeping=idle?.sleep == true || reaction==7
    eating=idle?.snack == true
    surprise=idle?.startled == true
    gust=idle?.gust ?? 0
    let context = NSGraphicsContext.current!.cgContext
    context.saveGState()
    defer { context.restoreGState() }
    context.scaleBy(x:0.5,y:0.5)
    context.translateBy(x:-1,y:-7)
    let colors = anglerColors(outfit)
    let beat = frame % 10
    let accent = surprise ? min(9,Int(max(0,(idle?.strike ?? 1.35)-1.35)*11)) : beat
    let wag = sleeping || reaction==3 ? 1 : [1,1,2,3,4,5,5,4,2,1][beat]
    let inhale = sleeping || reaction==3 ? 0 : [0,0,0,0,1,1,2,2,1,0][beat]
    let lean = sleeping ? 0 : [0,0,0,1,1,1,0,0,0,0][beat]
    let lift=sin(gust*Double.pi)
    let hop = (mood == 0 && (2...4).contains(tick)) || (reaction == 2 && beat < 4)
    let blink = frame%23==22 || (eating && frame%6<3)
    let half = frame%23==21 || (frame>0 && frame%23==0) || (mood==0 && pose==1)
    let halfWink = mood==1 && (tick==3 || tick==11)
    anglerTail(wag,colors)
    pixels(0,-(inhale+1)/2,1) {
        anglerTorso(colors)
        anglerClothing(colors)
    }
    anglerFeet(colors)
    anglerHip(outfit)
    let moodID = wink ? 6 : sleeping ? 7 : surprise ? 2 : reaction
    let nod = (reaction==3 || reaction==4) ? 1 : 0
    let forward = reaction==4 ? 1 : reaction==5 || reaction==2 ? -1 : 0
    pixels(lean+forward,nod-inhale,1) {
        anglerHead(outfit,hop,surprise,sleeping,blink,happy,moodID,tip,lift,colors,twitch:beat==2 && !sleeping, half:half, halfWink:halfWink)
    }
    pixels(0,-(inhale+1)/2,1) { anglerCollar(outfit,colors) }
    anglerPaw(colors)
    anglerRightArm(colors)
    guard effects else { return }
    if sleeping {
        for i in 0..<3 {
            let t=(beat+3*i)%10
            guard t<9 else {continue}
            let z = t<3 ? ["www","..w",".w.","www"] : ["wwwww","...w.","..w..",".w...","wwwww"]
            pixels(34+t*4/3,6-2*t,1) {
                pixels(1,1,1) {sprite(z,["w":0x443471])}
                sprite(z,["w":t<3 ? 0xbef4ff : 0xfff9df])
            }
        }
    } else if surprise || reaction==2 {
        for i in 0..<3 {
            let age=accent-i
            guard age>=0 && age<8 else { continue }
            let y=[3,0,-3,-5,-6,-7,-8,-9][age]+abs(i-1)*2
            let x=35+5*i+age*i/5
            pixels(x,y,1) {
                sprite([".##.","#wa#","#aa#","#aa#","#oo#",".##.","#wa#",".##."],["#":0x5f2b32,"w":light,"a":gold,"o":0xff9632])
            }
        }
    } else if reaction==5 && beat<8 {
        pixels(5,7+beat/2,1) {
            sprite(["..b..",".bwb.","bwwab","baabb",".bbb."],["b":0x25518a,"w":light,"a":0x71ddea])
        }
    } else if reaction==3 && (2...8).contains(beat) {
        pixels(18,19+(beat-2)*2,1) {
            sprite([".a.","awa",".b."],["a":0x67cefc,"w":light,"b":0x4280ba])
        }
    } else if eating {
        pixels(31,frame%6<3 ? 21:24,1) {sprite(["..##..",".#ww#.","#wwww#","#wddw#",".####."],colors)}
    } else if (mood==0 && pose>0) || reaction==1 {
        let step=mood==0 ? tick*10/16 : beat
        if step < 9 {
            pixels(36+step/2,4-[0,2,4,6,7,8,9,10,11][step],1) {
                let heart=step==0 || step>6 ? [".#.#.","#wpP#",".#P#.","..#.."] :
                    [".##..##.","#wp##pp#","#wppppP#","#ppppPP#",".#ppPP#.","..#PP#..","...##..."]
                sprite(heart,["#":0x63223f,"p":0xff6d86,"P":0xdf365c,"w":light])
                if step==3 || step==4 {sparkle(10,1,1,gold)}
            }
        }
    } else if (mood>0 && pose>1) || (reaction==8 && (2...7).contains(beat)) {
        sparkle(40,5-beat/2,beat==4 || beat==5 ? 2:1,gold)
        if tip>0 { sparkle(8,1,1,light) }
    }
}

func anglerColors(_ outfit: Int) -> [Character:Int] {
    let k=0x100e23, fur=0xff973f, under=0xc75427, sun=0xffc65e, paw=0xfff1ce
    let d=outfit==2 ? 0x493274 : outfit==1 ? 0x783529 : 0x18294e
    let b=outfit==2 ? 0x8555c5 : outfit==1 ? 0xe7781c : 0x2e548d
    let h=outfit==2 ? 0xbc8dff : outfit==1 ? 0xffc43b : 0x5683bc
    return ["#":k,"o":fur,"s":under,"y":sun,"w":paw,"a":0xffdb9a,"b":b,"d":d,"h":h,"p":0xff846d]
}

func anglerTail(_ wag: Int, _ colors: [Character:Int]) {
    let curl = [
        "...######....",
        ".##wwwwww#...",
        ".#wayyyya#...",
        "#wayyyyyo#...",
        "#yoyyysoo#...",
        "#yoooodss#...",
        "#yoooos##....",
        "#ooooooss###.",
        ".#oooooooos##",
        "..#oooooooss#",
        "..#sooooooss#",
        "...##sooooss#",
        ".....#######."
    ]
    let lift = max(0,wag-1)
    for i in 0..<(13+lift) {
        let row = i<8 ? i : 8+(i-8)*5/(5+lift)
        let shift = -lift*max(0,12-row)/17
        for (x,pixel) in curl[row].enumerated() {
            if let tint=colors[pixel] { tile(x+shift,24-lift+i,1,1,tint) }
        }
    }
}

func anglerTorso(_ colors: [Character:Int]) {
    pixels(11,22,1) {
        sprite([
            "....###########...",
            "...#ssssssoooss#..",
            "..##dssooooooos##.",
            "..##ooooosooooys#.",
            "..#oyyyooossssss#.",
            "..#oooooowooyyoo#.",
            ".#oooossooooooss#.",
            ".#ooosssssssssss#.",
            "#ooossss#########.",
            "#ooooos#..........",
            "#ooooos#..........",
            "#ooooos#..........",
            ".#oooos#..........",
            "..######.........."
        ],colors)
    }
}

func anglerClothing(_ colors: [Character:Int]) {
    pixels(11,24,1) {
        sprite([
            "....dddddd....d..",
            "...bh....hb...hd.",
            "...b.....hddddbd.",
            "...h......bbbbhd.",
            "..b...d..wbbbbbd.",
            ".....bdb.bbbbbbd#",
            "d...bbbbddddbbdd.",
            "dbbbbbbbd........",
            "dbbbbbhbd........",
            "ddbbbbbbd........",
            ".dbbddbbd........",
            "..ddddddd........"
        ],colors)
    }
}

func anglerFeet(_ colors: [Character:Int]) {
    pixels(10,28,1) {
        sprite([
            "...####...............",
            "..#bhhhbbddddddd###...",
            ".#bhhhhbbbbbbbbdooo##.",
            "#bhhbbbbbbb######yyo#.",
            "#bbbbbbbbd#oyyyo#yyo#.",
            "#dbbbbbbbd#oyyyo#www#.",
            ".#dbbbbbbd#owwww#www#.",
            "..#ddddddd#owwww#aaa#.",
            "...########saaaa#####.",
            "...........#####......"
        ],colors)
    }
}

func anglerHip(_ outfit: Int) {
    pixels(11,30,1) {
        switch outfit {
        case 1:
            sprite([".hhaaahh.","haahhhhh.","hhhhhhhh.","owwwwwww.",".ohhhhho.","..oooooo."],
                   ["h":0xffc126,"a":0xffea86,"o":0xd46a1d,"w":0xfff5dd])
        case 2:
            sparkle(4,3,1,0xffebac)
            tile(1,1,1,1,0xfff1e0)
            tile(7,2,1,1,0xfff1e0)
        case 3:
            tile(2,2,6,1,0x193356)
            tile(2,3,6,1,gold)
            tile(3,4,5,1,0x193356)
        case 4:
            sprite([".hhaahhb.","haahhbbb.","hhhbbbbb.","bbbbbbbd.",".dddhdhd."],
                   ["h":0x648fc3,"a":0x92c6df,"b":0x446898,"d":0x29476a])
        case 5:
            sprite([".hhbbbbd.","hhbbbbbd.","bbbbbbbd.","dbbbbbbd.",".ggggggg.","..oooooo."],
                   ["h":0x38c1ae,"b":0x10898c,"d":0x10536a,"g":gold,"o":0xb75929])
        case 6:
            sprite([".hhaabbb.","haabbbbd.","bbbbbddd.","bbbdzhzd.",".dddzzzd."],
                   ["h":0x419cbe,"a":0x7ce7ed,"b":0x22577a,"d":0x172e4a,"z":0xf29938])
        default: break
        }
    }
}

func anglerCollar(_ outfit: Int, _ colors: [Character:Int]) {
    let trim: Int
    switch outfit {
    case 1: trim = 0xffd334
    case 2: trim = 0xffeedb
    case 3: trim = gold
    case 4: trim = 0x92c6df
    case 5: trim = mint
    case 6: trim = 0x7ce7ed
    default: return
    }
    var cloth = colors
    cloth["t"] = trim
    pixels(13,25,1) {
        sprite([".ddddddddddddd.","dbttttttttbbbd.",".dbbbbbbbbbbbd.","..ddddddddddd.."],cloth)
    }
}

func anglerPaw(_ colors: [Character:Int]) {
    pixels(27,25,1) {
        sprite(["..####..",".#oaww#.",".#owww#.",".#owww#.",".#saaa#.","..####.."],colors)
    }
}


func anglerRightArm(_ colors: [Character:Int]) {
    pixels(14,25,1) {
        sprite([
            "..ssss.........",
            ".soyyo#...###..",
            ".oyyyos###aww##",
            ".oooyyoooowwwa#",
            ".soooooooowwa##",
            "..sssssdd#aa#..",
            "....########..."
        ],colors)
    }
}

func anglerFace() {
    pixels(9,6,1) {
        sprite([
            ".......#########........",
            ".....##ossssssoo##......",
            "....#soooooooooooo##....",
            "...#sooooooooooooooo#...",
            "..#sooooooossssssssss#..",
            ".#soooossssddddssssss#..",
            ".#soossddddddsssssoos#..",
            ".#sssddddsssoooooooos#..",
            "#ssdddsssooooyyoyooos#..",
            "#sddssossooyyyoyyooos#..",
            "#ddsssooooooyyywwyooos#.",
            "#dsssooooooooywwwyooos#.",
            "#sssooooooooawwwawwooo#.",
            "#ssssdooooooawwwppwwaa#.",
            ".#sssoosooowwwwwwdwwwa#.",
            ".#sooooooawwwwwwwwwww#..",
            "..##soooawwwwwwwwwaa#...",
            "....#ssoopaaaaaaaa##....",
            ".....#############......"
        ],["#":0x100e23,"o":0xff973f,"s":0xcf5325,"d":0x863328,
           "w":0xfff1d5,"y":0xffbf57,"a":0xffd894,"p":0xc5433e])
    }
}

func anglerEars(_ twitch:Bool = false) {
    let colors: [Character:Int] = ["#":0x18152d,"y":0xffc362,"o":0xff973c,"p":0xff846d,"s":0xbc4c24]
    let ear = [".###....","##yo#...","#yyyo#..","#yppoo#.","#ypppos#","#opppos#","#ooooos#","#osssso."]
    if twitch {
        pixels(9,3,1) {
            sprite([".####....","##yyo#...","#yaaoo#..",".#ypppo#.",".#opppos#",".#ooooos#",".#osssso."],colors)
        }
    } else {pixels(10,2,1) { sprite(ear,colors) }}
    pixels(23,0,1) { sprite(ear.map { String($0.reversed()) },colors) }
}

func anglerExpression(_ happy: Bool, _ closed: Bool, _ startled: Bool, _ reaction: Int, half:Bool=false,halfWink:Bool=false) {
    let k=0x17162c
    let relaxed = closed || happy || reaction==3 || reaction==5 || reaction==7 || reaction==8
    for (x,y) in [(19,16),(27,14)] {
        if relaxed || (reaction==6 && x==19) {
            tile(x-1,y+2,4,1,k)
        } else if (half || (halfWink && x==19)) && !startled {
            tile(x,y+1,2,2,k)
        } else {
            tile(x,y,2,reaction==4 ? 3 : 4,k)
        }
    }
    if happy || reaction==6 || reaction==8 {
        tile(17,20,4,1,0xff8562)
        tile(29,18,2,1,0xff8562)
    }
    if startled || reaction==5 { tile(25,21,2,1,0x92363b) }
}

func anglerHat(_ outfit: Int, _ tip: Int, _ lift: Double, _ colors: [Character:Int]) {
    let k=0x18152d, paw=0xfff0cf
    let b=0x8555c5, h=0xbc8dff
    if outfit==5 {
        shape(k,[(8,7),(13,11),(17,11),(20,-tip),(24,9),(29,8),(33,5),(31,13),(10,17)])
        shape(gold,[(9,9),(13,12),(17,12),(20,3-tip),(24,10),(29,9),(32,7),(30,12),(11,16)])
        line(12,14,29,11,0xbc4c24)
        oval(20,10,2,3,0x10898c);tile(19,9,2,2,mint)
        tile(19,9,1,1,light);tile(21,12,1,1,0x10536a)
        return
    }
    pixels(0,-1-max(tip,Int(lift.rounded())),1) {
        let rain = outfit==1
        let straw = outfit==0 || rain || outfit==6
        if straw || outfit==3 {
            let top = rain ? 0xffc126 : straw ? 0xffc152:0x365580
            let edge = rain ? 0xfff5dd : straw ? 0xffe08a:0x6285ad
            let dark = straw ? 0xb75929:0x203151
            let raised = tip
            if straw {
                shape(k,[(8,13),(10,10),(16-raised,9),(18-raised,5),(23+raised,4),(25+raised,8),(31,8),(32,10),(11,17)])
                shape(top,[(9,14),(11,11),(17-raised,10),(19-raised,6),(22+raised,5),(24+raised,9),(30,9),(12,16)])
                tile(19-raised,6,3+raised,1,edge);tile(17,9,3,1,edge)
                if !rain {
                    tile(8,10,3,3,k);tile(7,9,2,3,0x47752d);tile(8,10,2,1,0x9cca50)
                }
            } else {
                shape(k,[(7,13),(9,10),(16-raised,10),(16-raised,4),(18-raised,1),(23+raised,1),(25+raised,8),(31,8),(32,10),(8,17)])
                shape(top,[(8,13),(10,11),(17-raised,11),(17-raised,5),(19-raised,2),(22+raised,2),(24+raised,9),(30,9),(31,10),(8,16)])
                tile(19-raised,2,4+raised,1,edge)
                tile(20,4,1,5,light);tile(18,5,5,1,light)
                tile(18,8,5,1,light);tile(18,7,1,1,light);tile(22,7,1,1,light)
            }
            if straw {
                pixels(3,7,1) {
                    sprite([
                        "....................#######.......",
                        "................####yyyyyaaaa###..",
                        "...............#sssyyyyyyyyaaaay#.",
                        ".............#syyyyyyaaaooosssddd#",
                        "...........#syyyyyyyynn####dddddd#",
                        "........#ssyyyyyyo###......#dddd#.",
                        "......#soyyyyyos##.........#dddn#.",
                        ".....#oooyyoys##...........#d###..",
                        "...##ooyyyos##..............#.....",
                        "..#sooyaos##......................",
                        ".#pooyos##........................",
                        ".#sooos#..........................",
                        "#yooy##...........................",
                        "#oood#............................",
                        "#oddd#............................",
                        "###dd#............................",
                        "...###............................"
                    ],rain ? ["#":0x100e23,"o":0xffc126,"s":0xe37d19,"d":0x99411a,
                       "y":0xffda35,"a":0xfff5dd,"n":0x261730,"p":0xffea86] :
                       ["#":0x100e23,"o":0xff973f,"s":0xc75427,"d":0x713033,
                       "y":0xffc65e,"a":0xffdf9b,"n":0x261730,"p":0xff846d])
                    if rain { line(3,12,9,7,light);line(9,7,17,4,light) }
                }
            } else {
                shape(k,[(5,17),(12,12),(24,8),(34,7),(38,9),(38,12),(31,12),(21,15),(10,20),(6,20)])
                shape(dark,[(6,17),(13,13),(26,9),(34,8),(37,9),(37,11),(30,11),(18,15),(8,19),(6,19)])
                shape(0xe39037,[(6,17),(13,13),(27,9),(35,8),(37,10),(29,10),(18,14),(6,19)])
                line(10,15,25,10,0xffe9a6);tile(27,9,5,1,0xffe8a6)
                tile(35,8,2,1,k)
            }
            if outfit==6 {
                var glass = colors
                glass["h"] = 0x7ce7ed
                glass["b"] = 0x28789d
                for (x,y) in [(13,8),(21,6)] {
                    pixels(x,y,1) { sprite([".######.","#hhhhbb#","#hwwbbd#","#hwbbdd#","#dbbddd#",".######."],glass) }
                }
                tile(20,9,2,1,0xf29938)
            }
        } else if outfit==2 {
            shape(k,[(4,9),(10,4),(16,1),(19,1),(25,4),(31,9),(33,13),(20,15),(8,19),(8,12)])
            shape(b,[(5,9),(12,4),(18,3),(25,5),(31,10),(23,12),(9,17),(9,10)])
            line(9,8,17,4,h);line(18,4,24,6,h)
            pixels(17,6,1) { sprite([".ww.","ww..","ww..",".www"],["w":0xffebac]) }
            sparkle(13,9,1,light)
            shape(paw,[(8,15),(17,11),(27,9),(31,10),(32,12),(20,13),(9,18)])
            oval(5,10,4,4,k);oval(5,10,3,3,paw);tile(3,10,2,2,0xe1b7ce)
        } else if outfit==4 {
            shape(k,[(7,22),(6,14),(12,7),(14,1),(21,2),(24,4),(30,5),(35,10),(35,16),(32,21),(30,13),(22,14),(12,21),(14,25),(11,26)])
            shape(0x567fb0,[(8,22),(7,14),(13,8),(15,2),(20,3),(23,5),(30,6),(34,11),(34,16),(31,13),(20,14),(10,22),(12,25)])
            shape(0x92c6df,[(9,17),(16,9),(21,6),(29,6),(34,11),(22,11)])
            tile(22,8,2,3,k);tile(28,8,3,1,0x4b6692)
            line(11,19,22,12,light);line(22,12,32,11,light)
            for (x,y) in [(14,18),(18,16),(23,13),(28,13),(32,13)] {tile(x,y,2,2,paw)}
            shape(0x36567d,[(11,16),(3,16),(6,11),(17,9)])
            line(13,11,14,13,0x29476a);line(15,10,16,12,0x29476a)
        }
    }
}

private func anglerHead(_ outfit:Int,_ hop:Bool,_ surprise:Bool,_ sleeping:Bool,_ blink:Bool,
                        _ happy:Bool,_ reaction:Int,_ tip:Int,_ lift:Double,_ colors:[Character:Int],twitch:Bool=false,half:Bool=false,halfWink:Bool=false) {
    pixels(0,(hop || surprise) ? -1 : sleeping ? 1:0,1) {
        anglerFace()
        if outfit != 2 && outfit != 4 { anglerEars(twitch && outfit != 5) }
        anglerExpression(happy,sleeping || blink,surprise || lift>0.15 || hop,reaction,half:half,halfWink:halfWink)
        anglerHat(outfit,tip,lift,colors)
    }
}

func swimmingCat(_ time: Double, at center: CGPoint, direction: Double, size: CGFloat = 1.48) {
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.saveGState()
    defer { ctx.restoreGState() }
    ctx.translateBy(x:center.x, y:center.y)
    ctx.scaleBy(x:direction * size/2, y:size/2)
    ctx.translateBy(x:-6,y:-19)
    ctx.setShouldAntialias(false)
    ctx.beginTransparencyLayer(auxiliaryInfo:nil)
    let beat = time*5
    let colors=anglerColors(0)
    let outline = 0x100e23
    let fur = 0xff973f
    let shade = 0xc75427
    for radius in [3,2] {
        for i in 0...16 {
            let y = 22-i/12+Int((Double(i)*0.09*sin(beat*0.5-Double(i)*0.24)).rounded())
            let tint = i>=14 ? 0xfff1ce : i>=12 ? 0xffc65e : (8...9).contains(i) ? shade : fur
            oval(-5-i,y,radius,radius,radius==3 ? outline:tint)
        }
    }
    func paddle(_ phase: Double, front: Bool, near: Bool) {
        let reach = cos(phase), sweep = sin(phase)
        let x = front ? 14 : -4
        let y = near ? 26 : 25
        let elbow = front ? 13+Int((4*reach).rounded()) : -4-Int((4*reach).rounded())
        let bend = y+3+Int(((front ? 2 : -2)*sweep).rounded())
        let foot = front ? 20+Int((8*reach).rounded()) : -10-Int((6*reach).rounded())
        let depth = y+(front ? 6 : 7)+Int(((front ? 4 : -3)*sweep-1.5*reach).rounded())
        func limb(_ x0:Int,_ y0:Int,_ x1:Int,_ y1:Int,_ radius:Int,_ tint:Int) {
            let span = max(1,abs(x1-x0),abs(y1-y0))
            for i in 0...span {
                oval(x0+(x1-x0)*i/span,y0+(y1-y0)*i/span,radius,radius,tint)
            }
        }
        for r in [3,2] {
            let tint = r==3 ? outline : near ? shade : 0x963c27
            limb(x,y,elbow,bend,r,tint)
            limb(elbow,bend,foot,depth,r,tint)
            oval(foot,depth,r+1,r,r==3 ? outline : near ? 0xffcb77 : 0xffaa5f)
        }
        let coat = near ? fur : 0xdf6e30
        limb(x,y-1,elbow,bend-1,1,coat)
        limb(elbow,bend-1,foot,depth-1,1,coat)
        oval(foot,depth-1,2,1,near ? 0xfff1ce : 0xffcc87)
        if near {
            oval(x,y-1,2,2,fur)
            tile(x-1,y-2,3,1,0xffc65e)
        }
    }
    paddle(beat + .pi,front:true,near:false)
    paddle(beat + 0.5,front:false,near:false)
    pixels(-9,18,1) {
        sprite([
            ".......#################.........",
            "....###bbbbbbhhhbbbbbbbb###......",
            "...#ooyybhhhhhbbbhbbbbddooooooss#",
            "..#ooyyobbbbbbbbbybbbbdooooooos#.",
            ".#ooosoobbbbbbbbbbbbbdooyyyoooo#.",
            "#oooosoobbbhhhhhbdbbbdooyyoooow#.",
            "#oooooobbbbbbbbbbdbbbdoooowwwwa#.",
            "#sooooobbbbbbbbbbdbbbddooowwwa#..",
            ".#soooobbbbbbbbbdbbbbddoowwwa#...",
            "..#ssobbbbbbddddbbbbdddaawwa#....",
            "...#sodbbbbbbbbdddddddaawwa#.....",
            "....##dddddddddddddddaawwa#......",
            "......##dddddddddddd#######......",
            "........############............."
        ],colors)
    }
    paddle(beat + .pi + 0.5,front:false,near:true)
    paddle(beat,front:true,near:true)
    pixels(0,-1,1) {
        anglerHead(0,false,false,false,time.truncatingRemainder(dividingBy:4.2)>4.04,false,0,0,0,colors)
    }
    ctx.setBlendMode(.sourceAtop)
    ctx.setAlpha(0.40)
    tile(-30,22,72,25,0x1682b1)
    ctx.setAlpha(0.22)
    tile(-30,29,72,16,0x145388)
    ctx.endTransparencyLayer()
}

func catSwim(_ t: Double) {
    func pose(_ t: Double) -> (CGPoint, Double) {
        let phase = t * 0.176 - 0.59
        let dx = cos(phase)
        let facing = dx < 0 ? -1.0 : 1.0
        let x = 280 + 224 * sin(phase)
        let y = 20 + 1.25 * sin(t * 1.45) + 0.45 * sin(t*5)
        return (CGPoint(x:x,y:y),facing)
    }
    let (position,face) = pose(t)
    swimmingCat(t, at:position,direction:face)
    pixels(Int(position.x.rounded()),Int(position.y.rounded())+3,1) {
        let wave=Int((sin(5*t)).rounded())
        func foam(_ x:Int,_ y:Int,_ w:Int,_ c:Int) {
            tile(face>0 ? x : -x-w,y,w,1,c)
        }
        foam(6,0,14,0x80e5ec)
        foam(12,-1,7,0xdefffd)
        foam(18,-2,3,0x9cf6fa)
        foam(2,1,9,0x62c2db)
        foam(-12,wave,10,0x7ee2f3)
        foam(-6,wave,5,0xc9ffff)
        for i in 0..<8 {
            let age=(t*0.84+Double(i)/8).truncatingRemainder(dividingBy:1)
            let x=Int(-16-29*age)
            let y=(i%2==0 ? 1 : -1)*Int(1+5*age)
            foam(x,y,Int(10*(1-age))+1,i%2==0 ? 0xb4f6ff : 0x68cfd9)
        }
    }
    for (i,delay) in [0.0,0.24,0.57].enumerated() {
        let age = (t+3.0-delay).truncatingRemainder(dividingBy:3.0)
        guard age < 1.8 else { continue }
        let (p,f) = pose(t-age)
        let carry = 224 * 0.176 * cos((t-age)*0.176-0.59)
        let x = p.x + 18.7*f + 13*f*(1-exp(-5*age)) + carry*(1-exp(-1.25*age))/1.25 + 2*sin(age*6)
        let y = p.y + 1 - 14*age - 17*age*age
        let r = 1.45 + 1.4*age + (i==0 ? 0.65 : 0)
        let bubble = NSBezierPath(ovalIn:NSRect(x:x-r,y:y-r,width:r*2,height:r*2))
        let fade = min(1,(1.8-age)*2)
        color(0x64defb).withAlphaComponent(0.23*fade).setFill()
        bubble.fill()
        color(0xc4ffff).withAlphaComponent(0.89*fade).setStroke()
        bubble.lineWidth = 0.85
        bubble.stroke()
        NSColor.white.withAlphaComponent(fade).setFill()
        NSBezierPath(ovalIn:NSRect(x:x-r*0.65,y:y-r*0.66,width:1.15,height:1.15)).fill()
    }
}

func lakeBoat(_ kind:Int,_ tide:Tide,_ t:Double) {
    guard kind != 0 else { return }
    let sail = kind == 1
    let cream = tide == .night ? 0xcdd5f6 : 0xffedba
    let stripe = sail ? 0xd95649 : 0x238e98
    let flicker = Int((sin(t*2.3)*2).rounded())
    let c: [Character:Int] = ["#":ink,"s":0x4a3656,"r":stripe,"o":0xff9851,"w":cream,"b":0x81c6cf,"y":gold,"a":0xa65c48,"v":0x59769f]
    if sail {
        sprite([
            ".............#######",
            ".............#rrro#",
            "...........#.#.###",
            "..........w#.#w",
            ".........ww#.#ww",
            "........www#.#www",
            ".......wwww#.#wwww",
            "......wwwww#.#wwwww",
            ".....wwwwww#.#woooo",
            ".....ooooow#.#wrrrrw",
            "....wrrrrrw#.#wwwwwww",
            "...wwwwwwww#.#wwwwwwww",
            "...wwwwwwwb#.#wwwwwwwb",
            "..bbbbbbbbb#.#bbbbbbbbb",
            ".............#"
        ],c)
    } else {
        sprite([
            "..................#",
            "..................#",
            ".................###",
            ".................#y#",
            ".....#...........###",
            "......#.....###...#",
            ".......#....#r#...#",
            "........#.###########",
            ".........#wwoooooooow#",
            ".........#############",
            "..........#byy#byy#w#",
            "......#...#yyy#yyy#w#..#",
            ".....###..#www#www#w#..#",
            ".....#o#..#bbbbbbbbb####",
            "...######################"
        ],c)
    }
    pixels(0,15,1) {
        sprite([".##########################","..#wwwwwwwwwwwwwwwwwwwwww#",
                "...#rrr#s#rrrrrrrr#s#rrr#","....#rrr#rrrrrrrrrr#rrr#",
                ".....#ssssssssssssssss#","......################"],c)
    }
    for k in 0...3 {
        let dx = Int(2*sin(t*2+Double(k)))
        tile(6+2*k+dx,21+k*2,16-3*k,1,mix(k == 0 ? ink : stripe,0x486398,0.46))
        if k > 0 { tile(12-dx,21+k*2,4,1,mix(cream,0x6179ab,0.55)) }
    }
    tile(1+flicker,20,7,1,0xb2eae8)
    tile(21-flicker,21,6,1,cream)
}

func lakeFurniture(_ kind:Int,_ tide:Tide,_ t:Double) {
    let c: [Character:Int] = ["#":ink,"w":light,"y":gold,"o":0xff8946,"r":0xd6474b,"p":0xff9ba4,"s":0x733542,"a":0xbd6242,"l":0xc3dc66,"g":0x59a74e,"d":0x236057,"b":0x4495a1,"v":0x60508d]
    switch kind {
    case 1:
        pixels(0,3,1) {
            sprite([
                "..........pp",
                "....ww...pwyr...g",
                "...wyyp...rr..lgg",
                "....pp.g..d..gdd",
                ".lg..d.lg.d.d.ww",
                ".lgg.d.gdgdd.wyyp",
                "..ddgdd.dgdd..pp",
                "....dggdggd.dg..lg",
                ".pp..dgdlggdg..lgd",
                "pwyp.gddgdddglgdd",
                ".rrggdddgllgdgd",
                "..ddgllgddgddgg.",
                ".################",
                ".#oooooooooooooy#",
                ".#assssssssssssa#",
                "..#aroaaroaaraa#",
                "..#aaosaaoaaaoa#",
                "..#aasaaasaaaas#",
                "..#ssssssssssss#",
                "...############"
            ],c)
        }
    case 2:
        pixels(0,5,1) {
            sprite([
                ".....########",
                ".....#wwwww###",
                ".....#byyyw#.#",
                ".....#bwwwb###",
                "......#bbb#",
                "...#############",
                "...#rrrrrrrrrrr#",
                "...#owwwwwwwwys#",
                "...#sssssssssss#",
                ".#############",
                ".#bbbbbbbbbbb#",
                ".#wwwwwwwwyyb#",
                ".#ddddddddddd#",
                "..##############",
                "..#vvvvvvvvvvvv#",
                "..#ywwwwwwwwwwv#",
                "..##############"
            ],c)
        }
        for j in 0..<5 {
            let phase = (Int(t*5)+j*2)%10
            tile(8+Int(1.6*sin(Double(phase))),4-phase,2,1,phase<6 ? light : 0xc0bacb)
        }
    case 3:
        tile(2,3,2,18,ink); tile(3,4,1,17,0xb84e39)
        tile(0,2,18,2,ink); tile(1,2,15,1,0xf78b42)
        tile(13,4,1,3,ink); tile(7,4,1,7,ink)
        for (x,y) in [(10,6),(4,10)] {
            if tide == .night {
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current?.cgContext.setAlpha(0.16)
                oval(x+3,y+4,7,7,0xff933e)
                NSGraphicsContext.restoreGraphicsState()
            }
            pixels(x,y,1) {
                sprite(["..###..",".#yyy#.","#rooor#","#oyyyo#","#oywyo#","#oyyyo#","#rooor#",".#####.","...r...","..oro.."],c)
            }
        }
        tile(0,20,6,2,ink); tile(1,20,4,1,gold)
    default: break
    }
}

struct PierMoment {
    let style: PierStyle
    let tide: Tide
    let weather: Weather
    let season: Season
    let t: Double
    let holiday: Bool
    let event: Int
    let pose: Int
    let clock: Double
    var strike: Double { t.truncatingRemainder(dividingBy: 13) }
    var starfall: Bool { tide == .night && weather == .stars }
    var eclipse: Bool { event == 3 && tide == .night && weather == .clear }
    var rainbow: Bool { event == 2 && tide != .night && weather == .rain }
    var whale: Bool { event == 1 && weather != .thunder }
    var startled: Bool { weather == .thunder && (1.35...2.2).contains(strike) }
    var sleep: Bool { pose == 1 && clock > 1 && clock < 10 && !startled }
    var snack: Bool { pose == 2 && (1...8).contains(clock) && !startled }
    var gust: Double { pose == 3 && !startled && style.outfit <= 1 ? max(0, min(1, (clock-1)/3.6)) : 0 }

    init(_ tide: Tide,_ t: Double,_ style: PierStyle, date: Date, event: Int? = nil, pose: Int? = nil) {
        self.tide = tide
        self.style = style
        self.t = t
        let month = Calendar.current.component(.month,from:date)
        season = Season(month:month)
        holiday = month == 12
        weather = style.sky(at:date,tide:tide)
        let minute = Int(date.timeIntervalSince1970/60)
        self.event = event ?? (minute*17 % 43 + 43) % 43
        clock = t.truncatingRemainder(dividingBy: 16)
        let cycle = Int(t / 16) + minute / 30
        self.pose = pose ?? [0, tide == .night ? 1 : 2, 0, 3, 0, 1, 0, 2][cycle % 8]
    }

    func veil(_ alpha: Double, _ draw: () -> Void) {
        let g = NSGraphicsContext.current!.cgContext
        g.saveGState()
        g.setAlpha(max(0,min(1,alpha)))
        draw()
        g.restoreGState()
    }

    func skyDetail(_ sunX:Int) {
        if style.cove == 3 {
            for j in 0..<96 {
                let x = 94+j
                let u = Double(j)
                let y = 24+Int(6*cos(u*0.068+t*0.35)+2*sin(u*0.16-t*0.5))
                let glow = sin(u * .pi / 96) * (0.78+0.18*cos(u*1.6+t*0.8))
                let tint = mix(0x59ffcd,0x79cbff,Double(j/8)/12)
                for k in 0..<6 {
                    let dx = x-145, dy = y-k*2-17
                    let strength = dx*dx+dy*dy<110 ? 0.38 : 1.0
                    veil(glow*Double(6-k)/7*strength) {tile(x,y-k*2,1,2,tint)}
                }
            }
        }
        if eclipse {
            let dx = Int(23*cos(t*0.18))
            oval(sunX,17,10,10,0xe27568)
            oval(sunX+dx,17,10,10,0x36254b)
            if abs(dx) <= 3 { sparkle(sunX-9,20,2,0xffcb7e) }
        }
        if rainbow {
            for ring in 0...1 {
                for (k,c) in [0xff8295,0xffc265,0xffeea8,0x86f9cb,0x6dbdea,0xc99afe].enumerated() {
                    let radius = 34+ring*13-k
                    veil(ring == 0 ? 0.76 : 0.39) {
                        for y in 0..<radius {
                            let w = Int(sqrt(Double(radius*radius-y*y)))
                            let h = Int(sqrt(Double(radius*radius-(y+1)*(y+1))))
                            tile(113+h,46-y,w-h+1,1,c)
                            tile(113-w,46-y,w-h+1,1,c)
                        }
                    }
                }
            }
        }
        if starfall {
            for j in 0..<3 {
                let phase = (t+Double(j)*2.3).truncatingRemainder(dividingBy:8)
                if phase >= 1.65 { continue }
                let x = 168-j*23-Int(phase*44), y = Int(phase*19)
                for k in 0..<18 {
                    veil((1-Double(k)/18)*min(1,(1.65-phase)*3)) {
                        tile(x+k,y-k*2/5,2,1,0xacfaff)
                        if k%4==1 { tile(x+k,y-k*2/5+2,1,1,gold) }
                    }
                }
                sparkle(x,y,1,light)
            }
        }
        if weather == .thunder {
            veil(0.46) { tile(0,0,208,48,0x1d2545) }
            for j in 0...12 {
                let a = (j*31+Int(t*4))%256-32
                let b = 5+(j*9)%8
                oval(a,b,24,6,0x4a4c76)
                oval(a,b-4,26,8,0x313754)
            }
            if (1.25...1.67).contains(strike) {
                let path = [(129,8),(119,18),(125,17),(115,27),(119,27),(108,40)]
                veil(1-(strike-1.25)/0.42) {
                    for (a,b) in zip(path,path.dropFirst()) {
                        for off in [-1,1,0] { line(a.0+off,a.1,b.0+off,b.1,off == 0 ? 0xffffed : 0x8ccdee) }
                    }
                    line(116,26,108,23,0xf7d7ff);line(108,23,102,29,0x9fc4ff)
                }
            }
        }
    }

    func horizon() {
        switch style.cove {
        case 1:
            shape(ink,[(111,49),(126,43),(145,41),(158,49)])
            shape(0xffdcc2,[(127,44),(130,20),(137,20),(140,44)])
            for i in 0...2 {tile(130-i,25+i*7,8+2*i,3,0xd55648)}
            veil(0.22) { shape(0x822743,[(130,22),(133,22),(131,44),(127,44)]) }
            tile(132,39,3,5,ink)
            tile(134,31,1,2,ink)
            tile(125,44,17,2,0x9c5d49)
            tile(128,16,11,6,ink);tile(130,17,7,4,gold);tile(132,17,2,4,light)
            shape(0x902f36,[(126,16),(133,10),(141,16)])
            tile(126,15,15,2,ink);tile(133,9,1,3,ink)
            let beam = Int(55*sin(t*1.08))
            if abs(beam)>4 {
                veil(0.17) { shape(0xffed96,[(133,18),(133+beam,12),(133+beam,26)]) }
            }
            for i in 0..<8 { tile(133-i%4,50+2*i,3+i%5,1,i%3 == 1 ? gold : 0xe69a7d) }
        case 2:
            for x in [118,146] {
                tile(x-1,25,7,24,0x661f43);tile(x,25,3,23,0xf26751)
                tile(x-2,43,9,6,ink)
                for k in 0..<7 {tile(x-1+Int(2*sin(t+Double(k))),51+k*2,5,1,0xb95269)}
            }
            tile(112,30,44,3,0x9a3244);tile(112,30,44,1,0xfc9269)
            tile(132,24,4,7,0xd45549)
            shape(ink,[(107,18),(119,21),(148,21),(160,18),(155,25),(111,25)])
            tile(111,24,45,2,0xe35746);tile(114,24,39,1,0xffb871)
            for k in 0...4 {tile(121+6*k,33,1,2+min(k,4-k),light)}
        case 3:
            for j in 0..<14 {
                let x = 100+j*6+Int(2*sin(t+Double(j)))
                veil(0.35) { tile(x,50+j*13%28,3+j%4,1,0x70fff6) }
            }
        default: break
        }
        if whale { breach() }
        if style.boat > 0 {
            let x = 148 + Int((12*cos(t*0.11)).rounded())
            let y = 66 + Int((sin(t*1.6)).rounded())
            pixels(x-14,y-18,1) { lakeBoat(style.boat,tide,t) }
        }
        if weather == .mist {
            for k in 0..<4 {
                veil(0.16) {
                    for j in 0..<8 { oval((j*39+k*61+Int(t*Double(2+k)))%292-42,37+5*k+j%4,43,4,0xfff4df) }
                }
            }
        }
    }

    private func breach() {
        let time = t.truncatingRemainder(dividingBy: 16)
        guard time < 5 else {return}
        let u = min(time/3.3,1)
        let x = 166-Int(47*u), y = 94-Int(256*u*(1-u))
        NSGraphicsContext.saveGraphicsState()
        NSRect(x:65,y:0,width:140,height:57).clip()
        let a = 1.08*cos(u*Double.pi)
        let g = NSGraphicsContext.current!.cgContext
        g.translateBy(x:CGFloat(x),y:CGFloat(y));g.rotate(by:a)
        let deep = 0x1f3261, blue = 0x405d91, steel = 0x7399c3
        let pearl = 0xd9ecf4, grey = 0x95b5d2
        g.saveGState()
        g.translateBy(x:14,y:0)
        g.rotate(by:0.3*sin(2*u*Double.pi)-0.05)
        shape(ink,[(-3,-3),(6,-2),(10,-8),(15,-10),(18,-10),(15,-6),(15,-3),(12,0),(16,3),(17,7),(18,10),(13,9),(9,7),(6,3),(-3,4)])
        shape(deep,[(-2,-2),(7,-1),(11,-7),(16,-9),(13,-3),(10,0),(15,4),(16,8),(11,6),(7,2),(-2,3)])
        line(8,-2,11,-6,blue)
        line(11,-6,15,-8,steel)
        line(9,3,14,7,blue)
        g.restoreGState()
        shape(ink,[(-22,-2),(-18,-5),(-10,-9),(-4,-10),(3,-9),(7,-7),(10,-9),(12,-9),(11,-6),(17,-2),(17,3),(10,5),(3,8),(-8,9),(-16,7),(-21,4),(-22,2)])
        shape(deep,[(-21,-1),(-16,-5),(-7,-9),(1,-8),(9,-5),(15,-2),(18,1),(7,5),(-11,6),(-20,3)])
        shape(blue,[(-21,-1),(-15,-5),(-6,-9),(2,-7),(11,-3),(6,-2),(-6,-3),(-13,0)])
        shape(steel,[(-17,-4),(-8,-7),(0,-7),(4,-5),(-9,-5),(-15,-3)])
        tile(-11,-7,4,1,grey)
        tile(-18,-3,2,1,grey)
        tile(-14,-3,1,1,steel)
        tile(-10,-3,3,3,ink)
        tile(-10,-3,1,1,light)
        shape(grey,[(-21,1),(-14,2),(-9,1),(-3,3),(6,4),(1,7),(-8,8),(-16,6),(-20,4)])
        shape(pearl,[(-20,2),(-15,3),(-9,2),(-4,4),(0,6),(-9,7),(-17,5)])
        for i in 0..<3 {
            let start = -18+i*3
            line(start,3,start+6,6,steel)
        }
        line(-21,0,-15,1,ink)
        line(-15,1,-10,0,ink)
        g.translateBy(x:-5,y:1)
        g.rotate(by:0.24*cos(2*u*Double.pi+0.65)+0.18)
        shape(ink,[(-2,0),(2,-1),(7,1),(13,7),(18,13),(12,12),(7,9),(1,4)])
        shape(deep,[(-1,0),(3,0),(8,3),(16,12),(7,8),(2,4)])
        line(1,0,6,2,blue)
        line(3,4,10,9,grey)
        line(11,9,15,11,pearl)
        NSGraphicsContext.restoreGraphicsState()
        for (start,at) in [(0.25,158),(2.34,118)] {
            let age = time-start
            if age<0 || age>1.8 {continue}
            for j in 0..<23 {
                let phase = age-Double(j%4)*0.12
                let flight = 0.82+Double(j*7%9)*0.08
                if phase<0 || phase>flight {continue}
                let dx = Int(phase*Double(j-11)*1.6)
                let dy = Int(phase*(flight-phase)*Double(12+j*13%27))
                let h = min(dy+1,1+j%3)
                let c = j%3==0 ? 0xbff9ff : light
                tile(at+dx,57-dy,1+j%2,h,c)
                if dy>5 {tile(at+dx-1,55-dy,1,1,c)}
            }
            let foam = Int(10*sin(age*Double.pi/1.8))
            tile(at-foam,57,foam*2,1,light)
            veil(min(1,(1.8-age)*2)) { ring(at,58,Int(3+age*13),0xe9fbff) }
        }
    }

    func pier() {
        if season == .spring || style.cove == 2 || season == .autumn {
            let pink = style.cove == 2 || season == .spring
            let leaf = pink ? [0x872d55,0xe76083,0xffacc4,0xffdbcb] : [0x702b40,0xc4452b,0xf88136,0xffcb62]
            for side in [1,-1] {
                let edge = side == 1 ? 0 : 207
                shape(ink,[(edge,39),(edge,27),(edge+side*24,12),(edge+side*17,21),(edge+side*4,28),(edge+side*2,35)])
                line(edge+side*7,27,edge+side*10,12,ink)
                let clusters = [(2,10),(9,6),(17,5),(26,8),(1,22),(12,13),(29,17),(4,15),(19,10),(33,21),(13,19)]
                for (j,point) in clusters.enumerated() {
                    let x = edge+side*point.0
                    let y = point.1+(side == 1 ? 0 : j%7-2)
                    let w = 7-j%3
                    oval(x,y+2,w,5,leaf[0])
                    oval(x,y,w+1,4,leaf[1])
                    oval(x+side*3,y-2,w-1,3,leaf[2])
                    tile(x,y-5,4,1,leaf[3])
                    tile(x-3,y-3,2,2,leaf[3])
                    tile(x+side*w,y,2,2,leaf[2])
                    tile(x-2,y+3,3,2,leaf[1])
                    tile(x+3,y+4,1,1,leaf[2])
                    tile(x+side*(w+1),y-2,2,2,leaf[2])
                    tile(x-side*3,y+2,2,1,leaf[3])
                }
            }
            for j in 0..<17 {
                let x=(j*49+Int(t*7+5*sin(t+Double(j))))%208
                let y=(j*13+Int(t*Double(j%4+4)))%88
                if !pink && j%3 == 0 {
                    tile(x,y,4,3,leaf[2]);tile(x+2,y-1,3,2,leaf[1])
                }
                tile(x,y,2,1,leaf[3]);tile(x,y+1,1,1,leaf[2])
            }
        }
        if holiday {
            for side in [0,1] {
                var previous = (side == 0 ? 0 : 207,7)
                for k in 1...14 {
                    let x = side == 0 ? 3*k : 207-3*k
                    let y = 7+k*(12-k)/3
                    line(previous.0,previous.1,x,y,ink)
                    previous = (x,y)
                    if k%2 == 0 && k < 14 {
                        let shade = [0xff8276,0x78ffcf,0xffcd57,0x9ae8ff][(k/2+side)%4]
                        if tide == .night { veil(0.18) {oval(x,y+3,4,4,shade)} }
                        tile(x,y,1,3,ink)
                        tile(x-1,y+2,3,3,shade)
                        tile(x,y+2,1,1,light)
                    }
                }
            }
        }
        pixels(14,40,1) { lakeFurniture(style.furniture,tide,t) }
    }

    func air() {
        let snow = weather == .snow
        if weather == .rain || weather == .thunder || snow {
            let n = weather == .thunder ? 93 : 49
            for i in 0..<n {
                let s = t*Double(snow ? 5+i%5 : 46+i%23)
                let x = (i*37 + Int(2080+(snow ? 5*sin(t+Double(i)) : -s*0.34).truncatingRemainder(dividingBy:208)))%208
                let y = (i*31+Int(s))%92-4
                if (39...76).contains(x) && (29...65).contains(y) {continue}
                if snow {tile(x,y,i%4==0 ? 2:1,i%4==0 ? 2:1,light)}
                else {
                    veil(i%3==0 ? 0.74:0.36){line(x,y,x-1,y+3,0xcff5ff)}
                }
            }
            if !snow {
                for k in 0..<10 {
                    let age = (t*1.85+Double(k)*0.31).truncatingRemainder(dividingBy:1)
                    veil(0.65*(1-age)) {ring(88+k*43%112,50+k*29%36,Int(age*7)+1,0xd4fcff)}
                }
            }
        }
    }
}

enum MenuPier: String, CaseIterable {
    case classic = "Classic"
    case cat = "Dock cat"
    case pier = "Lantern pier"
    case lake = "Lake panorama"

    var width: Int {
        switch self {
        case .classic: return 22
        case .cat: return 42
        case .pier: return 56
        case .lake: return 88
        }
    }
}

struct MenuPierScene: Equatable {
    let mode: MenuPier
    let tide: Tide
    let outfit: Int
    let deck: Int
    let cove: Int
    let weather: Weather
    let rod: ShopItem
    let float: ShopItem
    let bite: Bool

    init(_ mode:MenuPier, save:Save, at date:Date, bite:Bool) {
        self.mode = mode
        let style = save.pierStyle ?? PierStyle()
        tide = Tide.at(date)
        outfit = style.outfit
        deck = style.pier ?? 0
        cove = style.cove
        weather = style.sky(at:date,tide:tide)
        rod = save.activeRod
        float = save.activeFloat
        self.bite = bite
    }

    @MainActor func icon(_ frame:Int) -> NSImage? {
        guard mode != .classic, let bitmap = try? LakePhoto.image(mode.width*2,44,scale:1,draw: {
            pixels(0,0,1) { draw(frame) }
        }) else { return nil }
        bitmap.size = NSSize(width:mode.width,height:22)
        let image = NSImage(size:bitmap.size)
        image.addRepresentation(bitmap)
        return image
    }

    private func draw(_ frame:Int) {
        let panorama = mode == .lake
        if panorama {
            NSBezierPath(roundedRect:NSRect(x:0,y:0,width:176,height:44),xRadius:9,yRadius:9).addClip()
            horizon(frame)
        }
        let x = mode == .cat ? 1 : 29
        if mode != .cat {
            pixels(2,-23,1) {
                NSBezierPath(rect:NSRect(x:0,y:23,width:67,height:44)).addClip()
                timberPier(tide,frame,variant:deck,miniature:true)
                tile(65,61,2,9,ink)
            }
        } else {
            bevel(0,38,41,6,ink,1)
            tile(1,39,39,2,0xffc176)
            tile(1,41,39,2,0xa65943)
            for i in [9,23,36] { tile(i,39,1,4,0x68394a) }
        }
        let y = 37 + (bite ? frame % 3-1 : [0,0,-1,-1,-1,0,0,1,1,1][frame%10])
        let fx = x+64+(bite ? 0 : [0,1,1,1,0,0,-1,-1,-1,0][frame%10])
        let tip = bite ? 6 : 10
        let tint = rod.info.tint
        for offset in [-1,1,0] {
            let c = offset == 0 ? tint : ink
            line(x+29,32+offset,x+45,tip+4+offset,c)
            line(x+45,tip+4+offset,x+51,tip+offset,c)
        }
        line(x+51,tip,fx,y-5,light)
        ring(fx,y,12+frame%4,panorama ? 0x9adeee : 0x87d5f4)
        ring(fx,y,7,light)
        lineFloat(fx,y,float)
        pixels(x,11,2) { fishingCat(frame,reaction:bite ? 4 : 0,outfit:outfit,effects:false) }
        if bite {
            let b = frame%6 < 3 ? 0 : 1
            pixels(x+61,6+b,1) {
                sprite([".###.###.",".#g#.#g#.",".#w#.#w#.",".#w#.#w#.",".#g#.#g#.",".###.###.",".........",".###.###.",".#g#.#g#.",".###.###."],["#":ink,"g":gold,"w":light])
            }
        }
    }

    private func horizon(_ frame:Int) {
        let night = tide == .night
        let palette = [
            [0x814b91,0xd57685,0xffab78,0xffd38b,0x985479,0x51365f,0xcd7281,0x534878],
            [0x4194d4,0x60b9e0,0x8bdbe8,0xfde5ae,0x578899,0x275068,0x41b8c5,0x155378],
            [0x161b46,0x2b2971,0x654696,0xc577a8,0x483970,0x232048,0x535698,0x172047]
        ][tide.rawValue]
        for i in 0...3 { tile(0,7*i,176,7,palette[i]) }
        let sun = night ? 0xfff4ce : 0xfff5b4
        if night {
            for j in 1...19 {
                sparkle((j*29)%173,2+j*13%15,(j+frame/3)%7 == 0 ? 1 : 0,light)
            }
        } else {
            for (x,y,w) in [(30,7,25),(78,14,22),(144,9,21)] {
                tile(x,y,w,2,light)
                tile(x+6,y-2,w/3,2,light)
            }
        }
        oval(120,12,7,7,sun)
        if night { tile(117,10,2,2,0xecc9ac);tile(122,14,3,1,0xecc9ac) }
        shape(palette[4],[(0,26),(0,14),(57,24),(79,17),(93,23),(106,21),(120,25),(144,15),(176,21),(176,28),(0,28)])
        shape(palette[5],[(0,28),(0,18),(69,23),(94,25),(107,27),(139,24),(176,19),(176,28)])
        for i in 0..<8 { tile(0,28+2*i,176,2,mix(palette[6],palette[7],Double(i)/7)) }
        for j in 0..<7 {
            let drift = (frame/2+j*7)%5
            tile(114+drift+j%2,28+j*2,12-j,1,j%2 == 0 ? sun : gold)
            tile(136+(j*13)%29+drift,29+j*2,5,1,palette[6])
        }
        if cove == 1 {
            tile(145,9,8,19,light)
            for y in [13,21] { tile(145,y,8,4,0xd7453c) }
            tile(144,6,10,5,ink);tile(147,7,4,3,gold)
            shape(ink,[(142,6),(149,1),(156,6)])
        } else if cove == 2 {
            for x in [140,156] {tile(x,13,3,16,0xc13a38);tile(x,25,3,4,ink)}
            tile(137,15,24,2,0xe2543f);tile(135,11,28,3,0xfc7650)
            tile(135,9,28,2,ink)
            for x in [134,162] {tile(x,7,2,3,ink)}
        }
        for x in [2,11,166,174] {
            let top = x == 11 || x == 166 ? 10 : 4
            for i in 0..<3 {
                let y = top+i*6
                shape(ink,[(x-4-i,y+9),(x,y),(x+4+i,y+9)])
            }
            tile(x-1,top+17,3,30-top,ink)
        }
        if weather == .rain || weather == .snow || weather == .thunder {
            for j in 0..<15 {
                let x = (j*47+61)%175, y = (j*19+frame*2)%40
                if weather == .snow {tile(x,y,2,2,light)} else {line(x,y,x-1,y+3,0xb6cbef)}
            }
        }
    }
}
