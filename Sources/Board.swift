import AppKit
import ServiceManagement

enum Page { case scores, lineup, lake, journal, gear, settings, fight, landed, escaped }

enum Action {
    case getUpdate, postponeUpdate
    case scores(Bool), pick(Int), stockPage(Int), autoStock, close, first, reel, nextTier, practice(ReelGame), editDecor, aquarium, page(Page), pool(Int), inspect(Int), history(Int), mute(Save.Channel), volume(Save.Channel, Int, Bool), shop(ShopTab), preview(ShopItem), item(ShopItem), pause, quiet, pace, login
}

func label(_ text: String, _ x: Int, _ y: Int, _ size: Int, _ c: Int = light,
           _ alignment: NSTextAlignment = .left, bold: Bool = true) {
    let font = NSFont.monospacedSystemFont(ofSize: CGFloat(size), weight: bold ? .bold : .medium)
    let style: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color(c)]
    let width = Int(ceil(text.size(withAttributes: style).width))
    let offset = alignment == .center ? width / 2 : (alignment == .right ? width : 0)
    text.draw(at: NSPoint(x: x - offset, y: y), withAttributes: style)
}

final class Board: NSView {
    static let fullSize = NSSize(width: 432, height: 508)
    static let playSize = NSSize(width: 360, height: 246)
    var playing: Bool { page == .fight || page == .landed || page == .escaped }
    var save = Save()
    var updateVersion: String?
    var shopItem = ShopItem.bamboo
    var page = Page.lake
    weak var blur: NSVisualEffectView?
    var sheet = 0
    var selection: Int?
    var historyPage = 0
    static let reelSize = Fight.size
    var stockPage = 0
    var result = RoundResult()
    var practiceScores = false
    var displayedOffset: Double?
    var displayedAge: Double?
    var displayedBubble: CGPoint?
    var fight: Fight?
    var held = false
    var started = false
    var notice = ""
    var firstRippleAt: Date?
    var rippleVisible = false
    var onAction: (Action) -> Void = { _ in }
    var buttons: [(NSRect, Action)] = []
    var time = 0.0
    private var greetingStart = -2.0
    private var greeting = 2
    private static let catArea = NSRect(x: 76, y: 112, width: 68, height: 66)

    var greetingFrame: Int? {
        let age = time - greetingStart
        return page == .lake && age >= 0 && age < 1.6 ? greeting * 16 + Int(age * 10) : nil
    }

    func greetCat(at point: CGPoint) -> Bool {
        guard page == .lake, updateVersion == nil, Self.catArea.contains(point) else { return false }
        if time - greetingStart >= 0.2 {
            greetingStart = time
            greeting = (greeting + 1) % 3
            needsDisplay = true
        }
        return true
    }

    var tide = Tide.at(Date())
    var login = SMAppService.Status.notRegistered
    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    private var sliding: Save.Channel?
    private static let track = 110...274

    static func volumePercent(_ x: CGFloat) -> Int {
        let fraction = (x - CGFloat(track.lowerBound)) / CGFloat(track.count - 1)
        return Int((100 * min(1, max(0, fraction))).rounded())
    }

    override func mouseDown(with event: NSEvent) {
        let ringAtClick = displayedOffset
        if page != .fight || (displayedBubble == nil && ringAtClick == nil) { displayIfNeeded() }
        let point = convert(event.locationInWindow, from: nil)
        if greetCat(at: point) { return }
        if let hit = buttons.last(where: { $0.0.contains(point) }) {
            if case .volume(let channel, _, _) = hit.1 {
                sliding = channel
                onAction(.volume(channel, Self.volumePercent(point.x), false))
                return
            }
            if case .reel = hit.1 {
                guard fight!.elapsed >= 0 else { return }
                if fight!.mode == .bubbles && !started {
                    onAction(.reel)
                    return
                }
                if fight!.mode.timing && ringAtClick == nil { return }
                if fight!.mode == .bubbles && displayedBubble == nil { return }
                fight!.tap(at: point, displayedBubble: displayedBubble, displayedAge: displayedAge, displayedOffset: ringAtClick)
                displayedOffset = nil
                displayedBubble = nil
            }
            onAction(hit.1)
        } else if point.y < 54 {
            window?.performDrag(with: event)
        }
    }

    override func mouseDragged(with event: NSEvent) {
        if let channel = sliding {
            onAction(.volume(channel, Self.volumePercent(convert(event.locationInWindow, from: nil).x), false))
            return
        }
        guard page == .fight && held else { return }
        fight?.moveLure(to: convert(event.locationInWindow, from: nil))
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        if let channel = sliding {
            sliding = nil
            onAction(.volume(channel, Self.volumePercent(convert(event.locationInWindow, from: nil).x), true))
        }
        held = false
        needsDisplay = true
    }

    override func resetCursorRects() {
        if page == .lake && updateVersion == nil { addCursorRect(Self.catArea, cursor: .pointingHand) }
        for (area, _) in buttons { addCursorRect(area, cursor: .pointingHand) }
    }

    func button(_ title: String, _ x: Int, _ y: Int, _ w: Int, _ h: Int, _ action: Action?,
                _ c: Int = slate, _ size: Int = 14) {
        let active = c != slate && c != ink
        bevel(x, y + 3, w, h, active ? mix(c, ink, 0.53) : ink)
        bevel(x, y, w, h, c)
        tile(x + 4, y, w - 8, 2, mix(c, light, 0.2))
        label(title, x + w / 2, y + (h - size - 4) / 2, size, active ? ink : (action == nil ? muted : light), .center)
        if let action { buttons.append((NSRect(x: x, y: y, width: w, height: h), action)) }
    }

    override func draw(_ dirtyRect: NSRect) {
        buttons = []
        displayedOffset = nil
        displayedAge = nil
        displayedBubble = nil
        if playing {
            NSColor.clear.setFill()
            bounds.fill(using: .copy)
            if page == .fight { drawFight() } else { drawResult() }
            window?.invalidateCursorRects(for: self)
            return
        }
        bevel(0, 0, 432, 508, ink, 8)
        bevel(4, 4, 424, 500, panelColor, 6)
        pixels(20, 16, 3) { logo() }
        button("Scores", 177, 11, 82, 30, .scores(false), page == .scores ? gold : slate, 13)
        coin(278, 18)
        label("\(save.coins)", 370, 16, 17, gold, .right)
        button("×", 386, 11, 30, 30, .close, slate, 21)
        switch page {
        case .lake:
            NSGraphicsContext.saveGraphicsState()
            NSBezierPath(rect: NSRect(x: 8, y: 54, width: 416, height: 176)).addClip()
            pixels(8, 54, 2) { lake(tide, time, save, greeting: greetingFrame) }
            NSGraphicsContext.restoreGraphicsState()
            drawHome()
            if let version = updateVersion {
                bevel(19, 89, 394, 108, ink)
                label("Deskpond \(version) is available", 216, 100, 15, gold, .center)
                label("Your catches and gear stay on this Mac.", 216, 122, 13, light, .center)
                button("Update & Restart", 32, 148, 181, 34, .getUpdate, mint)
                button("Remind me later", 221, 148, 178, 34, .postponeUpdate)
            }
        case .fight, .escaped, .landed: break
        case .scores: drawScores()
        case .lineup: drawLineup()
        case .journal: drawJournal()
        case .gear: drawGear()
        case .settings: drawSettings()
        }
        tile(10, 446, 412, 2, ink)
        for (i, tab) in [Page.lake, .journal, .gear, .settings].enumerated() {
            button(["Lake", "Journal", "Tackle", "Settings"][i], 14 + 102 * i, 456, 98, 36, .page(tab),
                   page == tab ? gold : slate, 14)
        }
        window?.invalidateCursorRects(for: self)
    }

    func drawHome() {
        let first = save.total == 0
        let active = save.allows(Date())
        let status = save.paused ? "Paused" : (active ? "Watching" : "Quiet hours")
        label(tide.name + " pool", 24, 248, 22)
        tile(397 - status.count * 9 - 13, 257, 8, 8, active ? mint : gold)
        label(status, 408, 251, 15, active ? mint : gold, .right)
        let intro: String
        if rippleVisible { intro = "Click the ripple on your desktop!" }
        else if active, let firstRippleAt {
            let seconds = max(1, Int(ceil(firstRippleAt.timeIntervalSinceNow)))
            intro = "Your first ripple in \(seconds)s"
        } else { intro = "Click a ripple to hook a fish." }
        let heading = first ? intro : "\(save.book.count) / \(Species.count) found    \(save.total) caught"
        label(heading, 24, 290, 16, light)
        if first {
            label("Reopen from the bobber in your menu bar.", 24, 317, 14, muted, bold: false)
        } else {
            let player = save.currentRank
            label("Rank \(player.rank)", 24, 318, 14, gold)
            caption(player.objective, 106, 318, 14, color(light))
            label("\(player.progress)/\(player.goal)", 408, 318, 14, mint, .right)
            tile(24, 343, 384, 4, ink)
            if player.progress > 0 { tile(24, 343, 384 * player.progress / player.goal, 4, mint) }
        }
        if save.paused {
            button("Resume ripples", 24, 368, 384, 48, .pause, mint, 17)
        } else if first {
            button(rippleVisible ? "Cast now" : "Show ripple now", 24, 368, 384, 48, .first, mint, 17)
        } else {
            button("Aquarium", 24, 368, 126, 48, .aquarium, mint, 15)
            button("Choose fish", 156, 368, 130, 48, .page(.lineup), slate, 14)
            button("Practice", 292, 368, 116, 48, .practice(.rings), slate, 14)
        }
    }

    func drawScores() {
        let modes = ReelGame.allCases
        let perfect = Grade.allCases.reduce(0) { total, grade in
            total + modes.filter { save.best($0, grade, practice: practiceScores) == 500 }.count
        }
        label("Personal bests", 22, 59, 21)
        label("\(perfect)/20 perfect", 410, 64, 13, gold, .right)
        button("Fishing", 22, 95, 190, 32, .scores(false), practiceScores ? slate : mint)
        button("Practice", 220, 95, 190, 32, .scores(true), practiceScores ? mint : slate)
        label("Tier", 30, 158, 13, muted)
        for (i, mode) in modes.enumerated() {
            let words = mode.rawValue.split(separator: " ")
            for (line, word) in words.enumerated() {
                label(String(word), 156 + i * 73, 142 + line * 16, 13, light, .center)
            }
        }
        for grade in Grade.allCases {
            let y = 183 + grade.rawValue * 39
            bevel(21, y, 390, 35, ink)
            tile(23, y + 6, 3, 23, grade.color)
            label(grade.name, 33, y + 9, 13, grade.color)
            for (i, mode) in modes.enumerated() {
                let best = save.best(mode, grade, practice: practiceScores)
                let x = 156 + i * 73
                if best == 500 {
                    bevel(x - 27, y + 5, 54, 25, 0x493921)
                }
                let tint = best == nil ? muted : (best == 500 ? gold : light)
                label(best.map(String.init) ?? "·", x, y + 7, 16, tint, .center)
            }
        }
        label("500 points", 23, 389, 15, gold)
        caption(practiceScores ? "Perfect practice round" : "Double the fish value", 139, 390, 14, color(light), weight: .semibold)
        let detail = practiceScores ? "Practice scores stay separate and earn no coins." :
            "Catches earn 1% extra per 10 points, rounded to coins."
        caption(detail, 23, 414, 13, color(muted))
    }

    func drawLineup() {
        let caught = save.collected
        let picked = save.lineup ?? []
        let last = max(0, (caught.count - 1) / 9)
        let full = picked.count >= Aquarium.capacity
        label("Aquarium", 22, 58, 21)
        label(save.lineup == nil ? "Automatic" : "\(picked.count) / \(Aquarium.capacity) chosen", 408, 63, 14, mint, .right)
        let hint = full ? "Remove a fish above to make room." :
            (caught.isEmpty ? "Catch your first fish to get started." : "Pick up to six. Click again to remove.")
        for i in 0..<Aquarium.capacity {
            let x = 21 + 66 * i
            let box = NSRect(x: x, y: 90, width: 60, height: 47)
            color(ink).setFill()
            pill(box, radius: 8).fill()
            if i < picked.count, let fish = caught.first(where: { $0.sprite == picked[i] }) {
                pixels(x + 13, 103, 1) { drawFish(fish) }
                buttons.append((box, .pick(fish.sprite)))
            } else {
                label("+", x + 30, 101, 18, muted, .center)
            }
        }
        caption(hint, 23, 144, 14, color(muted))
        for (slot, fish) in caught.dropFirst(stockPage * 9).prefix(9).enumerated() {
            let x = 21 + 132 * (slot % 3)
            let y = 170 + 72 * (slot / 3)
            let box = NSRect(x: x, y: y, width: 126, height: 66)
            let chosen = picked.contains(fish.sprite)
            let card = pill(box, radius: 9)
            color(chosen ? 0x1b4f56 : ink).setFill()
            card.fill()
            if chosen {
                color(mint).setStroke()
                card.lineWidth = 1.5
                card.stroke()
                label("✓", x + 112, y + 4, 13, mint, .center)
            }
            pixels(x + 29, y + 2, 2) { drawFish(fish) }
            captionCentered(fish.name, box.midX, CGFloat(y + 46), chosen ? mint : light)
            if chosen || !full { buttons.append((box, .pick(fish.sprite))) }
        }
        button("Auto", 21, 394, 68, 34, .autoStock, save.lineup == nil ? gold : slate)
        button("‹", 101, 394, 38, 34, stockPage > 0 ? .stockPage(-1) : nil)
        label("\(stockPage + 1)/\(last + 1)", 174, 402, 13, muted, .center)
        button("›", 210, 394, 38, 34, stockPage < last ? .stockPage(1) : nil)
        button("Show tank", 261, 394, 150, 34, .aquarium, mint)
    }

    private func captionCentered(_ text: String, _ x: CGFloat, _ y: CGFloat, _ tint: Int) {
        var size: CGFloat = 12
        func width() -> CGFloat { text.size(withAttributes: [.font: NSFont.systemFont(ofSize: size, weight: .semibold)]).width }
        while width() > 119 && size > 9 { size -= 0.5 }
        caption(text, x - width() / 2, y, size, color(tint), weight: .semibold)
    }

    func drawResult() {
        let game = fight!
        let fish = game.fish
        glass(bounds, radius: 22)
        if page == .landed {
            let record = save.book[fish.species.name]
            let c = fish.grade.color
            let badge = game.practice ? "   /   PRACTICE" :
                (record?.number == 1 ? "   /   NEW" : (record?.best == fish.mm ? "   /   BEST" : ""))
            pixels(11, 10 + Int(2 * sin(time * 3)), 3) { drawFish(fish.species) }
            caption(fish.grade.name.uppercased() + badge, 130, 10, 11, color(c), weight: .bold)
            caption(fish.species.name, 130, 26, 19, weight: .bold)
            caption(sizeLabel(fish.mm), 130, 52, 14)
            caption(game.practice ? "Demo catch" : "+\(result.total) coins", 228, 52, 14, color(gold), weight: .semibold)
        } else {
            pixels(4, 6, 1) { ripple(time) }
            caption("It got away!", 157, 17, 19, color(gold), weight: .bold)
            caption("\(game.threshold) points needed", 157, 44, 14)
        }

        let best = save.best(game.mode, fish.grade, practice: game.practice) ?? game.points
        let strip = NSRect(x: 13, y: 80, width: 334, height: 34)
        color(ink).withAlphaComponent(0.72).setFill()
        pill(strip, radius: 9).fill()
        caption(game.mode.rawValue, 24, 88, 14, .white, weight: .semibold)
        label("\(game.points)/500", 168, 87, 15, game.points == 500 ? gold : light, .center)
        let recordLabel = result.newBest ? "New best!" : "Best \(best)"
        label(recordLabel, 334, 89, 13, result.newBest ? mint : muted, .right)
        buttons.append((strip, .scores(game.practice)))

        if page == .escaped {
            label("\(fish.grade.name)   /   \(game.practice ? "Practice" : "Fishing")", 180, 126, 14, fish.grade.color, .center)
            label(game.mode.hint, 180, 156, 13, muted, .center)
        } else {
            if game.practice {
                caption(game.points == 500 ? "Perfect practice round!" : "Practice round", 19, 122, 14, color(mint), weight: .semibold)
            } else {
                let kind = game.points == 500 ? "Perfect 500" : "Score \(game.bonusPercent)%"
                let source = game.pole == .bounty ? "Bounty" : "Fish"
                caption("\(source) +\(result.base)", 19, 122, 13, .white, weight: .semibold)
                caption("\(kind)  +\(result.scoreBonus)", 113, 122, 13, color(gold), weight: .bold)
                if result.rankBonus > 0 {
                    label("Rank +\(result.rankBonus)", 340, 122, 13, mint, .right)
                }
            }
            if result.rankBonus > 0 {
                let unlock = TankTheme.allCases.first { $0.rank == save.currentRank.rank }
                let message = unlock.map { $0.name + " glass unlocked" } ?? save.currentRank.objective
                caption("Rank \(save.currentRank.rank)   /   \(message)", 19, 154, 14, color(mint), weight: .bold)
            } else {
                drawFact(fish.species, x: 18, y: 147, width: 326)
            }
        }
        let options: [(String, Action)] = game.practice
            ? [("Replay", .practice(game.mode)), ("Next game", .practice(game.mode.next)), ("Done", .close)]
            : [("Journal", .page(.journal)), ("Scores", .scores(false)), ("Done", .close)]
        for (i, option) in options.enumerated() {
            let frame = NSRect(x: 12 + 114 * i, y: 195, width: 108, height: 37)
            let primary = game.practice ? i == 1 : i == 2
            (primary ? color(mint) : NSColor.white.withAlphaComponent(0.16)).setFill()
            pill(frame).fill()
            label(option.0, Int(frame.midX), 205, 14, primary ? ink : light, .center)
            buttons.append((frame, option.1))
        }
    }

    func drawFact(_ species: Species, x: Int, y: Int, width: Int) {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 14, weight: .medium), .foregroundColor: NSColor.white
        ]
        species.fact.draw(with: NSRect(x: x, y: y, width: width, height: 44),
                          options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: attrs)
    }

    func drawJournal() {
        let pool = Tide.allCases[sheet]
        let entries = Species.catalog[sheet]
        if let index = selection, let record = save.book[entries[index].name] {
            drawHistory(entries[index], record, Grade.allCases[index / Species.perGrade])
            return
        }
        for i in 0..<3 {
            button(Tide.allCases[i].name, 16 + i * 135, 57, 130, 30, .pool(i), i == sheet ? mint : slate, 13)
        }
        label(pool.hours, 17, 98, 13, muted)
        label("\(save.book.count) / \(Species.count) found", 413, 98, 13, gold, .right)
        for grade in Grade.allCases {
            let y = 125 + grade.rawValue * 56
            label(grade.name, 16, y + 15, 12, grade.color)
            for slot in 0..<Species.perGrade {
                let index = grade.rawValue * Species.perGrade + slot
                let species = entries[index]
                let x = 91 + slot * 47
                let caught = save.book[species.name] != nil
                bevel(x, y, 44, 46, caught ? slate : ink, 4)
                pixels(x + 2, y + 9, 1) {
                    NSGraphicsContext.current!.cgContext.scaleBy(x: 1.18, y: 1.18)
                    drawFish(species, hidden: !caught)
                }
                if caught {
                    tile(x + 14, y + 40, 16, 2, grade.color)
                    buttons.append((NSRect(x: x, y: y, width: 44, height: 46), .inspect(index)))
                }
            }
        }
        label("Select a catch for its history and fun fact.", 216, 414, 13, muted, .center)
    }

    func drawHistory(_ species: Species, _ record: Record, _ grade: Grade) {
        button("< Journal", 16, 56, 104, 28, .pool(sheet), slate, 13)
        label(grade.name, 412, 62, 14, grade.color, .right)
        pixels(14, 94, 3) { drawFish(species) }
        label(species.name, 130, 103, 18)
        label("Caught \(record.number)    Best \(sizeLabel(record.best))", 130, 133, 13, muted)
        let log = record.history ?? []
        let pages = max(1, (log.count + 3) / 4)
        label("Catch history", 19, 176, 15, gold)
        if pages > 1 {
            button("<", 282, 169, 31, 25, historyPage > 0 ? .history(-1) : nil)
            label("\(historyPage + 1)/\(pages)", 349, 176, 12, muted, .center)
            button(">", 384, 169, 31, 25, historyPage + 1 < pages ? .history(1) : nil)
        }
        for (i, event) in log.reversed().dropFirst(historyPage * 4).prefix(4).enumerated() {
            let y = 205 + i * 28
            let stamp = event.date.formatted(date: .abbreviated, time: .shortened)
            label(stamp, 20, y, 13, light, bold: false)
            label(sizeLabel(event.mm), 411, y, 13, mint, .right)
        }
        if record.undated > 0 {
            label("Undated catches from earlier builds: \(record.undated)", 20, 320, 13, muted)
        }
        bevel(14, 351, 404, 85, ink)
        label("Fun fact", 26, 361, 14, gold)
        drawFact(species, x: 26, y: 384, width: 378)
    }

    private func tankPreview(_ item: ShopItem) {
        let scene = item.tab == .scenes ? item : save.scene
        var decor = save.ornaments
        if item.tab == .decor && !decor.contains(item) { decor.append(item) }
        NSGraphicsContext.saveGraphicsState()
        let context = NSGraphicsContext.current!.cgContext
        context.translateBy(x: 76, y: 97)
        context.scaleBy(x: 0.5, y: 0.5)
        let frame = NSRect(origin: .zero, size: Aquarium.size)
        NSBezierPath(rect: frame).addClip()
        Aquarium.scenes[scene]!.draw(in: frame, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        Aquarium.drawOrnaments(decor, scene: scene, layout: save.layout(for: scene), time: time)
        let fish = save.collected.filter { save.lineup?.contains($0.sprite) ?? true }
        for (i, species) in fish.prefix(3).enumerated() {
            let phase = time * 0.7 + Double(i * 4)
            let x = 98 + i * 136 + Int(sin(phase) * 25)
            let y = [70, 117, 46][i] + Int(cos(phase) * 9)
            pixels(x, y, 3) { drawFish(species) }
        }
        NSGraphicsContext.restoreGraphicsState()
    }

    func drawGear() {
        let item = shopItem
        let tab = item.tab
        let catalog = tab.items
        for (i, section) in ShopTab.allCases.enumerated() {
            button(section.rawValue, 16 + 102 * i, 55, 94, 30, .shop(section), section == tab ? mint : slate)
        }
        let info = item.info
        let owned = save.owns(item)
        let active = save.equipped(item)
        let affordable = save.coins >= info.price
        let removable = tab == .decor
        let aquarium = removable || tab == .scenes
        bevel(16, 94, 400, 184, ink)
        if aquarium {
            tankPreview(item)
            let i = catalog.firstIndex(of: item)!
            button("‹", 26, 140, 38, 38, .preview(catalog[(i + catalog.count - 1) % catalog.count]), slate, 22)
            button("›", 368, 140, 38, 38, .preview(catalog[(i + 1) % catalog.count]), slate, 22)
            label(info.name, 28, 231, 16, light)
        } else {
            bevel(24, 102, 120, 120, mix(ink, info.tint, 0.13))
            pixels(24, 102, 5) { shopSprite(item, time: time) }
            label(info.name, 160, 116, 22, info.tint)
            (info.detail as NSString).draw(in: NSRect(x: 160, y: 151, width: 241, height: 70),
                withAttributes: [.font: NSFont.monospacedSystemFont(ofSize: 14, weight: .medium), .foregroundColor: color(light)])
            label(owned ? "In your collection" : "\(info.price) coins", 28, 231, 16, owned ? mint : gold)
        }
        let status = owned ? (active ? "Equipped" : "Owned") : (affordable ? "Buy once, keep forever" : "Need \(info.price - save.coins) more coins")
        label(status, 28, 253, 13, active ? mint : muted)
        if active && removable {
            button("Arrange", 159, 233, 106, 33, .editDecor, mint)
        }
        let action = active ? (removable ? "Remove" : "Equipped") : (owned ? (removable ? "Place" : "Equip") : "Buy \(info.price)")
        let enabled = (owned || affordable) && (!active || removable)
        button(action, 276, 233, 128, 33, enabled ? .item(item) : nil, enabled ? (owned ? slate : gold) : (active ? mint : slate))
        let step = tab == .floats ? 136 : 102
        let width = step - 8
        for (i, entry) in catalog.enumerated() {
            let x = 16 + i % 4 * step
            let y = 289 + i / 4 * 77
            let selected = item == entry
            let equipped = save.equipped(entry)
            let surface = selected ? slate : ink
            bevel(x, y, width, 70, selected ? gold : surface)
            bevel(x + 2, y + 2, width - 4, 66, surface, 3)
            if let image = Aquarium.scenes[entry] {
                image.draw(in: NSRect(x: x + 5, y: y + 5, width: width - 10, height: 40), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
            } else {
                pixels(x + width / 2 - 24, y + 1, 2) { shopSprite(entry, time: time) }
            }
            if equipped {
                bevel(x + 4, y + 4, 16, 16, mint, 3)
                pixels(x + 6, y + 7, 2) {
                    line(0, 2, 2, 4, ink)
                    line(2, 4, 5, 0, ink)
                }
            }
            label(entry.info.name, x + width / 2, y + 49, tab == .scenes ? 11 : 12, selected ? gold : (equipped ? mint : light), .center)
            buttons.append((NSRect(x: x, y: y, width: width, height: 70), .preview(entry)))
        }
        if tab == .scenes {
            label("Glass fades as you work.", 20, 388, 14, muted)
            button("View aquarium", 254, 379, 162, 36, .aquarium)
        } else if tab == .floats {
            label("Floats change your look only.", 216, 388, 15, muted, .center)
        }
    }

    func drawSettings() {
        label("Settings", 20, 61, 21)
        let loginLabel = login == .enabled ? "On" : (login == .requiresApproval ? "Approve" : "Off")
        let rows: [(String, String, String, Action)] = [
            ("Surprise ripples", "Over your open apps", save.paused ? "Off" : "On", .pause),
            ("Frequency", Save.rates[save.pace].window, Save.rates[save.pace].label, .pace),
            ("Quiet work hours", "Mon to Fri, 9 AM to 4 PM", save.quiet ? "On" : "Off", .quiet),
            ("Open at login", "Run in the menu bar", loginLabel, .login)
        ]
        for (i, row) in rows.enumerated() {
            let y = 91 + i * 53
            bevel(16, y, 400, 49, ink)
            label(row.0, 30, y + 4, 16)
            label(row.1, 30, y + 26, 13, muted)
            button(row.2, 294, y + 6, 108, 34, row.3, row.2 == "Off" ? slate : mint)
        }
        for (i, channel) in [Save.Channel.music, .effects].enumerated() {
            let y = 325 + i * 50
            let value = save.level(channel)
            let silent = save.silent(channel)
            let accent = silent ? muted : (channel == .music ? mint : gold)
            let left = Self.track.lowerBound, right = Self.track.upperBound
            let x = left + ((right - left) * value + 50) / 100
            bevel(16, y - 22, 400, 45, ink)
            label(channel.title, 29, y - 10, 15)
            tile(left, y - 4, right - left, 8, slate)
            tile(left, y - 4, x - left, 8, accent)
            bevel(x - 7, y - 10, 14, 20, accent, 2)
            tile(x - 2, y - 5, 4, 10, ink)
            buttons.append((NSRect(x: left - 10, y: y - 20, width: right - left + 20, height: 40), .volume(channel, value, false)))
            label("\(value)%", 332, y - 9, 14, accent, .right)
            button(silent ? "Unmute" : "Mute", 342, y - 16, 64, 30, .mute(channel), slate, 12)
        }
        label(notice.isEmpty ? "Uses your Mac’s local time." : notice, 216, 407, 13, muted, .center)
    }
}
