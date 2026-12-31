import Foundation
import CoreGraphics

enum Tide: Int, CaseIterable {
    case morning, afternoon, night

    static func at(_ date: Date) -> Tide {
        switch Calendar.current.component(.hour, from: date) {
        case 5..<12: return .morning
        case 12..<18: return .afternoon
        default: return .night
        }
    }

    var name: String { ["Morning", "Afternoon", "Night"][rawValue] }
    var hours: String { ["5 AM to noon", "Noon to 6 PM", "6 PM to 5 AM"][rawValue] }
}

enum Bait: String, Codable, CaseIterable {
    case bread = "Bread", worm = "Worm", shrimp = "Shrimp", glow = "Glow grub"

    var offer: (price: Int, hours: Int, rare: Int, epic: Int, legendary: Int) {
        switch self {
        case .bread: return (10, 1, 2, 0, 0)
        case .worm: return (25, 2, 3, 1, 0)
        case .shrimp: return (55, 3, 5, 2, 0)
        case .glow: return (110, 5, 6, 3, 1)
        }
    }

    var icon: [String] {
        switch self {
        case .bread: return ["....cccc....","..ccyyyycc..",".cyywwwwyyc.",".cywwwwwywc.",".cywwywwwwc.","..cwwwwywc..","..cywwwwwc..","..cwwwwwwc..","..cywwwyyc..","..cccccccc.."]
        case .worm: return [".......ppp..","......pwwrp.",".....pwwkrp.",".....pprrp..","......prrp..",".pp...pwpp..","pwpp.ppprp..","prpwpwprp...",".prrprrp....","..ppppp....."]
        case .shrimp: return ["...pppp..p..","..pwwwwpp...",".pwryykkwp..",".prprrrrppp.",".prp.ppp.p..",".prrp.......","..pwrpp..pp.","...ppyrpprp.",".....ppyrp..",".......pppp."]
        case .glow: return ["...y..y.....","..gwwggg....",".gkggkkwg...","..ggwwgg....","...gmmmg..w.","...gwwmg....",".w..gmmmg...",".y..ggwwgg..","...gyyywg...",".w..gyyg..w."]
        }
    }
}

struct BaitTimer: Codable {
    let kind: Bait
    let end: Date

    func remaining(_ now: Date) -> String {
        let minutes = Int(ceil(max(0, end.timeIntervalSince(now)) / 60))
        return String(format: "%dh %02dm", minutes / 60, minutes % 60)
    }
}

enum Grade: Int, CaseIterable {
    case common, uncommon, rare, epic, legendary
    var name: String { ["Common", "Uncommon", "Rare", "Epic", "Legendary"][rawValue] }
    var color: Int { [0xcee5e7, 0x75efae, 0x69caff, 0xe1a1ff, 0xffca54][rawValue] }
    static let costumeGoals = [25, 18, 12, 6, 3]
    var costumeGoal: Int { Self.costumeGoals[rawValue] }
    var base: Int { [12, 25, 55, 130, 320][rawValue] }

    static func roll(_ ticket: Int, current: FishingCurrent = .calm, bait: Bait? = nil) -> Grade {
        var remaining = ticket
        for (grade, weight) in zip(allCases, current.odds(with: bait)) {
            remaining -= weight * 10
            if remaining < 0 { return grade }
        }
        preconditionFailure("Encounter tickets must be in 0..<1000")
    }
}

enum FishingCurrent: Int, CaseIterable, Codable {
    case calm, brisk, wild

    var name: String { ["Calm", "Brisk", "Wild"][rawValue] }
    func odds(with bait: Bait?) -> [Int] {
        guard let b = bait?.offer else { return odds }
        let base = odds
        return [base[0] - b.rare - b.epic - b.legendary, base[1], base[2] + b.rare,
                base[3] + b.epic, base[4] + b.legendary]
    }
    var odds: [Int] {
        switch self {
        case .calm: return [52, 28, 14, 5, 1]
        case .brisk: return [45, 28, 18, 7, 2]
        case .wild: return [38, 28, 21, 10, 3]
        }
    }
    var rank: Int { [1, 4, 10][rawValue] }
    var catches: Int { [0, 20, 75][rawValue] }
    var speedPercent: Int { rawValue * 5 }
    var speed: Double { 1 + Double(speedPercent) / 100 }
    var extraPoints: Int { rawValue * 15 }

    func unlocked(in save: Save) -> Bool {
        save.currentRank.rank >= rank || save.total >= catches
    }
}

struct Species {
    let name: String
    let length: ClosedRange<Int>
    let fact: String
    let sprite: Int
    let tide: Tide
    let grade: Grade
    var poolIndex: Int { Self.catalog[tide.rawValue].firstIndex { $0.sprite == sprite }! }
    var crop: CGRect {
        CGRect(x: sprite % 7 * 204, y: sprite / 7 * 132, width: 204, height: 132)
    }

    init(_ sprite: Int, _ name: String, _ cm: ClosedRange<Int>, _ fact: String, _ tide: Tide? = nil, _ grade: Grade? = nil) {
        self.tide = tide ?? Tide(rawValue: sprite / 35)!
        self.grade = grade ?? Grade(rawValue: sprite % 35 / Self.perGrade)!
        self.sprite = sprite
        self.name = name
        length = cm
        self.fact = fact
    }

    static let perGrade = 7
    static let count = catalog.reduce(0) { $0 + $1.count }
    static let original: [[Species]] = [
        [
            Species(0, "Golden Shiner", 4...13, "Golden shiners scatter eggs among plants."),
            Species(1, "European Perch", 12...36, "A perch has spines in its first dorsal fin."),
            Species(2, "Clownfish", 4...13, "Clownfish shelter among anemone tentacles."),
            Species(3, "Sea Star", 5...30, "Tiny tube feet help sea stars move."),
            Species(4, "Hermit Crab", 2...15, "A growing hermit crab needs a bigger shell."),
            Species(5, "Cleaner Shrimp", 3...9, "Cleaner shrimp pick parasites off reef fish."),
            Species(6, "Squirrelfish", 12...33, "Big eyes help squirrelfish hunt at night."),
            Species(7, "Koi", 23...61, "Koi are ornamental varieties of carp."),
            Species(8, "Pea Puffer", 1...3, "Pea puffers live in freshwater in India."),
            Species(9, "Butterflyfish", 6...20, "A false eyespot can confuse a predator."),
            Species(10, "Blue Tang", 8...31, "Blue tangs have a sharp spine by the tail."),
            Species(11, "Seahorse", 4...25, "Male seahorses carry the developing young."),
            Species(12, "Sea Nettle", 8...48, "Sea nettles trail tentacles that sting prey."),
            Species(13, "Blue Crab", 6...23, "Its back legs work like swimming paddles."),
            Species(14, "Ribbon Eel", 42...114, "Ribbon eels often peek out of burrows."),
            Species(15, "Bluespotted Ray", 35...95, "A ray's eyes sit on top of its body."),
            Species(16, "Lionfish", 15...44, "Lionfish carry venom in their spines."),
            Species(17, "Parrotfish", 15...85, "Some beach sand comes from parrotfish poop."),
            Species(18, "Reef Octopus", 12...95, "An octopus has three hearts."),
            Species(19, "Lobster", 15...64, "Lobsters shed their shells to grow."),
            Species(20, "Boxfish", 5...41, "Bony plates form a box around its body."),
            Species(21, "Sailfish", 80...215, "A sailfish can fold its sail into a groove."),
            Species(22, "Triggerfish", 14...51, "It can lock a spine upright to wedge into rocks."),
            Species(23, "Green Turtle", 45...127, "Many females return to their birth beach."),
            Species(24, "Giant Clam", 40...120, "Algae in its tissues make food from sunlight."),
            Species(25, "Mandarinfish", 3...7, "Mandarinfish produce their own blue pigment."),
            Species(26, "Moorish Idol", 9...23, "Its long white streamer is part of a fin."),
            Species(27, "Cuttlefish", 10...48, "A cuttlebone helps control buoyancy."),
            Species(28, "Sperm Whale", 750...1700, "Sperm whales hunt squid on deep dives."),
            Species(29, "Angelfish", 6...18, "Angelfish use tall fins to steer among plants."),
            Species(30, "Blue-ringed Octopus", 6...20, "Its bright blue rings flash as a warning."),
            Species(31, "Mantis Shrimp", 5...30, "Some mantis shrimp smash shells with a punch."),
            Species(32, "Whale Shark", 300...1350, "The biggest fish eats tiny drifting animals."),
            Species(33, "Leafy Seadragon", 17...35, "Its leafy frills help it hide in seaweed."),
            Species(34, "Pearl Oyster", 8...25, "Layers of nacre give pearls their shimmer.")
        ],
        [
            Species(35, "Rainbow Darter", 6...17, "Many darters rest on the streambed."),
            Species(36, "Northern Puffer", 8...23, "Pufferfish have four fused tooth plates."),
            Species(37, "Sardine", 8...26, "A school can turn almost as one."),
            Species(38, "Mackerel", 15...48, "Dark wavy bars help break up its outline."),
            Species(39, "Goldfish", 4...33, "Goldfish can remember things for months."),
            Species(40, "Guppy", 2...6, "Guppies give birth to live young."),
            Species(41, "Catfish", 15...105, "Catfish can taste with their whiskers."),
            Species(42, "Yellow Perch", 18...50, "Perch use their stripes to blend into weeds."),
            Species(43, "Tench", 21...57, "Tench forage for food on the bottom."),
            Species(44, "Salmon", 35...99, "Many salmon follow scents to their home river."),
            Species(45, "Rainbow Trout", 18...74, "Steelhead are rainbow trout that go to sea."),
            Species(46, "Largemouth Bass", 12...62, "A bass can suck prey into its mouth."),
            Species(47, "Northern Pike", 28...125, "Pike ambush prey from underwater plants."),
            Species(48, "Swordtail", 5...15, "The male's sword is an extension of his tail fin."),
            Species(49, "Blue Shark", 67...153, "Sharks sense tiny electric fields from prey."),
            Species(50, "Striped Marlin", 73...174, "Striped marlin can flash bright blue bars."),
            Species(51, "White Sturgeon", 80...410, "Rows of bony shields protect its body."),
            Species(52, "Piranha", 14...35, "Some piranhas eat seeds and fruit."),
            Species(53, "Flying Fish", 15...41, "Flying fish glide above waves on spread fins."),
            Species(54, "Mahi-mahi", 50...178, "Mahi-mahi is also called dolphinfish."),
            Species(55, "Betta", 4...8, "Bettas can breathe air at the surface."),
            Species(56, "Southern Stingray", 80...218, "Stingrays often hide beneath sand."),
            Species(57, "Electric Eel", 84...196, "Electric eels are a kind of knifefish."),
            Species(58, "Bottlenose Dolphin", 170...390, "Dolphins use clicks to locate prey by sound."),
            Species(59, "Blacktip Reef Shark", 70...190, "Young blacktips often live in shallow lagoons."),
            Species(60, "Bluefin Tuna", 80...305, "Bluefin keep parts of their bodies warm."),
            Species(61, "King Crab", 35...160, "King crabs are close relatives of hermit crabs."),
            Species(62, "Harbor Seal", 96...182, "Whiskers help seals follow a fish's wake."),
            Species(63, "Blue Marlin", 227...491, "Marlin can strike prey with their bills."),
            Species(64, "Tiger Shark", 200...490, "Young tiger sharks have dark vertical bars."),
            Species(65, "Beluga Whale", 250...500, "Beluga calves are born gray."),
            Species(66, "Sawfish", 140...535, "The saw detects electric signals from prey."),
            Species(67, "Hammerhead", 150...500, "Its wide head spaces its eyes far apart."),
            Species(68, "Manatee", 200...390, "New molars move forward as old teeth wear out."),
            Species(69, "Axolotl", 12...30, "Axolotls can regrow missing limbs.")
        ],
        [
            Species(70, "Common Shiner", 5...14, "Most minnows have teeth in their throats."),
            Species(71, "Pumpkinseed", 10...28, "A pumpkinseed is a type of sunfish."),
            Species(72, "Moon Jelly", 6...36, "A moon jelly has no brain or heart."),
            Species(73, "Hatchetfish", 3...12, "Belly lights help hide it from below."),
            Species(74, "Sea Urchin", 4...18, "Most urchins chew with five teeth."),
            Species(75, "Sea Cucumber", 8...45, "Sea cucumbers recycle nutrients in sand."),
            Species(76, "Flounder", 15...73, "One eye migrates as a flounder grows."),
            Species(77, "Black Seadevil", 5...18, "Female black seadevils carry a glowing lure."),
            Species(78, "American Eel", 36...89, "Young true eels are flat and transparent."),
            Species(79, "Footballfish", 8...37, "A female uses her lure to bring prey close."),
            Species(80, "Blobfish", 15...32, "At depth a blobfish keeps a fuller shape."),
            Species(81, "Spotted Moray", 42...155, "Morays have a second pair of jaws in the throat."),
            Species(82, "Horseshoe Crab", 18...60, "Its blood looks blue because it uses copper."),
            Species(83, "Scorpionfish", 12...44, "Scorpionfish can look just like rocks."),
            Species(84, "Porcupinefish", 18...47, "Its spines stand up when it inflates."),
            Species(85, "Discus", 8...20, "Discus fry feed on mucus from their parents."),
            Species(86, "Dumbo Octopus", 12...42, "Its ear-like flaps are swimming fins."),
            Species(87, "Viperfish", 12...33, "Long fangs fit outside its closed mouth."),
            Species(88, "Vampire Squid", 10...30, "It gathers drifting debris called marine snow."),
            Species(89, "Great White Shark", 270...610, "Its pale belly blends with sunlight from below."),
            Species(90, "Blue Sea Slug", 2...7, "Sea slugs can smell with paired rhinophores."),
            Species(91, "Orca", 210...525, "Orcas are the largest members of the dolphin family."),
            Species(92, "Manta Ray", 97...241, "Manta rays feed on tiny drifting animals."),
            Species(93, "Barreleye", 8...16, "Its eyes turn inside a transparent head."),
            Species(94, "Gulper Eel", 35...92, "Its enormous jaws unfold like an umbrella."),
            Species(95, "Ocean Sunfish", 90...310, "A rudder-like fin replaces a typical tail."),
            Species(96, "Eagle Ray", 75...290, "Flat teeth crush the shells of its prey."),
            Species(97, "Nautilus", 9...25, "Gas-filled chambers help it stay afloat."),
            Species(98, "Sea Bunny", 1...3, "The ears of this sea slug help it smell."),
            Species(99, "Humpback Whale", 701...1600, "Humpback whales can sing long, complex songs."),
            Species(100, "Giant Squid", 330...1280, "Its eyes can be as big as dinner plates."),
            Species(101, "Goblin Shark", 210...430, "Its jaws shoot forward to capture prey."),
            Species(102, "Oarfish", 210...790, "Oarfish can swim upright with heads up."),
            Species(103, "Narwhal", 300...540, "The tusk is a long spiral tooth."),
            Species(104, "Coelacanth", 75...190, "Its paired fins move a bit like walking legs.")
        ]
    ]
    static let additions = [
        Species(105, "Royal Gramma", 3...8, "It swims upside down beneath reef ledges.", .morning, .rare)
    ]
    static let atlasCount = original.joined().count
    static let byID = Array(original.joined()) + additions
    static let catalog = Tide.allCases.map { tide in byID.filter { $0.tide == tide } }
    static let slots = catalog.map { pool in
        Grade.allCases.map { grade in pool.indices.filter { pool[$0].grade == grade } }
    }
}

struct Catch {
    let tide: Tide
    let index: Int
    let mm: Int
    var species: Species { Species.catalog[tide.rawValue][index] }
    var grade: Grade { species.grade }
    var fraction: Double {
        let range = species.length
        return (Double(mm) / 10 - Double(range.lowerBound)) / Double(range.upperBound - range.lowerBound)
    }
    // Game balance values in grams at the top of each length range, in sprite order.
    static let weightScale = [
        25, 720, 45, 450, 180, 9, 540,
        3700, 1, 190, 550, 35, 2800, 800,
        650, 3000, 1350, 8500, 4000, 6200, 1700,
        42000, 2200, 160000, 180000, 6, 300, 2600,
        42000000, 145, 65, 550, 16000000, 180, 920,
        42, 320, 140, 1050, 950, 3, 14000,
        1700, 3400, 11500, 5200, 4700, 15500, 35,
        21000, 30000, 370000, 1100, 590, 38000, 9,
        85000, 19000, 460000, 67000, 560000, 8500, 135000,
        720000, 820000, 1550000, 520000, 440000, 1160000, 220,
        30, 370, 1550, 16, 580, 1150, 4100,
        250, 1900, 2100, 1400, 12500, 4500, 1550,
        3100, 310, 1700, 150, 420, 2070000, 6,
        2800000, 310000, 70, 1200, 2450000, 125000, 1250,
        2, 36000000, 390000, 195000, 220000, 1370000, 89000,
        9
    ]

    func gameWeightMG(condition: Double) -> Int {
        let ratio = Double(mm) / Double(species.length.upperBound * 10)
        return max(1, Int((Double(Self.weightScale[species.sprite]) * 1000 * pow(ratio, 3) * condition).rounded()))
    }

    var payout: Int { Int((Double(grade.base) * (0.7 + 0.95 * fraction)).rounded()) }

    static func roll(tide: Tide, avoiding: Set<String> = [], current: FishingCurrent = .calm, bait: Bait? = nil) -> Catch {
        let grade = Grade.roll(Int.random(in: 0..<1000), current: current, bait: bait)
        let pool = Species.slots[tide.rawValue][grade.rawValue]
        let undiscovered = pool.filter { !avoiding.contains(Species.catalog[tide.rawValue][$0].name) }
        let index = undiscovered.randomElement() ?? pool.randomElement()!
        let range = Species.catalog[tide.rawValue][index].length
        let mm = Int.random(in: (range.lowerBound * 10)...(range.upperBound * 10))
        return Catch(tide: tide, index: index, mm: mm)
    }
}

func sizeLabel(_ mm: Int) -> String { "\(mm / 10).\(mm % 10) cm" }

func weightLabel(_ mg: Int) -> String {
    if mg < 1000 { return "\(mg) mg" }
    if mg < 1000000 { return String(format: "%.1f g", Double(mg) / 1000) }
    return String(format: "%.2f kg", Double(mg) / 1000000)
}

struct Landing: Codable {
    var cove: Int?
    var weightMG: Int?
    var costume: Bool?
    let date: Date
    let mm: Int
}

struct Record: Codable {
    var wearing: Bool?
    var history: [Landing]?
    var undated: Int { number - (history?.count ?? 0) }
    var number = 0
    var best = 0
}

enum RecordSort: String, CaseIterable {
    case count = "Most caught", length = "Longest", weight = "Heaviest"
}

struct SpeciesRecord {
    let fish: Species
    let grade: Grade
    let count: Int
    let length: Int
    let weight: Int?

    func value(_ sort: RecordSort) -> Int {
        switch sort {
        case .count: return count
        case .length: return length
        case .weight: return weight ?? 0
        }
    }
}

struct Angler: Codable {
    var rank = 1
    var progress = 0
    var modes: Set<String> = []
    private var stage: Int { (rank - 1) % 5 }
    private var cycle: Int { min(4, (rank - 1) / 5) }
    var goal: Int { [ReelGame.allCases.count, 2 + cycle, 2 + cycle, 1 + cycle, 3 + cycle][stage] }
    var reward: Int { 35 + 5 * min(rank, 25) }
    var objective: String {
        if stage == 0 && modes.count >= 2 {
            let left = ReelGame.allCases.filter { !modes.contains($0.rawValue) }
            return "Win " + left.map(\.rawValue).joined(separator: " + ")
        }
        return ["Win all four games", "Land Uncommon or better", "Win without a miss",
         "Score \(350 + cycle * 20)+ in one game", "Catch upper-half sizes"][stage]
    }

    mutating func record(_ game: Fight) -> Int {
        guard game.finished, game.won, !game.practice else { return 0 }
        switch stage {
        case 0:
            modes.insert(game.mode.rawValue)
            progress = modes.count
        case 1: if game.tier >= 1 { progress += 1 }
        case 2: if game.clean { progress += 1 }
        case 3: if game.points >= 350 + cycle * 20 { progress += 1 }
        default: if game.fish.fraction >= 0.5 { progress += 1 }
        }
        guard progress >= goal else { return 0 }
        let bonus = reward
        rank += 1
        progress = 0
        modes.removeAll()
        return bonus
    }
}

struct RoundResult {
    var costume = false
    var anglerCat = false
    var newBest = false
    var base = 0
    var scoreBonus = 0
    var rankBonus = 0
    var total: Int { base + scoreBonus + rankBonus }
}

enum ShopTab: String, CaseIterable {
    case rods = "Rods", floats = "Floats", decor = "Decor", scenes = "Scenes"
    var items: [ShopItem] {
        switch self {
        case .rods: return [.bamboo, .willow, .starfall, .tempo, .trawler, .foam, .bounty, .scout]
        case .floats: return [.cherry, .mint, .honey]
        case .decor: return [.fan, .anchor, .pearl, .lantern, .quartz, .wreck, .chest, .pagoda]
        case .scenes: return [.reef, .kelp, .cavern, .temple]
        }
    }
}

enum ShopItem: Int, CaseIterable {
    // IDs are stored in existing saves, including floats 3...5.
    case bamboo = 0, willow, starfall, cherry, mint, honey
    case tempo = 6, trawler, foam, bounty, scout
    case fan = 20, anchor, pearl, lantern, quartz, wreck, chest, pagoda
    case reef = 40, kelp, cavern, temple

    var tab: ShopTab { ShopTab.allCases.first { $0.items.contains(self) }! }

    var info: (name: String, price: Int, tint: Int, detail: String) {
        switch self {
        case .bamboo: return ("Bamboo", 0, 0xdf9855, "Original rod. No assists.")
        case .willow: return ("Willow", 90, 0x73e1b7, "Wider targets in all four games.")
        case .starfall: return ("Starfall", 360, 0xbe96ff, "Twice the assists of Willow.")
        case .cherry: return ("Cherry", 0, 0xff5843, "A scarlet cherry with a leafy stem.")
        case .mint: return ("Mint", 45, 0x42edab, "A sea-glass pearl on a lily pad.")
        case .honey: return ("Honey", 155, 0xffbf26, "A little striped bee with glass wings.")
        case .tempo: return ("Tempo", 480, 0x66dcff, "20% slower rings and reel arrow.")
        case .trawler: return ("Trawler", 520, 0xfb826f, "Adds 14 px to the Fish Chase radius.")
        case .foam: return ("Foam", 560, 0x88f7eb, "Bubbles last 0.34s longer. Extra 0.1s for a perfect pop.")
        case .bounty: return ("Bounty", 950, 0xffcb60, "Raises fish value by 15% before score bonuses.")
        case .scout: return ("Scout", 1450, 0xe2ff8d, "Finds an unseen species in the rolled tier when available.")
        case .fan: return ("Sea fan", 65, 0xff8278, "Coral branches")
        case .anchor: return ("Anchor", 105, 0x91c7e0, "Salvaged iron")
        case .pearl: return ("Pearl", 165, 0xffcada, "A gleaming pearl")
        case .lantern: return ("Lantern", 230, 0xffb666, "A warm beacon")
        case .quartz: return ("Quartz", 290, 0xcc9aff, "Amethyst spires")
        case .wreck: return ("Shipwreck", 380, 0xf5985c, "A lost sailboat")
        case .chest: return ("Treasure", 450, 0xffdd52, "Sunken gold")
        case .pagoda: return ("Pagoda", 640, 0xe35e74, "A submerged shrine")
        case .reef: return ("Coral Reef", 0, 0x56deef, "Your original reef")
        case .kelp: return ("Kelp Forest", 260, 0x7be694, "Sunlit emerald water")
        case .cavern: return ("Crystal Cave", 520, 0xc894ff, "Glowing amethyst")
        case .temple: return ("Lost Temple", 880, 0xffd183, "Ruins at midnight")
        }
    }

    var assist: Double { self == .starfall ? 2 : (self == .willow ? 1 : 0) }
}

struct DecorPlacement: Codable, Equatable {
    let x: CGFloat
    let bottom: CGFloat
    let size: CGFloat

    init(_ x: CGFloat, _ bottom: CGFloat, _ size: CGFloat) {
        self.size = min(152, max(32, size))
        self.x = min(556 - self.size / 2, max(4 + self.size / 2, x))
        self.bottom = min(256, max(54 + self.size, bottom))
    }

    var frame: CGRect { CGRect(x: x - size / 2, y: bottom - size, width: size, height: size) }

    func resized(by delta: CGFloat) -> Self { Self(x, bottom, size + delta) }

    static func initial(_ item: ShopItem) -> Self {
        switch item {
        case .fan: return Self(53, 217, 96)
        case .anchor: return Self(442, 246, 68)
        case .pearl: return Self(141, 251, 54)
        case .lantern: return Self(88, 243, 57)
        case .quartz: return Self(508, 206, 88)
        case .wreck: return Self(208, 256, 94)
        case .chest: return Self(320, 252, 65)
        case .pagoda: return Self(381, 247, 92)
        default: preconditionFailure("Only tank decorations have a position")
        }
    }
}

extension Tide {
    var bossKey: String { "deskpond.boss.v1.\(rawValue)" }
    var bossName: String { ["Kraken", "Megalodon", "Leviathan"][rawValue] }
}

struct BossStock {
    private let wins: [Int]
    init(store: UserDefaults = .standard) {
        wins = Tide.allCases.map { store.integer(forKey: $0.bossKey) }
    }
    func count(_ tide: Tide) -> Int { wins[tide.rawValue] }
    func visible(_ tide: Tide, _ save: Save) -> Bool {
        count(tide) == 5 && save.hiddenBosses?.contains(tide.rawValue) != true
    }
    func toggle(_ tide: Tide, in save: inout Save) {
        guard count(tide) == 5 else { return }
        var hidden = save.hiddenBosses ?? []
        if !hidden.insert(tide.rawValue).inserted { hidden.remove(tide.rawValue) }
        save.hiddenBosses = hidden
    }
}

enum DashboardTheme: String, CaseIterable, Codable {
    case cabin = "Cabin", sakura = "Sakura", aurora = "Aurora"
}

enum LakeFrame: String, Codable, CaseIterable {
    case classic = "Classic", reeds = "Lilies", blossom = "Sakura", night = "Starlight"
    var price: Int {
        switch self {
        case .classic: return 0
        case .reeds: return 120
        case .blossom: return 220
        case .night: return 320
        }
    }
}

struct Save: Codable {
    private var baitTimer: BaitTimer?

    func bait(at now: Date) -> BaitTimer? {
        guard let baitTimer, now < baitTimer.end else { return nil }
        return baitTimer
    }

    mutating func buyBait(_ kind: Bait, at now: Date) -> Bool {
        guard bait(at: now) == nil, coins >= kind.offer.price else { return false }
        coins -= kind.offer.price
        baitTimer = BaitTimer(kind: kind, end: now.addingTimeInterval(Double(kind.offer.hours * 3600)))
        return true
    }

    var hiddenBosses: Set<Int>?
    var pierStyle: PierStyle?
    var dashboardTheme: DashboardTheme?
    var lakeFrame: LakeFrame?
    var ownedFrames: Set<LakeFrame>?

    func hasFrame(_ frame: LakeFrame) -> Bool {
        frame == .classic || ownedFrames?.contains(frame) == true || lakeFrame == frame
    }
    mutating func wearFrame(_ frame: LakeFrame) -> Bool {
        if !hasFrame(frame) {
            guard coins >= frame.price else { return false }
            coins -= frame.price
            ownedFrames = (ownedFrames ?? []).union([frame])
        }
        lakeFrame = frame
        return true
    }
    var ordinaryRipples: Int?
    private var referralRewards: Set<UUID>?

    mutating func claimReferrals(_ receipts: [UUID]) -> Int {
        let fresh = Set(receipts).subtracting(referralRewards ?? [])
        guard !fresh.isEmpty else { return 0 }
        referralRewards = (referralRewards ?? []).union(fresh)
        let bonus = 100 * fresh.count
        coins += bonus
        return bonus
    }

    var layouts: [Int: [Int: DecorPlacement]]?

    func layout(for scene: ShopItem) -> [Int: DecorPlacement] { layouts?[scene.rawValue] ?? [:] }

    mutating func place(_ item: ShopItem, at position: DecorPlacement) {
        if layouts == nil { layouts = [:] }
        let key = scene.rawValue
        layouts?[key, default: [:]][item.rawValue] = position
    }

    var backdrop: Int?
    var decorations: [Int]?
    var activeRod: ShopItem { ShopItem(rawValue: rod) ?? .bamboo }
    var activeFloat: ShopItem { ShopItem(rawValue: float + 3) ?? .cherry }
    var scene: ShopItem { ShopTab.scenes.items.first { $0.rawValue == backdrop } ?? .reef }
    var ornaments: [ShopItem] { ShopTab.decor.items.filter { decorations?.contains($0.rawValue) == true } }

    func owns(_ item: ShopItem) -> Bool { item.info.price == 0 || owned.contains(item.rawValue) }

    func equipped(_ item: ShopItem) -> Bool {
        switch item.tab {
        case .rods: return item == activeRod
        case .floats: return item == activeFloat
        case .scenes: return item == scene
        case .decor: return ornaments.contains(item)
        }
    }

    private var bestScores: [String: Int]?

    private func scoreKey(_ mode: ReelGame, _ grade: Grade, practice: Bool) -> String {
        "\(practice ? "practice" : "fishing").\(mode.rawValue).\(grade.rawValue)"
    }

    func best(_ mode: ReelGame, _ grade: Grade, practice: Bool) -> Int? {
        bestScores?[scoreKey(mode, grade, practice: practice)]
    }

    var lineup: [Int]?
    var theme: Int?
    private var selectedCurrent: FishingCurrent?
    var current: FishingCurrent {
        guard let choice = selectedCurrent, choice.unlocked(in: self) else { return .calm }
        return choice
    }

    mutating func select(_ choice: FishingCurrent) {
        if choice.unlocked(in: self) { selectedCurrent = choice }
    }

    var angler: Angler?
    var currentRank: Angler { angler ?? Angler() }
    var collected: [Species] { Species.catalog.flatMap { $0 }.filter { book[$0.name] != nil } }

    var anglerCat: Bool?
    var catUnlockedAt: Date?
    var costumeCount: Int { book.values.filter { $0.wearing != nil }.count }
    func dressed(_ species: Species) -> Bool { book[species.name]?.wearing == true }

    mutating func complete(_ game: Fight, roll: (Int) -> Int = { Int.random(in: 0..<$0) }) -> RoundResult {
        var result = RoundResult()
        guard game.finished else { return result }
        let key = scoreKey(game.mode, game.fish.grade, practice: game.practice)
        if game.points > (bestScores?[key] ?? -1) {
            if bestScores == nil { bestScores = [:] }
            bestScores?[key] = game.points
            result.newBest = game.points > 0
        }
        guard game.won, !game.practice else { return result }
        result.base = game.fish.payout
        if game.pole == .bounty { result.base += (result.base * 15 + 50) / 100 }
        result.scoreBonus = (result.base * game.bonusPercent + 50) / 100
        result.anglerCat = anglerCat == nil && roll(1000) == 0
        let date = Date()
        if result.anglerCat { anglerCat = true; catUnlockedAt = date }
        result.costume = land(game.fish, value: result.base, date: date)
        if daily?.leaving == false {
            var event = DailyCatch(game.fish,date:date)
            if daily?.weights == true { event.mg = book[game.fish.species.name]?.history?.last?.weightMG }
            daily?.waiting.append(event)
        }
        var player = currentRank
        result.rankBonus = player.record(game)
        angler = player
        coins += result.scoreBonus + result.rankBonus
        return result
    }

    var aquariumMusic: Bool?
    var muteMusic: Bool?
    var muteEffects: Bool?
    var musicVolume: Int?
    var effectsVolume: Int?

    enum Channel {
        case music, effects
        var title: String { self == .music ? "Music" : "Effects" }
    }

    func level(_ channel: Channel) -> Int {
        min(100, max(0, (channel == .music ? musicVolume : effectsVolume) ?? 60))
    }

    func silent(_ channel: Channel) -> Bool {
        level(channel) == 0 || (channel == .music ? muteMusic : muteEffects) == true
    }

    func gain(_ channel: Channel) -> Float {
        silent(channel) ? 0 : Float(level(channel)) / 60
    }

    mutating func setVolume(_ channel: Channel, _ percent: Int) {
        let value = min(100, max(0, percent))
        switch channel {
        case .music: musicVolume = value; muteMusic = false
        case .effects: effectsVolume = value; muteEffects = false
        }
    }

    mutating func toggleMute(_ channel: Channel) {
        if level(channel) == 0 { setVolume(channel, 60); return }
        if channel == .music { muteMusic = muteMusic != true }
        else { muteEffects = muteEffects != true }
    }
    var coins = 0
    var daily: DailyProfile?
    var book: [String: Record] = [:]
    var rod = 0
    var float = 0
    var owned = [0, 3]
    var paused = false
    var quiet = false
    var pace = 1
    var firstRippleShown: Bool?
    var needsFirstRipple: Bool { book.isEmpty && firstRippleShown != true }
    func firstRippleDelay(at date: Date) -> TimeInterval? {
        needsFirstRipple && allows(date) ? 8 : nil
    }
    func records(on day: Date?, sortedBy sort: RecordSort) -> [SpeciesRecord] {
        let interval = day.flatMap { Calendar.current.dateInterval(of: .day, for: $0) }
        var rows: [SpeciesRecord] = []
        for pool in Species.catalog {
            for fish in pool {
                guard let record = book[fish.name] else { continue }
                var count = interval == nil ? record.number : 0
                var length = interval == nil ? record.best : 0
                var weight: Int?
                for catchLog in record.history ?? [] {
                    if let interval {
                        guard catchLog.date >= interval.start, catchLog.date < interval.end else { continue }
                        count += 1
                        length = max(length, catchLog.mm)
                    }
                    if let mg = catchLog.weightMG { weight = max(weight ?? 0, mg) }
                }
                guard count > 0 else { continue }
                rows.append(SpeciesRecord(fish: fish, grade: fish.grade,
                                          count: count, length: length, weight: weight))
            }
        }
        return rows.sorted {
            let a = $0.value(sort), b = $1.value(sort)
            return a == b ? $0.fish.name < $1.fish.name : a > b
        }
    }

    var total: Int { book.values.reduce(0) { $0 + $1.number } }

    static let rates: [(label: String, window: String, seconds: ClosedRange<Double>)] = [
        ("15 min", "Random, 5 to 15 minutes", 300...900),
        ("30 min", "Random, 15 to 30 minutes", 900...1800),
        ("1 hour", "Random, 30 to 60 minutes", 1800...3600),
    ]
    static let key = "fishing-v1"

    static func load(from store: UserDefaults, version: String) throws -> Save {
        guard store.object(forKey: key) != nil else {
            guard store.object(forKey: key + ".backup") == nil else { throw CocoaError(.fileReadCorruptFile) }
            return Save()
        }
        guard let data = store.data(forKey: key) else { throw CocoaError(.fileReadCorruptFile) }
        var save = try JSONDecoder().decode(Save.self, from: data)
        if store.string(forKey: key + ".version") != version {
            store.set(data, forKey: key + ".backup")
            store.set(version, forKey: key + ".version")
        }
        if !rates.indices.contains(save.pace) { save.pace = 1 }
        save.updateNames()
        for fish in Species.byID {
            guard let record = save.book[fish.name], record.wearing == nil,
                  record.number >= fish.grade.costumeGoal else { continue }
            save.book[fish.name]?.wearing = false
        }
        return save
    }

    mutating func updateNames() {
        let names = [
            "Honey Minnow": "Golden Shiner",
            "Reed Perch": "European Perch",
            "Apricot Koi": "Koi",
            "Cloud Ray": "Bluespotted Ray",
            "Sun Sail": "Sailfish",
            "Rosefin Shark": "Triggerfish",
            "Dawn Leviathan": "Sperm Whale",
            "Imperial Koi": "Angelfish",
            "Brook Darter": "Rainbow Darter",
            "Sand Puffer": "Northern Puffer",
            "Tiger Perch": "Yellow Perch",
            "Moss Koi": "Tench",
            "Glass Shark": "Blue Shark",
            "Parrot Sail": "Striped Marlin",
            "Ember Ray": "Southern Stingray",
            "Twinbolt Eel": "Electric Eel",
            "Solar Marlin": "Blue Marlin",
            "Jade Titan": "Tiger Shark",
            "Moon Minnow": "Common Shiner",
            "Plum Perch": "Pumpkinseed",
            "Lantern Jaw": "Black Seadevil",
            "Janus Eel": "American Eel",
            "Luna Puffer": "Porcupinefish",
            "Ghost Koi": "Discus",
            "Velvet Orca": "Orca",
            "Starry Ray": "Manta Ray",
            "Abyss Crown": "Sea Bunny",
            "Astral Whale": "Humpback Whale"
        ]
        for (old, new) in names {
            guard var record = book.removeValue(forKey: old) else { continue }
            if let existing = book[new] {
                record.wearing = existing.wearing ?? record.wearing
                record.number += existing.number
                record.best = max(record.best, existing.best)
                record.history = ((record.history ?? []) + (existing.history ?? [])).sorted { $0.date < $1.date }
            }
            book[new] = record
        }
    }

    func persist(to store: UserDefaults = .standard) {
        store.set(try! JSONEncoder().encode(self), forKey: Self.key)
    }

    @discardableResult
    mutating func land(_ fish: Catch, value: Int? = nil, date: Date = Date()) -> Bool {
        let name = fish.species.name
        var record = book[name] ?? Record()
        if record.history == nil { record.history = [] }
        record.number += 1
        let costume = record.wearing == nil && record.number >= fish.grade.costumeGoal
        if costume { record.wearing = true }
        let weight = fish.gameWeightMG(condition: Double.random(in: 0.86...1.14))
        var landing = Landing(weightMG: weight, costume: costume ? true : nil, date: date, mm: fish.mm)
        landing.cove = pierStyle?.cove ?? 0
        record.history?.append(landing)
        record.best = max(record.best, fish.mm)
        book[name] = record
        coins += value ?? fish.payout
        return costume
    }

    @discardableResult
    mutating func equip(_ index: Int) -> Bool {
        guard let item = ShopItem(rawValue: index) else { return false }
        if !owns(item) {
            let cost = item.info.price
            guard coins >= cost else { return false }
            coins -= cost
            owned.append(index)
        }
        switch item.tab {
        case .rods: rod = index
        case .floats: float = index - 3
        case .scenes: backdrop = index
        case .decor:
            var ids = decorations ?? []
            if let position = ids.firstIndex(of: index) { ids.remove(at: position) }
            else { ids.append(index) }
            decorations = ids
        }
        return true
    }

    func allows(_ date: Date) -> Bool {
        let calendar = Calendar.current
        let weekday = calendar.component(.weekday, from: date)
        let hour = calendar.component(.hour, from: date)
        return !paused && !(quiet && (2...6).contains(weekday) && (9..<16).contains(hour))
    }


    func waitTime() -> TimeInterval {
        Double.random(in: Self.rates[pace].seconds)
    }
}

enum ReelGame: String, CaseIterable {
    case rings = "Ring Timing", chase = "Fish Chase", bubbles = "Bubble Pop", dial = "Gold Dial"

    var timing: Bool { self == .rings || self == .dial }

    var next: ReelGame {
        let games = Self.allCases
        return games[(games.firstIndex(of: self)! + 1) % games.count]
    }

    var hint: String {
        switch self {
        case .rings: return "Match gold to the white line"
        case .bubbles: return "Pop fast for more points"
        case .dial: return "Tap on the white center line"
        case .chase: return "Keep your catch inside the ring"
        }
    }
}

struct ReelMix {
    private var bag: [ReelGame] = []
    private var last: ReelGame?

    mutating func next() -> ReelGame {
        if bag.isEmpty {
            repeat { bag = ReelGame.allCases.shuffled() } while bag.last == last
        }
        let mode = bag.removeLast()
        last = mode
        return mode
    }
}

struct Fight {
    static let size = CGSize(width: 408, height: 210)
    let fish: Catch
    let rod: Int
    var pole: ShopItem { ShopItem(rawValue: rod) ?? .bamboo }
    var mode: ReelGame = .chase
    var practice = false
    var current: FishingCurrent = .calm
    var hits = 0
    var misses = 0
    var elapsed = 0.0
    var feedback = ""
    var hit = false
    var bubbleX = Double.random(in: 80...328)
    var tier: Int { fish.grade.rawValue }
    static let attempts = 5
    var points = 0
    var bonusPercent: Int { points == 500 ? 100 : points / 10 }
    var lastPoints = 0
    var lastOffset: Double?
    var attempt: Int { hits + misses }
    var threshold: Int {
        let base = mode == .bubbles && fish.grade == .legendary ? 400 : [250, 325, 365, 395, 425][tier]
        return base + current.extraPoints
    }
    var timingRound: Int { max(0, attempt - (elapsed < 0 ? 1 : 0)) }
    var zoneAngle: Double { phase + Double(timingRound) * 2.4 }
    var direction: Double { tier >= 2 && timingRound % 2 == 1 ? -1 : 1 }
    // Keep the scored target still until the next spin starts.
    private var timingHits: Double { mode.timing ? Double(hits - (elapsed < 0 && hit ? 1 : 0)) : 0 }
    var timingWindow: Double { (4.9 + pole.assist * 0.6) * (1 - 0.10 * timingHits) }
    var timingGreat: Double { timingWindow * 0.52 }
    var timingPerfect: Double { 0.70 + pole.assist * 0.06 - 0.025 * timingHits }
    static let radiansPerOffset = Double.pi / 34
    var needleAngle: Double { zoneAngle - direction * (lastOffset ?? ringOffset) * Self.radiansPerOffset }
    var feedbackTime: Double { mode == .bubbles ? 0.34 : 0.55 }
    var beat: Double {
        let duration = [1.35, 1.04, 0.94, 0.85, 0.78][tier] - fish.fraction * 0.055
        let base = duration / (1 + 0.08 * timingHits)
        return (pole == .tempo ? base * 1.25 : base) / current.speed
    }
    var ringRadius: Double { 32 - 2.5 * timingHits }
    var ringSpeed: Double { 34 / beat }
    var ringOffset: Double { (beat - elapsed) * ringSpeed }
    var aligned: Bool { abs(ringOffset) <= timingPerfect }
    var lifetime: Double { ([1.40, 1.15, 1.02, 0.94, 0.86][tier] - fish.fraction * 0.05 + 0.085 * bubbleAssist) / current.speed }
    var bubbleAssist: Double { pole == .foam ? 4 : pole.assist }
    var bubbleRadius: Double { [31.0, 25, 22.5, 20, 18][tier] - fish.fraction + pole.assist * 2 }
    var bubbleRim: Double { bubbleRadius + 4 }
    var bubbleHitRadius: Double { bubbleRim + 1.5 }
    var tapTarget: CGPoint {
        if mode == .rings {
            let path = [0.0, -1.0, 0.75, -0.45, 1.0]
            let spread = tier == 0 ? 0.0 : 52 + Double(tier) * 15
            return CGPoint(x: 204 + path[min(timingRound, 4)] * spread * (phase < .pi ? 1 : -1), y: 104)
        }
        let t = max(0, elapsed) / lifetime
        return CGPoint(x: bubbleX + (7 + 3 * level) * sin((4 + 0.95 * level) * t), y: 130 - 51 * t)
    }
    var time = 0.0
    static let chaseDuration = 5.0
    var trackingTime = 0.0
    var phase = Double.random(in: 0..<(2 * .pi))
    var lure = CGPoint(x: 92, y: 106)
    var level: Double { Double(tier) + fish.fraction * 0.4 }
    var radius: Double { [44.0, 35, 32, 30, 28][tier] - 1.5 * fish.fraction + (pole == .trawler ? 14 : 4 * pole.assist) }
    var clean: Bool { mode == .chase ? trackingTime >= Self.chaseDuration - 0.35 : misses == 0 }
    var remaining: Double { max(0, Self.chaseDuration - time) }
    var target: CGPoint { position(at: time) }
    var facingRight: Bool { position(at: time + 0.04).x > target.x }
    var onTarget: Bool { hypot(lure.x - target.x, lure.y - target.y) <= radius }
    var finished: Bool {
        if mode == .chase { return remaining < 1e-8 }
        return elapsed >= 0 && attempt == Self.attempts
    }
    var won: Bool { finished && points >= threshold }

    func bubbleValue(at age: Double) -> Int {
        let perfect = 0.38 + bubbleAssist * 0.025
        let fraction = min(1, max(0, (age - perfect) / (lifetime - perfect)))
        return Int((100 - 70 * fraction).rounded())
    }

    mutating func tap(at point: CGPoint, displayedBubble: CGPoint? = nil, displayedAge: Double? = nil, displayedOffset: Double? = nil) {
        guard elapsed >= 0, !finished else { return }
        if mode == .chase { moveLure(to: point); return }
        if mode.timing {
            let offset = displayedOffset ?? ringOffset
            lastOffset = offset
            let distance = abs(offset)
            let grade: String
            if distance <= timingPerfect { (grade,lastPoints) = ("Perfect",100) }
            else if distance <= timingGreat { (grade,lastPoints) = ("Great",85) }
            else if distance <= timingWindow { (grade,lastPoints) = ("Okay",55) }
            else { (grade,lastPoints) = ("Miss",0) }
            score(lastPoints > 0, "\(grade)  +\(lastPoints)")
        } else {
            let center = displayedBubble ?? tapTarget
            let popped = hypot(point.x - center.x, point.y - center.y) <= bubbleHitRadius
            lastPoints = popped ? bubbleValue(at: displayedAge ?? elapsed) : 0
            score(popped, popped ? (lastPoints == 100 ? "Perfect  +100" : "Pop  +\(lastPoints)") : "Missed  +0")
        }
    }

    private mutating func score(_ hit: Bool, _ message: String) {
        if hit { hits += 1 } else { misses += 1 }
        points += lastPoints
        self.hit = hit
        feedback = message
        elapsed = -feedbackTime
    }

    private mutating func advanceTap(_ seconds: Double) {
        let resetting = elapsed < 0
        elapsed += seconds
        if resetting && elapsed >= 0 {
            lastOffset = nil
            if finished { return }
            if mode == .bubbles {
                let previous = bubbleX
                repeat { bubbleX = Double.random(in: 54...354) } while abs(previous - bubbleX) < 94
            }
        }
        if mode == .rings {
            if ringRadius + ringOffset < 9 { elapsed = 0 }
        } else if mode == .dial {
            elapsed = elapsed.truncatingRemainder(dividingBy: 2 * beat)
        } else if elapsed > lifetime {
            lastPoints = 0
            score(false, "Burst  +0")
        }
    }

    private func position(at elapsed: Double) -> CGPoint {
        let t = elapsed * current.speed * ([1.12, 1.46, 1.56, 1.63, 1.70][tier] + 0.075 * fish.fraction)
        let burst = tier == 0 ? 0.0 : (0.09 + 0.012 * Double(tier)) * sin(3.2 * t + phase)
        let sweep = t + phase + 0.16 * sin(t * 2.3 + phase) + burst
        let x = Self.size.width / 2 + 106 * sin(sweep) + 24 * sin(t * 1.75)
        let y = 106 + 29 * cos(t * 1.55 + phase) + 8 * sin(t * 3.1)
        return CGPoint(x: x, y: y)
    }

    mutating func moveLure(to point: CGPoint) {
        lure.x = min(Self.size.width - 38, max(38, point.x))
        lure.y = min(158, max(54, point.y))
    }

    mutating func tick(_ seconds: Double, held: Bool) {
        guard !finished else { return }
        if mode != .chase { advanceTap(seconds); return }
        let tracking = held && onTarget
        guard time > 0 || tracking else { return }
        let dt = min(seconds, remaining)
        if tracking { trackingTime += dt }
        time += dt
        points = Int((trackingTime * 100).rounded())
    }
}

func randomSpot(in area: CGRect, size: CGSize, pointer: CGPoint, avoiding window: CGRect?, tank: CGRect? = nil, widget: CGRect? = nil) -> CGPoint? {
    guard area.width >= size.width, area.height >= size.height else { return nil }
    for _ in 0..<48 {
        let x = CGFloat.random(in: area.minX...(area.maxX - size.width)).rounded()
        let y = CGFloat.random(in: area.minY...(area.maxY - size.height)).rounded()
        let frame = CGRect(origin: CGPoint(x: x, y: y), size: size)
        if frame.insetBy(dx: -80, dy: -80).contains(pointer) { continue }
        if let window, frame.intersects(window) { continue }
        if let tank, frame.intersects(tank) { continue }
        if let widget, frame.intersects(widget) { continue }
        return frame.origin
    }
    return nil
}

enum Weather: String, CaseIterable, Codable {
    case clear = "Clear", rain = "Rain", thunder = "Thunderstorm", mist = "Lake fog", snow = "Snow", stars = "Shooting stars"
}

enum Season: Int, CaseIterable {
    case winter, spring, summer, autumn
    init(month: Int) { self = Self.allCases[month % 12 / 3] }
}

enum LakeSection: String, CaseIterable {
    case scenery = "Scenery", weather = "Weather", pier = "Pier", furniture = "Furniture", boat = "Boat"

    var items: [LakeItemChoice] {
        switch self {
        case .scenery: return PierStyle.coves.indices.map(LakeItemChoice.scenery)
        case .weather: return [.weather(nil)] + Weather.allCases.map { .weather($0) }
        case .pier: return LakeItemChoice.decks
        case .furniture: return PierStyle.furniture.indices.map(LakeItemChoice.furniture)
        case .boat: return PierStyle.boats.indices.map(LakeItemChoice.boat)
        }
    }
}

enum LakeItemChoice: Equatable {
    case outfit(Int), pier(Int), scenery(Int), weather(Weather?), furniture(Int), boat(Int)

    var section: LakeSection? {
        switch self {
        case .outfit: return nil
        case .pier: return .pier
        case .scenery: return .scenery
        case .weather: return .weather
        case .furniture: return .furniture
        case .boat: return .boat
        }
    }

    func restriction(_ save: Save, _ tide: Tide) -> String? {
        switch self {
        case .scenery(let i) where save.license < i:
            return "\(save.total)/\(PierStyle.thresholds[i]) catches to unlock"
        case .weather(.stars) where tide != .night: return "Available at night · 6 PM"
        default: return nil
        }
    }

    static let outfits = PierStyle.outfits.indices.map(LakeItemChoice.outfit)
    static let piers = ["Timber","Bamboo","Shrine","Moonstone"]
    static let decks = piers.indices.map(LakeItemChoice.pier)

    var name: String {
        switch self {
        case .outfit(let i): return PierStyle.outfits[i]
        case .pier(let i): return Self.piers[i]
        case .scenery(let i): return PierStyle.coves[i]
        case .weather(let w): return w?.rawValue ?? "Automatic"
        case .furniture(let i): return PierStyle.furniture[i]
        case .boat(let i): return i == 0 ? "Open water" : PierStyle.boats[i]
        }
    }

    var price: Int {
        switch self {
        case .outfit(let i): return [0,90,140,0,0,0,180][i]
        case .pier(let i): return [0,120,220,320][i]
        default: return 0
        }
    }

    var reward: Tide? {
        if case .outfit(let i) = self { return Tide(rawValue:i-3) }
        return nil
    }

    func active(_ style: PierStyle) -> Bool {
        switch self {
        case .outfit(let i): return style.outfit == i
        case .pier(let i): return (style.pier ?? 0) == i
        case .scenery(let i): return style.cove == i
        case .weather(let w): return style.weather == w
        case .furniture(let i): return style.furniture == i
        case .boat(let i): return style.boat == i
        }
    }

    func owned(_ style: PierStyle, _ stock: BossStock) -> Bool {
        if let reward { return stock.count(reward) >= 5 }
        if active(style) { return true }
        switch self {
        case .outfit(let i): return price == 0 || style.wardrobe?.contains(i) == true
        case .pier(let i): return price == 0 || style.decks?.contains(i) == true
        default: return true
        }
    }

    func preview(_ style: inout PierStyle) {
        switch self {
        case .outfit(let i): style.outfit = i
        case .pier(let i): style.pier = i
        case .scenery(let i): style.cove = i
        case .weather(let w): style.weather = w
        case .furniture(let i): style.furniture = i
        case .boat(let i): style.boat = i
        }
    }
}

extension Save {
    mutating func equipLake(_ item: LakeItemChoice, stock: BossStock, at date: Date = Date()) -> Bool {
        guard item.restriction(self,Tide.at(date)) == nil else { return false }
        var style = pierStyle ?? PierStyle()
        guard !item.active(style) else { return false }
        if !item.owned(style,stock) {
            guard item.reward == nil, coins >= item.price else { return false }
            coins -= item.price
        }
        switch item {
        case .outfit(let i):
            style.wardrobe = (style.wardrobe ?? []).union([style.outfit,i])
        case .pier(let i):
            style.decks = (style.decks ?? []).union([style.pier ?? 0,i])
        default: break
        }
        item.preview(&style)
        pierStyle = style
        return true
    }
}

struct PierStyle: Codable {
    var pier: Int?
    var wardrobe: Set<Int>?
    var decks: Set<Int>?
    var weather: Weather?
    var cove = 0
    var outfit = 0
    var furniture = 0
    var boat = 0
    var bossGear = Set<Int>()
    var exhibit = 0

    static let coves = ["Pine lake","Beacon bay","Blossom inlet","Midnight trench"]
    static let licenses = ["Rookie","Skipper","Navigator","Master Angler"]
    static let thresholds = [0,10,35,75]
    static let outfits = ["Straw hat","Raincoat","Pajamas","Captain Ink","Shark hood","Tide crown","Goggles"]
    static let furniture = ["Classic","Garden","Reading nook","Lanterns"]
    static let boats = ["None","Sailboat","Fishing boat"]
    static let exhibits = ["None","Dawn garden","Reef arch","Moon crystals"]
    static let gear = ["Inkbrush rod","Shark tooth float","Storm lantern"]

    func sky(at date: Date, tide: Tide) -> Weather {
        if let weather { return weather == .stars && tide != .night ? .clear : weather }
        let block = Int(date.timeIntervalSince1970 / 1200)
        let n = (block &* 48271 &+ (block / 7) &* 251) % 101
        switch n {
        case 0..<7: return .thunder
        case 7..<23: return .rain
        case 23..<36: return .mist
        case 36..<58 where Season(month:Calendar.current.component(.month,from:date)) == .winter: return .snow
        case 58..<84 where tide == .night: return .stars
        default: return .clear
        }
    }
}

extension Save {
    var license: Int { PierStyle.thresholds.lastIndex(where: { total >= $0 }) ?? 0 }
    func exhibitCount(_ tide: Tide) -> Int {
        Species.catalog[tide.rawValue].filter { $0.grade == .common && book[$0.name] != nil }.count
    }
    mutating func bossRoll(_ roll: Int) -> Bool {
        let misses = ordinaryRipples ?? 0
        let hit = roll == 0 || misses >= 75
        ordinaryRipples = hit ? 0 : misses + 1
        return hit
    }
}

enum SizeMedal: String, CaseIterable {
    case bronze = "Bronze", silver = "Silver", gold = "Gold", platinum = "Platinum"
    init(_ species: Species, _ mm: Int) {
        let range = species.length
        let x = mm - range.lowerBound*10, span = (range.upperBound-range.lowerBound)*10
        self = x*100 >= span*95 ? .platinum : x*100 >= span*80 ? .gold : x*100 >= span*50 ? .silver : .bronze
    }
    var tint: Int {
        switch self {
        case .bronze: return 0xf1a571
        case .silver: return 0xd1def4
        case .gold: return 0xffcb60
        case .platinum: return 0x80fff5
        }
    }
}

extension Save {
    func speciesCaught(in range: DateInterval) -> Set<Int> {
        Set(collected.filter { species in
            book[species.name]?.history?.contains { $0.date >= range.start && $0.date < range.end } == true
        }.map(\.sprite))
    }

    func yearbook(at date: Date) -> [String] {
        let year = Calendar.current.component(.year,from:date)
        let interval = Calendar.current.dateInterval(of:.year,for:date)!
        var lengths = [(Species, Int, Int)]()
        var days = Set<Date>()
        var spots = [Int](repeating:0,count:PierStyle.coves.count)
        for fish in collected {
            let catches = book[fish.name]?.history?.filter { $0.date >= interval.start && $0.date < interval.end } ?? []
            if let best = catches.map(\.mm).max() {
                lengths.append((fish,catches.count,best))
                for catchLog in catches {
                    days.insert(Calendar.current.startOfDay(for:catchLog.date))
                    if let i=catchLog.cove, spots.indices.contains(i) {spots[i]+=1}
                }
            }
        }
        let count = lengths.reduce(0) { $0+$1.1 }
        var lines = ["Deskpond  /  \(year)", "\(days.count) \(days.count == 1 ? "day" : "days") fishing", "\(count) \(count == 1 ? "catch" : "catches") · \(lengths.count) species"]
        if let top = spots.max(),top>0,let first=spots.firstIndex(of:top) {
            lines.append("Favorite spot · "+PierStyle.coves[first])
        }
        if let record = lengths.max(by: {$0.2 < $1.2}) {
            lines.append("Longest · \(record.0.name) · \(sizeLabel(record.2))")
        }
        if let rare = lengths.max(by: {$0.0.grade.rawValue < $1.0.grade.rawValue}) {
            lines.append("Rarest tier · \(rare.0.name) · \(rare.0.grade.name)")
        }
        return lines
    }
}

struct TankPostcard: Codable {
    static let capacity = 6
    let version: Int
    let scene: Int
    let fish: [Int]
    let dressed: Set<Int>
    let residents: Set<Int>
    let cat: Bool
    let decor: [Int:DecorPlacement]
    let exhibit: Int
    let stormLight: Bool
    let week: Int
    let expedition: Set<Int>

    static func weekNumber(_ date: Date) -> Int {
        Int(floor((date.timeIntervalSince1970-345600)/604800))
    }

    init(_ save: Save, page: Int, bosses: BossStock, date: Date) {
        version = 1
        scene = save.scene.rawValue
        let caught = save.collected.map(\.sprite)
        let selected = save.lineup?.filter { caught.contains($0) } ?? caught
        let visible = Array(selected.dropFirst(page*Self.capacity).prefix(Self.capacity))
        fish = visible
        dressed = Set(save.collected.filter { visible.contains($0.sprite) && save.dressed($0) }.map(\.sprite))
        residents = Set(Tide.allCases.filter { bosses.visible($0,save) }.map(\.rawValue))
        cat = save.anglerCat == true
        let layout = save.layout(for:save.scene)
        decor = Dictionary(uniqueKeysWithValues:save.ornaments.map { ($0.rawValue,layout[$0.rawValue] ?? .initial($0)) })
        exhibit=save.pierStyle?.exhibit ?? 0
        stormLight=save.pierStyle?.bossGear.contains(2) == true
        week = Self.weekNumber(date)
        let start = Date(timeIntervalSince1970:Double(week)*604800+345600)
        expedition = save.speciesCaught(in: DateInterval(start:start,duration:604800))
    }

    func displayData() throws -> Data {
        var card = try JSONSerialization.jsonObject(with: JSONEncoder().encode(self)) as! [String:Any]
        card["week"] = 0
        card["expedition"] = [Int]()
        return try JSONSerialization.data(withJSONObject:card)
    }

    var valid: Bool {
        let ids = Set(Species.byID.map(\.sprite))
        return version==1 && PierStyle.exhibits.indices.contains(exhibit) && ShopTab.scenes.items.contains { $0.rawValue==scene }
          && fish.count<=Self.capacity && fish.count==Set(fish).count && Set(fish).isSubset(of:ids)
          && dressed.isSubset(of:fish) && residents.isSubset(of:0...2) && expedition.isSubset(of:ids)
          && decor.allSatisfy { key,p in
            ShopTab.decor.items.contains { $0.rawValue==key } && DecorPlacement(p.x,p.bottom,p.size)==p
          }
    }

    func goal(with guest: TankPostcard? = nil) -> String {
        let others = guest?.week == week ? guest?.expedition ?? [] : []
        let count = expedition.union(others).count
        return count>=10 ? "Expedition complete · \(count) species" : "Weekly expedition · \(count)/10 species"
    }
}
