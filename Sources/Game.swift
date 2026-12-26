import Foundation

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

enum Grade: Int, CaseIterable {
    case common, uncommon, rare, epic, legendary
    var name: String { ["Common", "Uncommon", "Rare", "Epic", "Legendary"][rawValue] }
    var color: Int { [0xcee5e7, 0x75efae, 0x69caff, 0xe1a1ff, 0xffca54][rawValue] }
    var base: Int { [12, 25, 55, 130, 320][rawValue] }

    static func roll(_ ticket: Int) -> Grade {
        switch ticket {
        case 0..<520: return .common
        case 520..<800: return .uncommon
        case 800..<940: return .rare
        case 940..<990: return .epic
        default: return .legendary
        }
    }
}

struct Species {
    let name: String
    let length: ClosedRange<Int>
    let fact: String
    let sprite: Int
    var crop: CGRect {
        CGRect(x: sprite % 7 * 204, y: sprite / 7 * 132, width: 204, height: 132)
    }

    init(_ sprite: Int, _ name: String, _ cm: ClosedRange<Int>, _ fact: String) {
        self.sprite = sprite
        self.name = name
        length = cm
        self.fact = fact
    }

    static let perGrade = 7
    static let count = catalog.reduce(0) { $0 + $1.count }
    static let catalog: [[Species]] = [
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
}

struct Catch {
    let tide: Tide
    let index: Int
    let mm: Int
    var species: Species { Species.catalog[tide.rawValue][index] }
    var grade: Grade { Grade(rawValue: index / Species.perGrade)! }
    var fraction: Double {
        let range = species.length
        return (Double(mm) / 10 - Double(range.lowerBound)) / Double(range.upperBound - range.lowerBound)
    }
    var payout: Int { Int((Double(grade.base) * (0.7 + 0.95 * fraction)).rounded()) }

    static func roll(tide: Tide) -> Catch {
        let grade = Grade.roll(Int.random(in: 0..<1000))
        let index = grade.rawValue * Species.perGrade + Int.random(in: 0..<Species.perGrade)
        let range = Species.catalog[tide.rawValue][index].length
        let mm = Int.random(in: (range.lowerBound * 10)...(range.upperBound * 10))
        return Catch(tide: tide, index: index, mm: mm)
    }
}

func sizeLabel(_ mm: Int) -> String { "\(mm / 10).\(mm % 10) cm" }

struct Landing: Codable {
    let date: Date
    let mm: Int
}

struct Record: Codable {
    var history: [Landing]?
    var undated: Int { number - (history?.count ?? 0) }
    var number = 0
    var best = 0
}

struct Save: Codable {
    var muteMusic: Bool?
    var muteEffects: Bool?
    var coins = 0
    var book: [String: Record] = [:]
    var rod = 0
    var float = 0
    var owned = [0, 3]
    var paused = false
    var quiet = false
    var pace = 1
    var total: Int { book.values.reduce(0) { $0 + $1.number } }

    static let prices = [0, 90, 360, 0, 45, 155]
    static let items = ["Bamboo rod", "Willow rod", "Starfall rod", "Cherry float", "Mint float", "Honey float"]
    static let colors = [0xdf9855, 0x73e1b7, 0xbe96ff, 0xff5843, 0x42edab, 0xffbf26]
    static let rates = ["Often", "Relaxed", "Sparse", "Test"]
    static let key = "fishing-v1"

    static func load() -> Save {
        guard let data = UserDefaults.standard.data(forKey: key),
              var save = try? JSONDecoder().decode(Save.self, from: data) else { return Save() }
        save.updateNames()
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
            if let record = book.removeValue(forKey: old) { book[new] = record }
        }
    }

    func persist() {
        UserDefaults.standard.set(try! JSONEncoder().encode(self), forKey: Self.key)
    }

    mutating func land(_ fish: Catch) {
        let name = fish.species.name
        var record = book[name] ?? Record()
        if record.history == nil { record.history = [] }
        record.history?.append(Landing(date: Date(), mm: fish.mm))
        record.number += 1
        record.best = max(record.best, fish.mm)
        book[name] = record
        coins += fish.payout
    }

    mutating func equip(_ index: Int) {
        if !owned.contains(index) {
            let cost = Self.prices[index]
            guard coins >= cost else { return }
            coins -= cost
            owned.append(index)
        }
        if index < 3 { rod = index } else { float = index - 3 }
    }

    func allows(_ date: Date) -> Bool {
        let calendar = Calendar.current
        let weekday = calendar.component(.weekday, from: date)
        let hour = calendar.component(.hour, from: date)
        return !paused && !(quiet && (2...6).contains(weekday) && (9..<16).contains(hour))
    }

    var testing: Bool { pace == 3 }

    func waitTime() -> TimeInterval {
        if testing { return Double.random(in: 10...30) }
        let minutes = [4.0, 16.0, 43.0][pace]
        return 60 * (minutes * 0.2 - log(Double.random(in: 0.000001...1)) * minutes * 0.8)
    }
}

struct Fight {
    let fish: Catch
    let rod: Int
    var time = 0.0
    var tension = 0.19
    var progress = 0.22
    var phase = Double.random(in: 0...6.28)
    var level: Double { Double(fish.grade.rawValue) + fish.fraction * 0.6 }
    var width: Double { 0.40 - 0.035 * level + 0.049 * Double(rod) }
    var target: Double {
        let t = time * (0.95 + level * 0.24)
        return 0.51 + (0.085 + level * 0.021) * sin(t + phase) + 0.048 * sin(t * 2.15)
    }
    var onTarget: Bool { abs(target - tension) <= width / 2 }
    var finished: Bool { progress >= 1 || progress <= 0 || time >= 16 }
    var won: Bool { progress >= 1 }

    mutating func tick(_ seconds: Double, held: Bool) {
        guard !finished else { return }
        time += seconds
        tension = min(1, max(0, tension + seconds * (held ? 0.68 : -0.51)))
        if onTarget {
            progress += seconds / (4.2 + level * 0.8)
        } else if time > 1.1 {
            progress -= seconds * (0.13 + level * 0.018)
        }
    }
}

func randomSpot(in area: CGRect, size: CGSize, pointer: CGPoint, avoiding window: CGRect?) -> CGPoint? {
    guard area.width >= size.width, area.height >= size.height else { return nil }
    for _ in 0..<48 {
        let x = CGFloat.random(in: area.minX...(area.maxX - size.width)).rounded()
        let y = CGFloat.random(in: area.minY...(area.maxY - size.height)).rounded()
        let frame = CGRect(origin: CGPoint(x: x, y: y), size: size)
        if frame.insetBy(dx: -80, dy: -80).contains(pointer) { continue }
        if let window, frame.intersects(window) { continue }
        return frame.origin
    }
    return nil
}
