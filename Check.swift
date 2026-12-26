import AppKit

func render(_ name: String, width: Int, height: Int, draw: () -> Void) throws {
    let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height,
                                 bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                 colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    let context = NSGraphicsContext(bitmapImageRep: image)!.cgContext
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
    context.translateBy(x: 0, y: CGFloat(height))
    context.scaleBy(x: 1, y: -1)
    draw()
    NSGraphicsContext.restoreGraphicsState()
    try image.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "build/" + name + ".png"))
}

@main
struct Check {
    static func main() throws {
        var counts = [Int](repeating: 0, count: 5)
        for i in 0..<1000 { counts[Grade.roll(i).rawValue] += 1 }
        precondition(counts == [520, 280, 140, 50, 10])
        let creatures = Species.catalog.flatMap { $0 }
        precondition(creatures.count == 105 && Set(creatures.map(\.name)).count == 105)
        precondition(Set(creatures.map(\.fact)).count == 105)
        precondition(Species.catalog.allSatisfy { $0.count == Species.perGrade * Grade.allCases.count })
        var save = Save()
        save.equip(2)
        precondition(save.coins == 0 && save.rod == 0)
        for tide in Tide.allCases {
            for _ in 0..<10000 {
                let fish = Catch.roll(tide: tide)
                precondition((0...1).contains(fish.fraction) && fish.payout > 0)
                save.land(fish)
            }
            for index in Species.catalog[tide.rawValue].indices {
                let range = Species.catalog[tide.rawValue][index].length
                let small = Catch(tide: tide, index: index, mm: range.lowerBound * 10)
                let big = Catch(tide: tide, index: index, mm: range.upperBound * 10)
                precondition(big.payout > small.payout)
                if save.book[small.species.name] == nil { save.land(small) }
                for step in 0..<32 {
                    var round = Fight(fish: big, rod: 0, phase: Double(step) * .pi / 16)
                    var input = true
                    for i in 0..<640 {
                        if i % 6 == 0 { input = round.tension < round.target }
                        round.tick(0.025, held: input)
                    }
                    precondition(round.won)
                }
                var missed = Fight(fish: small, rod: 2)
                for _ in 0..<640 { missed.tick(0.025, held: true) }
                precondition(missed.finished && !missed.won)
            }
        }
        precondition(save.total >= 30000 && save.book.count == Species.count)
        let coins = save.coins
        save.equip(2)
        save.equip(0)
        save.equip(2)
        precondition(save.coins == coins - 360 && save.rod == 2)
        let restored = try JSONDecoder().decode(Save.self, from: JSONEncoder().encode(save))
        precondition(restored.total == save.total && restored.rod == 2 && restored.coins == save.coins)
        save.pace = 3
        let delays = (0..<10000).map { _ in save.waitTime() }
        precondition(delays.allSatisfy { (10...30).contains($0) })
        precondition(delays.min()! < 11 && delays.max()! > 29)
        for pace in 0...2 {
            save.pace = pace
            let waits = (0..<10000).map { _ in save.waitTime() / 60 }
            let mean = waits.reduce(0, +) / 10000
            precondition(abs(mean / [4.0, 16.0, 43.0][pace] - 1) < 0.05)
            print("Random interval mean in minutes:", mean)
        }
        print("Passed 30,000 rolls, all 105 fights, payouts, gear and save roundtrip")
        let area = CGRect(x: -1440, y: 0, width: 1440, height: 900)
        let pointer = CGPoint(x: -300, y: 740)
        let window = CGRect(x: -1300, y: 220, width: 432, height: 508)
        let size = CGSize(width: 144, height: 68)
        var centerHits = 0
        for _ in 0..<5000 {
            let point = randomSpot(in: area, size: size, pointer: pointer, avoiding: window)!
            let frame = CGRect(origin: point, size: size)
            precondition(area.contains(frame) && !window.intersects(frame))
            precondition(!frame.insetBy(dx: -80, dy: -80).contains(pointer))
            if area.insetBy(dx: 350, dy: 250).contains(point) { centerHits += 1 }
        }
        precondition(centerHits > 100)
        print("5,000 random positions passed, including", centerHits, "central spots")
        _ = NSApplication.shared
        for dimension in [16, 32, 128, 256, 512] {
            for scale in [1, 2] {
                let size = dimension * scale
                let suffix = scale == 1 ? "" : "@2x"
                try render("Deskpond.iconset/icon_\(dimension)x\(dimension)" + suffix, width: size, height: size) {
                    appIcon(size)
                }
            }
        }
        let board = Board(frame: NSRect(x: 0, y: 0, width: 432, height: 508))
        board.save = Save()
        board.tide = .night
        board.fight = Fight(fish: Catch(tide: .night, index: 29, mm: 10107), rod: 0)
        for page in [Page.lake, .fight, .landed, .journal, .gear, .settings, .escaped] {
            board.page = page
            if page == .landed { board.save.land(board.fight!.fish) }
            board.sheet = 2
            board.selection = nil
            if page == .journal { board.save = save }
            let size = page == .fight ? Board.reelSize : (board.playing ? Board.playSize : Board.fullSize)
            board.setFrameSize(size)
            try render("\(page)", width: Int(size.width), height: Int(size.height)) { board.draw(board.bounds) }
            for (frame, _) in board.buttons { precondition(board.bounds.contains(frame)) }
        }
        board.page = .journal
        board.selection = 29
        try render("history", width: 432, height: 508) { board.draw(board.bounds) }
        var old = try JSONDecoder().decode(Record.self, from: Data(#"{"number":2,"best":608}"#.utf8))
        precondition(old.undated == 2)
        save.book = ["Janus Eel": old]
        save.updateNames()
        save.land(Catch(tide: .night, index: 8, mm: 503))
        old = save.book["American Eel"]!
        precondition(old.undated == 2 && old.best == 608 && old.history?.count == 1)
        try render("ripple", width: 144, height: 68) { ripple(1.5) }
        try render("collection", width: 1008, height: 2100) {
            tile(0, 0, 1008, 2100, panelColor)
            for (i, species) in Species.catalog.flatMap({ $0 }).enumerated() {
                let x = i % 7 * 144
                let y = i / 7 * 140
                pixels(x + 4, y + 16, 4) { drawFish(species) }
                label(species.name, x + 72, y + 115, 12, light, .center)
            }
        }
    }
}
