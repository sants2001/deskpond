import AppKit

enum Motion {
    case swim, glide, ray, undulate, pulse, hover, crawl, rest

    init(_ species: Species) {
        switch species.name {
        case "Sea Urchin", "Giant Clam", "Pearl Oyster", "Sea Star", "Sea Cucumber": self = .rest
        case "Sea Nettle", "Moon Jelly": self = .pulse
        case "Seahorse", "Leafy Seadragon", "Dumbo Octopus", "Nautilus", "Cuttlefish",
             "Black Seadevil", "Footballfish", "Barreleye", "Vampire Squid": self = .hover
        case "American Eel", "Ribbon Eel", "Electric Eel", "Spotted Moray", "Gulper Eel", "Oarfish": self = .undulate
        case "Blue Crab", "Hermit Crab", "Horseshoe Crab", "King Crab", "Lobster", "Scorpionfish",
             "Flounder", "Sea Bunny", "Blue Sea Slug", "Axolotl", "Reef Octopus", "Mantis Shrimp",
             "Cleaner Shrimp", "Blue-ringed Octopus", "Blobfish": self = .crawl
        case "Manta Ray", "Eagle Ray", "Southern Stingray", "Bluespotted Ray": self = .ray
        case "Green Turtle", "Orca", "Bottlenose Dolphin", "Great White Shark", "Harbor Seal", "Narwhal",
             "Whale Shark", "Beluga Whale", "Sperm Whale", "Humpback Whale", "Manatee": self = .glide
        default: self = .swim
        }
    }
}

struct Swimmer {
    let species: Species
    let motion: Motion
    let cycle: SwimCycle?
    let scale: Double
    var center: CGPoint
    var velocity = CGVector.zero
    var goal: CGPoint
    var cruise = 0.0
    var nextChange = 0.0
    var beat = Double.random(in: 0...(2 * .pi))
    var walking: Bool {
        switch species.name {
        case "Blue Crab", "King Crab", "Hermit Crab", "Lobster", "Cleaner Shrimp", "Mantis Shrimp", "Axolotl": return true
        default: return false
        }
    }
    var sideways: Bool { species.name == "Blue Crab" || species.name == "King Crab" }
    var octopus: Bool { species.name.hasSuffix("Octopus") }
    var facing = 1.0
    var visibility = 1.0

    struct Visit {
        let item: ShopItem
        let target: CGPoint
        let shelter: Bool
        var pause: Double
        var timeout: Double = 13
        var arrived = false
    }

    var visit: Visit?
    var depth = 0.0
    var clearing = 0.0
    var behind: Bool { depth > 0.5 }
    var visualScale: CGFloat { scale * (1 - 0.29 * depth) }
    var body: CGRect {
        CGRect(x: center.x - 17 * visualScale, y: center.y - 11 * visualScale,
               width: 34 * visualScale, height: 22 * visualScale)
    }

    func destination(_ item: ShopItem, at placement: DecorPlacement) -> Visit? {
        guard motion != .rest && motion != .pulse else { return nil }
        let frame = placement.frame
        let hull = item == .wreck || item == .pagoda || item == .chest
        let fits = placement.size >= scale * 34 * (item == .wreck ? 1.2 : 1.45)
        let cover = hull && fits && motion != .glide && motion != .ray
        let light = item == .lantern || item == .pearl || item == .quartz
        let y = frame.minY + frame.height * (item == .wreck ? 0.77 : 0.65)
        guard motion != .crawl || y >= 184 else { return nil }
        let side: CGFloat = center.x < frame.midX ? -1 : 1
        let x = frame.midX + (light ? side * frame.width * 0.36 : 0)
        let aim = CGPoint(x: min(512, max(48, x)), y: max(motion == .crawl ? 201 : 42, min(224, y)))
        let distance = hypot(aim.x - center.x, aim.y - center.y)
        guard distance < (motion == .crawl || motion == .hover ? 145 : 310) else { return nil }
        let pause = cover ? Double.random(in: 1.5...3.4) : (light ? 1.15 : 0)
        return Visit(item: item, target: aim, shelter: cover, pause: pause)
    }

    mutating func leave() {
        guard let visit else { return }
        self.visit = nil
        clearing = 4
        wander()
        let right = center.x < 120 || (center.x < 440 && velocity.dx >= 0)
        goal.x = right ? 502 : 58
        if motion != .crawl { goal.y = max(55, visit.target.y - 88) }
        cruise = max(cruise, motion == .crawl ? 12 : 25)
        nextChange = 5
    }

    mutating func updateVisit(_ dt: Double, food: CGPoint?, decor: [CGRect]) {
        if var trip = visit {
            trip.timeout -= dt
            if hypot(center.x - trip.target.x, center.y - trip.target.y) < 8 { trip.arrived = true }
            if trip.arrived { trip.pause -= dt }
            visit = trip
            if food != nil || trip.timeout <= 0 || (trip.arrived && trip.pause <= 0) { leave() }
        }
        clearing -= dt
        let submerged = visit != nil || (behind && clearing > 0 && decor.contains { body.intersects($0) })
        depth = min(1, max(0, depth + dt * (submerged ? 0.85 : -0.7)))
    }

    init(_ species: Species, slot: Int) {
        self.species = species
        motion = Motion(species)
        cycle = motion == .rest || ["Sea Bunny", "Blue Sea Slug", "Horseshoe Crab"].contains(species.name) ? nil : SwimCycle(species)
        scale = min(2.65, 1.28 + log10(Double(species.length.upperBound)) * 0.48)
        let x = 68 + Double((slot * 3) % 7) * 70
        let y = motion == .rest || motion == .crawl ? 218.0 : 60 + Double(slot % 3) * 62
        center = CGPoint(x: x, y: y)
        goal = center
        facing = x > 280 ? 1 : -1
        if sideways || octopus || motion == .pulse { facing = 1 }
    }

    mutating func wander() {
        let towardsRight = center.x < 145 || (center.x < 415 && facing < 0)
        let x = towardsRight ? Double.random(in: 421...496) : Double.random(in: 64...139)
        goal = CGPoint(x: x, y: Double.random(in: 50...194))
        nextChange = Double.random(in: 4...8)
        switch motion {
        case .swim: cruise = Double.random(in: 25...46)
        case .undulate: cruise = Double.random(in: 24...36)
        case .ray, .glide: cruise = Double.random(in: 16...31)
        case .pulse, .hover:
            cruise = Double.random(in: 6...13)
            goal.x = min(480, max(80, center.x + Double.random(in: -100...100)))
        case .crawl:
            goal.y = Double.random(in: 214...222)
            let moving = cruise == 0 || Int.random(in: 0...3) != 0
            if sideways || octopus {
                let right = center.x < 162 || (center.x < 398 && Bool.random())
                goal.x = center.x + (right ? 113 : -113)
            }
            cruise = moving ? (sideways ? Double.random(in: 17...27) : walking ? 13 : octopus ? 10 : 5) : 0
            nextChange = moving ? Double.random(in: 1.6...3.8) : Double.random(in: 0.65...1.45)
        case .rest: cruise = 0
        }
    }

    mutating func step(_ dt: Double, food: CGPoint?, neighbors: [Swimmer], pointer: CGPoint?, decor: [CGRect]) {
        let distance = pointer.map { hypot(center.x - $0.x, center.y - $0.y) } ?? 160
        let opacity = min(0.93, max(0.06, (distance - 24) / 80))
        visibility += (opacity - visibility) * (1 - exp(-dt * 17))
        guard motion != .rest else { return }

        updateVisit(dt, food: food, decor: decor)
        nextChange -= dt
        let drifting = motion == .pulse || motion == .hover
        if visit == nil && (nextChange <= 0 || (!drifting && abs(goal.x - center.x) < 28)) { wander() }
        let feeding = food != nil && motion != .crawl && motion != .pulse
        let aim = feeding ? food! : (visit?.target ?? goal)
        let dx = aim.x - center.x
        let dy = aim.y - center.y
        let length = max(visit == nil ? 54 : 24, hypot(dx, dy))
        let surge = max(0, sin(beat))
        let approachSpeed = motion == .crawl ? 17.0 : (drifting ? 24.0 : 39.0)
        var speed = (visit == nil ? cruise : approachSpeed) * (feeding ? 1.65 : 0.93 + 0.22 * surge)
        if octopus { speed *= 0.56 + 1.36 * surge * surge }
        if motion == .swim && !feeding { speed *= 0.87 + 0.18 * cos(beat * 0.29) }
        var vx = speed * dx / length
        var vy = min(0.38 * speed, max(-0.38 * speed, speed * dy / length))
        switch motion {
        case .pulse:
            vx += 3.2 * sin(beat * 0.45)
            vy += 7.5 - 32 * surge * surge
        case .hover: vy += 2.7 * sin(beat)
        case .ray, .glide: vy += 4 * cos(beat)
        case .crawl: vy = cruise > 0 ? dy * 0.28 : 0
        default: break
        }
        if visit != nil {
            vy = min(23, max(-23, speed * dy / length))
            if visit?.arrived == true { vy += 1.4 * sin(beat) }
        }
        for other in neighbors where other.species.sprite != species.sprite && other.behind == behind {
            let x = center.x - other.center.x
            let y = center.y - other.center.y
            let approach = (velocity.dx - other.velocity.dx) * 0.8
            let ahead = x * approach < 0 ? max(0, abs(x) - abs(approach)) : abs(x)
            let gap = max(0.1, hypot(ahead, 1.7 * y))
            let spacing = (scale + other.scale) * (food == nil ? 25 : 17)
            if gap < spacing {
                let repel = 1 - gap / spacing
                if motion == .crawl {
                    vx += x / max(1, abs(x)) * repel * 7
                } else {
                    let side = (y == 0 ? species.sprite < other.species.sprite : y < 0) ? -1.0 : 1.0
                    vy += side * repel * (drifting ? 12 : 34)
                }
            }
        }
        if motion != .crawl {
            if visit == nil { vy += max(0, 55 - center.y) * 0.8 - max(0, center.y - 199) * 0.8 }
            vy = min(23, max(-23, vy))
        }
        let easing = 1 - exp(-dt * (walking || motion == .pulse ? 5 : feeding ? 3.2 : 1.8))
        velocity.dx += (vx - velocity.dx) * easing
        velocity.dy += (vy - velocity.dy) * easing
        center.x = min(512, max(48, center.x + dt * velocity.dx))
        center.y = min(225, max(motion == .crawl ? 198 : 34, center.y + dt * velocity.dy))
        if !drifting && !sideways && !octopus && abs(velocity.dx) > 3 {
            let direction = velocity.dx > 0 ? -1.0 : 1.0
            facing += max(-dt * 4, min(dt * 4, direction - facing))
        } else {
            facing += ((facing >= 0 ? 1.0 : -1.0) - facing) * (1 - exp(-dt * 5))
        }
        let pace = hypot(velocity.dx, velocity.dy)
        if walking {
            beat += dt * velocity.dx * (facing < 0 ? -1 : 1) * 1.25 / visualScale
            return
        }
        switch motion {
        case .pulse: beat += dt * (species.name == "Moon Jelly" ? 2.4 : 1.97)
        case .crawl, .hover: beat += dt * (octopus ? 2.05 + 0.055 * pace : 1.7 + 0.05 * pace)
        case .ray, .glide: beat += dt * (0.95 + 0.03 * pace)
        case .undulate: beat += dt * (1.55 + 0.116 * pace)
        case .swim: beat += dt * (1.6 + 0.11 * pace)
        case .rest: break
        }
    }

    func draw(highlight: Bool) -> CGRect {
        let context = NSGraphicsContext.current!.cgContext
        context.saveGState()
        defer { context.restoreGState() }
        context.translateBy(x: center.x, y: center.y)
        let pitch = atan2(velocity.dy, max(25, abs(velocity.dx)))
        let bank = motion == .pulse || motion == .hover ? 0.045 * sin(beat) : max(-0.28, min(0.28, -pitch * 0.7))
        context.scaleBy(x: facing < 0 ? -visualScale : visualScale, y: visualScale)
        context.rotate(by: motion == .crawl ? 0 : bank)
        context.scaleBy(x: 0.58 + 0.42 * abs(facing), y: 1)
        if walking { context.translateBy(x: 0, y: -0.31 * abs(sin(beat))) }
        if octopus { context.translateBy(x: 0, y: -0.65 * max(0, sin(beat))) }
        context.setAlpha(visibility * (1 - 0.24 * depth))
        if highlight { context.setShadow(offset: .zero, blur: 10, color: color(mint).cgColor) }
        if let cycle {
            cycle.draw(beat)
        } else {
            context.translateBy(x: -17, y: -11)
            drawFish(species)
        }
        return body
    }
}

enum TankTheme: Int, CaseIterable {
    case reef, sunset, moon, aurora
    var name: String { ["Reef", "Sunset", "Moonlight", "Aurora"][rawValue] }
    var rank: Int { [1, 2, 4, 7][rawValue] }
    var top: Int { [0xabffff, 0xffba81, 0xb7b5ff, 0x6cffc9][rawValue] }
    var base: Int { [0x063661, 0xbf4168, 0x42308b, 0x17697e][rawValue] }
}

final class Aquarium: NSView {
    static let size = NSSize(width: 560, height: 258)
    static let capacity = 6
    static let minWidth = 280.0
    static let maxWidth = 1120.0
    private let grip = NSRect(x: 10, y: 10, width: 38, height: 36)
    private let picker = NSRect(x: 182, y: 12, width: 126, height: 30)
    private let minimize = NSRect(x: 398, y: 12, width: 54, height: 30)
    private let maximize = NSRect(x: 457, y: 12, width: 54, height: 30)
    var chooseFish: () -> Void = {}
    private let arrange = NSRect(x: 316, y: 12, width: 75, height: 30)
    private let backItem = NSRect(x: 10, y: 9, width: 32, height: 32)
    private let nextItem = NSRect(x: 154, y: 9, width: 32, height: 32)
    private let shrink = NSRect(x: 201, y: 9, width: 34, height: 32)
    private let grow = NSRect(x: 300, y: 9, width: 34, height: 32)
    private let resetItem = NSRect(x: 349, y: 9, width: 84, height: 32)
    private let done = NSRect(x: 449, y: 9, width: 101, height: 32)
    private var layout: [Int: DecorPlacement] = [:]
    private var editingItem: ShopItem?
    private var originalFrame: CGRect?
    private var gesture: (start: CGPoint, placement: DecorPlacement, scaling: Bool)?
    var editing: Bool { editingItem != nil }
    var onPlace: (ShopItem, DecorPlacement) -> Void = { _, _ in }
    var onArrange: () -> Void = {}

    func edit(_ item: ShopItem?) {
        guard let first = ornaments.first else { return }
        stopVisits()
        interactive = true
        editingItem = item.flatMap { ornaments.contains($0) ? $0 : nil } ?? first
        glassOpacity = 1
        food = nil
        if let window, let area = window.screen?.visibleFrame, window.frame.width < 680 {
            originalFrame = window.frame
            window.setFrame(Self.fitted(window.frame, in: area, width: 680), display: true)
        }
        needsDisplay = true
    }

    private func endEditing() {
        editingItem = nil
        gesture = nil
        if let originalFrame {
            window?.setFrame(originalFrame, display: true)
            self.originalFrame = nil
        }
    }

    private func placement(_ item: ShopItem) -> DecorPlacement {
        layout[item.rawValue] ?? .initial(item)
    }

    private func handle(_ frame: CGRect) -> CGRect {
        CGRect(x: min(532, frame.maxX - 13), y: frame.minY - 13, width: 26, height: 26)
    }

    private func savePlacement(_ item: ShopItem, _ position: DecorPlacement) {
        layout[item.rawValue] = position
        onPlace(item, position)
    }

    private func touchDecor(_ item: ShopItem, at point: CGPoint) {
        let position = placement(item)
        gesture = nil
        if done.contains(point) {
            finishInteraction()
        } else if backItem.contains(point) || nextItem.contains(point) {
            let i = ornaments.firstIndex(of: item)!
            let direction = backItem.contains(point) ? -1 : 1
            editingItem = ornaments[(i + ornaments.count + direction) % ornaments.count]
        } else if shrink.contains(point) || grow.contains(point) {
            savePlacement(item, position.resized(by: grow.contains(point) ? 8 : -8))
        } else if resetItem.contains(point) {
            savePlacement(item, .initial(item))
        } else if handle(position.frame).contains(point) {
            gesture = (point, position, true)
        } else {
            let ordered = Self.ordered(ornaments, layout: layout).filter { $0 != item } + [item]
            if let hit = ordered.last(where: { placement($0).frame.contains(point) }) {
                editingItem = hit
                gesture = (point, placement(hit), false)
            }
        }
        needsDisplay = true
    }

    private func drawEditor(_ item: ShopItem) {
        let position = placement(item)
        let frame = position.frame
        let edge = pill(frame, radius: 7)
        color(ink).withAlphaComponent(0.72).setStroke()
        edge.lineWidth = 3
        edge.stroke()
        color(mint).setStroke()
        edge.lineWidth = 1.4
        edge.stroke()
        let knob = handle(frame)
        color(ink).setFill()
        NSBezierPath(ovalIn: knob.insetBy(dx: 2, dy: 2)).fill()
        color(mint).setFill()
        NSBezierPath(ovalIn: knob.insetBy(dx: 3, dy: 3)).fill()
        caption("↗", knob.midX - 7, knob.midY - 10, 15, color(ink), weight: .bold)
        color(ink).withAlphaComponent(0.90).setFill()
        pill(NSRect(x: 6, y: 5, width: 548, height: 40), radius: 17).fill()
        plate(backItem, "‹")
        plate(NSRect(x: 44, y: 9, width: 108, height: 32), item.info.name)
        plate(nextItem, "›")
        plate(shrink, "−")
        let percent = Int((position.size * 100 / DecorPlacement.initial(item).size).rounded())
        plate(NSRect(x: 236, y: 9, width: 63, height: 32), "\(percent)%")
        plate(grow, "+")
        plate(resetItem, "Reset")
        color(mint).setFill()
        pill(done).fill()
        caption("Done", done.midX - 18, done.midY - 9, 14, color(ink), weight: .bold)
        if time < hintUntil && gesture == nil {
            let y = frame.midY > 140 ? 59 : 211
            plate(NSRect(x: 105, y: y, width: 350, height: 30), "Drag to move. Pull the arrow to resize.")
        }
    }

    private var resizing: NSRect?
    private var theme = TankTheme.reef
    private var scene = ShopItem.reef
    private var ornaments: [ShopItem] = []
    private let closeBox = NSRect(x: 517, y: 12, width: 30, height: 30)
    private let previous = NSRect(x: 55, y: 12, width: 30, height: 30)
    private let next = NSRect(x: 143, y: 12, width: 30, height: 30)
    private var time = 0.0
    private var creatures: [Species] = []
    private var records: [String: Record] = [:]
    private var hits: [(NSRect, Species)] = []
    private var selected: Species?
    private var selectionTime = 0.0
    private var food: NSPoint?
    private var feedTime = 0.0
    private var dragStart: NSPoint?
    private var dragOrigin: NSPoint?
    private var page = 0
    private var pages: Int { max(1, (creatures.count + Self.capacity - 1) / Self.capacity) }
    private(set) var swimmers: [Swimmer] = []
    private var visitDelay = Double.random(in: 1...3)
    private var lastGuest: Int?

    private func stopVisits() {
        for index in swimmers.indices {
            swimmers[index].leave()
            swimmers[index].clearing = 0
        }
        visitDelay = Double.random(in: 1...3)
    }

    private func inviteVisitor() {
        let options = swimmers.indices.flatMap { i in
            ornaments.compactMap { item -> (Int, Swimmer.Visit)? in
                guard let trip = swimmers[i].destination(item, at: placement(item)) else { return nil }
                return (i, trip)
            }
        }
        let fresh = options.filter { swimmers[$0.0].species.sprite != lastGuest }
        let pool = fresh.isEmpty ? options : fresh
        let shelters = pool.filter { $0.1.shelter }
        let choices = !shelters.isEmpty && Int.random(in: 0..<3) != 0 ? shelters : pool
        if let (index, trip) = choices.randomElement() {
            swimmers[index].visit = trip
            lastGuest = swimmers[index].species.sprite
        }
        visitDelay = choices.isEmpty ? 2 : Double.random(in: 4...9)
    }
    private var hintUntil = 0.0
    var glassVisible = !UserDefaults.standard.bool(forKey: "hide-aquarium-glass") {
        didSet {
            if !glassVisible { stopVisits() }
            needsDisplay = true
        }
    }
    private var glassOpacity = 1.0
    var interactive = false {
        didSet {
            if !interactive { endEditing() }
            window?.ignoresMouseEvents = !interactive
            hintUntil = time + 5
            dragStart = nil
            resizing = nil
            selected = nil
            needsDisplay = true
        }
    }
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        window?.ignoresMouseEvents = !interactive
    }
    var finishInteraction: () -> Void = {}
    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        setBoundsSize(Self.size)
    }

    static func fitted(_ frame: NSRect, in area: NSRect, width requested: CGFloat) -> NSRect {
        let maximum = min(maxWidth, area.width, area.height * size.width / size.height)
        let w = min(maximum, max(minWidth, requested.rounded()))
        let h = (w * size.height / size.width).rounded(.down)
        let x = frame.midX > area.midX ? frame.maxX - w : frame.minX
        let y = frame.midY > area.midY ? frame.maxY - h : frame.minY
        return NSRect(x: min(area.maxX - w, max(area.minX, x)), y: min(area.maxY - h, max(area.minY, y)), width: w, height: h)
    }

    private func rememberFrame() {
        if let window { UserDefaults.standard.set(NSStringFromRect(window.frame), forKey: "aquarium-frame") }
    }

    func restore(in area: NSRect) {
        let saved = UserDefaults.standard.string(forKey: "aquarium-frame").map(NSRectFromString)
        let initial = NSRect(x: area.maxX - 378, y: area.minY + 18, width: 360, height: 166)
        let frame = saved ?? initial
        let screen = NSScreen.screens.first { $0.visibleFrame.contains(CGPoint(x: frame.midX, y: frame.midY)) }
        window?.setFrame(Self.fitted(frame, in: screen?.visibleFrame ?? area, width: frame.width), display: true)
    }

    func moveToCorner(_ corner: Int) {
        guard let window, let area = window.screen?.visibleFrame else { return }
        let frame = window.frame
        let margin = min(16, (area.width - frame.width) / 2, (area.height - frame.height) / 2)
        let x = corner % 2 == 0 ? area.minX + margin : area.maxX - frame.width - margin
        let y = corner < 2 ? area.maxY - frame.height - margin : area.minY + margin
        window.setFrameOrigin(NSPoint(x: x, y: y))
        rememberFrame()
    }

    func resize(to width: CGFloat) {
        guard let window, let area = window.screen?.visibleFrame else { return }
        window.setFrame(Self.fitted(window.frame, in: area, width: width), display: true)
        rememberFrame()
    }

    func style(_ save: Save) {
        if scene != save.scene || ornaments != save.ornaments || layout != save.layout(for: save.scene) { stopVisits() }
        theme = TankTheme(rawValue: save.theme ?? 0) ?? .reef
        scene = save.scene
        ornaments = save.ornaments
        layout = save.layout(for: scene)
        if let editingItem, !ornaments.contains(editingItem) { interactive = false }
        needsDisplay = true
    }

    func stock(_ save: Save, showing newest: Species? = nil) {
        records = save.book
        let caught = save.collected
        style(save)
        if let selection = save.lineup {
            creatures = selection.compactMap { id in caught.first { $0.sprite == id } }
            page = 0
        } else {
            creatures = caught
        }
        if let newest, let index = creatures.firstIndex(where: { $0.sprite == newest.sprite }) {
            page = index / Self.capacity
        }
        page = min(page, pages - 1)
        populate()
    }

    private func populate() {
        let school = creatures.dropFirst(page * Self.capacity).prefix(Self.capacity)
        swimmers = school.enumerated().map { slot, species in
            swimmers.first(where: { $0.species.sprite == species.sprite }) ?? Swimmer(species, slot: slot)
        }
        selected = nil
        hits = []
        food = nil
        needsDisplay = true
    }

    func advance(_ seconds: Double) {
        let dt = min(0.1, seconds)
        time += dt
        let pointer = interactive ? nil : window.map { convert($0.mouseLocationOutsideOfEventStream, from: nil) }
        let working = pointer.map { bounds.contains($0) } ?? false
        glassOpacity += ((working ? 0.15 : 1) - glassOpacity) * (1 - exp(-dt * 6))
        let bait = food.map { CGPoint(x: $0.x, y: $0.y + (time - feedTime) * 12) }
        let active = glassVisible && !editing && !ornaments.isEmpty
        if active && bait == nil && !swimmers.contains(where: { $0.visit != nil || $0.behind }) {
            visitDelay -= dt
            if visitDelay <= 0 { inviteVisitor() }
        }
        let frames = active ? ornaments.map { placement($0).frame } : []
        let previous = swimmers
        for index in swimmers.indices {
            swimmers[index].step(dt, food: bait, neighbors: previous, pointer: pointer, decor: frames)
        }
        if time - feedTime > 4.5 { food = nil }
        if time - selectionTime > 7 { selected = nil }
        needsDisplay = true
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        dragStart = nil
        dragOrigin = nil
        hintUntil = 0
        if let editingItem {
            touchDecor(editingItem, at: point)
            return
        } else if arrange.contains(point) {
            onArrange()
        } else if grip.contains(point) {
            resizing = window?.frame
            dragStart = NSEvent.mouseLocation
        } else if minimize.contains(point) || maximize.contains(point) {
            resize(to: minimize.contains(point) ? Self.minWidth : Self.maxWidth)
        } else if picker.contains(point) {
            chooseFish()
        } else if closeBox.contains(point) {
            finishInteraction()
        } else if pages > 1 && (previous.contains(point) || next.contains(point)) {
            page = (page + (next.contains(point) ? 1 : -1) + pages) % pages
            populate()
        } else if let hit = hits.last(where: { $0.0.contains(point) }) {
            selected = selected?.sprite == hit.1.sprite ? nil : hit.1
            selectionTime = time
        } else {
            dragStart = NSEvent.mouseLocation
            dragOrigin = window?.frame.origin
        }
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        if let item = editingItem, let gesture {
            let point = convert(event.locationInWindow, from: nil)
            let dx = point.x - gesture.start.x
            let dy = point.y - gesture.start.y
            let start = gesture.placement
            let change = (0.5 * dx - dy) / 1.25
            layout[item.rawValue] = gesture.scaling ? start.resized(by: change) :
                DecorPlacement(start.x + dx, start.bottom + dy, start.size)
            needsDisplay = true
            return
        }
        guard let start = dragStart, let window else { return }
        let cursor = NSEvent.mouseLocation
        let dx = cursor.x - start.x
        let dy = cursor.y - start.y
        if let frame = resizing, let area = window.screen?.visibleFrame {
            let ratio = Self.size.height / Self.size.width
            let delta = (dy * ratio - dx) / (1 + ratio * ratio)
            window.setFrame(Self.fitted(frame, in: area, width: frame.width + delta), display: true)
        } else if let origin = dragOrigin, hypot(dx, dy) > 3 {
            window.setFrameOrigin(NSPoint(x: origin.x + dx, y: origin.y + dy))
        }
    }

    override func mouseUp(with event: NSEvent) {
        if let item = editingItem, let gesture {
            self.gesture = nil
            if gesture.placement != placement(item) { savePlacement(item, placement(item)) }
            return
        }
        guard let start = dragStart else { return }
        dragStart = nil
        let cursor = NSEvent.mouseLocation
        if resizing != nil || hypot(cursor.x - start.x, cursor.y - start.y) > 3 {
            resizing = nil
            if let window, let screen = window.screen ?? NSScreen.main {
                window.setFrame(Self.fitted(window.frame, in: screen.visibleFrame, width: window.frame.width), display: true)
                rememberFrame()
            }
            return
        }
        if selected != nil {
            selected = nil
        } else if !creatures.isEmpty {
            let point = convert(event.locationInWindow, from: nil)
            food = CGPoint(x: min(bounds.width - 78, max(78, point.x)), y: min(151, max(52, point.y)))
            feedTime = time
        }
    }

    private func plate(_ frame: NSRect, _ text: String) {
        color(0x03162c).withAlphaComponent(0.77).setFill()
        pill(frame).fill()
        let font = NSFont.systemFont(ofSize: 14, weight: .semibold)
        let width = text.size(withAttributes: [.font: font]).width
        caption(text, frame.midX - width / 2, frame.midY - 9, 14, .white, weight: .semibold)
    }

    static let scenes: [ShopItem: NSImage] = {
        var scenes: [ShopItem: NSImage] = [.reef: pond]
        let source = NSImage(contentsOf: Bundle.main.resourceURL!.appendingPathComponent("Waters.png"))!
        let atlas = source.cgImage(forProposedRect: nil, context: nil, hints: nil)!
        let height = atlas.height / 3
        for (i, scene) in [ShopItem.kelp, .cavern, .temple].enumerated() {
            let frame = NSRect(x: 0, y: i * height + 4, width: atlas.width, height: height - 8)
            scenes[scene] = NSImage(cgImage: atlas.cropping(to: frame)!, size: size)
        }
        return scenes
    }()

    private static let scenery = scenes.mapValues { source in
        NSImage(size: size, flipped: true) { frame in
            source.draw(in: frame, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
            let context = NSGraphicsContext.current!.cgContext
            context.saveGState()
            context.setBlendMode(.destinationIn)
            let edge = NSGradient(colors: [.clear, .clear, NSColor.white.withAlphaComponent(0.95)])!
            edge.draw(fromCenter: CGPoint(x: 280, y: 67), radius: 0, toCenter: CGPoint(x: 280, y: 67),
                      radius: 311, options: .drawsAfterEndingLocation)
            context.restoreGState()
            return true
        }
    }

    private static let tinted = Dictionary(uniqueKeysWithValues: ShopTab.scenes.items.map { scene in
        let shade: Int
        switch scene {
        case .kelp: shade = 0x117565
        case .cavern: shade = 0x5242a9
        case .temple: shade = 0x17487e
        default: shade = 0x096295
        }
        let textures = decorImages.mapValues { source in
            NSImage(size: NSSize(width: 320, height: 320), flipped: true) { frame in
                source.draw(in: frame, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
                let context = NSGraphicsContext.current!.cgContext
                context.saveGState()
                context.setBlendMode(.sourceAtop)
                NSGradient(colors: [color(0x9cefff).withAlphaComponent(0.06),
                                    color(shade).withAlphaComponent(0.15),
                                    color(shade).withAlphaComponent(0.44)])!.draw(in: frame, angle: 90)
                context.restoreGState()
                return true
            }
        }
        return (scene, textures)
    })

    private static func ordered(_ items: [ShopItem], layout: [Int: DecorPlacement]) -> [ShopItem] {
        items.sorted { (layout[$0.rawValue] ?? .initial($0)).bottom < (layout[$1.rawValue] ?? .initial($1)).bottom }
    }

    private static func falloff(_ area: CGRect, tint: NSColor) {
        let context = NSGraphicsContext.current!.cgContext
        context.saveGState()
        context.translateBy(x: area.midX, y: area.midY)
        context.scaleBy(x: area.width / 2, y: area.height / 2)
        NSGradient(starting: tint, ending: tint.withAlphaComponent(0))!.draw(
            fromCenter: .zero, radius: 0, toCenter: .zero, radius: 1, options: [])
        context.restoreGState()
    }

    static func drawOrnaments(_ items: [ShopItem], scene: ShopItem, layout: [Int: DecorPlacement],
                              time: Double, selected: ShopItem? = nil) {
        guard !items.isEmpty else { return }
        let textures = tinted[scene]!
        var order = ordered(items, layout: layout)
        if let selected {
            order.removeAll { $0 == selected }
            order.append(selected)
        }
        for item in order {
            let position = layout[item.rawValue] ?? .initial(item)
            let frame = position.frame
            let w = position.size
            let contact = CGRect(x: frame.minX, y: frame.maxY - w * 0.18, width: w, height: w * 0.20)
            falloff(contact, tint: color(0x01122c).withAlphaComponent(0.66))
            if item == .lantern || item == .quartz {
                let glow = color(item.info.tint).withAlphaComponent(0.30 + 0.055 * sin(time * 2))
                let area = frame.insetBy(dx: -w * 0.22, dy: -w * 0.22)
                falloff(area, tint: glow)
            }
            textures[item]!.draw(in: frame, from: .zero, operation: .sourceOver, fraction: 1,
                                 respectFlipped: true, hints: [.interpolation: NSImageInterpolation.high.rawValue])
        }
    }

    private func drawSchool(behind: Bool) {
        for swimmer in swimmers where (glassVisible && !editing && swimmer.behind) == behind {
            let rect = swimmer.draw(highlight: selected?.sprite == swimmer.species.sprite)
            if !(swimmer.visit?.arrived == true && swimmer.visit?.shelter == true) {
                hits.append((rect, swimmer.species))
            }
        }
    }

    private func drawWater(_ mask: NSBezierPath) {
        let context = NSGraphicsContext.current!.cgContext
        context.saveGState()
        defer { context.restoreGState() }
        let background = editing ? Self.scenes[scene]! : Self.scenery[scene]!
        background.draw(in: bounds, from: .zero, operation: .sourceOver, fraction: editing ? 1 : 0.82 * glassOpacity, respectFlipped: true, hints: nil)
        context.setAlpha(glassOpacity)
        NSGradient(colors: [
            color(theme.top).withAlphaComponent(0.22), color(theme.top).withAlphaComponent(0.04),
            color(theme.base).withAlphaComponent(0.055), color(theme.base).withAlphaComponent(0.32)
        ])!.draw(in: bounds, angle: 90)
        if !editing {
            context.setAlpha(1)
            drawSchool(behind: true)
            context.setAlpha(glassOpacity)
        }
        if !ornaments.isEmpty {
            context.beginTransparencyLayer(auxiliaryInfo: nil)
            Self.drawOrnaments(ornaments, scene: scene, layout: layout, time: time, selected: editingItem)
            context.endTransparencyLayer()
        }
        let sheen = NSGradient(colors: [color(theme.top).withAlphaComponent(0.16), .clear])!
        for i in 0..<3 {
            let x = [50.0, 94.0, 440.0][i] + 6 * sin(time * 0.29 + Double(i))
            let width = [34.0, 11.0, 20.0][i]
            let ray = NSBezierPath()
            ray.move(to: CGPoint(x: x, y: 1))
            ray.line(to: CGPoint(x: x + width, y: 1))
            ray.line(to: CGPoint(x: x + width * 2 + 78, y: 164))
            ray.line(to: CGPoint(x: x + 64, y: 164))
            ray.close()
            sheen.draw(in: ray, angle: 90)
        }
        for i in 0..<16 {
            let seed = Double(i)
            let phase = (time * (0.047 + 0.009 * Double(i % 4)) + seed * 0.618).truncatingRemainder(dividingBy: 1)
            let x = Double(i % 2 == 0 ? 36 : 469) + Double(i * 29 % 57) + sin(time * 0.88 + seed) * 6
            let y = 244 - phase * 228
            let r = 1.4 + Double(i % 4) * 0.78
            let fade = sin(.pi * phase)
            let bubble = NSBezierPath(ovalIn: NSRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
            color(0x88eafb).withAlphaComponent(0.44 * fade).setStroke()
            bubble.lineWidth = 0.85
            bubble.stroke()
            NSColor.white.withAlphaComponent(0.7 * fade).setFill()
            NSBezierPath(ovalIn: NSRect(x: x - 0.59 * r, y: y - 0.72 * r, width: 1.5, height: 1.5)).fill()
        }
        let surface = NSBezierPath()
        for x in stride(from: 0.0, through: 560, by: 4) {
            let y = 10 + 1.3 * sin(x / 42 + time * 0.67) + 0.7 * cos(x / 16 - time * 0.54)
            let p = CGPoint(x: x, y: y)
            if x == 0 { surface.move(to: p) } else { surface.line(to: p) }
        }
        NSColor.white.withAlphaComponent(0.31).setStroke()
        surface.stroke()
        mask.lineWidth = 2.4
        mask.stroke()
        let inner = pill(bounds.insetBy(dx: 3, dy: 3), radius: 18)
        color(0x1b829e).withAlphaComponent(0.24).setStroke()
        inner.stroke()
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.clear.setFill()
        bounds.fill(using: .copy)
        NSGraphicsContext.saveGraphicsState()
        let mask = pill(bounds.insetBy(dx: 1, dy: 1), radius: 20)
        mask.addClip()
        hits = []
        if glassVisible || editing { drawWater(mask) }
        if interactive {
            color(ink).withAlphaComponent(0.13).setFill()
            mask.fill()
        }
        if let food, time - feedTime < 2.7 {
            for i in 0..<7 {
                let age = time - feedTime
                let x = food.x + sin(Double(i) * 2 + age) * 18
                let y = food.y + 12 * age + Double(i * 11 % 21) - 10
                pixels(Int(x), Int(y), 1) {
                    oval(0, 0, 3, 3, 0xa04e32)
                    oval(0, -1, 2, 2, gold)
                }
            }
        }
        let context = NSGraphicsContext.current!.cgContext
        if editing {
            context.setAlpha(0.3)
            context.beginTransparencyLayer(auxiliaryInfo: nil)
        }
        drawSchool(behind: false)
        if editing { context.endTransparencyLayer() }
        NSGraphicsContext.restoreGraphicsState()
        guard interactive else { return }
        if let editingItem { drawEditor(editingItem); return }
        if let selected, let record = records[selected.name] {
            color(ink).withAlphaComponent(0.87).setFill()
            pill(NSRect(x: 12, y: 180, width: 536, height: 65), radius: 14).fill()
            caption(selected.name, 28, 189, 16, color(mint), weight: .bold)
            label("Best " + sizeLabel(record.best), 530, 191, 13, gold, .right)
            caption(selected.fact, 28, 215, 14)
        } else if creatures.isEmpty {
            plate(NSRect(x: 109, y: 112, width: 342, height: 36), "Your first catch will swim here.")
        } else if time < hintUntil {
            plate(NSRect(x: 65, y: 211, width: 430, height: 33), "Drag to move. Pull the top left to resize.")
        }
        if pages > 1 {
            plate(previous, "‹")
            plate(next, "›")
            plate(NSRect(x: 88, y: 12, width: 52, height: 30), "\(page + 1)/\(pages)")
        }
        plate(grip, "↖")
        plate(picker, "Choose fish")
        plate(arrange, "Decor")
        plate(minimize, "Min")
        plate(maximize, "Max")
        plate(closeBox, "✓")
        NSColor.white.withAlphaComponent(0.4).setStroke()
        mask.stroke()
    }
}
