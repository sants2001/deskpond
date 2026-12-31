import AppKit
import ServiceManagement

enum Page {
    case practiceRoom, frames
    case records, currents, scores, lineup, lake, journal, gear, settings, fight, landed, escaped }

enum Action {
    case dashboard(DashboardTheme)
    case previewFrame(LakeFrame), wearFrame(LakeFrame), tankVisibility
    case browseLake(LakeItemChoice), equipLake(LakeItemChoice)
    case daily, bossJournal, baitShop, buyBait(Bait)
    case bossPage(Bool), toggleBoss(Tide)
    case share(CatchCard)
    case current(FishingCurrent), records(Bool, RecordSort, Int), speciesRecord(Int)
    case getUpdate, postponeUpdate, outfit, cat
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

private struct CabinPalette {
    let wall, trim, door, button, page, lettering, accent, action, inset: Int
}

private extension DashboardTheme {
    var colors: CabinPalette {
        switch self {
        case .cabin:
            return CabinPalette(wall:0x301f35,trim:0xc88158,door:0x633641,button:0x51374c,page:0xffdfa4,
                                lettering:0x492c39,accent:gold,action:mint,inset:0x25454a)
        case .sakura:
            return CabinPalette(wall:0x421f3c,trim:0xd87b95,door:0x753856,button:0x663552,page:0xffdfda,
                                lettering:0x592338,accent:0xffb1bd,action:0xffd28a,inset:0x57334e)
        case .aurora:
            return CabinPalette(wall:0x101e3e,trim:0x5186a9,door:0x214165,button:0x2b3962,page:0xc6edeb,
                                lettering:0x172e4c,accent:0x88eddc,action:0xcbbaff,inset:0x1a3854)
        }
    }
}

final class Board: NSView {
    static let fullSize = NSSize(width: 432, height: 508)
    static let playSize = NSSize(width: 360, height: 246)
    var playing: Bool { page == .fight || page == .landed || page == .escaped }
    var save = Save()
    var updateVersion: String?
    var lakeSelection: LakeItemChoice?
    private var landscapeSamples: [NSImage] = []
    var showBait = false
    var shopItem = ShopItem.bamboo
    var page = Page.lake
    weak var blur: NSVisualEffectView?
    var sheet = 0
    var selection: Int?
    var historyPage = 0
    static let reelSize = Fight.size
    var stockPage = 0
    var frameChoice = LakeFrame.classic
    var tankShowing = false
    var arrived = -10.0
    var showBosses = false
    var bosses = BossStock()
    var result = RoundResult()
    var practiceScores = false
    var todayOnly = true
    var recordSort = RecordSort.count
    var recordPage = 0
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
    var liftStarted = -Double.infinity
    private var greetingStart = -2.0
    private var greeting = 2
    private static let catArea = NSRect(x: 86, y: 112, width: 76, height: 76)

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

    private var theme: DashboardTheme {
        return save.dashboardTheme ?? .cabin
    }
    private var palette: CabinPalette { theme.colors }
    private var walnut: Int { palette.button }
    private var coffee: Int { palette.lettering }
    private var pine: Int { theme == .sakura ? 0x873152 : 0x21564f }
    private var sepia: Int { theme == .aurora ? 0x2c5063 : 0x79413b }
    private var brass: Int { palette.trim }
    private var honey: Int { palette.page }
    private var velvet: Int { mix(palette.wall,ink,0.4) }
    private var cabin: Bool {
        return page == .lake || page == .practiceRoom || page == .frames || page == .lineup || page == .journal || page == .gear || page == .settings
    }

    private func displayCase(_ x:Int, _ y:Int, _ w:Int, _ h:Int, face:Int, rim:Int) {
        bevel(x,y,w,h,rim)
        bevel(x+2,y+2,w-4,h-4,face,3)
        tile(x+5,y,w-10,1,mix(rim,light,0.34))
    }

    func button(_ title: String, _ x: Int, _ y: Int, _ w: Int, _ h: Int, _ action: Action?,
                _ tint: Int = slate, _ size: Int = 14) {
        let c: Int
        switch tint {
        case slate where cabin: c = walnut
        case gold where cabin: c = palette.accent
        case mint where cabin: c = palette.action
        default: c = tint
        }
        let active = c != slate && c != ink && c != walnut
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
        let homeTitle = "Home"
        let styling = lakeSelection != nil
        if cabin {
            bevel(4,4,424,500,mix(brass,palette.wall,0.45),6)
            bevel(6,6,420,496,palette.wall,6)
            tile(12,5,408,2,palette.accent)
            tile(12,500,408,2,palette.door)
        }
        let trim = cabin ? walnut : slate
        pixels(20, 16, 3) { logo() }
        button("Scores", 177, 11, 82, 30, .scores(false), page == .scores || page == .records ? gold : trim, 13)
        coin(278, 18)
        label("\(save.coins)", 370, 16, 17, gold, .right)
        button("×", 386, 11, 30, 30, .close, trim, 21)
        switch page {
        case .practiceRoom: drawPracticeRoom()
        case .frames: drawFrameShop()
        case .lake:
            NSGraphicsContext.saveGraphicsState()
            NSBezierPath(rect: NSRect(x: 8, y: 54, width: 416, height: 176)).addClip()
            pixels(8, 54, 2) { lake(tide, time, save, greeting: greetingFrame, day: Date()) }
            NSGraphicsContext.restoreGraphicsState()
            drawHome()
            if let version = updateVersion {
                bevel(19, 89, 394, 108, ink)
                label("Deskpond \(version) is available", 216, 100, 15, gold, .center)
                label("Your progress stays on this device", 216, 122, 13, light, .center)
                button("Update & Restart", 32, 148, 181, 34, .getUpdate, mint)
                button("Remind me later", 221, 148, 178, 34, .postponeUpdate)
            }
        case .fight, .escaped, .landed: break
        case .records: drawRecords()
        case .currents: drawCurrents()
        case .scores: drawScores()
        case .lineup: drawLineup()
        case .journal: drawJournal()
        case .gear: drawGear()
        case .settings: drawSettings()
        }
        tile(10, 446, 412, 2, cabin ? brass : ink)
        for (i, tab) in [Page.lake, .journal, .gear, .settings].enumerated() {
            button([homeTitle, "Journal", "Tackle", "Settings"][i], 14 + 102 * i, 456, 98, 36, .page(tab),
                   page == tab && !(page == .gear && styling) ? gold : trim, 14)
        }
        window?.invalidateCursorRects(for: self)
    }

    func drawHome() {
        frameLake(54,save.lakeFrame ?? .classic)
        if updateVersion == nil && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            arrivalBubbles(time-arrived)
        }
        paper(14,239,404,91)
        let active = save.allows(Date()) && !save.paused
        let status = save.paused ? "Paused" : active ? "Watching" : "Quiet hours"
        let style = save.pierStyle ?? PierStyle()
        pixels(25,246,2) { emblem(theme) }
        label(PierStyle.coves[style.cove],52,246,17,coffee)
        label(tide.name+" · "+status,405,250,13,active ? pine : 0x924538,.right)
        if save.total == 0 {
            let hint: String
            if rippleVisible { hint = "Click the ripple on your desktop!" }
            else if active, let firstRippleAt {
                hint = "Your first ripple in \(max(1,Int(ceil(firstRippleAt.timeIntervalSinceNow))))s"
            } else { hint = "Click a ripple to hook a fish." }
            label(hint,26,278,15,coffee)
            label("Reopen from the bobber in your menu bar.",26,304,14,coffee,bold:false)
        } else {
            let player = save.currentRank
            label("\(save.book.count)/\(Species.count) found  ·  \(save.total) caught",26,272,13,sepia)
            label("Rank \(player.rank)",26,296,14,pine)
            caption(player.objective,103,296,14,color(coffee))
            label("\(player.progress)/\(player.goal)",405,296,13,pine,.right)
            tile(26,319,380,5,mix(brass,honey,0.46))
            tile(26,319,380*player.progress/player.goal,5,pine)
        }
        let first = save.paused || save.total == 0
        let main = save.paused ? "Resume ripples" : rippleVisible ? "Cast now" : "Show ripple now"
        button(first ? main : "Aquarium",14,343,198,41,first ? (save.paused ? .pause : .first) : .page(.lineup),mint,16)
        button("Practice",220,343,198,41,.page(.practiceRoom),walnut,16)
        button("Boss journal",14,396,133,36,.bossJournal,walnut,13)
        button(save.current.name+" current",154,396,136,36,.page(.currents),walnut,13)
        button("Customize",297,396,121,36,.page(.frames),gold,13)
    }

    func drawCurrents() {
        label("Fishing currents", 20, 58, 21)
        label("Rank \(save.currentRank.rank) / \(save.total) caught", 412, 64, 12, gold, .right)
        let bait = save.bait(at: Date())?.kind
        caption(bait.map { "Odds include your \($0.rawValue) boost." } ?? "Faster games give you better odds of hooking rare fish.", 20, 89, 14, color(muted))
        for current in FishingCurrent.allCases {
            let y = 118 + 106 * current.rawValue
            let active = save.current == current
            let ready = current.unlocked(in: save)
            let accent = [mint, 0x69caff, gold][current.rawValue]
            bevel(16, y, 400, 98, active ? accent : ink)
            bevel(18, y + 2, 396, 94, active ? 0x143044 : ink)
            for i in 0...current.rawValue {
                let top = y + 19 + i * 5 - current.rawValue * 2
                for x in 0..<25 {
                    tile(29+x, top + [1,0,0,1,2,2][x/2%6], 1, 2, accent)
                }
            }
            label(current.name, 64, y+10, 17, accent)
            let detail = current == .calm ? "Standard speed and score" :
                "\(current.speedPercent)% faster   /   +\(current.extraPoints) to land"
            caption(detail, 29, CGFloat(y+36), 13, color(light))
            if ready {
                button(active ? "Active" : "Select", 311, y+11, 91, 30, active ? nil : .current(current), active ? accent : slate, 13)
            } else {
                label("Locked", 401, y+10, 13, muted, .right)
                label("Rank \(current.rank) or \(current.catches) catches", 401, y+32, 12, gold, .right)
            }
            var left = 30
            let weights = current.odds(with: bait)
            for (grade, odds) in zip(Grade.allCases, weights) {
                let width = 372 * odds / 100
                tile(left, y+57, width, 4, grade.color)
                left += width
            }
            for (i,grade) in [Grade.rare, .epic, .legendary].enumerated() {
                label("\(grade.name) \(weights[grade.rawValue])%", 30 + 116*i, y+70, 13, grade.color)
            }
        }
    }

    func drawScores() {
        let modes = ReelGame.allCases
        let perfect = Grade.allCases.reduce(0) { total, grade in
            total + modes.filter { save.best($0, grade, practice: practiceScores) == 500 }.count
        }
        button("Leaderboard ›",22,54,185,32,.daily,gold,15)
        label("\(perfect)/20 perfect", 410, 64, 13, gold, .right)
        button("Fishing", 22, 95, 120, 32, .scores(false), practiceScores ? slate : mint)
        button("Practice", 150, 95, 120, 32, .scores(true), practiceScores ? mint : slate)
        button("Records ›", 278, 95, 132, 32, .records(true, .count, 0), slate)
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

    func drawRecords() {
        let rows = save.records(on: todayOnly ? Date() : nil, sortedBy: recordSort)
        let count = rows.reduce(0) { $0 + $1.count }
        let rare = rows.filter { $0.grade.rawValue >= Grade.rare.rawValue }.reduce(0) { $0 + $1.count }
        label("My records", 20, 59, 20)
        button("Today", 207, 55, 90, 29, .records(true, recordSort, 0), todayOnly ? mint : slate, 13)
        button("All time", 305, 55, 107, 29, .records(false, recordSort, 0), todayOnly ? slate : mint, 13)
        label("\(count) caught", 20, 99, 15)
        label("\(rare) Rare or better", 410, 99, 15, gold, .right)
        for (i, sort) in RecordSort.allCases.enumerated() {
            button(sort.rawValue, 18 + 133*i, 129, 128, 30, .records(todayOnly, sort, 0), sort == recordSort ? gold : slate, 13)
        }
        let pages = max(1, (rows.count+3)/4)
        let shown = min(recordPage, pages-1)
        if rows.isEmpty {
            pixels(165, 210, 3) { drawFish(Species.catalog[0][2]) }
            label(todayOnly ? "No catches today" : "No catches yet", 216, 302, 16, light, .center)
            label("Land a fish to set a record.", 216, 329, 13, muted, .center)
        }
        for (i, row) in rows.dropFirst(shown*4).prefix(4).enumerated() {
            let y = 174 + 54*i
            bevel(18, y, 396, 50, ink)
            tile(19, y+6, 3, 38, row.grade.color)
            pixels(29, y+3, 2) { drawFish(row.fish, dressed: save.dressed(row.fish)) }
            label(row.fish.name, 107, y+5, 14, row.grade.color)
            label("×\(row.count)", 402, y+5, 14, recordSort == .count ? gold : light, .right)
            label(sizeLabel(row.length), 107, y+27, 13, recordSort == .length ? gold : muted)
            label(row.weight.map(weightLabel) ?? "No weight", 402, y+27, 13, recordSort == .weight ? gold : muted, .right)
            buttons.append((NSRect(x:18,y:y,width:396,height:50), .speciesRecord(row.fish.sprite)))
        }
        button("‹ Scores", 18, 397, 103, 30, .scores(false), slate, 13)
        button("‹", 219, 397, 42, 30, shown > 0 ? .records(todayOnly, recordSort, shown-1) : nil)
        label("\(shown+1) / \(pages)", 316, 405, 13, muted, .center)
        button("›", 370, 397, 42, 30, shown+1 < pages ? .records(todayOnly, recordSort, shown+1) : nil)
    }

    private func drawBossLineup() {
        label("Aquarium", 22, 60, 20)
        button("Fish", 219, 55, 88, 31, .bossPage(false), slate, 14)
        button("Bosses", 312, 55, 99, 31, .bossPage(true), gold, 14)
        caption("Win five encounters to add a boss to your tank.", 23, 98, 14, color(muted))
        for tide in Tide.allCases {
            let y = 124 + 79 * tide.rawValue
            let unlocked = bosses.count(tide) == 5
            let shown = bosses.visible(tide, save)
            let box = NSRect(x: 21, y: y, width: 390, height: 72)
            color(shown ? 0x144455 : ink).setFill()
            pill(box, radius: 9).fill()
            let pose = BossPose(tide, beat: time * 0.37)
            pose.draw(at: CGPoint(x: 76, y: y+36), width: 104, opacity: unlocked ? 1 : 0.33)
            label(tide.bossName, 136, y+11, 17, unlocked ? light : muted)
            label(tide.name+" · "+String(bosses.count(tide))+"/5", 136, y+39, 13, unlocked ? mint : muted)
            button(!unlocked ? "Locked" : shown ? "In tank" : "Add", 306, y+18, 92, 34,
                   unlocked ? .toggleBoss(tide) : nil, shown ? mint : slate, 14)
            if unlocked { buttons.append((box, .toggleBoss(tide))) }
        }
        let ride = bosses.visible(.night, save) && save.anglerCat == true
        caption(ride ? "The fishing cat can ride Leviathan." : "Bosses keep their own slots alongside your fish.", 23, 365, 14, color(ride ? mint : muted))
        button(tankShowing ? "Hide tank" : "Show tank", 21, 394, 390, 34, .tankVisibility, mint)
    }

    func drawLineup() {
        if showBosses { drawBossLineup(); return }
        let caught = save.collected
        let picked = save.lineup ?? []
        let last = max(0, (caught.count - 1) / 9)
        let full = picked.count >= Aquarium.capacity
        label("Aquarium", 22, 60, 20)
        button("Fish", 219, 55, 88, 31, .bossPage(false), gold, 14)
        button("Bosses", 312, 55, 99, 31, .bossPage(true), slate, 14)
        let hint = full ? "Remove a fish above to make room." :
            (caught.isEmpty ? "Catch your first fish to get started." : "Pick up to six. Click again to remove.")
        for i in 0..<Aquarium.capacity {
            let x = 21 + 66 * i
            let box = NSRect(x: x, y: 90, width: 60, height: 47)
            color(ink).setFill()
            pill(box, radius: 8).fill()
            if i < picked.count, let fish = caught.first(where: { $0.sprite == picked[i] }) {
                pixels(x + 13, 103, 1) { drawFish(fish, dressed: save.dressed(fish)) }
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
            pixels(x + 29, y + 2, 2) { drawFish(fish, dressed: save.dressed(fish)) }
            captionCentered(fish.name, box.midX, CGFloat(y + 46), chosen ? mint : light)
            if chosen || !full { buttons.append((box, .pick(fish.sprite))) }
        }
        button("Auto", 21, 394, 68, 34, .autoStock, save.lineup == nil ? gold : slate)
        button("‹", 101, 394, 38, 34, stockPage > 0 ? .stockPage(-1) : nil)
        label("\(stockPage + 1)/\(last + 1)", 174, 402, 13, muted, .center)
        button("›", 210, 394, 38, 34, stockPage < last ? .stockPage(1) : nil)
        button(tankShowing ? "Hide tank" : "Show tank",261,394,150,34,.tankVisibility,mint)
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
        if time-liftStarted < CatCorner.revealAt {
            label("Reeling in…",180,86,21,gold,.center)
            label("Watch the live pier",180,121,15,light,.center)
            button("×",317,10,32,32,.close,ink,18)
            return
        }
        if page == .landed {
            let record = save.book[fish.species.name]
            let c = fish.grade.color
            let badge = result.costume ? "   /   1 OF 1" : game.practice ? "   /   PRACTICE" :
                (record?.number == 1 ? "   /   NEW" : (record?.best == fish.mm ? "   /   BEST" : ""))
            pixels(11, 10 + Int(2 * sin(time * 3)), 3) { drawFish(fish.species, dressed: result.costume) }
            var heading = fish.grade.name.uppercased() + badge
            if !game.practice, let record, record.wearing == nil {
                heading += "   /   Outfit \(record.number)/\(fish.grade.costumeGoal)"
            }
            caption(heading, 130, 10, 11, color(c), weight: .bold)
            caption(fish.species.name, 130, 26, 19, weight: .bold)
            if !game.practice, let weight = record?.history?.last?.weightMG {
                caption(sizeLabel(fish.mm), 130, 46, 13)
                caption(weightLabel(weight), 130, 61, 12, color(mint))
            } else {
                caption(sizeLabel(fish.mm), 130, 52, 14)
            }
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
            if result.costume || result.anglerCat {
                let title = result.costume ? Outfit.all[fish.species.sprite].name + " unlocked" : "Fishing cat unlocked"
                caption(title, 19, 146, 15, color(gold), weight: .bold)
                let detail = result.anglerCat ? "Fishing cat joined your aquarium!" : "Change outfits in your journal"
                caption(detail, 19, 167, 13, color(mint))
            } else if result.rankBonus > 0 {
                let unlock = TankTheme.allCases.first { $0.rank == save.currentRank.rank }
                let message = unlock.map { $0.name + " glass unlocked" } ?? save.currentRank.objective
                caption("Rank \(save.currentRank.rank)   /   \(message)", 19, 154, 14, color(mint), weight: .bold)
            } else {
                drawFact(fish.species, x: 18, y: 147, width: 326)
            }
        }
        var options: [(String, Action)] = game.practice
            ? [("Replay", .practice(game.mode)), ("Next game", .practice(game.mode.next)), ("Done", .close)]
            : [("Journal", .page(.journal)), ("Scores", .scores(false)), ("Done", .close)]
        if page == .landed, !game.practice, let last = save.book[fish.species.name]?.history?.last {
            options[1] = result.anglerCat ? ("Cat card", .share(.cat(save.catUnlockedAt))) : ("Share", .share(.fish(fish.species, last)))
        }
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
            drawHistory(entries[index], record, entries[index].grade)
            return
        }
        for i in 0..<3 {
            button(Tide.allCases[i].name, 14 + i * 102, 57, 98, 30, .pool(i), i == sheet ? mint : walnut, 13)
        }
        button("Bosses ›",320,57,98,30,.bossJournal,gold,13)
        if cabin {
            paper(14,95,404,306)
            tile(22,121,388,2,brass)
        }
        label(pool.hours, cabin ? 25 : 17, cabin ? 100 : 98, 13, cabin ? coffee : muted)
        label("\(save.book.count) found   /   \(save.costumeCount) outfits", cabin ? 406 : 413, cabin ? 100 : 98, 13, cabin ? pine : gold, .right)
        for grade in Grade.allCases {
            let y = 125 + grade.rawValue * 56
            if cabin {
                let center = 54
                let rank = grade.rawValue
                for j in 0...rank {
                    let x = center + 11*j - rank*11/2
                    shape(coffee,[(x,y+6),(x+5,y+12),(x,y+18),(x-5,y+12)])
                    shape(grade.color,[(x,y+8),(x+3,y+12),(x,y+16),(x-3,y+12)])
                    tile(x-1,y+10,2,2,light)
                }
                label(grade.name,center,y+23,12,coffee,.center)
                if rank < 4 { tile(23,y+50,385,1,mix(brass,honey,0.45)) }
            } else { label(grade.name, 16, y + 15, 12, grade.color) }
            let row = Species.slots[sheet][grade.rawValue]
            let step = min(47, (cabin ? 320 : 329) / row.count)
            let width = step - 3
            for (slot,index) in row.enumerated() {
                let species = entries[index]
                let x = (cabin ? 92+(320-step*row.count)/2 : 91) + slot * step
                let caught = save.book[species.name] != nil
                if cabin {
                    displayCase(x,y,width,46,face:caught ? palette.button : velvet,rim:caught ? palette.door : brass)
                } else { bevel(x, y, width, 46, caught ? slate : ink, 4) }
                let scale = CGFloat(width - 4) / 34
                pixels(x + 2, y + 23 - Int(scale*11), 1) {
                    NSGraphicsContext.current!.cgContext.scaleBy(x: scale, y: scale)
                    drawFish(species, hidden: !caught, dressed: save.dressed(species))
                }
                if let record = save.book[species.name] {
                    if record.wearing != nil {
                        sparkle(x+width-7, y+6, 3, gold)
                    } else {
                        let bar = width - 12
                        tile(x+6, y+39, bar, 3, ink)
                        tile(x+6, y+39, max(1,bar*record.number/grade.costumeGoal), 3, gold)
                    }
                    buttons.append((NSRect(x: x, y: y, width: width, height: 46), .inspect(index)))
                }
            }
        }
        if save.anglerCat != nil {
            button(save.anglerCat == true ? "Fishing cat on" : "Fishing cat off", 16, 409, 135, 28, .cat, save.anglerCat == true ? mint : slate, 12)
            button("Cat card", 157, 409, 72, 28, .share(.cat(save.catUnlockedAt)), gold, 12)
            label("1/1   Fishing cat", 412, 416, 13, gold, .right)
        } else if cabin {
            pixels(25,410,2) { fishingCat(0) }
            label("Fishing cat",78,416,14,gold)
            label("1 in 1,000 per catch",406,417,13,honey,.right)
        } else { label("Fishing cat   1 in 1,000 per catch", 18, 416, 12, muted) }
    }

    func drawHistory(_ species: Species, _ record: Record, _ grade: Grade) {
        button("< Journal", 16, 56, 104, 28, .pool(sheet), slate, 13)
        label(grade.name, 412, 62, 14, grade.color, .right)
        if cabin {
            displayCase(14,94,108,72,face:velvet,rim:brass)
            paper(14,198,404,143)
            for y in [224,252,280] { tile(23,y,384,1,mix(brass,honey,0.45)) }
        }
        pixels(cabin ? 17 : 14, cabin ? 97 : 94, 3) { drawFish(species, dressed: record.wearing == true) }
        if let wearing = record.wearing {
            button(wearing ? "Wear original" : "Wear costume", 134, 56, 147, 28, .outfit, wearing ? slate : mint, 12)
            label("1/1  " + Outfit.all[species.sprite].name, 130, 149, 12, gold)
        } else {
            label("Outfit   \(record.number)/\(grade.costumeGoal) catches",130,149,12,honey)
            tile(305,154,96,5,slate)
            tile(305,154,96*record.number/grade.costumeGoal,5,gold)
        }
        label(species.name, 130, 103, 18)
        let medal = SizeMedal(species,record.best)
        label(medal.rawValue, 410, 88, 12, medal.tint, .right)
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
            let y = (cabin ? 206 : 205) + i * 28
            let stamp = event.date.formatted(date: .abbreviated, time: .shortened)
            caption(stamp, 24, CGFloat(y), 12, color(cabin ? coffee : light))
            if event.costume == true { label("1/1", 173, y, 11, cabin ? sepia : gold) }
            if let mg = event.weightMG { label(weightLabel(mg), 277, y, 11, cabin ? coffee : light, .right) }
            label(sizeLabel(event.mm), 353, y, 11, cabin ? pine : mint, .right)
            button("Share", 360, y-4, 50, 21, .share(.fish(species, event)), slate, 11)
        }
        if record.undated > 0 {
            label("Undated catches from earlier builds: \(record.undated)", 24, 320, 13, cabin ? sepia : muted)
        }
        if cabin {
            displayCase(14,351,404,85,face:palette.inset,rim:brass)
            sparkle(396,369,5,gold)
            sparkle(385,375,2,light)
        } else { bevel(14, 351, 404, 85, ink) }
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
            pixels(x, y, 3) { drawFish(species, dressed: save.dressed(species)) }
        }
        NSGraphicsContext.restoreGraphicsState()
    }

    private func emblem(_ choice:DashboardTheme) {
        let art: [String]
        switch choice {
        case .cabin:
            art = ["....##....","...#..#...","..######..",".#rrrrrr#.","..#yyyy#..","..#ywwy#..","..#yyyy#..",".#rrrrrr#.","..######..","....rr...."]
        case .sakura:
            art = ["...#..#...","..#p##p#..",".#wpwppp#.","#pppwrppp#",".#wryyrp#.",".#pryyrw#.","#ppprpppp#",".#wpp#wp#.","..###.##..",".........."]
        case .aurora:
            art = ["...###....","..#yy#..b.",".#yy#..bwb","#yyy#...b.","#yyy#.....","#yyyy#...#","#yyyyy###b",".#yyyyyy#.","..#bybb#..","...####..."]
        }
        sprite(art,["#":ink,"y":gold,"r":0xe06347,"w":0xfff8dc,"p":0xff97b5,"b":0x72eddf])
    }

    private func arrivalBubbles(_ age: Double) {
        guard age >= 0 && age < 1.65 else { return }
        for i in 0..<8 {
            let t = (age-Double(i%4)*0.14)/1.2
            guard t >= 0 && t < 1 else { continue }
            let x = (i<4 ? 21 : 410) + (i<4 ? 1 : -1)*(i%4)*10 + Int(3*sin(t*6+Double(i)))
            let y = 212 - Int(t*Double(45+i*6))
            let r = i%3+2
            NSGraphicsContext.current?.cgContext.setAlpha(0.64*sin(.pi*t))
            tile(x-r,y-1,1,3,light);tile(x+r,y-1,1,3,light)
            tile(x-1,y-r,3,1,light);tile(x-1,y+r,3,1,light)
            tile(x-1,y-r+1,2,1,light)
        }
        NSGraphicsContext.current?.cgContext.setAlpha(1)
    }

    private func frameLake(_ y:Int,_ choice: LakeFrame) {
        let rim: Int, tip: Int, design: [String]
        switch choice {
        case .classic: rim=brass; tip=palette.accent; design=[]
        case .reeds:
            rim=0x398777;tip=0xace78c
            design=["......g...","..w..gh...","..wp.gg..h","ppyypp.ggh",".pwwp.gg..","..gp.gg...","hhhgggg...","gggg......"]
        case .blossom:
            rim=0xbc4b72;tip=0xffb0c7
            design=["...pp..p..","..pwwpp...","p.pwwp...p",".ppyypp...","..pwwpp..p",".pppp..p..","....p.....","..p......."]
        case .night:
            rim=0x7564bb;tip=0xb6b8ff
            design=["....y....w","....y...ww","...ywy...w",".yywwwyy..","...ywy....","....y...y.","....y.....","w........."]
        }
        for edge in [y-2,y+176] { tile(8,edge,416,2,rim) }
        for x in [8,421] {
            if choice != .classic { tile(x,y,3,176,rim) }
            for top in [y,y+173] { tile(x==8 ? x : x-9,top,12,3,tip) }
            for top in [y,y+165] { tile(x,top,3,11,tip) }
        }
        guard !design.isEmpty else { return }
        for (x,dir) in [(10,1),(420,-1)] {
            for (top,dy) in [(y+2,1),(y+172,-1)] {
                for (row,line) in design.enumerated() {
                    for (col,c) in line.enumerated() where c != "." {
                        let tint = c=="p" ? 0xff91ae : c=="y" ? 0xffce62 : c=="g" ? 0x37a279 : c=="h" ? 0xaeee84 : 0xfff7e8
                        tile(x+dir*2*col,top+dy*2*row,2,2,tint)
                    }
                }
                for i in 0..<3 {tile(x+dir*(22+i*5),top,3,2,tip)}
            }
        }
    }

    private func drawFrameShop() {
        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(rect:NSRect(x:8,y:54,width:416,height:176)).addClip()
        pixels(8,54,2) { lake(tide,time,save) }
        NSGraphicsContext.restoreGraphicsState()
        frameLake(54,frameChoice)
        styleDoors(239)
        label("Lake frames",16,302,16,honey)
        label("Preview",414,304,13,muted,.right)
        for (i,f) in LakeFrame.allCases.enumerated() {
            button(f.rawValue,14+102*i,329,98,32,.previewFrame(f),f==frameChoice ? gold : walnut,13)
        }
        paper(14,372,404,63)
        let owned = save.hasFrame(frameChoice)
        let cost = owned ? 0 : frameChoice.price
        let equipped = (save.lakeFrame ?? .classic) == frameChoice
        label(frameChoice.rawValue,27,379,16,coffee)
        label(owned ? "In your collection" : "\(cost) coins · permanent",27,405,13,sepia)
        let title = equipped ? "Equipped" : owned ? "Equip" : save.coins < cost ? "Need \(cost-save.coins) more" : "Buy & equip"
        button(title,258,385,146,35,equipped || save.coins<cost ? nil : .wearFrame(frameChoice),equipped || save.coins<cost ? walnut : mint,14)
    }

    private func drawPracticeRoom() {
        label("Practice",18,62,20,honey)
        label("No coins or catches",411,66,13,muted,.right)
        for (i,mode) in ReelGame.allCases.enumerated() {
            let y=102+i*78
            bevel(14,y,404,70,brass)
            bevel(16,y+2,400,66,palette.door)
            let fish = Species.byID[[2,10,16,25][i]]
            pixels(21,y+13,2) { drawFish(fish) }
            label(mode.rawValue,101,y+12,16,light)
            label(mode.hint,101,y+38,13,honey)
            label("›",394,y+18,22,palette.accent,.center)
            buttons.append((NSRect(x:14,y:y,width:404,height:70),.practice(mode)))
        }
        label("Tap the tier in a game to change difficulty.",216,419,13,muted,.center)
    }


    private func paper(_ x:Int,_ y:Int,_ w:Int,_ h:Int) {
        bevel(x,y,w,h,brass)
        bevel(x+2,y+2,w-4,h-5,honey,3)
        tile(x+6,y+2,w-12,2,mix(honey,0xffffff,0.54))
        tile(x+6,y+h-5,w-12,2,mix(brass,honey,0.48))
    }

    private func styleDoors(_ y:Int) {
        let style = save.pierStyle ?? PierStyle()
        for i in 0...1 {
            let x = 14+204*i
            let choice:LakeItemChoice = i == 0 ? .outfit(style.outfit) : .scenery(style.cove)
            let selected = page == .gear && i == 0 && lakeSelection?.section == nil
            bevel(x,y+2,198,50,ink)
            bevel(x,y,198,50,selected ? gold : brass)
            bevel(x+2,y+2,194,46,selected ? 0x245354 : palette.door,3)
            tile(x+5,y+2,188,2,selected ? 0x74b79c : mix(brass,honey,0.2))
            let shown = selected ? lakeSelection ?? choice : choice
            switch shown {
            case .outfit(let n): pixels(x+9,y+12,2) { fishingCat(0,outfit:n) }
            case .scenery: pierSample(style.pier ?? 0,x+6,y+6,44,38)
            default: break
            }
            label(i == 0 ? "Wardrobe" : "My lake",x+57,y+7,15,light)
            label(i == 0 ? shown.name : "Scenery & dock",x+57,y+27,12,selected ? mint : honey)
            if !selected {
                label("›",x+181,y+11,20,gold,.center)
                buttons.append((NSRect(x:x,y:y,width:198,height:50),.browseLake(choice)))
            }
        }
    }

    private func pierSample(_ i:Int,_ x:Int,_ y:Int,_ w:Int,_ h:Int) {
        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(rect:NSRect(x:x,y:y,width:w,height:h)).addClip()
        tile(x,y,w,h,0x36476b)
        tile(x,y+h-16,w,16,0x285577)
        pixels(x,y+h-86,1) { timberPier(tide,0,variant:i) }
        NSGraphicsContext.restoreGraphicsState()
    }

    private func landscape(_ i:Int,_ x:Int,_ y:Int) {
        if landscapeSamples.isEmpty {
            for n in PierStyle.coves.indices {
                var sample = Save()
                sample.pierStyle = PierStyle(weather:.clear,cove:n)
                let phase:Tide = [.afternoon,.afternoon,.morning,.night][n]
                let shot = NSImage(size:NSSize(width:84,height:46),flipped:true) { _ in
                    pixels(n == 0 ? -124 : -96,-6,1) {
                        lake(phase,2,sample,showCat:false,showPier:false,day:Date(timeIntervalSince1970:1751328000),event:0,pose:0)
                    }
                    return true
                }
                landscapeSamples.append(shot)
            }
        }
        landscapeSamples[i].draw(in:NSRect(x:x,y:y,width:84,height:46),from:.zero,operation:.copy,fraction:1,respectFlipped:true,hints:[.interpolation:NSImageInterpolation.none.rawValue])
    }

    private func weatherSample(_ sky:Weather?) {
        if sky == .stars {
            for (x,y) in [(4,14),(11,9),(15,15)] { sparkle(x,y,1,light) }
            for i in 0...5 { tile(6+i,10-i,2,1,0x83acf2) }
            sparkle(5,11,2,gold)
            return
        }
        if sky == nil || sky == .clear {
            for (x,y) in [(10,2),(10,16),(3,9),(17,9),(5,4),(15,4),(5,14),(15,14)] { tile(x,y,2,2,gold) }
            oval(10,9,5,5,0xff983d); oval(10,8,4,4,gold)
            if sky == .clear {return}
        }
        let cloud = sky == .thunder ? 0x9892ce : 0xfff3d7
        for (x,y,r) in [(5,10,3),(10,8,5),(15,10,3)] {
            oval(x,y+1,r,r,0x788bb9)
            oval(x,y,r,r,cloud)
        }
        tile(5,10,10,3,cloud)
        switch sky {
        case .rain: for x in [5,10,15] { line(x,15,x-1,18,0x85e8ff) }
        case .snow: for x in [5,11,16] { sparkle(x,16+x%2,1,light) }
        case .mist: tile(3,15,12,1,light);tile(6,18,12,1,0xc2daee)
        case .thunder:
            for i in 0...1 { line(11+i,11,8+i,15,gold);tile(8,15,5,1,gold);line(11+i,15,8+i,19,gold) }
        default: break
        }
    }

    private func lakeSample(_ item:LakeItemChoice,_ x:Int,_ w:Int,_ style:PierStyle) {
        let cx = x+w/2
        switch item {
        case .scenery(let i): landscape(i,cx-42,359)
        case .pier(let i): pierSample(i,cx-42,359,84,46)
        case .furniture(let i):
            NSGraphicsContext.saveGraphicsState()
            NSBezierPath(rect:NSRect(x:cx-42,y:359,width:84,height:46)).addClip()
            tile(cx-42,359,84,46,0x33466a)
            pixels(cx-36,282,2) {
                timberPier(tide,0,variant:style.pier ?? 0,furnished:i>0)
                pixels(14,38,1) { lakeFurniture(i,tide,0) }
            }
            NSGraphicsContext.restoreGraphicsState()
        case .boat(let i):
            tile(cx-59,359,118,46,0x34466a)
            tile(cx-59,390,118,15,0x256483)
            for k in 0..<11 {tile(cx-50+(k*31)%96,391+k%4*3,6,1,0x5499ab)}
            if i == 0 {
                sparkle(cx-4,386,2,light);sparkle(cx+4,380,1,gold)
            } else {
                pixels(cx-14,371,1) { lakeBoat(i,tide,0) }
            }
        case .weather(let weather):
            pixels(cx-20,361,2) { weatherSample(weather) }
        case .outfit(let i): pixels(cx-20,371,2) { fishingCat(0,outfit:i) }
        }
    }

    func drawLakeShop(_ item: LakeItemChoice) {
        let style = save.pierStyle ?? PierStyle()
        let section = item.section
        let choices = section?.items ?? LakeItemChoice.outfits
        var sample = save, look = style
        item.preview(&look)
        sample.pierStyle = look
        let y = section == nil ? 114 : 96
        if let section {
            var x = 14
            for (tab,w) in zip(LakeSection.allCases,[82,82,60,98,66]) {
                if let current = tab.items.first(where: { $0.active(style) }) {
                    button(tab.rawValue,x,54,w,31,.browseLake(current),tab == section ? gold : slate,13)
                }
                x += w+4
            }
        } else { styleDoors(54) }
        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(rect:NSRect(x:8,y:y,width:416,height:176)).addClip()
        let phase:Tide = item == .weather(.stars) ? .night : tide
        pixels(8,y,2) { lake(phase,time,sample,day:Date(),event:0,pose:0) }
        NSGraphicsContext.restoreGraphicsState()
        frameLake(y,save.lakeFrame ?? .classic)
        let owned = item.owned(style,bosses)
        let active = item.active(style)
        let lock = item.restriction(save,tide)
        let canBuy = item.reward == nil && save.coins >= item.price
        let enabled = !active && lock == nil && (owned || canBuy)
        let shop = section == nil || section == .pier
        let title: String
        if active { title = shop ? "Equipped" : "In use" }
        else if lock != nil || (!owned && item.reward != nil) { title = "Locked" }
        else if owned { title = shop ? "Equip" : "Apply" }
        else { title = "Buy \(item.price)" }
        let detail:String
        if let lock { detail = lock }
        else if let reward = item.reward { detail = "\(reward.bossName) · \(bosses.count(reward))/5 wins" }
        else if !owned { detail = canBuy ? "Buy to equip and keep" : "Need \(item.price-save.coins) more coins" }
        else if shop { detail = "In your collection" }
        else if case .scenery(let i) = item { detail = "\(PierStyle.licenses[i]) · \(save.total) caught" }
        else if item == .weather(nil) { detail = "Changes every 20 minutes" }
        else { detail = active ? "Saved to your lake" : "Preview · free to change" }
        let top = y+185
        paper(14,top,404,59)
        label(item.name,26,top+6,17,coffee)
        label(detail,26,top+30,13,sepia)
        button(title,274,top+11,131,32,enabled ? .equipLake(item) : nil,enabled ? gold : active ? mint : slate)
        let w = (404-5*(choices.count-1))/choices.count
        for (i,choice) in choices.enumerated() {
            let x = 14+i*(w+5)
            let tint = item == choice ? gold : choice.active(style) ? mint : brass
            displayCase(x,352,w,86,face:item == choice ? palette.door : ink,rim:tint)
            lakeSample(choice,x,w,style)
            let note: String
            switch choice {
            case .outfit: note = choice.active(style) ? "On" : choice.owned(style,bosses) ? "Owned" : choice.reward == nil ? "\(choice.price)" : "Boss"
            case .weather: note = ["Auto","Clear","Rain","Storm","Fog","Snow","Stars"][i]
            default: note = choice.name
            }
            let words = note.split(separator:" ")
            if words.count == 2 && note.count > 10 && w < 110 {
                label(String(words[0]),x+w/2,405,12,light,.center)
                label(String(words[1]),x+w/2,419,12,light,.center)
            } else {
                label(note,x+w/2,411,12,choice.active(style) ? mint : light,.center)
            }
            if choice.restriction(save,tide) != nil {
                bevel(x+4,356,19,18,ink,2)
                bevel(x+10,359,7,7,gold,2);tile(x+12,361,3,4,ink)
                tile(x+8,364,11,7,gold);tile(x+13,366,1,3,ink)
            }
            buttons.append((NSRect(x:x,y:352,width:w,height:86),.browseLake(choice)))
        }
    }

    func drawBait() {
        let now = Date()
        let active = save.bait(at: now)
        let current = save.current
        let base = current.odds.suffix(3).reduce(0, +)
        label("\(current.name)  /  Rare or better", 20, 98, 16, light)
        label("\(base)% base", 413, 99, 14, gold, .right)
        let colors: [Character: Int] = ["w":light, "c":0xb16236, "y":gold, "k":ink,
            "r":0xeb545e, "p":0xff9990, "g":mint, "m":0x1dac94]
        for (i, kind) in Bait.allCases.enumerated() {
            let y = 126 + i * 66
            let b = kind.offer
            let inUse = active?.kind == kind
            let enabled = active == nil && save.coins >= b.price
            displayCase(16,y,400,60,face:inUse ? 0x154855 : velvet,rim:inUse ? mint : brass)
            pixels(24, y+10, 4) { sprite(kind.icon, colors) }
            label("\(kind.rawValue)  /  \(b.hours)h", 82, y+8, 15, inUse ? mint : light)
            let odds = current.odds(with: kind)
            label("\(odds[2]+odds[3]+odds[4])%  ·  Epic \(odds[3])%  ·  Legend \(odds[4])%", 82, y+33, 12, honey)
            let action = inUse ? "Active" : active != nil ? "\(b.price) coins" : "Buy \(b.price)"
            button(action, 308, y+12, 98, 32, enabled ? .buyBait(kind) : nil, enabled ? gold : inUse ? mint : walnut, 13)
        }
        label(active.map { "\($0.kind.rawValue) active  /  \($0.remaining(now)) left" } ?? "Starts on purchase. One bait at a time.", 20, 396, 14, active == nil ? gold : mint)
        label("Regular ripples only. Runs while closed.", 20, 420, 13, honey)
    }

    func drawGear() {
        let item = shopItem
        let tab = item.tab
        let catalog = tab.items
        if let lakeSelection { drawLakeShop(lakeSelection); return }
        for (i, section) in ShopTab.allCases.enumerated() {
            button(section.rawValue,16+67*i,55,63,30,.shop(section),!showBait && section==tab ? mint : walnut,13)
        }
        button(save.bait(at: Date()) == nil ? "Bait" : "Bait •",284,55,63,30,.baitShop,showBait ? mint : walnut,13)
        button("Style",351,55,65,30,.browseLake(.outfit(save.pierStyle?.outfit ?? 0)),walnut,13)
        if showBait { drawBait(); return }
        let info = item.info
        let owned = save.owns(item)
        let active = save.equipped(item)
        let affordable = save.coins >= info.price
        let removable = tab == .decor
        let aquarium = removable || tab == .scenes
        if cabin {
            displayCase(14,93,404,187,face:velvet,rim:brass)
            paper(14,225,404,55)
        } else { bevel(16, 94, 400, 184, ink) }
        if aquarium {
            tankPreview(item)
            let i = catalog.firstIndex(of: item)!
            button("‹", 26, 140, 38, 38, .preview(catalog[(i + catalog.count - 1) % catalog.count]), slate, 22)
            button("›", 368, 140, 38, 38, .preview(catalog[(i + 1) % catalog.count]), slate, 22)
            label(info.name, 28, 231, 16, cabin ? coffee : light)
        } else {
            if cabin {
                displayCase(23,100,122,122,face:mix(velvet,info.tint,0.14),rim:walnut)
                sparkle(36,114,4,info.tint)
                sparkle(130,206,3,gold)
            } else { bevel(24, 102, 120, 120, mix(ink, info.tint, 0.13)) }
            pixels(24, 102, 5) { shopSprite(item, time: time) }
            label(info.name, 160, 116, 22, info.tint)
            (info.detail as NSString).draw(in: NSRect(x: 160, y: 151, width: 241, height: 70),
                withAttributes: [.font: NSFont.monospacedSystemFont(ofSize: 14, weight: .medium), .foregroundColor: color(light)])
            label(owned ? "In your collection" : "\(info.price) coins", 28, 231, 16, cabin ? coffee : (owned ? mint : gold))
        }
        let status = owned ? (active ? "Equipped" : "Owned") : (affordable ? "Buy once, keep forever" : "Need \(info.price - save.coins) more coins")
        label(status, 28, 253, 13, cabin ? (active ? pine : sepia) : (active ? mint : muted))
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
            if cabin {
                displayCase(x,y,width,70,face:selected ? palette.door : velvet,rim:selected ? gold : equipped ? mint : brass)
            } else {
                let surface = selected ? slate : ink
                bevel(x, y, width, 70, selected ? gold : surface)
                bevel(x + 2, y + 2, width - 4, 66, surface, 3)
            }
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
            label("Glass fades as you work.", 20, 388, 14, cabin ? honey : muted)
            button("View aquarium", 254, 379, 162, 36, .aquarium)
        } else if tab == .floats {
            label("Floats change your look only.", 216, 388, 15, cabin ? honey : muted, .center)
        }
    }

    private func settingIcon(_ i:Int) {
        switch i {
        case 0:
            oval(8,11,7,3,pine)
            oval(8,11,5,2,honey)
            oval(8,11,3,1,pine)
            tile(8,1,1,4,coffee)
            oval(8,7,3,3,coffee)
            oval(8,7,2,2,light)
            tile(6,5,5,2,0xdf5340)
        case 1:
            tile(6,0,5,3,coffee)
            oval(8,8,7,7,coffee)
            oval(8,8,6,6,0xec9942)
            oval(8,8,5,5,light)
            line(8,4,8,8,pine)
            line(8,8,11,10,pine)
        case 2:
            oval(7,8,6,6,walnut)
            oval(10,5,5,5,honey)
            sparkle(12,4,2,sepia)
            tile(14,10,1,1,sepia)
        default:
            shape(pine,[(0,8),(8,1),(16,8)])
            tile(3,8,11,6,coffee)
            tile(5,8,7,5,0xc2693c)
            tile(7,9,3,5,gold)
            tile(2,14,13,1,sepia)
        }
    }

    func drawSettings() {
        label("Settings", 20, 59, cabin ? 18 : 21, cabin ? honey : light)
        if cabin {
            for (i, option) in DashboardTheme.allCases.enumerated() {
                let x = 126 + i*99
                let swatch = option.colors
                let selected = theme == option
                displayCase(x,52,94,32,face:selected ? swatch.page : swatch.door,rim:selected ? swatch.accent : swatch.trim)
                pixels(x+6,58,2) { emblem(option) }
                label(option.rawValue,x+59,59,13,selected ? swatch.lettering : light,.center)
                if selected { tile(x+29,80,36,2,swatch.lettering) }
                else { buttons.append((NSRect(x:x,y:52,width:94,height:32),.dashboard(option))) }
            }
            paper(14,90,404,209)
            displayCase(14,304,404,94,face:palette.inset,rim:brass)
            tile(25,350,382,1,mix(palette.inset,honey,0.25))
        }
        let loginLabel = login == .enabled ? "On" : (login == .requiresApproval ? "Approve" : "Off")
        let rows: [(String, String, String, Action)] = [
            ("Surprise ripples", "Over your open apps", save.paused ? "Off" : "On", .pause),
            ("Frequency", Save.rates[save.pace].window, Save.rates[save.pace].label, .pace),
            ("Quiet work hours", "Mon to Fri, 9 AM to 4 PM", save.quiet ? "On" : "Off", .quiet),
            ("Open at login", "Run in the menu bar", loginLabel, .login)
        ]
        for (i, row) in rows.enumerated() {
            let y = 91 + i * 53
            if cabin {
                if i > 0 { tile(25,y-2,381,1,mix(brass,honey,0.38)) }
                pixels(25,y+9,2) { settingIcon(i) }
            } else { bevel(16, y, 400, 49, ink) }
            label(row.0, cabin ? 67 : 30, y + 5, 16, cabin ? coffee : light)
            label(row.1, cabin ? 67 : 30, y + 26, 13, cabin ? sepia : muted)
            button(row.2, 294, y + 6, 108, 34, row.3, row.2 == "Off" ? slate : mint)
        }
        for (i, channel) in [Save.Channel.music, .effects].enumerated() {
            let y = 325 + i * 50
            let value = save.level(channel)
            let silent = save.silent(channel)
            let accent = silent ? muted : (channel == .music ? mint : gold)
            let left = Self.track.lowerBound, right = Self.track.upperBound
            let x = left + ((right - left) * value + 50) / 100
            if !cabin { bevel(16, y - 22, 400, 45, ink) }
            label(channel.title, 29, y - 10, 15)
            tile(left, y - 4, right - left, 8, cabin ? velvet : slate)
            tile(left, y - 4, x - left, 8, accent)
            bevel(x - 7, y - 10, 14, 20, accent, 2)
            tile(x - 2, y - 5, 4, 10, ink)
            buttons.append((NSRect(x: left - 10, y: y - 20, width: right - left + 20, height: 40), .volume(channel, value, false)))
            label("\(value)%", 332, y - 9, 14, accent, .right)
            button(silent ? "Unmute" : "Mute", 342, y - 16, 64, 30, .mute(channel), slate, 12)
        }
        label(notice.isEmpty ? "Uses your Mac’s local time." : notice, 216, 411, 13, cabin ? honey : muted, .center)
    }
}
