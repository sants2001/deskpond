import AppKit
import AVFoundation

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
    static func recordChecks() throws {
        var save = Save()
        precondition(Catch.weightScale.count == Species.count)
        for fish in Species.catalog.joined() {
            let catchOfDay = Catch(tide:fish.tide, index:fish.poolIndex, mm:fish.length.lowerBound*10)
            precondition(catchOfDay.gameWeightMG(condition:0.86) > 0)
        }
        let date = Date()
        let midnight = Calendar.current.startOfDay(for: date)
        let yesterday = midnight.addingTimeInterval(-1)
        save.book["Clownfish"] = Record(history:[
            Landing(date:yesterday,mm:125),
            Landing(weightMG:8100,date:midnight,mm:70),
            Landing(weightMG:6100,date:date,mm:75)
        ],number:4,best:130)
        save.book["Lionfish"] = Record(history:[Landing(weightMG:700000,date:date,mm:370)],number:1,best:370)
        save.book["King Crab"] = Record(history:[Landing(date:yesterday,mm:990)],number:1,best:990)
        save.book["Whale Shark"] = Record(history:[Landing(weightMG:12000000000,date:date,mm:12500)],number:1,best:12500)
        save.book["Blue-ringed Octopus"] = Record(history:[Landing(weightMG:68000,date:date,mm:180)],number:1,best:180)
        let rows = save.records(on:date, sortedBy:.count)
        precondition(rows.count == 4 && rows[0].count == 2 && rows[0].length == 75 && rows[0].weight == 8100)
        precondition(rows.filter { $0.grade.rawValue >= 2 }.reduce(0) { $0 + $1.count } == 3)
        precondition(save.records(on:yesterday,sortedBy:.length).first?.fish.name == "King Crab")
        let all = save.records(on:nil,sortedBy:.weight)
        precondition(all.first?.weight == 12000000000 && all.last?.weight == nil && all.count == 5)
        precondition(all.reduce(0) { $0 + $1.count } == save.total)
        precondition(all.first { $0.fish.name == "Clownfish" }?.length == 130)
        let old = try JSONDecoder().decode(Landing.self,from:Data(#"{"date":1,"mm":125}"#.utf8))
        precondition(old.weightMG == nil)
        let board = Board(frame:NSRect(origin:.zero,size:Board.fullSize))
        board.page = .records
        try render("records-empty",width:432,height:508) { board.draw(board.bounds) }
        board.save = try JSONDecoder().decode(Save.self,from:JSONEncoder().encode(save))
        precondition(board.save.records(on:nil, sortedBy:.weight).first?.weight == 12000000000)
        board.recordSort = .weight
        try render("records",width:432,height:508) { board.draw(board.bounds) }
        precondition(board.buttons.allSatisfy { board.bounds.contains($0.0) })
        print("Record checks passed for day boundaries, undated saves, separate bests, weight and rarity.")
    }

    static func currentChecks() throws {
        let now = Date()
        for kind in Bait.allCases {
            var player = Save()
            precondition(!player.buyBait(kind, at: now))
            player.coins = 1000
            precondition(player.buyBait(kind, at: now))
            let end = now.addingTimeInterval(Double(kind.offer.hours * 3600))
            let restored = try JSONDecoder().decode(Save.self, from: JSONEncoder().encode(player))
            precondition(restored.bait(at: end.addingTimeInterval(-1))?.kind == kind)
            precondition(restored.bait(at: end) == nil)
            precondition(!player.buyBait(.bread, at: now))
            precondition(player.coins == 1000 - kind.offer.price)
            precondition(player.buyBait(.bread, at: end))
            for current in FishingCurrent.allCases {
                var weights = [Int](repeating:0, count:5)
                for ticket in 0..<1000 { weights[Grade.roll(ticket, current:current, bait:kind).rawValue] += 1 }
                precondition(weights == current.odds(with:kind).map { $0 * 10 })
                precondition(weights[0] < current.odds[0] * 10 && weights[1] == 280)
            }
        }
        let counts = [[520,280,140,50,10], [450,280,180,70,20], [380,280,210,100,30]]
        let board = Board(frame: NSRect(origin: .zero, size: Board.fullSize))
        board.page = .currents
        try render("currents-locked", width:432, height:508) { board.draw(board.bounds) }
        for current in FishingCurrent.allCases {
            var tickets = [Int](repeating:0, count:5)
            for i in 0..<1000 { tickets[Grade.roll(i, current: current).rawValue] += 1 }
            precondition(tickets == counts[current.rawValue])
            for grade in Grade.allCases {
                let index = grade.rawValue * Species.perGrade
                let fish = Catch(tide: .morning, index: index, mm: Species.catalog[0][index].length.upperBound * 10)
                for mode in ReelGame.allCases {
                    var game = Fight(fish:fish, rod:0, mode:mode, current:current, phase:0)
                    let baseline = Fight(fish:fish, rod:0, mode:mode, phase:0)
                    let goals = mode == .bubbles ? [250,325,365,395,400] : [250,325,365,395,425]
                    precondition(baseline.threshold == goals[grade.rawValue])
                    if mode.timing && current == .calm && grade.rawValue >= Grade.epic.rawValue {
                        var close = baseline
                        for turn in 0..<5 {
                            let okay = grade == .epic && turn == 4
                            let offset = okay ? close.timingWindow * 0.9 : close.timingGreat * 0.9
                            close.tap(at:close.tapTarget, displayedOffset:offset)
                            close.tick(0.6, held:false)
                        }
                        precondition(close.won && close.points == close.threshold)
                    }
                    precondition(game.threshold == baseline.threshold + current.rawValue * 15)
                    precondition(abs(game.beat * current.speed - baseline.beat) < 0.00001)
                    precondition(abs(game.lifetime * current.speed - baseline.lifetime) < 0.00001)
                    if mode == .chase {
                        game.time = 0.1
                        var reference = baseline
                        reference.time = game.time * current.speed
                        precondition(game.target == reference.target)
                        game.time = 0
                        for _ in 0..<100 {
                            game.moveLure(to: game.target)
                            game.tick(0.05, held:true)
                        }
                    } else {
                        for _ in 0..<5 {
                            game.elapsed = mode.timing ? game.beat : 0.25
                            game.tap(at:game.tapTarget)
                            game.tick(0.6, held:false)
                        }
                    }
                    precondition(game.won && game.points == 500)
                    game.points = game.threshold - 1
                    precondition(!game.won)
                    game.points += 1
                    precondition(game.won)
                }
            }
            if current == .calm { continue }
            var player = Save()
            player.angler = Angler(rank:current.rank-1)
            player.select(current)
            precondition(player.current == .calm)
            player.angler = Angler(rank:current.rank)
            player.select(current)
            precondition(player.current == current)
            player = Save()
            for _ in 1..<current.catches { player.land(Catch(tide:.morning,index:2,mm:82)) }
            player.select(current)
            precondition(player.current == .calm)
            player.land(Catch(tide:.morning,index:2,mm:82))
            player.select(current)
            board.save = try JSONDecoder().decode(Save.self,from:JSONEncoder().encode(player))
            precondition(board.save.current == current)
        }
        try render("currents", width:432, height:508) { board.draw(board.bounds) }
        board.page = .lake
        try render("lake-wild", width:432, height:508) { board.draw(board.bounds) }
        print("Currents passed 3,000 tickets, rank and catch gates, save roundtrip and 60 game combinations.")
    }

    static func costumeChecks() throws {
        precondition(Outfit.all.count == Species.count && Set(Outfit.all.map(\.name)).count == Species.count)
        let creatures = Species.byID
        for scene in CostumeScene.allCases {
            let fish = creatures[scene.rawValue]
            precondition(fish.sprite == scene.rawValue && SwimCycle(fish, dressed:true).pixelAligned)
            let art = scene.render(fish)
            precondition(art.width == 204 && art.height == 132)
        }
        let atlas = NSImage(contentsOf:Bundle.main.resourceURL!.appendingPathComponent("Creatures.png"))!
            .cgImage(forProposedRect:nil,context:nil,hints:nil)!
        for id in creatures.indices where id != 15 && id != 92 {
            let fish = creatures[id]
            precondition(CostumeScene(rawValue:id) == nil)
            precondition(SwimCycle(fish, dressed:true).pixelAligned == SwimCycle(fish).pixelAligned)
            if id >= Species.atlasCount {
                let base = try Data(contentsOf:Bundle.main.url(forResource:"Reef\(id)",withExtension:"png")!)
                let outfit = try Data(contentsOf:Bundle.main.url(forResource:"Reef\(id)Outfit",withExtension:"png")!)
                precondition(base != outfit && SwimCycle(fish).pixelAligned)
                for sheet in [base,outfit] {
                    let png = NSBitmapImageRep(data:sheet)!
                    precondition(png.pixelsWide == 1920 && png.pixelsHigh == 900)
                }
                continue
            }
            if id == 2 { continue }
            let base = atlas.cropping(to:fish.crop)!
            let dressed = Outfit.all[id].dressed(base,id:id).image
            let ctx = CGContext(data:nil,width:204,height:132,bitsPerComponent:8,bytesPerRow:816,
                                space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
            ctx.draw(base,in:CGRect(origin:.zero,size:fish.crop.size))
            let original = ctx.data!.assumingMemoryBound(to:UInt8.self)
            let pixels = dressed.dataProvider!.data! as Data
            var changed = 0
            for i in stride(from:0,to:pixels.count,by:4) {
                precondition(original[i+3] > 128 || pixels[i+3] <= 128, "Detached marking on \(fish.name)")
                if abs(Int(original[i]) - Int(pixels[i])) > 10 { changed += 1 }
            }
            precondition(changed > 30, "Missing markings on \(fish.name)")
        }
        for scene in [CostumeScene.cloud, .moon] {
            let fish = creatures[scene.rawValue]
            let swimmer = SwimCycle(fish)
            let first = scene.render(fish, swimmer:swimmer)
            let next = scene.render(fish, swimmer:swimmer, phase:.pi/2)
            precondition(first.width == 240 && first.height == 180)
            precondition(first.dataProvider!.data! as Data != next.dataProvider!.data! as Data)
        }
        print("\(CostumeScene.allCases.count) ray scenes and native motion for the remaining costumes passed.")
        precondition(Grade.allCases.map(\.costumeGoal) == [25,18,12,6,3])
        var profile = Save()
        for fish in Species.catalog.joined() {
            let catchOfDay = Catch(tide: fish.tide, index:fish.poolIndex, mm: fish.length.lowerBound * 10)
            var fight = Fight(fish: catchOfDay, rod: 0, mode: .dial, hits: 5, points: 500)
            fight.practice = true
            _ = profile.complete(fight) { _ in preconditionFailure("Practice rolled a collectible") }
            fight.practice = false
            fight.points = 0
            _ = profile.complete(fight) { _ in preconditionFailure("Escaped catch rolled a collectible") }
            fight.points = 500
            var draws: [Int] = []
            let plain = profile.complete(fight) { draws.append($0); return $0 - 1 }
            precondition(!plain.costume && !plain.anglerCat && draws == [1000])
            precondition(profile.book[fish.name]?.number == 1)
            let goal = fish.grade.costumeGoal
            for _ in 2..<goal {
                let progress = profile.complete(fight) { precondition($0 == 1000); return 1 }
                precondition(!progress.costume && profile.book[fish.name]?.wearing == nil)
            }
            let special = profile.complete(fight) { precondition($0 == 1000); return 1 }
            precondition(profile.book[fish.name]?.number == goal && profile.book[fish.name]?.history?.last?.costume == true)
            precondition(special.costume && !special.anglerCat && profile.dressed(fish) && special.base == plain.base)
            let repeatCatch = profile.complete(fight) { precondition($0 == 1000); return 1 }
            precondition(!repeatCatch.costume && profile.book[fish.name]?.history?.filter { $0.costume == true }.count == 1)
        }
        precondition(profile.costumeCount == Species.count && profile.anglerCat == nil)
        let clown = Fight(fish: Catch(tide: .morning, index: 2, mm: 91), rod: 0, mode: .dial, hits: 5, points: 500)
        let cat = profile.complete(clown) { precondition($0 == 1000); return 0 }
        precondition(cat.anglerCat && !cat.costume)
        precondition(profile.catUnlockedAt == profile.book["Clownfish"]?.history?.last?.date)
        profile.anglerCat = false
        profile.book["Clownfish"]?.wearing = false
        let data = try JSONEncoder().encode(profile)
        var saved = try JSONDecoder().decode(Save.self, from: data)
        _ = saved.complete(clown) { _ in preconditionFailure("Hidden collectible rerolled") }
        precondition(saved.anglerCat == false && saved.costumeCount == Species.count && !saved.dressed(clown.fish.species))
        precondition(saved.catUnlockedAt == profile.catUnlockedAt && saved.catUnlockedAt != nil)
        let catPNG = CatchCard.cat(saved.catUnlockedAt).renderPNG()
        let image = NSBitmapImageRep(data:catPNG)!
        precondition(image.pixelsWide == 1080 && image.pixelsHigh == 1350)
        precondition(catPNG != CatchCard.cat(nil).renderPNG())
        let log = saved.book["Clownfish"]!.history!
        let regular = CatchCard.fish(clown.fish.species,log[0]).renderPNG()
        var dressed = log[0]
        dressed.costume = true
        precondition(regular != CatchCard.fish(clown.fish.species,dressed).renderPNG())
        print("Catch cards passed PNG size, date, save, legacy cat and costume checks.")
        let board = Board(frame: NSRect(origin:.zero,size:Board.fullSize))
        board.page = .journal
        board.save = profile
        try render("wardrobe",width:432,height:508) { board.draw(board.bounds) }
        board.save = Save()
        board.fight = clown
        for _ in 1..<clown.fish.grade.costumeGoal { board.save.land(clown.fish) }
        board.selection = 2
        try render("clownProgress",width:432,height:508) { board.draw(board.bounds) }
        board.result = board.save.complete(clown) { _ in 0 }
        precondition(board.result.costume && board.result.anglerCat)
        try render("clownHistory",width:432,height:508) { board.draw(board.bounds) }
        board.page = .landed
        board.setFrameSize(Board.playSize)
        try render("bigTop",width:360,height:246) { board.draw(board.bounds) }
        print("All \(Species.count) costumes, per-species milestones, independent fishing cat, practice, duplicates and persistence passed.")
    }

    static func habitatChecks() {
        let placement = DecorPlacement(288, 241, 138)
        let school = Species.catalog[0]
        for species in Species.catalog.joined() {
            var swimmer = Swimmer(species, slot: 1)
            let articulated = species.sprite >= Species.atlasCount || ["Sea Nettle", "Moon Jelly", "Nautilus", "Vampire Squid", "Giant Squid", "Cuttlefish"].contains(species.name)
                || species.name.hasSuffix("Octopus") || species.name.hasSuffix("Crab")
            precondition((swimmer.cycle?.pixelAligned == true) == articulated)
            swimmer.visit = swimmer.destination(.wreck, at: placement)
            for _ in 0..<450 {
                swimmer.step(0.05, food: nil, neighbors: [], pointer: nil, decor: [placement.frame])
                precondition((48...512).contains(swimmer.center.x) && (34...225).contains(swimmer.center.y))
            }
            precondition(swimmer.visit == nil && !swimmer.behind)
        }
        var crab = Swimmer(school[13], slot: 1)
        crab.goal.x = 420
        crab.cruise = 20
        crab.nextChange = 3
        let phase = crab.beat
        for _ in 0..<25 { crab.step(0.04, food: nil, neighbors: [], pointer: nil, decor: []) }
        precondition(crab.beat > phase && crab.center.x > 288 && crab.center.y == 218 && crab.facing == 1)
        for id in [2, 12, 13, 14, 18, 30] { precondition(Swimmer(school[id], slot: 0).cycle != nil) }
        var clown = Swimmer(school[2], slot: 1)
        for offset in [-24.0, 24.0] {
            var scout = clown
            scout.nextChange = 2
            scout.goal.x += 100
            scout.cruise = 28
            let boss = CGPoint(x: scout.center.x + 45, y: scout.center.y + offset)
            scout.step(1.0/30, food: nil, neighbors: [], pointer: nil, decor: [], bosses: [boss])
            precondition(scout.velocity.dy * offset < 0)
        }
        let trip = clown.destination(.wreck, at: placement)!
        precondition(trip.shelter && placement.frame.contains(trip.target))
        precondition(clown.destination(.wreck, at: DecorPlacement(288, 241, 32))?.shelter == false)
        precondition(Swimmer(school[32], slot: 1).destination(.wreck, at: placement)?.shelter == false)
        precondition(Swimmer(school[3], slot: 1).destination(.wreck, at: placement) == nil)
        precondition(Swimmer(school[13], slot: 1).destination(.wreck, at: DecorPlacement(288, 146, 72)) == nil)
        precondition(Swimmer(school[14], slot: 1).destination(.wreck, at: placement)?.shelter == true)
        clown.visit = trip
        var sheltered = 0
        for _ in 0..<480 {
            let last = clown.center
            clown.step(1.0 / 24, food: nil, neighbors: [], pointer: nil, decor: [placement.frame])
            precondition(hypot(clown.center.x - last.x, clown.center.y - last.y) < 3)
            if clown.visit?.arrived == true {
                precondition(clown.behind && placement.frame.contains(clown.center))
                sheltered += 1
            }
        }
        precondition(sheltered > 24 && clown.visit == nil && !clown.behind)
        clown.visit = trip
        clown.step(0.05, food: .zero, neighbors: [], pointer: nil, decor: [placement.frame])
        precondition(clown.visit == nil)
        let tank = Aquarium(frame: CGRect(origin: .zero, size: Aquarium.size))
        var sample = Save()
        sample.land(Catch(tide: .morning, index: 2, mm: 90))
        sample.coins = 380
        sample.equip(ShopItem.wreck.rawValue)
        sample.place(.wreck, at: placement)
        tank.glassVisible = true
        tank.stock(sample)
        for _ in 0..<80 where tank.swimmers.first?.visit == nil { tank.advance(0.05) }
        precondition(tank.swimmers.first?.visit != nil)
        sample.place(.wreck, at: .initial(.wreck))
        tank.style(sample)
        precondition(tank.swimmers.first?.visit == nil)
        tank.glassVisible = false
        for _ in 0..<150 { tank.advance(0.05) }
        precondition(tank.swimmers.first?.visit == nil)
        print("Habitat checks passed for hiding, surfacing, food, sizes, dragging and hidden decor.")
    }

    static func shopChecks() throws {
        var player = try JSONDecoder().decode(Save.self, from: Data(#"{"coins":0,"book":{},"rod":2,"float":1,"owned":[0,2,3,4],"paused":false,"quiet":false,"pace":3}"#.utf8))
        precondition(player.activeRod == .starfall && player.activeFloat == .mint)
        precondition(player.scene == .reef && player.ornaments.isEmpty)
        precondition(ShopTab.allCases.flatMap(\.items).count == ShopItem.allCases.count)
        for item in ShopItem.allCases {
            if !player.owns(item) {
                precondition(!player.equip(item.rawValue) && !player.owns(item))
                player.coins = item.info.price
            }
            precondition(player.equip(item.rawValue) && player.equipped(item) && player.coins == 0)
            if item.tab == .decor {
                precondition(player.equip(item.rawValue) && !player.equipped(item))
            }
            precondition(player.equip(item.rawValue) && player.equipped(item) && player.coins == 0)
        }
        precondition(player.layout(for: .temple).isEmpty)
        let left = DecorPlacement(-100, 0, 400)
        let right = DecorPlacement(1000, 300, 1)
        precondition(left.frame == CGRect(x: 4, y: 54, width: 152, height: 152))
        precondition(right.frame == CGRect(x: 524, y: 224, width: 32, height: 32))
        player.place(.anchor, at: left)
        player.equip(ShopItem.reef.rawValue)
        player.place(.anchor, at: right)
        player.equip(ShopItem.anchor.rawValue)
        player.equip(ShopItem.anchor.rawValue)
        player.equip(ShopItem.temple.rawValue)
        let saved = try JSONDecoder().decode(Save.self, from: JSONEncoder().encode(player))
        precondition(saved.layout(for: .reef)[ShopItem.anchor.rawValue] == right)
        precondition(saved.layout(for: .temple)[ShopItem.anchor.rawValue] == left)
        precondition(saved.layout(for: .kelp).isEmpty && saved.coins == 0)
        print("Per-scene layout persistence, bounds, resize limits and re-equipping passed.")
        precondition(saved.activeRod == .scout && saved.scene == .temple && saved.ornaments == ShopTab.decor.items)
        precondition(saved.owned.count == Set(saved.owned).count)
        for tide in Tide.allCases {
            let pool = Species.catalog[tide.rawValue]
            let known = Set(pool.enumerated().filter { $0.offset % Species.perGrade != 0 }.map { $0.element.name })
            for _ in 0..<500 {
                let catchOfDay = Catch.roll(tide: tide, avoiding: known)
                precondition(catchOfDay.index % Species.perGrade == 0)
            }
            _ = Catch.roll(tide: tide, avoiding: Set(pool.map(\.name)))
        }
        for grade in Grade.allCases {
            let index = grade.rawValue * Species.perGrade
            let fish = Catch(tide: .morning, index: index, mm: Species.catalog[0][index].length.upperBound * 10)
            let normal = Fight(fish: fish, rod: 0)
            func using(_ item: ShopItem) -> Fight { Fight(fish: fish, rod: item.rawValue) }
            precondition(using(.tempo).beat == normal.beat * 1.25)
            precondition(using(.trawler).radius == normal.radius + 14)
            precondition(abs(using(.foam).lifetime - normal.lifetime - 0.34) < 0.0001)
            precondition(using(.foam).bubbleValue(at: 0.48) == 100 && normal.bubbleValue(at: 0.40) < 100)
            var game = using(.bounty)
            game.mode = .rings
            game.hits = 5
            game.points = 500
            let before = player.coins
            let reward = player.complete(game)
            precondition(reward.base == fish.payout + (fish.payout * 15 + 50) / 100)
            precondition(reward.scoreBonus == reward.base && player.coins == before + reward.total)
        }
        print("Shop passed, including old saves, free swaps, decor, all five rod perks and perfect payouts.")
    }

    static func updateChecks() throws {
        let suite = "Deskpond-test-" + UUID().uuidString
        let store = UserDefaults(suiteName: suite)!
        defer { store.removePersistentDomain(forName: suite) }
        let original = Data(#"{"owned":[0,3,2,25],"angler":{"rank":8,"progress":1,"modes":[]},"quiet":true,"float":0,"paused":false,"theme":1,"coins":4297,"book":{"Clownfish":{"history":[{"mm":98,"date":721692800}],"number":1,"best":98},"Whale Shark":{"best":8522,"history":[{"date":721692800,"mm":8522}],"number":1}},"rod":2,"bestScores":{"fishing.Gold Dial.0":500},"lineup":[2,32],"layouts":{"40":{"25":{"x":348,"size":87,"bottom":242}}},"decorations":[25],"pace":2}"#.utf8)
        var legacy = try JSONDecoder().decode(Save.self, from: original)
        var collector = legacy
        collector.book["Clownfish"]?.number = 25
        collector.book["Moon Jelly"] = Record(number:24)
        collector.book["Pumpkinseed"] = Record(wearing:true,number:3)
        collector.book["Golden Shiner"] = Record(wearing:false,number:2)
        collector.persist(to:store)
        let migrated = try Save.load(from:store,version:"1.14.4")
        precondition(migrated.book["Clownfish"]?.wearing == false && migrated.book["Moon Jelly"]?.wearing == nil)
        precondition(migrated.book["Pumpkinseed"]?.wearing == true && migrated.book["Golden Shiner"]?.wearing == false)
        precondition(migrated.total == collector.total && migrated.coins == collector.coins && migrated.anglerCat == nil)
        precondition(migrated.book["Clownfish"]?.history?.first?.costume == nil && migrated.costumeCount == 3)
        migrated.persist(to:store)
        let again = try Save.load(from:store,version:"1.14.4")
        precondition(again.costumeCount == 3 && again.total == collector.total)
        legacy.pace = 3
        store.set(try JSONEncoder().encode(legacy), forKey: Save.key)
        let upgraded = try Save.load(from: store, version: "1.12")
        precondition(upgraded.pace == 1 && upgraded.total == 2 && upgraded.coins == 4297)
        store.set(original, forKey: Save.key)
        var after = try Save.load(from: store, version: "1.13.0")
        precondition(after.total == 2 && after.coins == 4297 && after.currentRank.rank == 8)
        precondition(after.best(.dial, .common, practice: false) == 500 && after.lineup == [2,32])
        precondition(after.layout(for: .reef)[25] == DecorPlacement(348,242,87))
        precondition(after.book["Clownfish"]?.history?.first?.mm == 98 && after.quiet && after.rod == 2)
        after.persist(to: store)
        let expected = try JSONSerialization.jsonObject(with: original) as! NSDictionary
        let actual = try JSONSerialization.jsonObject(with: store.data(forKey: Save.key)!) as! NSDictionary
        precondition(expected == actual)
        precondition(Save().muteMusic != true && after.muteMusic != true)
        after.muteMusic = true
        after.coins += 1
        after.persist(to: store)
        let muted = try Save.load(from: store, version: "1.13.0")
        precondition(muted.muteMusic == true)
        precondition(store.data(forKey: Save.key + ".backup") == original)
        let corrupted = Data("invalid".utf8)
        store.set(corrupted, forKey: Save.key)
        precondition((try? Save.load(from: store, version: "1.14.0")) == nil)
        precondition(store.data(forKey: Save.key) == corrupted && store.data(forKey: Save.key + ".backup") == original)
        store.removeObject(forKey: Save.key)
        precondition((try? Save.load(from: store, version: "1.14.0")) == nil)
        let feed = #"{"mac":{"version":"1.13.1","size":12949959,"sha256":"01452d933471d5ba55aec7bf2c129b9f4b1e5cc7bdfe0c8c7ef69c7a355514f1","url":"https://github.com/sants2001/deskpond/releases/download/v1.13.1/Deskpond-1.13.1-macOS-universal.zip","signature":"08B4YP9jfr/Eqji4110fxjHC8QcFiwZFTM3cPT0KZM2GX7jgNYBJbLhu/5tjK4wDK0SMrAEpCg5/eQubI1T0SQ=="}}"#
        for (current, expected) in [("1.13.0",true),("1.13.1",false),("1.13.2",false),("1.9.0",true),("1.100.0",false)] {
            let next = try UpdateChecker.available(Data(feed.utf8),current:current)
            precondition((next != nil) == expected)
        }
        for field in ["1.13.1", "12949959", "08B4YP9", "01452d93"] {
            let corrupt = feed.replacingOccurrences(of:field,with:"1.13.3")
            do {
                _ = try UpdateChecker.available(Data(corrupt.utf8),current:"1.13.0")
                preconditionFailure("Untrusted feed accepted")
            } catch {}
        }
        print("1.12 save upgrade, record equality, backups, damaged data and update versions passed.")
    }

    static func timingChecks() {
        for mode in [ReelGame.rings, .dial] {
            for grade in Grade.allCases {
                let index = grade.rawValue * Species.perGrade
                let fish = Catch(tide:.morning, index:index, mm:Species.catalog[0][index].length.upperBound * 10)
                for current in FishingCurrent.allCases {
                    for rod in [0,1,2,6] {
                        var round = Fight(fish:fish, rod:rod, mode:mode, current:current)
                        for _ in 0..<Fight.attempts {
                            let beat = round.beat, window = round.timingWindow, line = round.timingPerfect
                            precondition(line < round.timingGreat && round.timingGreat < window)
                            precondition(2 * line / round.ringSpeed >= 1.0/60)
                            for (error,points,label) in [(line,100,"Perfect"),(line+0.001,85,"Great"),
                                (round.timingGreat,85,"Great"),(round.timingGreat+0.001,55,"Okay"),
                                (window,55,"Okay"),(window+0.001,0,"Miss")] {
                                for sign in [-1.0,1.0] {
                                    var tap = round
                                    tap.tap(at:.zero,displayedOffset:sign*error)
                                    precondition(tap.lastPoints == points && tap.feedback.hasPrefix(label))
                                    precondition(tap.ringRadius == round.ringRadius && tap.timingWindow == window && tap.beat == beat && tap.lastOffset == sign*error)
                                    tap.tap(at:.zero,displayedOffset:0)
                                    precondition(tap.points == round.points + points)
                                    tap.tick(0.6,held:false)
                                    if points == 0 {
                                        precondition(tap.misses == 1 && tap.ringRadius == round.ringRadius && tap.beat == beat && tap.timingWindow == window)
                                    } else if !tap.finished {
                                        precondition(tap.beat < beat && tap.timingWindow < window && tap.timingPerfect < line)
                                        if mode == .rings { precondition(tap.ringRadius < round.ringRadius && tap.ringSpeed > round.ringSpeed) }
                                    }
                                }
                            }
                            round.elapsed = beat
                            round.tap(at:.zero)
                            round.tick(0.6,held:false)
                        }
                        precondition(round.finished && round.points == 500)
                    }
                }
            }
        }
        print("Rings and Gold Dial edges, feedback freeze, hit progression and 60 Hz timing passed for all tiers and currents.")
    }

    static func main() throws {
        timingChecks()
        try updateChecks()
        try shopChecks()
        var counts = [Int](repeating: 0, count: 5)
        for i in 0..<1000 { counts[Grade.roll(i).rawValue] += 1 }
        precondition(counts == [520, 280, 140, 50, 10])
        let creatures = Species.byID
        precondition(creatures.count >= 106 && Set(creatures.map(\.name)).count == Species.count)
        precondition(Set(creatures.map(\.fact)).count == Species.count)
        for (id,fish) in creatures.enumerated() {
            precondition(fish.sprite == id && Species.slots[fish.tide.rawValue][fish.grade.rawValue].contains(fish.poolIndex))
        }
        precondition(Species.slots.joined().allSatisfy { $0.count >= Species.perGrade })
        var mix = ReelMix()
        var last: ReelGame?
        for _ in 0..<1000 {
            let set = ReelGame.allCases.map { _ in mix.next() }
            precondition(Set(set).count == ReelGame.allCases.count && set.first != last)
            last = set.last
        }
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
                    for i in 0..<600 {
                        if i % 5 == 0 { round.moveLure(to: round.target) }
                        round.tick(0.025, held: true)
                        if round.finished { break }
                    }
                    precondition(round.won)
                }
                for mode in [ReelGame.rings, .dial, .bubbles] {
                    var demo = Fight(fish: big, rod: 0, mode: mode, practice: true)
                    if mode.timing { for _ in 0..<300 { demo.tick(0.1, held: false) } }
                    precondition(demo.misses == 0)
                    for _ in 0..<Fight.attempts {
                        demo.elapsed = mode.timing ? demo.beat : 0.38
                        demo.tap(at: demo.tapTarget)
                        demo.tap(at: demo.tapTarget)
                        for _ in 0..<6 { demo.tick(0.1, held: false) }
                    }
                    precondition(demo.won && demo.finished && demo.misses == 0 && demo.points == 500)
                    var edge = Fight(fish: big, rod: 0, mode: mode)
                    if mode == .bubbles {
                        let seen = edge.tapTarget
                        edge.tick(0.09, held: false)
                        edge.tap(at: CGPoint(x: seen.x, y: seen.y + edge.bubbleHitRadius - 0.01), displayedBubble: seen)
                        precondition(edge.hits == 1)
                        edge.tick(0.4, held: false)
                        precondition(edge.bubbleValue(at: 0.38) == 100 && edge.bubbleValue(at: 0.40) < 100)
                        precondition(edge.bubbleValue(at: 0.48) > edge.bubbleValue(at: 0.60))
                        let out = CGPoint(x: edge.tapTarget.x + edge.bubbleHitRadius + 0.01, y: edge.tapTarget.y)
                        edge.tap(at: out)
                        precondition(edge.misses == 1)
                    } else {
                        precondition(demo.points == 500)
                        for i in 0..<Fight.attempts {
                            let previous = edge.tapTarget
                            let error = i == 0 ? 0.0 : edge.timingWindow
                            edge.tap(at: previous, displayedOffset: error)
                            precondition(i == 0 ? edge.lastPoints == 100 : (1..<100).contains(edge.lastPoints))
                            for _ in 0..<6 { edge.tick(0.1, held: false) }
                            if mode == .rings && i < 4 { precondition((edge.tapTarget == previous) == (edge.tier == 0)) }
                        }
                        precondition(edge.finished && edge.won == (edge.points >= edge.threshold))
                    }
                    var loss = Fight(fish: big, rod: 2, mode: mode)
                    loss.tap(at: mode == .rings ? loss.tapTarget : .zero)
                    precondition(loss.misses == 1)
                    for _ in 0..<180 { loss.tick(0.1, held: false) }
                    if mode.timing {
                        precondition(loss.attempt == 1 && !loss.finished)
                        for _ in 1..<Fight.attempts {
                            loss.tap(at: .zero, displayedOffset: 30)
                            for _ in 0..<6 { loss.tick(0.1, held: false) }
                        }
                    }
                    precondition(loss.finished && !loss.won && loss.misses == Fight.attempts)
                    precondition(loss.timingWindow > demo.timingWindow && loss.lifetime > demo.lifetime)
                }
                var missed = Fight(fish: small, rod: 2)
                missed.moveLure(to: missed.target)
                missed.tick(0.1, held: true)
                missed.moveLure(to: .zero)
                for _ in 0..<640 { missed.tick(0.025, held: false) }
                precondition(missed.finished && !missed.won && missed.points == 10)
                for rate in [30, 60, 120] {
                    var tracked = Fight(fish: big, rod: 0)
                    for frame in 0..<(5 * rate) {
                        tracked.moveLure(to: tracked.target)
                        tracked.tick(1.0 / Double(rate), held: frame < 4 * rate)
                    }
                    precondition(tracked.finished && tracked.points == 400 && tracked.won == (tracked.threshold <= 400))
                }
                for mode in ReelGame.allCases {
                    var boundary = Fight(fish: small, rod: 0, mode: mode)
                    boundary.time = Fight.chaseDuration
                    boundary.hits = 5
                    boundary.points = boundary.threshold - 1
                    precondition(boundary.finished && !boundary.won)
                    boundary.points += 1
                    precondition(boundary.won)
                }
            }
        }
        precondition(save.total >= 30000 && save.book.count == Species.count)
        var previous: [Int]?
        for tier in Grade.allCases {
            let index = tier.rawValue * Species.perGrade
            let range = Species.catalog[0][index].length
            let fish = Catch(tide: .morning, index: index, mm: 5 * (range.lowerBound + range.upperBound))
            let scores = ReelGame.allCases.map { mode -> Int in
                var game = Fight(fish: fish, rod: 0, mode: mode)
                if mode == .chase {
                    var total = 0
                    for phase in 0..<64 {
                        var run = Fight(fish: fish, rod: 0, phase: Double(phase) * .pi / 32)
                        var path = [CGPoint]()
                        for frame in 0..<300 {
                            path.append(run.target)
                            run.moveLure(to: path[max(0, frame - 12)])
                            run.tick(1.0 / 60, held: true)
                        }
                        total += run.points
                    }
                    return total / 64
                }
                if mode.timing {
                    var total = 0
                    for ms in stride(from: 0, through: 200, by: 10) {
                        var run = game
                        for _ in 0..<Fight.attempts {
                            run.elapsed = run.beat + Double(ms) / 1000
                            run.tap(at:.zero)
                            run.tick(0.6,held:false)
                        }
                        total += run.points
                    }
                    return total / 21
                }
                for _ in 0..<Fight.attempts {
                    game.elapsed = 0.56
                    game.tap(at: game.tapTarget)
                    game.tick(0.6, held: false)
                }
                return game.points
            }
            if let previous { precondition(zip(scores, previous).allSatisfy { $0 < $1 }) }
            print(tier.name, "timing simulation scores", scores)
            previous = scores
        }
        var samplePlayer = Save()
        let testFish = Catch(tide: .morning, index: 10, mm: 258)
        for _ in 0..<30 {
            for mode in ReelGame.allCases {
                var game = Fight(fish: testFish, rod: 0, mode: mode)
                game.points = 500
                game.hits = Fight.attempts
                game.time = Fight.chaseDuration
                game.trackingTime = game.time
                let old = samplePlayer.coins
                let reward = samplePlayer.complete(game)
                precondition(samplePlayer.coins == old + reward.rankBonus + 2 * testFish.payout)
                precondition(reward.total == samplePlayer.coins - old)
                game.practice = true
                let after = samplePlayer
                precondition(samplePlayer.complete(game).total == 0 && samplePlayer.total == after.total && samplePlayer.coins == after.coins)
            }
        }
        precondition(samplePlayer.currentRank.rank > 10)
        var scores = try JSONDecoder().decode(Save.self, from: Data(#"{"coins":72,"book":{},"rod":0,"float":0,"owned":[0,3],"paused":false,"quiet":false,"pace":3}"#.utf8))
        precondition(scores.coins == 72 && scores.best(.rings, .common, practice: false) == nil)
        for grade in Grade.allCases {
            for (i, mode) in ReelGame.allCases.enumerated() {
                let index = grade.rawValue * Species.perGrade
                let fish = Catch(tide: .night, index: index, mm: Species.catalog[2][index].length.lowerBound * 10)
                var game = Fight(fish: fish, rod: 0, mode: mode)
                game.points = 500
                precondition(scores.complete(game).total == 0 && scores.best(mode, grade, practice: false) == nil)
                game.time = 5
                game.hits = 5
                game.points = game.threshold - 1
                let start = scores.coins
                let escape = scores.complete(game)
                precondition(escape.total == 0 && scores.coins == start && escape.newBest)
                let high = i == grade.rawValue ? 500 : 440 + 8 * grade.rawValue + i
                game.points = high
                let reward = scores.complete(game)
                let extra = high == 500 ? fish.payout : Int((Double(fish.payout * (high / 10)) / 100).rounded())
                precondition(reward.newBest && reward.scoreBonus == extra)
                precondition(scores.coins == start + fish.payout + extra + reward.rankBonus)
                precondition(!scores.complete(game).newBest)
                game.points = game.threshold
                precondition(!scores.complete(game).newBest && scores.best(mode, grade, practice: false) == high)
                let before = scores
                game.practice = true
                game.points = 499 - grade.rawValue - i
                let demo = scores.complete(game)
                precondition(demo.newBest && demo.total == 0 && before.coins == scores.coins && before.total == scores.total)
                precondition(scores.best(mode, grade, practice: false) == high && scores.best(mode, grade, practice: true) == game.points)
            }
        }
        let archived = try JSONDecoder().decode(Save.self, from: JSONEncoder().encode(scores))
        for grade in Grade.allCases {
            for mode in ReelGame.allCases {
                for practice in [false, true] {
                    precondition(archived.best(mode, grade, practice: practice) == scores.best(mode, grade, practice: practice))
                }
            }
        }
        print("All 40 score records, payouts, ties, escapes, rank stacking, practice separation and legacy saves passed.")
        let areaTest = CGRect(x: -1392, y: 32, width: 1350, height: 760)
        for width in [20.0, 280, 456, 1120, 2000] {
            let frame = Aquarium.fitted(CGRect(x: -390, y: 42, width: 330, height: 130), in: areaTest, width: width)
            precondition((280...1120).contains(frame.width) && frame.maxX == -60 && frame.minY == 42 && areaTest.contains(frame))
        }
        print("All ring scores, tap edges, rank challenges, practice exclusion and tank sizes passed.")
        let coins = save.coins
        save.equip(2)
        save.equip(0)
        save.equip(2)
        precondition(save.coins == coins - 360 && save.rod == 2)
        let restored = try JSONDecoder().decode(Save.self, from: JSONEncoder().encode(save))
        precondition(restored.total == save.total && restored.rod == 2 && restored.coins == save.coins)
        var fresh = Save()
        precondition(fresh.pace == 1 && fresh.firstRippleDelay(at: Date()) == 8)
        fresh.paused = true
        precondition(fresh.firstRippleDelay(at: Date()) == nil)
        fresh.paused = false
        fresh.quiet = true
        let weekday = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 28, hour: 10))!
        precondition(fresh.firstRippleDelay(at: weekday) == nil)
        fresh.quiet = false
        fresh.firstRippleShown = true
        let shown = try JSONDecoder().decode(Save.self, from: JSONEncoder().encode(fresh))
        precondition(shown.firstRippleDelay(at: Date()) == nil && shown.total == 0)
        precondition(restored.total > 0 && restored.firstRippleDelay(at: Date()) == nil)
        print("First ripple, pause, quiet hours, persistence and returning players passed.")
        let windows: [ClosedRange<Double>] = [300...900, 900...1800, 1800...3600]
        precondition(Save.rates.map(\.seconds) == windows)
        for (index, window) in windows.enumerated() {
            save.pace = index
            let waits = (0..<10000).map { _ in save.waitTime() }
            precondition(waits.allSatisfy(window.contains))
            precondition(waits.min()! < window.lowerBound + (window.upperBound - window.lowerBound) * 0.05)
            precondition(waits.max()! > window.upperBound - (window.upperBound - window.lowerBound) * 0.05)
            print("Ripple range passed", Save.rates[index].label, window)
        }
        print("Passed 30,000 rolls, all \(Species.count) fights, payouts, gear and save roundtrip")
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
        let frame = CatCorner.frame(in:area)
        precondition(area.maxX-frame.maxX == 16 && area.maxY-frame.maxY == 16)
        let model = Board(frame:NSRect(origin:.zero,size:Board.fullSize))
        let corner = CatCorner(board:model)
        let panel = overlay(corner)
        precondition(panel.ignoresMouseEvents && panel.styleMask.contains(.nonactivatingPanel))
        precondition(corner.bounds.size == frame.size)
        model.tide = .afternoon
        let fish = Species.byID[2]
        for won in [true,false] {
            corner.caught = won ? fish : nil
            corner.cycle = won ? Swimmer(fish,slot:0).cycle : nil
            let poses = CommandLine.arguments.contains("--corner-preview") ? Array(0..<60) : [6,26,36,48]
            for i in poses {
                model.time = Double(i)/20
                corner.finishedAt = i < 30 ? nil : 1.5
                try render("corner-\(won)-\(i)",width:624,height:264) {
                    pixels(0,0,3) { corner.draw(corner.bounds) }
                }
            }
        }
        print("Upper-right passive panel, cast, landing and empty hook rendered.")
        try recordChecks()
        try currentChecks()
        try costumeChecks()
        var boardSave = Save()
        let clownWin = Fight(fish: Catch(tide:.morning,index:2,mm:91),rod:0,mode:.dial,hits:5,points:500)
        _ = boardSave.complete(clownWin)
        precondition(boardSave.daily == nil)
        boardSave.daily = DailyProfile()
        var rehearsal = clownWin
        rehearsal.practice = true
        _ = boardSave.complete(rehearsal)
        precondition(boardSave.daily!.waiting.isEmpty)
        boardSave.daily!.weights = true
        _ = boardSave.complete(clownWin)
        precondition(boardSave.daily!.waiting.first?.mg == boardSave.book[clownWin.fish.species.name]?.history?.last?.weightMG)
        let firstBatch = boardSave.daily!.waiting
        boardSave = try JSONDecoder().decode(Save.self,from:JSONEncoder().encode(boardSave))
        precondition(firstBatch.count == 1 && boardSave.daily!.waiting == firstBatch)
        _ = boardSave.complete(clownWin)
        boardSave.daily!.accept(firstBatch)
        boardSave.daily!.accept(firstBatch)
        precondition(boardSave.daily!.waiting.count == 1 && boardSave.daily!.waiting != firstBatch)
        boardSave.daily!.leaving = true
        _ = boardSave.complete(clownWin)
        precondition(boardSave.daily!.waiting.count == 1)
        print("Offline queue, opt-in, restart, retry, practice and deletion checks passed.")
        habitatChecks()
        for dimension in [16, 32, 128, 256, 512] {
            for scale in [1, 2] {
                let size = dimension * scale
                let suffix = scale == 1 ? "" : "@2x"
                try render("Deskpond.iconset/icon_\(dimension)x\(dimension)" + suffix, width: size, height: size) {
                    appIcon(size)
                }
            }
        }
        let mascot = Board(frame: NSRect(origin: .zero, size: Board.fullSize))
        mascot.firstRippleAt = Date().addingTimeInterval(8)
        try render("first-ripple", width:432, height:508) { mascot.draw(mascot.bounds) }
        mascot.firstRippleAt = nil
        mascot.rippleVisible = true
        try render("first-cast", width:432, height:508) { mascot.draw(mascot.bounds) }
        mascot.rippleVisible = false
        let cheek = CGPoint(x: 110,y: 147)
        precondition(!mascot.greetCat(at: CGPoint(x: 80,y: 78)))
        mascot.updateVersion = "pending"
        precondition(!mascot.greetCat(at: cheek))
        mascot.updateVersion = nil
        mascot.page = .fight
        precondition(!mascot.greetCat(at: cheek))
        mascot.page = .lake
        for i in 0..<4 {
            mascot.time = Double(i * 2)
            precondition(mascot.greetCat(at: cheek) && mascot.greetCat(at: cheek))
            precondition(mascot.greetingFrame == i % 3 * 16)
            mascot.time += 0.55
            try render("greeting-\(i)", width: 832, height: 352) {
                pixels(-16,-108,2) { mascot.draw(mascot.bounds) }
            }
            mascot.time += 1.1
            precondition(mascot.greetingFrame == nil)
        }
        precondition(mascot.save.total == 0 && mascot.page == .lake)
        print("Dock cat, three reactions, repeat taps, updates and fight exclusion passed.")
        let board = Board(frame: NSRect(x: 0, y: 0, width: 432, height: 508))
        board.save = Save()
        board.tide = .night
        board.updateVersion = "1.14.0"
        try render("update", width: 432, height: 508) { board.draw(board.bounds) }
        board.updateVersion = nil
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
            if page == .settings {
                let previous = board.save
                var mix = Save()
                precondition(mix.gain(.music) == 1 && mix.gain(.effects) == 1)
                precondition(Board.volumePercent(0) == 0 && Board.volumePercent(192) == 50 && Board.volumePercent(400) == 100)
                mix.setVolume(.effects, 92)
                mix.setVolume(.music, 24)
                mix.toggleMute(.effects)
                precondition(mix.silent(.effects) && mix.level(.effects) == 92 && mix.gain(.music) == 0.4)
                let data = try JSONEncoder().encode(mix)
                board.save = try JSONDecoder().decode(Save.self, from: data)
                precondition(board.save.silent(.effects) && board.save.level(.music) == 24)
                try render("volume", width:864, height:1016) { pixels(0,0,2) { board.draw(board.bounds) } }
                board.save.toggleMute(.effects)
                precondition(board.save.level(.effects) == 92 && !board.save.silent(.effects))
                board.save.setVolume(.music, 0)
                precondition(Sound.theme(for:board, visible:true) == nil)
                board.save.toggleMute(.music)
                precondition(board.save.gain(.music) == 1)
                board.save = previous
                print("Volume levels, independent mute, restore, endpoints and persistence passed.")
            }
        }
        board.page = .scores
        board.setFrameSize(Board.fullSize)
        board.save = scores
        try render("scores", width: 864, height: 1016) { pixels(0, 0, 2) { board.draw(board.bounds) } }
        board.page = .landed
        board.setFrameSize(Board.playSize)
        board.fight = Fight(fish: testFish, rod: 0, mode: .dial, hits: 5, points: 500)
        board.result = board.save.complete(board.fight!)
        try render("perfect", width: 720, height: 492) { pixels(0, 0, 2) { board.draw(board.bounds) } }
        board.save = save
        board.page = .fight
        board.setFrameSize(Board.reelSize)
        board.fight = Fight(fish: Catch(tide: .morning, index: 2, mm: 98), rod: 0, phase: 0.8)
        func snapshot(_ name: String) throws {
            try render(name, width: 816, height: 420) {
                pixels(0, 0, 2) { board.draw(board.bounds) }
            }
        }
        for (mode,theme) in [(ReelGame.rings,"Rings"),(.chase,"Chase"),(.bubbles,"Bubbles"),(.dial,"Dial")] {
            board.fight!.mode = mode
            precondition(Sound.theme(for:board, visible:true) == theme)
            precondition(Sound.theme(for:board, visible:false) == nil)
            board.save.muteMusic = true
            precondition(Sound.theme(for:board, visible:true) == nil)
            board.save.muteMusic = false
            let url = Bundle.main.url(forResource:theme,withExtension:"m4a")!
            let track = try AVAudioPlayer(contentsOf:url)
            precondition(track.duration > 14 && track.numberOfChannels == 2)
        }
        let originalTide = board.tide
        for hour in 0..<24 {
            let sample = Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: Date())!
            board.tide = Tide.at(sample)
            let expected = (5..<12).contains(hour) ? "Morning" : (12..<18).contains(hour) ? "Afternoon" : "Night"
            for page in [Page.landed, .escaped, .lake, .settings] {
                board.page = page
                precondition(Sound.theme(for:board, visible:true) == expected)
            }
        }
        board.tide = originalTide
        board.page = .fight
        board.fight!.mode = .chase
        print("All four minigame themes and 24 hours of lake routing passed.")
        let prior = board.save
        board.save = Save()
        precondition(Sound.theme(for:board, visible:false, aquariumVisible:true) == nil)
        board.save.aquariumMusic = true
        let tankSave = try JSONEncoder().encode(board.save)
        board.save = try JSONDecoder().decode(Save.self, from:tankSave)
        for tide in Tide.allCases {
            board.tide = tide
            precondition(Sound.theme(for:board, visible:false, aquariumVisible:true) == tide.name)
            let url = Bundle.main.url(forResource:tide.name, withExtension:"m4a")!
            let track = try AVAudioPlayer(contentsOf:url)
            precondition(track.duration > 45 && track.numberOfChannels == 2)
        }
        board.tide = originalTide
        precondition(Sound.theme(for:board, visible:true, aquariumVisible:true) == "Chase")
        precondition(Sound.theme(for:board, visible:false) == nil)
        board.save.toggleMute(.music)
        precondition(Sound.theme(for:board, visible:false, aquariumVisible:true) == nil)
        board.save.setVolume(.music,0)
        precondition(Sound.theme(for:board, visible:false, aquariumVisible:true) == nil)
        board.save = prior
        print("Aquarium music opt-in, persistence, mute, zero, hidden tank and game priority passed.")
        try snapshot("ready")
        board.held = true
        board.started = true
        board.time = 1.8
        board.fight!.time = 1.8
        board.fight!.trackingTime = 1.7
        board.fight!.points = 170
        let center = board.fight!.target
        board.fight!.moveLure(to: center)
        try snapshot("tracking")
        board.fight = Fight(fish: board.fight!.fish, rod: 0, mode: .rings, practice: true)
        board.fight!.elapsed = 0.38
        try snapshot("timing")
        board.fight!.elapsed = board.fight!.beat
        try snapshot("aligned")
        let rings = board.fight!
        for (name, offset) in [("perfect",0.0),("great",1.8),("okay",3.8),("miss",8.0)] {
            board.fight = rings
            board.fight!.tap(at: .zero, displayedOffset: offset)
            try snapshot("rings-" + name)
        }
        board.fight = rings
        for hit in 1...4 {
            board.fight!.tap(at: .zero, displayedOffset: 0)
            board.fight!.tick(0.6, held: false)
            board.fight!.elapsed = board.fight!.beat * 0.5
            try snapshot("rings-hit-\(hit)")
        }
        board.fight = rings
        board.fight!.mode = .bubbles
        board.fight!.elapsed = 0.7
        board.fight!.bubbleX = 274
        try snapshot("pop")
        board.fight = Fight(fish: board.fight!.fish, rod: 0, mode: .dial, practice: true, phase: 0)
        board.fight!.elapsed = board.fight!.beat * 0.72
        try snapshot("dial")
        board.fight!.elapsed = board.fight!.beat
        try snapshot("dial-perfect")
        board.fight = Fight(fish: Catch(tide: .morning, index: 32, mm: 8600), rod: 0, mode: .rings, practice: true)
        board.fight!.hits = 3
        board.fight!.points = 254
        board.fight!.elapsed = board.fight!.beat * 0.61
        try snapshot("legendary")
        board.fight!.tap(at: board.fight!.tapTarget)
        try snapshot("accuracy")
        board.page = .journal
        board.setFrameSize(Board.fullSize)
        board.selection = 29
        try render("history", width: 432, height: 508) { board.draw(board.bounds) }
        let tank = Aquarium(frame: NSRect(origin: .zero, size: Aquarium.size))
        var sample = Save()
        for index in [2, 13, 15, 20, 25, 32] {
            sample.land(Catch(tide: .morning, index: index, mm: Species.catalog[0][index].length.lowerBound * 10))
        }
        board.save = save
        board.save.lineup = [2, 13, 25, 32]
        board.page = .lineup
        try render("lineup", width: 864, height: 1016) { pixels(0, 0, 2) { board.draw(board.bounds) } }
        board.page = .lake
        board.save = sample
        try render("welcome", width: 432, height: 508) { board.draw(board.bounds) }
        tank.stock(sample)
        for _ in 0..<270 { tank.advance(1.0 / 30) }
        try render("aquarium", width: 1120, height: 516) {
            pixels(0, 0, 2) { tank.draw(tank.bounds) }
        }
        sample.coins = 8000
        for item in [ShopItem.cavern, .pearl, .fan, .chest] { sample.equip(item.rawValue) }
        board.save = sample
        board.page = .gear
        for (item, name) in [(ShopItem.scout, "shop"), (.lantern, "shop-decor"), (.temple, "scenes"), (.mint, "floats")] {
            board.shopItem = item
            try render(name, width: 864, height: 1016) { pixels(0, 0, 2) { board.draw(board.bounds) } }
            precondition(board.buttons.allSatisfy { board.bounds.contains($0.0) })
        }
        board.showBait = true
        try render("bait", width: 864, height: 1016) { pixels(0, 0, 2) { board.draw(board.bounds) } }
        precondition(board.buttons.filter { if case .buyBait = $0.1 { return true }; return false }.count == 4)
        precondition(board.save.buyBait(.glow, at: Date()))
        try render("bait-active", width: 864, height: 1016) { pixels(0, 0, 2) { board.draw(board.bounds) } }
        precondition(!board.buttons.contains { if case .buyBait = $0.1 { return true }; return false })
        board.showBait = false
        board.save = sample
        board.shopItem = .fan
        try render("shop-arrange", width: 864, height: 1016) { pixels(0, 0, 2) { board.draw(board.bounds) } }
        for item in ShopTab.decor.items where !sample.equipped(item) { sample.equip(item.rawValue) }
        tank.glassVisible = true
        tank.style(sample)
        try render("scene", width: 1120, height: 516) {
            tile(0, 0, 1120, 516, 0x242630)
            pixels(0, 0, 2) { tank.draw(tank.bounds) }
        }
        sample.place(.wreck, at: DecorPlacement(213, 253, 117))
        tank.style(sample)
        tank.edit(.wreck)
        try render("arrange", width: 1120, height: 516) {
            pixels(0, 0, 2) { tank.draw(tank.bounds) }
        }
        tank.interactive = false
        for scene in ShopTab.scenes.items {
            sample.equip(scene.rawValue)
            sample.decorations = [ShopItem.fan, .anchor, .lantern, .wreck, .quartz].map { $0.rawValue }
            tank.style(sample)
            try render("habitat-" + String(scene.rawValue), width: 1120, height: 516) {
                pixels(0, 0, 2) { tank.draw(tank.bounds) }
            }
        }
        var old = try JSONDecoder().decode(Record.self, from: Data(#"{"number":2,"best":608}"#.utf8))
        precondition(old.undated == 2)
        save.book = ["Janus Eel": old]
        save.updateNames()
        save.land(Catch(tide: .night, index: 8, mm: 503))
        old = save.book["American Eel"]!
        precondition(old.undated == 2 && old.best == 608 && old.history?.count == 1)
        try render("ripple", width: 144, height: 68) { ripple(1.5) }
        precondition(Bundle.main.url(forResource: "BossTides", withExtension: "html") != nil)
        final class BossProgress: UserDefaults {
            var wins = [0, 0, 0]
            override func integer(forKey key: String) -> Int {
                guard let tide = Tide.allCases.first(where: { $0.bossKey == key }) else { return 0 }
                return wins[tide.rawValue]
            }
        }
        let ledger = BossProgress()
        var collection = Save()
        for tide in Tide.allCases {
            ledger.wins[tide.rawValue] = 4
            let locked = BossStock(store: ledger)
            locked.toggle(tide, in: &collection)
            precondition(!locked.visible(tide, collection) && collection.hiddenBosses?.isEmpty != false)
            ledger.wins[tide.rawValue] = 5
            let captured = BossStock(store: ledger)
            precondition(captured.visible(tide, collection))
            captured.toggle(tide, in: &collection)
            collection = try JSONDecoder().decode(Save.self, from: JSONEncoder().encode(collection))
            precondition(!captured.visible(tide, collection))
            captured.toggle(tide, in: &collection)
        }
        tank.stock(collection, store: ledger)
        precondition(tank.residents.count == 3 && collection.anglerCat == nil)
        collection.anglerCat = true
        tank.stock(collection, store: ledger)
        for _ in 0..<48 { tank.advance(0.1) }
        try render("boss-aquarium", width: 560, height: 258) { tank.draw(tank.bounds) }
        for tide in Tide.allCases {
            try render("boss-" + tide.name, width: 144, height: 68) { ripple(1.5, boss: tide) }
        }
        let fullHeight = (Species.count+6)/7*140
        try render("collection", width: 1008, height: fullHeight) {
            tile(0, 0, 1008, fullHeight, panelColor)
            for (i, species) in Species.byID.enumerated() {
                let x = i % 7 * 144
                let y = i / 7 * 140
                pixels(x + 4, y + 16, 4) { drawFish(species) }
                label(species.name, x + 72, y + 115, 12, light, .center)
            }
        }
    }
}
