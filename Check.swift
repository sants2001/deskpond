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
    static func habitatChecks() {
        let placement = DecorPlacement(288, 241, 138)
        let school = Species.catalog[0]
        for species in Species.catalog.joined() {
            var swimmer = Swimmer(species, slot: 1)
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
                for rod in [0,1,2,6] {
                    var round = Fight(fish:fish, rod:rod, mode:mode)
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
        print("Rings and Gold Dial edges, feedback freeze, hit progression and 60 Hz timing passed for all tiers.")
    }

    static func main() throws {
        timingChecks()
        try updateChecks()
        try shopChecks()
        var counts = [Int](repeating: 0, count: 5)
        for i in 0..<1000 { counts[Grade.roll(i).rawValue] += 1 }
        precondition(counts == [520, 280, 140, 50, 10])
        let creatures = Species.catalog.flatMap { $0 }
        precondition(creatures.count == 105 && Set(creatures.map(\.name)).count == 105)
        precondition(Set(creatures.map(\.fact)).count == 105)
        precondition(Species.catalog.allSatisfy { $0.count == Species.perGrade * Grade.allCases.count })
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
        let fish = Species.catalog[0][2]
        let cycle = Swimmer(fish,slot:0).cycle
        for caught in [true,false] {
            for i in [6,12,18,25] {
                let age = Double(i)/20
                let lift = CatchLift(age)
                try render("corner-\(caught)-\(i)",width:208,height:88) {
                    lake(.afternoon,age,Save(),lift:lift,emptyHook:!caught)
                    if caught { lift.drawFishOnLine(fish,cycle:cycle) }
                }
            }
        }
        for frame in 16..<32 {
            try render("wave-\(frame)",width:208,height:88) {
                lake(.afternoon,Double(frame-16)/10,Save(),greeting:frame)
            }
        }
        print("Cat corner catch and miss poses rendered.")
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
        board.updateVersion = "1.13.4"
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
