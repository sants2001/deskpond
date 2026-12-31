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
    let dressed: Bool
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
        case "Blue Crab", "King Crab", "Hermit Crab", "Horseshoe Crab", "Lobster", "Cleaner Shrimp", "Mantis Shrimp", "Axolotl": return true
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

    init(_ species: Species, slot: Int, dressed: Bool = false) {
        self.dressed = dressed
        self.species = species
        motion = Motion(species)
        cycle = motion == .rest || ["Sea Bunny", "Blue Sea Slug"].contains(species.name) ? nil : SwimCycle(species, dressed: dressed)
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

    mutating func step(_ dt: Double, food: CGPoint?, neighbors: [Swimmer], pointer: CGPoint?, decor: [CGRect], bosses: [CGPoint] = []) {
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
        if !behind && motion != .crawl && (visit == nil || length > 92) {
            for boss in bosses {
                let dy = center.y - boss.y
                let ahead = abs(center.x + velocity.dx*0.65 - boss.x)
                let gap = hypot(max(0, ahead - 72)*0.55, dy)
                if gap < 55 {
                    vy += (dy < 0 ? -1.0 : 1.0) * (55-gap)*1.85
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
        let crisp = cycle?.pixelAligned == true
        context.translateBy(x: crisp ? center.x.rounded() : center.x, y: crisp ? center.y.rounded() : center.y)
        let pitch = atan2(velocity.dy, max(25, abs(velocity.dx)))
        let bank = motion == .pulse || motion == .hover ? 0.045 * sin(beat) : max(-0.28, min(0.28, -pitch * 0.7))
        context.scaleBy(x: facing < 0 ? -visualScale : visualScale, y: visualScale)
        context.rotate(by: motion == .crawl || crisp ? 0 : bank)
        if !crisp { context.scaleBy(x: 0.58 + 0.42 * abs(facing), y: 1) }
        if walking && !crisp { context.translateBy(x: 0, y: -0.31 * abs(sin(beat))) }

        context.setAlpha(visibility * (1 - 0.24 * depth))
        if highlight { context.setShadow(offset: .zero, blur: 10, color: color(mint).cgColor) }
        if let cycle {
            cycle.draw(beat)
        } else {
            context.translateBy(x: -17, y: -11)
            drawFish(species, dressed: dressed)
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

struct BossPose {
    private static let atlas: [NSImage] = {
        let source = NSImage(contentsOf: Bundle.main.resourceURL!.appendingPathComponent("BossSwim.png"))!
        let sheet = source.cgImage(forProposedRect: nil, context: nil, hints: nil)!
        return (0..<192).map { index in
            let cell = CGRect(x: index % 8 * 256, y: index / 8 * 160, width: 256, height: 160)
            return NSImage(cgImage: sheet.cropping(to: cell)!, size: cell.size)
        }
    }()

    private let index: Int

    init(_ tide: Tide, beat: Double) {
        index = tide.rawValue * 48 + Int((beat - floor(beat)) * 48)
    }

    init(patrolTime t: Double) {
        // The two-second bite spans the acceleration, with five tail beats per patrol.
        if (2..<4).contains(t) {
            index = 144 + Int((t - 2)*24)
        } else {
            let beat = 0.42*t + (t >= 4 ? 0.8 : 0)
            index = 48 + Int((beat - floor(beat))*48)
        }
    }

    var seat: CGPoint {
        let angle = Double(index % 48) * .pi / 24
        return CGPoint(x: 20, y: 6 + 1.7*sin(angle))
    }

    func draw(at point: CGPoint, width: Double, facing: Double = -1, bank: Double = 0, opacity: Double = 1) {
        let g = NSGraphicsContext.current!.cgContext
        g.saveGState()
        g.translateBy(x: point.x, y: point.y)
        g.rotate(by: bank)
        g.scaleBy(x: -facing, y: 1 - 0.44*(1-abs(facing)))
        let rect = CGRect(x: -width/2, y: -width*0.3125, width: width, height: width*0.625)
        Self.atlas[index].draw(in: rect, from: .zero, operation: .sourceOver, fraction: opacity,
                               respectFlipped: true, hints: [.interpolation: NSImageInterpolation.high.rawValue])
        g.restoreGState()
    }
}

private struct BossSchool {
    let t: Double
    let wreck: DecorPlacement?
    private func smooth(_ x: Double) -> Double {
        let a = max(0, min(1, x))
        return a*a*(3-2*a)
    }

    private func heading(_ angle: Double, rate: Double) -> Double {
        let turn = smooth(abs(sin(angle)) / (0.35*rate))
        return (sin(angle) > 0 ? -1.0 : 1.0) * (0.71 + 0.29*turn)
    }

    private var den: (center: CGPoint, width: Double, tucked: Double, sway: Double) {
        let loop = t.truncatingRemainder(dividingBy: 24)
        let reach = smooth((loop-0.4)/3.5) - smooth((loop-16)/4)
        let rock = wreck ?? DecorPlacement(104, 252, 98)
        let shelter = min(1, rock.size / 105)
        let tucked = wreck == nil ? 0 : (1-reach)*shelter
        let w = 110 - 52*tucked
        let sway = rock.x < 280 ? 1.0 : -1.0
        let recoil = smooth((loop-12)/0.32) - smooth((loop-12.32)/1.05)
        let x = rock.x + sway * (56 + 4*sin(t*0.39) - 3*recoil) * (1-tucked)
        let y = rock.bottom - rock.size * 0.34 - 59*(1-tucked) - 6*cos(t*1.7) - 8*recoil
        let p = CGPoint(x: min(560-w/2,max(w/2,x)), y: min(215,max(54,y)))
        return (p, w, tucked, sway)
    }

    func kraken() {
        let (p, w, tucked, sway) = den
        let age = t.truncatingRemainder(dividingBy: 24) - 12
        if age > 0 && age < 3 {
            let tint = color(0x26113e)
            let plume = NSGradient(colors: [tint.withAlphaComponent(0.8), tint.withAlphaComponent(0.44),
                                             tint.withAlphaComponent(0)])!
            let g = NSGraphicsContext.current!.cgContext
            g.saveGState()
            for i in 0..<18 {
                let k = Double(i)*2.4
                let dt = age - Double(i)*0.033
                guard dt > 0 else { continue }
                let spread = sqrt(dt)
                let center = CGPoint(x:p.x+sway*(8+61*spread)+12*sin(k)*spread,
                                     y:p.y+10-11*dt+12*cos(k)*spread)
                let r = (8+Double(i%4)*4)*spread
                g.setAlpha(1-smooth((dt-0.4)/2))
                plume.draw(fromCenter:center, radius:0, toCenter:center, radius:r, options:[])
            }
            g.restoreGState()
        }
        BossPose(.morning, beat: t/4.8).draw(at:p,width:w*1.30, bank: 0.048*sin(t*1.2), opacity:0.95-0.38*tucked)
    }

    private var patrol: (center: CGPoint, angle: Double, surge: Double) {
        let surge = t.truncatingRemainder(dividingBy: 10)
        let dash = smooth((surge-2.2)/1.55)
        let angle = t * .pi / 10 + 0.62*(dash-surge/10) + 0.39
        let left = (wreck?.x ?? 100) < 280
        let x = (left ? 374.0 : 186.0) + 107*cos(angle)
        let y = 178 + 13*sin(angle*2+0.4) + 4*sin(t*1.8)
        return (CGPoint(x:x,y:y), angle, surge)
    }

    func shark() {
        let (p, angle, surge) = patrol
        let face = heading(angle, rate: .pi/10 - 0.062)
        if (2.22...4.2).contains(surge) {
            for i in 0..<16 {
                let age = (surge-2.22-Double(i)*0.075)
                if age < 0 || age > 0.78 {continue}
                let px = p.x - (53+age*71)*face
                let py = p.y + 8*sin(Double(i)*3.6) - age*12
                bubble(px,py,1.8+Double(i%3)*0.46,1-age/0.78)
            }
        }
        if abs(sin(angle)) < 0.16 {
            let u=abs(sin(angle))/0.16
            for j in 0..<3 {
                bubble(p.x+(cos(angle)>0 ? 1 : -1)*(57+Double(j*5)),p.y-4,3+u*Double(14+j*5),0.5*(1-u))
            }
        }
        let bank = -0.17*cos(2*angle+0.4)*sin(angle)
        BossPose(patrolTime: surge).draw(at: p, width: 147, facing: face, bank: bank, opacity: 0.95)
    }

    private func bubble(_ x: Double,_ y: Double,_ r: Double,_ alpha: Double) {
        color(0xc4ffff).withAlphaComponent(0.78*alpha).setStroke()
        let outline = NSBezierPath(ovalIn: CGRect(x:x-r,y:y-r,width:2*r,height:2*r))
        outline.lineWidth = 0.8
        outline.stroke()
        color(0xffffff).withAlphaComponent(alpha).setFill()
        CGRect(x:x-r*0.54,y:y-r*0.62,width:1.3,height:1.3).fill()
    }

    private var glide: (center: CGPoint, angle: Double) {
        let angle = t * .pi/15 + 0.23
        return (CGPoint(x:280+167*cos(angle),y:80+6*sin(t*0.54)+3*cos(t*1.22)), angle)
    }

    func centers(for residents: Set<Tide>) -> [CGPoint] {
        residents.map {
            switch $0 {
            case .morning: return den.center
            case .afternoon: return patrol.center
            case .night: return glide.center
            }
        }
    }

    func leviathan(cat: Bool) {
        let lap = t.truncatingRemainder(dividingBy:30)
        let (p, angle) = glide
        let face = heading(angle, rate: .pi/15)
        let pose = BossPose(.night,beat:t/3.25)
        let bank = -(0.085*cos(t*0.54)-0.07*sin(t*1.22))*sin(angle)
        let dx = -pose.seat.x*face
        let back = CGPoint(x:p.x+dx*cos(bank)-pose.seat.y*sin(bank),
                           y:p.y+dx*sin(bank)+pose.seat.y*cos(bank))
        pose.draw(at: p, width: 157, facing: face, bank: bank, opacity: 0.95)
        let lightUp = smooth((lap-6)/0.6)-smooth((lap-7.25)/1.2)
        if lightUp > 0 {
            let x = p.x + face*34, y = p.y - 31
            let glow = color(0x89fafa).withAlphaComponent(lightUp*0.76)
            NSGradient(colors:[glow,glow.withAlphaComponent(0)])!.draw(in: CGRect(x:x-20,y:y-20,width:40,height:40),relativeCenterPosition:.zero)
            pixels(Int(x),Int(y),1) {
                sparkle(1,-1,Int(4*lightUp)+1,0xf8ffff)
                sparkle(10,4,Int(2*lightUp)+1,mint)
            }
        }
        if (15.0...19.0).contains(lap) {
            let g=NSGraphicsContext.current!.cgContext
            g.saveGState()
            g.setAlpha(min(1,(lap-15)*2,(19-lap)*2))
            let x=Int(p.x)
            for i in -2...2 {
                oval(x+12*i,23+abs(i)*3,14,8,0x343d67)
                oval(x+12*i,21+abs(i)*3,12,6,0x656999)
            }
            for j in 0..<12 {tile(x-27+5*j,32+(Int(t*27)+j*13)%16,1,3,0x93dbfa)}
            if (lap*1.3).truncatingRemainder(dividingBy:1)<0.23 {
                line(x+6,24,x-2,38,0xbeffff);line(x-2,38,x+4,38,0xbeffff);line(x+4,38,x-4,50,light)
            }
            g.restoreGState()
        }
        guard cat else {return}
        let aboard = lap >= 3.7 && lap < 10.8
        let blend = smooth((lap-1)/2.7)-smooth((lap-10.8)/2.1)
        let catX = 280+184*cos(angle+0.07)
        let catY = 27+3*sin(t*0.54+1.8)+2*sin(t*5)
        let x = catX+(back.x-catX)*blend
        let y = catY+(back.y-15-catY)*blend-8*sin(blend * .pi)
        let direction = aboard ? face : heading(angle+0.07, rate: .pi/15)
        if aboard {
            let g = NSGraphicsContext.current!.cgContext
            g.saveGState()
            g.setShouldAntialias(false)
            g.translateBy(x:x,y:y+15)
            g.scaleBy(x:direction*1.65,y:1.65)
            g.translateBy(x:-9,y:-14)
            fishingCat(Int(t*7),reaction:(4.0...5.4).contains(lap) ? 1 : 0)
            g.restoreGState()
            if (4.0...5.4).contains(lap) {
                let rise = (lap-4)/1.4
                pixels(Int(back.x+18),Int(back.y-29-12*rise),1){
                    sprite([".##.##.","#hh#hh#","#hwhhh#",".#hhh#.","..#h#..","...#..."],["#":ink,"h":0xff6875,"w":light])
                }
            }
        } else {
            swimmingCat(t,at:CGPoint(x:x,y:y),direction:direction)
        }
        for i in 0..<3 {
            let age = (t + Double(i)*0.32).truncatingRemainder(dividingBy:2.7)
            if age < 1.35 {
                bubble(x+direction*((aboard ? 10 : 18)+age*11),y-1-17*age-9*age*age,1.6+age,sin(age*2.32))
            }
        }
    }
}

final class Aquarium: NSView {
    static let size = NSSize(width: 560, height: 258)
    static let capacity = TankPostcard.capacity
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
    private var catVisible = false
    private(set) var residents = Set<Tide>()
    private var exhibit = 0
    private var stormLight = false
    func visit(_ card: TankPostcard) {
        precondition(card.valid)
        var replica=Save()
        replica.backdrop=card.scene
        replica.decorations=Array(card.decor.keys)
        replica.layouts=[card.scene:card.decor]
        replica.lineup=card.fish
        replica.anglerCat=card.cat
        for id in card.fish {
            let species=Species.byID[id]
            replica.book[species.name]=Record(wearing:card.dressed.contains(id),number:1)
        }
        glassVisible=true
        stock(replica)
        residents=Set(card.residents.compactMap(Tide.init(rawValue:)))
        exhibit=card.exhibit
        stormLight=card.stormLight
    }
    private var bossSchool: BossSchool {
        let wreck = glassVisible && ornaments.contains(.wreck) ? placement(.wreck) : nil
        return BossSchool(t:time, wreck:wreck)
    }
    private var hasCompanions: Bool {
        return catVisible || !residents.isEmpty
    }
    private var records: [String: Record] = [:]
    private var hits: [(NSRect, Species)] = []
    private var selected: Species?
    private var selectionTime = 0.0
    private var food: NSPoint?
    private var feedTime = 0.0
    private var dragStart: NSPoint?
    private var dragOrigin: NSPoint?
    private(set) var page = 0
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
        exhibit = save.pierStyle?.exhibit ?? 0
        stormLight = save.pierStyle?.bossGear.contains(2) == true
        if scene != save.scene || ornaments != save.ornaments || layout != save.layout(for: save.scene) { stopVisits() }
        theme = TankTheme(rawValue: save.theme ?? 0) ?? .reef
        scene = save.scene
        ornaments = save.ornaments
        layout = save.layout(for: scene)
        if let editingItem, !ornaments.contains(editingItem) { interactive = false }
        needsDisplay = true
    }

    func stock(_ save: Save, showing newest: Species? = nil, store: UserDefaults = .standard) {
        let bosses = BossStock(store: store)
        residents = Set(Tide.allCases.filter { bosses.visible($0, save) })
        catVisible = save.anglerCat == true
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
            let dressed = records[species.name]?.wearing == true
            return swimmers.first(where: { $0.species.sprite == species.sprite && $0.dressed == dressed })
                ?? Swimmer(species, slot: slot, dressed: dressed)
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
        let bosses = residents.isEmpty ? [] : BossSchool(t: time + 0.55, wreck: bossSchool.wreck).centers(for: residents)
        for index in swimmers.indices {
            swimmers[index].step(dt, food: bait, neighbors: previous, pointer: pointer, decor: frames, bosses: bosses)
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
            func paint() {
                textures[item]!.draw(in: frame, from: .zero, operation: .sourceOver, fraction: 1,
                                     respectFlipped: true, hints: [.interpolation: NSImageInterpolation.high.rawValue])
            }
            if item == .fan && time > 0 && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                let context = NSGraphicsContext.current!.cgContext
                let joint = (frame.maxY - w * 0.23).rounded()
                context.saveGState()
                context.clip(to: CGRect(x:frame.minX,y:joint,width:w,height:frame.maxY-joint))
                paint()
                context.restoreGState()
                context.saveGState()
                context.clip(to: CGRect(x:frame.minX-w*0.1,y:frame.minY-w*0.1,width:w*1.2,height:joint-frame.minY+w*0.1))
                context.translateBy(x: frame.midX, y: joint)
                context.rotate(by: 0.067 * current(frame.midX,time))
                context.translateBy(x: -frame.midX, y: -joint)
                paint()
                context.restoreGState()
            } else {
                paint()
            }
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

    private static func current(_ x: Double, _ t: Double) -> Double {
        0.72 * sin(t * 0.92 - x * 0.012) + 0.28 * sin(t * 1.53 - x * 0.021 + 0.4)
    }

    private func waterLight(_ t: Double) {
        let reef = scene == .reef
        let center = reef ? 64.0 : 287.0
        let span = reef ? 265.0 : scene == .kelp ? 174.0 : 131.0
        let tint = color(scene == .cavern ? 0xe3bcff : scene == .kelp ? 0xfff8aa : 0x9dfaff)
        let c = NSGraphicsContext.current!.cgContext
        c.saveGState()
        defer { c.restoreGState() }
        let gradient = NSGradient(starting: tint, ending: tint.withAlphaComponent(0))!
        for i in 0..<7 {
            let n = Double(i) - 3
            let x = center + n * (reef ? 14 : 20) + 9 * Self.current(center + n * 34, t)
            let end = x + (reef ? 97 : -24) + 19 * n + 25 * Self.current(x, t - 0.7)
            let depth = 172 + 36 * sin(n * 4 + t * 0.55)
            let w = 2.3 + 2 * (1 + cos(t * 1.4 + n * 3))
            let light = 0.085 + 0.059 * sin(t * 1.21 - n * 1.8)
            for spread in [3.7, 2.6, 1.8, 1.1, 0.55] {
                let dx = w * spread
                let ray = NSBezierPath()
                ray.move(to: CGPoint(x:x-dx,y:0))
                ray.line(to: CGPoint(x:x+dx,y:0))
                ray.line(to: CGPoint(x:end+dx*2.7,y:depth))
                ray.line(to: CGPoint(x:end-dx*2.7,y:depth))
                ray.close()
                c.setAlpha(light * 0.31)
                gradient.draw(in:ray,angle:90)
            }
        }
        c.setAlpha(1)
        c.setShouldAntialias(false)
        for i in 0..<56 {
            let n = Double(i)
            let floor = i >= 39
            let row = Double(i % 5)
            let phase = n * 2.41 + t * (0.88 + 0.12 * row)
            let pulse = (1 + sin(phase)) * 0.5
            let origin = (n * 0.618034).truncatingRemainder(dividingBy:1) * 2 - 1
            let x = (floor || reef ? 280 : center) + origin * (floor ? 108 : span)
            let shift = Self.current(x,t - row * 0.28)
            let y = floor ? 207 + row * 10 : 3 + row * 4.5
            let strength = pulse * (floor ? 0.16 : 0.46 - row * 0.064)
            let width = (5 + pulse * 16) * (floor ? 1.45 : 1)
            let a = (x + shift * 13 - width / 2).rounded()
            let b = (y + 2 * sin(phase + x * 0.08) + shift * 1.6).rounded()
            c.setFillColor(tint.withAlphaComponent(strength).cgColor)
            c.fill(CGRect(x:a,y:b,width:width.rounded(),height:1))
            c.fill(CGRect(x:a+width.rounded(),y:b+(i%2 == 0 ? 1 : -1),width:(width*0.46).rounded(),height:1))
            if pulse > 0.76 {
                c.setFillColor(NSColor.white.withAlphaComponent(strength*(pulse-0.76)*4).cgColor)
                c.fill(CGRect(x:a+2,y:b-1,width:3,height:2))
            }
        }
        for i in 0..<24 {
            let n = Double(i)
            let x = 36 + Double(i * 139 % 490)
            let f = (t * (0.019 + 0.005 * Double(i%3)) + n * 0.618).truncatingRemainder(dividingBy:1)
            let alpha = sin(f * .pi) * (0.27 + 0.19 * sin(n+t*1.32))
            let d = i%4 == 0 ? 1.5 : 1.0
            c.setFillColor(tint.withAlphaComponent(alpha).cgColor)
            c.fill(CGRect(x:x+13*Self.current(x,t-f),y:240-f*233,width:d,height:d))
        }
    }

    private func waterGarden(_ t: Double) {
        let roots: [(Double,Double,Double)]
        var fronds: [(Double,Double,Double)] = []
        let palette: [Int]
        switch scene {
        case .kelp:
            roots = [(27,252,65),(128,211,90),(392,218,49),(540,253,98)]
            fronds = [(119,93,68),(111,135,53),(480,86,-63),(483,127,-49)]
            palette = [0x094c42,0x397828,0x82ac26,0xe2e353]
        case .cavern:
            roots = [(19,258,36),(49,1,-51),(497,1,-59),(535,253,32)]
            palette = [0x193368,0x255d92,0x3299b9,0x71eefb]
        case .temple:
            roots = [(19,255,44),(102,222,26),(471,73,-38),(546,254,62)]
            palette = [0x073353,0x195e65,0x589047,0xb5c960]
            for (x,y) in [(63.0,108.0),(115,142),(476,128),(528,105)] {
                let intensity = 0.23 + 0.12 * Self.current(x,t) + 0.04 * sin(t*4+x)
                Self.falloff(CGRect(x:x-25,y:y-24,width:50,height:48), tint:color(0xffb13a).withAlphaComponent(intensity))
            }
        default:
            roots = [(12,181,87),(94,232,54),(419,238,44),(546,149,90)]
            palette = [0x075473,0x128074,0x55ad64,0xb8dc57]
        }
        let c = NSGraphicsContext.current!.cgContext
        c.saveGState()
        defer { c.restoreGState() }
        c.setShouldAntialias(false)
        for (index,plant) in (roots+fronds).enumerated() {
            let (x,y,h) = plant
            let broad = index >= roots.count
            let hanging = !broad && h < 0
            c.setAlpha(0.88)
            for j in 0..<(broad ? 1 : hanging ? 2 : 5) {
                let side = j%2 == 0 ? 1.0 : -1.0
                let len = h * [1,0.75,0.59,0.43,0.32][j]
                let spread = hanging ? side*0.09 : side*[0.12,0.35,0.56,0.64,0.86][j]
                let phase = Double(j)*2.1+x
                var left = [CGPoint](), ridge = [CGPoint](), right = [CGPoint]()
                for k in 0...20 {
                    let u = Double(k)/20
                    let wave = Self.current(x,t-1.1*u-Double(j)*0.18)
                    let bend = spread*u + 0.22*wave*u*u + 0.061*sin(8*u+phase+t)*u
                    let mid = x + side*Double(j) + abs(len)*bend
                    let py = y - len*u + sin(u*1.57)*wave*spread*5
                    let fold = sin(11*u+phase+t)
                    let ruffle = 0.11 * cos(31*u+phase)
                    let w = min(4.1,abs(len)*0.083) * pow(sin(.pi*u),0.58) * (0.82+0.19*fold+ruffle)
                    if broad {
                        let px = (x + len*u + wave*3*u).rounded()
                        let arc = y - 24*sin(.pi*u*0.88) + u*(11*wave + 2.2*fold + 1.4*cos(24*u+phase))
                        left.append(CGPoint(x:px,y:(arc+w*1.7).rounded()))
                        ridge.append(CGPoint(x:px,y:(arc+w*fold).rounded()))
                        right.append(CGPoint(x:px,y:(arc-w*1.7).rounded()))
                        continue
                    }
                    let radius = hanging ? 0.7 : w
                    left.append(CGPoint(x:(mid-radius).rounded(),y:py.rounded()))
                    ridge.append(CGPoint(x:(mid+radius*0.61*fold).rounded(),y:py.rounded()))
                    right.append(CGPoint(x:(mid+radius).rounded(),y:py.rounded()))
                }
                func ribbon(_ a:[CGPoint],_ b:[CGPoint],_ shade:Int,_ start:Int = 0) {
                    c.beginPath()
                    c.addLines(between: Array(a[start...]) + b[start...].reversed())
                    c.setFillColor(color(palette[shade]).cgColor)
                    c.fillPath()
                }
                ribbon(left,right,0)
                ribbon(ridge,right,1)
                ribbon(left,right,1,10)
                ribbon(ridge,right,2,7)
                ribbon(ridge,right,3,broad ? 19 : 16)
                if broad {
                    let rim = right.enumerated().map { k, p in
                        CGPoint(x:p.x,y:p.y + (left[k].y-p.y)*(0.16+0.09*cos(Double(k)*2+phase)))
                    }
                    ribbon(rim,right,3,6)
                    for k in 4...18 {
                        let gleam = 0.5 + 0.5*sin(t*1.3+Double(k)*0.55+x)
                        c.setFillColor(color(0xfffa8b).withAlphaComponent(gleam*0.85).cgColor)
                        c.fill(CGRect(x:right[k].x,y:right[k].y,width:2,height:1))
                        c.setFillColor(color(palette[2]).withAlphaComponent(0.7).cgColor)
                        c.fill(CGRect(x:ridge[k].x,y:ridge[k].y,width:2,height:1))
                    }
                }
                if hanging {
                    for k in stride(from:3,through:19,by:3) {
                        let p = ridge[k]
                        let dx = k%2 == 0 ? 1.0 : -1.0
                        c.setFillColor(color(palette[2]).cgColor)
                        c.fill(CGRect(x:p.x+dx*1.7-1,y:p.y,width:2,height:3))
                        c.setFillColor(color(palette[3]).cgColor)
                        c.fill(CGRect(x:p.x+dx*2.5,y:p.y+2,width:1,height:2))
                    }
                } else {
                    for k in [6,9,13,17] {
                        let p = left[k]
                        c.setFillColor(color(palette[k < 11 ? 1 : 2]).cgColor)
                        c.fill(CGRect(x:p.x,y:p.y,width:1,height:2))
                    }
                }
            }
        }
    }

    private func drawWater(_ mask: NSBezierPath) {
        let context = NSGraphicsContext.current!.cgContext
        context.saveGState()
        defer { context.restoreGState() }
        let background = Self.scenes[scene]!
        background.draw(in: bounds, from: .zero, operation: .sourceOver, fraction: editing ? 1 : 0.82 * glassOpacity, respectFlipped: true, hints: nil)
        context.setAlpha(glassOpacity)
        NSGradient(colors: [
            color(theme.top).withAlphaComponent(0.22), color(theme.top).withAlphaComponent(0.04),
            color(theme.base).withAlphaComponent(0.055), color(theme.base).withAlphaComponent(0.32)
        ])!.draw(in: bounds, angle: 90)
        let waterTime = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : time
        if glassOpacity > 0.16 {
            context.saveGState()
            context.setAlpha((glassOpacity - 0.16) / 0.84)
            if glassOpacity < 0.999 { context.beginTransparencyLayer(auxiliaryInfo: nil) }
            waterLight(waterTime)
            waterGarden(waterTime)
            if glassOpacity < 0.999 { context.endTransparencyLayer() }
            context.restoreGState()
        }
        if !editing {
            context.setAlpha(1)
            drawSchool(behind: true)
            if residents.contains(.morning) { bossSchool.kraken() }
            context.setAlpha(glassOpacity)
        }
        if !editing {
            var display:[Int:DecorPlacement] = [:]
            var items:[ShopItem] = []
            if (1...3).contains(exhibit) {
                let sets:[[ShopItem]] = [[.fan,.pearl],[.pagoda,.anchor],[.quartz,.pearl]]
                items = sets[exhibit-1]
                display[items[0].rawValue]=DecorPlacement(62,248,108)
                display[items[1].rawValue]=DecorPlacement(118,247,54)
            }
            if stormLight {
                items.append(.lantern)
                display[ShopItem.lantern.rawValue]=DecorPlacement(480,248,72)
                let focus=CGPoint(x:480,y:211)
                let glow=color(0x48ebff).withAlphaComponent(0.43+0.18*cos(time*2.5))
                NSGradient(colors:[glow,glow.withAlphaComponent(0)])!.draw(fromCenter:focus,radius:0,toCenter:focus,radius:64,options:[])
            }
            Self.drawOrnaments(items,scene:scene,layout:display,time:waterTime)
        }
        if !ornaments.isEmpty {
            context.beginTransparencyLayer(auxiliaryInfo: nil)
            var positions=layout
            if !editing, residents.contains(.morning), let wreck=bossSchool.wreck,
               let toy=ornaments.first(where: { $0 != .wreck && placement($0).size<80 && abs(placement($0).x-wreck.x)<160 }) {
                let home=placement(toy)
                let age=time.truncatingRemainder(dividingBy:24)
                let pull=pow(max(0,sin((age-6)*Double.pi/6)),2)
                if (6...12).contains(age) {
                    positions[toy.rawValue]=DecorPlacement(home.x+(wreck.x-home.x)*pull*0.62,home.bottom-42*pull,home.size)
                }
            }
            Self.drawOrnaments(ornaments, scene: scene, layout: positions, time: editing ? 0 : waterTime, selected: editingItem)
            context.endTransparencyLayer()
        }
        for i in 0..<16 {
            let seed = Double(i)
            let phase = (waterTime * (0.047 + 0.009 * Double(i % 4)) + seed * 0.618).truncatingRemainder(dividingBy: 1)
            let base = Double(i % 2 == 0 ? 36 : 469) + Double(i * 29 % 57)
            let x = base + Self.current(base,waterTime-phase) * 10 + sin(waterTime * 1.21 + seed) * 3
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
        NSColor.white.withAlphaComponent(0.31).setStroke()
        mask.lineWidth = 2.4
        mask.stroke()
        let inner = pill(bounds.insetBy(dx: 3, dy: 3), radius: 18)
        color(0x1b829e).withAlphaComponent(0.24).setStroke()
        inner.stroke()
        for edge in [3.0,557.0] {
            let y = 117 + 68 * Self.current(edge,waterTime * 0.64)
            let glint = NSRect(x:edge-0.8,y:y-32,width:1.6,height:64)
            NSGradient(colors:[.clear, color(0xc9ffff).withAlphaComponent(0.56),.clear])!.draw(in:glint,angle:90)
        }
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
        if !editing {
            if !glassVisible && residents.contains(.morning) { bossSchool.kraken() }
            if residents.contains(.afternoon) { bossSchool.shark() }
            if residents.contains(.night) { bossSchool.leviathan(cat: catVisible) }
            else if catVisible { catSwim(time) }
        }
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
        } else if creatures.isEmpty && !hasCompanions {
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
