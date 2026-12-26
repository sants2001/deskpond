import AppKit
import ServiceManagement

enum Page { case lake, journal, gear, settings, fight, landed, escaped }

enum Action {
    case close, first, reel, page(Page), pool(Int), inspect(Int), history(Int), music, effects, item(Int), pause, quiet, pace, login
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
    static let playSize = NSSize(width: 360, height: 188)
    var playing: Bool { page == .fight || page == .landed || page == .escaped }
    var save = Save.load()
    var page = Page.lake
    weak var blur: NSVisualEffectView?
    var sheet = 0
    var selection: Int?
    var historyPage = 0
    static let reelSize = NSSize(width: 316, height: 70)
    var fight: Fight?
    var held = false
    var started = false
    var notice = ""
    var onAction: (Action) -> Void = { _ in }
    var buttons: [(NSRect, Action)] = []
    var time = 0.0
    var tide = Tide.at(Date())
    var login = SMAppService.Status.notRegistered
    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        displayIfNeeded()
        let point = convert(event.locationInWindow, from: nil)
        if let hit = buttons.last(where: { $0.0.contains(point) }) {
            onAction(hit.1)
        } else if point.y < 54 {
            window?.performDrag(with: event)
        }
    }

    override func mouseUp(with event: NSEvent) {
        held = false
        needsDisplay = true
    }

    override func resetCursorRects() {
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
        coin(278, 18)
        label("\(save.coins)", 370, 16, 17, gold, .right)
        button("×", 386, 11, 30, 30, .close, slate, 21)
        switch page {
        case .lake:
            NSGraphicsContext.saveGraphicsState()
            NSBezierPath(rect: NSRect(x: 8, y: 54, width: 416, height: 176)).addClip()
            pixels(8, 54, 2) { lake(tide, time, save) }
            NSGraphicsContext.restoreGraphicsState()
            drawHome()
        case .fight, .escaped, .landed: break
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
        let heading = first ? "Click a ripple to hook a fish." : "\(save.book.count) / \(Species.count) found    \(save.total) caught"
        label(heading, 24, 290, 16, light)
        let hint = first ? "Hold and release to stay in the green." : "Ripples appear over your apps at random."
        label(hint, 24, 316, 14, muted, bold: false)
        if save.paused {
            button("Resume ripples", 24, 368, 384, 48, .pause, mint, 17)
        } else if first {
            button("Show my first ripple", 24, 368, 384, 48, .first, mint, 17)
        } else {
            button("Return to menu bar", 24, 368, 384, 48, .close, mint, 17)
        }
    }

    func drawResult() {
        let fish = fight!.fish
        glass(bounds, radius: 22)
        if page == .landed {
            let record = save.book[fish.species.name]!
            let c = fish.grade.color
            let badge = record.number == 1 ? "   /   NEW" : (record.best == fish.mm ? "   /   BEST" : "")
            pixels(11, 10 + Int(2 * sin(time * 3)), 3) { drawFish(fish.species) }
            caption(fish.grade.name.uppercased() + badge, 130, 10, 11, color(c), weight: .bold)
            caption(fish.species.name, 130, 26, 19, weight: .bold)
            caption(sizeLabel(fish.mm), 130, 52, 14)
            caption("+\(fish.payout) coins", 228, 52, 14, color(gold), weight: .semibold)
            drawFact(fish.species, x: 18, y: 84, width: 326)
        } else {
            pixels(108, 4, 1) { ripple(time) }
            label("It got away!", 180, 76, 19, gold, .center)
            label("Keep the needle in the green zone.", 180, 104, 13, muted, .center)
        }
        for (i, action) in [Action.page(.journal), .close].enumerated() {
            let frame = NSRect(x: 14 + 170 * i, y: 137, width: 162, height: 37)
            (i == 0 ? NSColor.white.withAlphaComponent(0.16) : color(mint)).setFill()
            pill(frame).fill()
            caption(i == 0 ? "Journal" : "Done", frame.midX - (i == 0 ? 24 : 17), 147, 14,
                    i == 0 ? .white : color(ink), weight: .semibold)
            buttons.append((frame, action))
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

    func drawGear() {
        label("Tackle shop", 20, 61, 20)
        label("Buy to equip", 410, 66, 13, muted, .right)
        for index in 0..<6 {
            let equipped = index == save.rod || index == save.float + 3
            let owned = save.owned.contains(index)
            let cost = Save.prices[index]
            let y = 97 + index * 57
            bevel(16, y, 400, 52, ink)
            pixels(23, y + 5, 2) {
                let c = Save.colors[index]
                if index < 3 {
                    line(3, 18, 14, 3, c)
                    line(4, 18, 15, 3, c)
                    line(15, 3, 19, 2, light)
                    line(19, 3, 19, 11, muted)
                    oval(9, 15, 2, 2, gold)
                } else { pixels(2, 1, 2) { bobber(4, 8, c) } }
            }
            label(Save.items[index], 78, y + 5, 16)
            label(index < 3 ? ["Standard zone", "Wider zone +5 pts", "Wider zone +10 pts"][index] : "Cosmetic",
                  78, y + 27, 13, muted)
            let title = equipped ? "Equipped" : (owned ? "Equip" : "\(cost) coins")
            let available = !equipped && (owned || save.coins >= cost)
            button(title, 298, y + 8, 108, 34, available ? .item(index) : nil,
                   equipped ? mint : (available ? gold : slate), 14)
        }
    }

    func drawSettings() {
        label("Settings", 20, 61, 21)
        let loginLabel = login == .enabled ? "On" : (login == .requiresApproval ? "Approve" : "Off")
        let rows: [(String, String, String, Action)] = [
            ("Surprise ripples", "Over your open apps", save.paused ? "Off" : "On", .pause),
            ("Frequency", ["4 min average", "16 min average", "43 min average", "Every 10 to 30 seconds"][save.pace], Save.rates[save.pace], .pace),
            ("Quiet work hours", "Mon to Fri, 9 AM to 4 PM", save.quiet ? "On" : "Off", .quiet),
            ("Open at login", "Run in the menu bar", loginLabel, .login)
        ]
        for (i, row) in rows.enumerated() {
            let y = 93 + i * 62
            bevel(16, y, 400, 58, ink)
            label(row.0, 30, y + 9, 16)
            label(row.1, 30, y + 33, 13, muted)
            button(row.2, 294, y + 13, 108, 36, row.3, row.2 == "Off" ? slate : mint)
        }
        button(save.muteMusic == true ? "Music off" : "Music on", 16, 352, 194, 37, .music,
               save.muteMusic == true ? slate : mint)
        button(save.muteEffects == true ? "Effects off" : "Effects on", 222, 352, 194, 37, .effects,
               save.muteEffects == true ? slate : mint)
        label(notice.isEmpty ? "Uses your Mac’s local time." : notice, 216, 407, 13, muted, .center)
    }
}
