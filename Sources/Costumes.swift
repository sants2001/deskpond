import AppKit

struct Outfit {
    let name: String
    private let pattern: Pattern?

    private enum Motif {
        case bands, beats, bloom, bolt, chevrons, crescent, crest, cross, dots, feather, fire, frond
        case frost, glints, ink, lace, lattice, leaf, mosaic, pearls, rings, sails, sash, seeds, shell
        case silk, specks, star, stars, stitches, streak, stripes, sun, tear, tiara, tiger
    }

    private struct Pattern {
        let back, fin: Int
        let kind: Motif
        let x, y: Int
    }

    private init(_ name: String) {
        self.name = name
        pattern = nil
    }

    private init(_ name: String, _ back: Int, _ fin: Int, _ kind: Motif, _ x: Int, _ y: Int) {
        self.name = name
        pattern = Pattern(back: back, fin: fin, kind: kind, x: x, y: y)
    }

    static let all: [Outfit] = [
        Outfit("Gold Rush", 0xffc32b, 0xf77821, .glints, 32, 21),
        Outfit("Forest Ranger", 0x4e9d54, 0xffa53b, .frond, 29, 17),
        Outfit("Big Top"),
        Outfit("Stardust", 0xff7a52, 0xbf376e, .stars, 33, 22),
        Outfit("Beachcomber", 0xf5b756, 0x26c6b6, .shell, 47, 11),
        Outfit("Sushi Chef", 0xe43c5b, 0xff9657, .stitches, 42, 17),
        Outfit("Torchbearer", 0xf65325, 0xffbb3c, .fire, 36, 19),
        Outfit("Spring Festival", 0xf55786, 0xffa558, .bloom, 29, 21),
        Outfit("Pea Pod", 0x8ecc33, 0xeafc79, .dots, 35, 15),
        Outfit("Flower Show", 0xec5591, 0xfda86a, .bloom, 32, 17),
        Outfit("Harbor Pilot"),
        Outfit("Carousel", 0xff9473, 0xf8c942, .sash, 37, 18),
        Outfit("Strawberry Jam", 0xf93a69, 0xffa3aa, .seeds, 22, 10),
        Outfit("Dock Master"),
        Outfit("Ribbon Dance", 0x774dea, 0x28dcdf, .silk, 29, 20),
        Outfit("Cloud Rider"),
        Outfit("Circus King", 0xfc5a23, 0xe93652, .crest, 30, 23),
        Outfit("Buccaneer", 0x16b4a2, 0xffad2a, .bands, 39, 20),
        Outfit("Ink Artist", 0x7838a5, 0x37d5bc, .ink, 36, 9),
        Outfit("Lobster Bisque", 0xf95f3c, 0xffc071, .shell, 38, 14),
        Outfit("Parcel Post", 0xfab55b, 0x3abbba, .stitches, 39, 19),
        Outfit("Regatta", 0x08aacc, 0xe94a61, .sails, 35, 17),
        Outfit("Quick Draw", 0xc55e34, 0xf5b445, .bolt, 34, 21),
        Outfit("Island Hiker", 0x459058, 0x56dbbe, .frond, 38, 18),
        Outfit("Royal Velvet", 0x943bb7, 0xe38885, .lace, 34, 24),
        Outfit("Lantern Waltz", 0xf9782e, 0xbd3a82, .pearls, 38, 19),
        Outfit("Temple Guard", 0xe7a132, 0xe55943, .crest, 27, 20),
        Outfit("Tea Time", 0xbb6739, 0x79c99d, .silk, 42, 15),
        Outfit("Star Captain", 0x32458c, 0x4cbbee, .stars, 22, 19),
        Outfit("Halo", 0xffe696, 0x71dfe4, .crescent, 28, 18),
        Outfit("Ringmaster", 0xf59116, 0xff643e, .rings, 43, 10),
        Outfit("Prizefighter", 0x079792, 0xee3544, .bands, 36, 16),
        Outfit("Night Sky", 0x613aee, 0x57bbff, .stars, 34, 20),
        Outfit("Garden Spirit", 0x3bb67d, 0xe9be40, .leaf, 33, 21),
        Outfit("Pearl Bride", 0xffadb6, 0xb798ea, .pearls, 34, 15),
        Outfit("Rainbow Racer"),
        Outfit("Snow Day", 0x41d7fa, 0x6498ff, .frost, 35, 18),
        Outfit("First Mate", 0x2452ae, 0x24cdb3, .stripes, 35, 19),
        Outfit("Express Mail", 0xed513d, 0x4973d7, .chevrons, 37, 21),
        Outfit("Sun Princess", 0xff962e, 0xffda6b, .sun, 31, 21),
        Outfit("Disco Fever", 0xa456f5, 0xff419c, .mosaic, 47, 21),
        Outfit("River Sheriff", 0x8c5236, 0xfbb655, .star, 32, 20),
        Outfit("Park Patrol", 0x159068, 0xf7b541, .frond, 28, 18),
        Outfit("Green Thumb", 0x49bb8c, 0xc0e154, .leaf, 36, 17),
        Outfit("Upstream", 0xe44b6c, 0x2f94ac, .chevrons, 32, 21),
        Outfit("Fly Fisher", 0xde698d, 0x82c8c2, .specks, 36, 20),
        Outfit("Bass Solo", 0x614dbb, 0x21bcdf, .beats, 35, 21),
        Outfit("Pine Scout", 0x2e8477, 0xf3af53, .frond, 35, 22),
        Outfit("Rose Duelist", 0xd32655, 0xffac72, .bloom, 30, 20),
        Outfit("Blue Thunder", 0x2e69ef, 0x4cdaff, .bolt, 34, 22),
        Outfit("Festival Sail", 0xff4672, 0x38cbc5, .sails, 35, 17),
        Outfit("Iron Guard", 0x6c82af, 0xf8bc65, .lattice, 36, 20),
        Outfit("Little Devil", 0xcc203c, 0xff8436, .fire, 35, 19),
        Outfit("Air Mail", 0x5ba7fa, 0xe44d49, .stitches, 38, 15),
        Outfit("Tiki Luau", 0x00a990, 0xffb42b, .bloom, 36, 21),
        Outfit("Silk Opera", 0xc63c86, 0x6d64ee, .silk, 42, 22),
        Outfit("Sand Dollar", 0xe8a65e, 0xf9dda6, .shell, 29, 24),
        Outfit("Power Surge", 0x3c3aaf, 0x22faca, .bolt, 31, 21),
        Outfit("Wave Rider"),
        Outfit("Black Flag", 0x37335c, 0xdb6b49, .cross, 36, 21),
        Outfit("Tuna Roll", 0x15468a, 0xfe9b65, .bands, 35, 22),
        Outfit("Crab Emperor", 0xbe254a, 0xf88938, .crest, 34, 13),
        Outfit("Snowball", 0x748bc2, 0x9fd7ff, .frost, 32, 21),
        Outfit("Royal Lance", 0x8951d5, 0xfcc46b, .crest, 37, 16),
        Outfit("Tiger Mask", 0xff9130, 0x6650bd, .tiger, 34, 19),
        Outfit("Frost Queen", 0x92cbf4, 0xb393fe, .tiara, 24, 18),
        Outfit("Lumberjack", 0x8e463a, 0xed8e39, .lattice, 37, 21),
        Outfit("Hard Hat"),
        Outfit("Sea Gardener", 0x3b9e8f, 0x94cb51, .leaf, 36, 19),
        Outfit("Cherry Blossom", 0xff729a, 0xaf7be4, .bloom, 37, 21),
        Outfit("Moonbeam", 0x788bf4, 0x4edfd6, .crescent, 29, 21),
        Outfit("Pumpkin Patch", 0xfe832b, 0x8ec43b, .seeds, 34, 17),
        Outfit("Moon Ballet", 0x8c84db, 0x55d4fc, .crescent, 24, 11),
        Outfit("Stowaway", 0x9e5336, 0x56949c, .bands, 30, 22),
        Outfit("Needle Crown", 0xae52cf, 0xfdba47, .tiara, 34, 19),
        Outfit("Pickle Chef", 0x7dab36, 0xc5e748, .specks, 34, 20),
        Outfit("Sandman", 0x905b91, 0xf4b865, .crescent, 34, 20),
        Outfit("Night Light", 0x30409c, 0x1fe7e6, .glints, 39, 22),
        Outfit("Midnight Run", 0x403097, 0x3687fa, .streak, 30, 21),
        Outfit("All Star", 0xe94447, 0xfdb534, .star, 36, 19),
        Outfit("Sad Clown", 0xee8eac, 0xc896dc, .tear, 27, 24),
        Outfit("Spotted Outlaw", 0xefab23, 0x9a293e, .specks, 31, 21),
        Outfit("Bronze Knight", 0xb86b37, 0xecb947, .crest, 21, 22),
        Outfit("Scorpion Fire", 0xff572b, 0xc52447, .fire, 35, 22),
        Outfit("Berry Prickle", 0xca3d76, 0x9e73ea, .seeds, 31, 17),
        Outfit("Dance Floor", 0x8844ed, 0xfb539c, .mosaic, 36, 19),
        Outfit("Dreamcatcher", 0xb16ce9, 0x6faaff, .lace, 34, 13),
        Outfit("Poison Fang", 0x653ca8, 0x20e0a3, .chevrons, 34, 20),
        Outfit("Count Crimson", 0xb12042, 0x7b315a, .sash, 42, 13),
        Outfit("Admiral", 0x24467f, 0xd2a455, .stripes, 34, 20),
        Outfit("Sea Fairy", 0x00a5cc, 0xa278ee, .glints, 33, 24),
        Outfit("Orca Maestro", 0x463a95, 0x24bcca, .beats, 35, 19),
        Outfit("Milky Way"),
        Outfit("Sky Watch", 0x176a91, 0x77dbfc, .stars, 40, 21),
        Outfit("Void Wizard", 0x4e2a87, 0xd44bd0, .crescent, 33, 20),
        Outfit("Solar Flare", 0xff9a38, 0xf45b56, .sun, 32, 18),
        Outfit("Eagle Scout", 0x3165b5, 0x81c7db, .feather, 32, 21),
        Outfit("Clockwork", 0xa05d2e, 0xfdb252, .rings, 45, 15),
        Outfit("Bunny Baker", 0xf7b774, 0xf59293, .specks, 31, 23),
        Outfit("Whale Song", 0x3359a1, 0x4fd2d2, .silk, 39, 20),
        Outfit("Scarlet Corsair"),
        Outfit("Goblin Gold", 0xf4b92e, 0xfe7e27, .glints, 40, 21),
        Outfit("Dragon King", 0xd82f44, 0xfeac3b, .lattice, 26, 22),
        Outfit("Ice Wizard", 0x60ccf8, 0x7c8ff6, .frost, 39, 19),
        Outfit("Ancient Oracle", 0x6843bf, 0x35beca, .rings, 36, 21),
        Outfit("Royal Regalia"),
    ]

    var limbColors: (Int, Int, Int)? {
        guard let pattern else { return nil }
        return (mix(0x1b1034,pattern.fin,0.55),pattern.fin,mix(pattern.fin,0xfff6dc,0.75))
    }

    private func detail(_ pattern: Pattern) {
        let x = pattern.x, y = pattern.y
        let ivory = 0xfff8df, honey = 0xffce60, mint = 0x96fff0
        let bright = mix(pattern.fin,ivory,0.58)
        let dark = mix(pattern.back,0x190f38,0.60)
        func diamond(_ u:Int,_ v:Int,_ r:Int,_ c:Int) {
            for j in -r...r {
                let d = r-abs(j)
                tile(u-d,v+j,2*d+1,1,c)
            }
        }
        func glint(_ i:Int,_ j:Int,_ r:Int) {
            diamond(x+i,y+j,r-1,bright)
            sparkle(x+i,y+j,r,ivory)
            tile(x+i,y+j,1,1,honey)
        }
        func gem(_ u:Int,_ v:Int,_ r:Int) {
            oval(u,v,r,r,dark)
            oval(u,v,r-1,r-1,bright)
            tile(u-1,v-1,1,1,ivory)
        }
        switch pattern.kind {
        case .stars:
            for (i,j) in [(-9,1),(-4,-3),(2,0),(8,-2),(12,2)] {tile(x+i,y+j,1,1,ivory)}
            line(x-9,y+1,x-4,y-3,bright)
            line(x-4,y-3,x+2,y,bright)
            glint(-4,-3,2);glint(2,0,3);glint(8,-2,1)
        case .glints:
            glint(-6,1,1);glint(0,-1,3);glint(7,0,2)
            for i in 0..<6 {tile(x-4+i*3,y+2+i%2,1,1,honey)}
        case .star:
            for i in 0..<5 {
                let a = Double(i)*2 * .pi/5
                let dx = Int((4*sin(a)).rounded()), dy = Int((-4*cos(a)).rounded())
                line(x,y,x+dx,y+dy,honey)
                line(x+1,y,x+dx,y+dy,ivory)
            }
            diamond(x,y,2,honey);tile(x,y,1,1,ivory)
        case .frond,.leaf,.feather:
            let slope = pattern.kind == .feather ? -1:1
            for i in 0..<4 {
                let u=x-5+3*i, v=y+slope*(2-i)
                let h = i==3 ? 2:3
                line(u,v,u-1,v-h,bright)
                line(u+1,v,u,v-h,pattern.fin)
                if pattern.kind != .feather {line(u+1,v,u+3,v+2,bright)}
            }
            line(x-7,y+3*slope,x+7,y-2*slope,ivory)
        case .shell,.lace:
            for i in -2...2 {
                line(x,y+3,x+i*3,y-3+abs(i),bright)
                tile(x+i*3,y-3+abs(i),1,1,ivory)
            }
            if pattern.kind == .lace { gem(x,y+2,2) }
        case .stitches,.specks,.seeds,.dots:
            let rows = pattern.kind == .stitches ? 1:3
            for j in 0..<rows {
                for i in 0..<5 {
                    let u=x-8+4*i+j%2, v=y-rows+1+2*j+abs(i-2)/2
                    let c = (i+j)%3==0 ? ivory:bright
                    if pattern.kind == .seeds && (i+j)%2==0 {continue}
                    if pattern.kind == .dots && i%2==0 && j==1 { diamond(u,v,1,ivory) }
                    else if pattern.kind == .stitches {line(u-1,v+1,u+1,v-1,c)}
                    else {tile(u,v,1,pattern.kind == .seeds ? 2:1,c)}
                }
            }
        case .fire:
            for (i,h) in [3,5,3].enumerated() {
                let u = x+i*5-6
                line(u,y+2,u+3,y-h,honey)
                line(u+1,y+2,u+3,y-h+2,ivory)
                tile(u+4,y-h-1,1,1,bright)
            }
        case .bloom:
            for (i,j) in [(0,-3),(-3,-1),(-2,2),(2,2),(3,-1)] {
                diamond(x+i,y+j,1,bright);tile(x+i,y+j,1,1,ivory)
            }
            diamond(x,y,1,honey)
        case .silk,.streak:
            for i in -11...11 {
                let v=y+Int((1.8*sin(Double(i)/3)).rounded())
                tile(x+i,v,1,1,ivory)
                if abs(i)<8 {tile(x+i,v+2,1,1,bright)}
            }
        case .sash,.bands,.stripes,.tiger:
            let count = pattern.kind == .tiger ? 4:2
            for i in 0..<count {
                let u=x+4*i-2*count+2
                let h = pattern.kind == .tiger ? 6-i%2:4
                for j in -h...h {
                    let lean = pattern.kind == .sash ? j:j/3
                    let c = pattern.kind == .stripes ? honey:bright
                    if pattern.kind == .tiger {tile(u+lean,y+j,1+(h-j)/6,1,dark)}
                    else {tile(u+lean,y+j,1,1,c)}
                }
            }
        case .ink:
            for (i,j,r) in [(-5,0,2),(0,-2,2),(5,1,2),(1,3,1)] {
                oval(x+i,y+j,r,r,i==0 ? honey:bright)
                tile(x+i,y+j,1,1,ivory)
            }
        case .crest,.tiara:
            for i in -1...1 {
                let u=x+4*i, v=y-3+abs(i)
                diamond(u,v,1,ivory)
                line(u,v,x+2*i,y+2,honey)
            }
            line(x-4,y+2,x+4,y+2,honey)
            diamond(x,y+1,1,ivory)
        case .bolt:
            for d in 0...1 {
                let c = d == 0 ? ivory:bright
                line(x-8,y+2+d,x,y-3+d,c)
                line(x,y-3+d,x-2,y+2+d,c)
                line(x-2,y+2+d,x+8,y-2+d,c)
            }
        case .sails:
            for i in -2...2 {
                let u=x+4*i, v=y+abs(i)
                line(x+i*2,y+5,u,v-4,bright)
                tile(u,v-4,2,1,ivory)
            }
        case .pearls:
            for i in -2...2 {gem(x+5*i,y-i*i/2,i==0 ? 2:1)}
        case .crescent:
            for i in -4...4 {
                for j in -4...4 where i*i+j*j <= 16 && (i-2)*(i-2)+(j+1)*(j+1)>13 {
                    tile(x+i,y+j,1,1,ivory)
                }
            }
            glint(5,-2,1)
        case .rings:
            gem(x,y,4);oval(x,y,2,2,dark);diamond(x,y,1,honey)
            glint(6,-2,1);glint(-6,2,1)
        case .frost,.sun:
            let c = pattern.kind == .sun ? honey:mint
            for i in -1...1 {
                for j in -1...1 where i != 0 || j != 0 {
                    line(x+i,y+j,x+4*i,y+4*j,c)
                    tile(x+4*i,y+4*j,1,1,ivory)
                }
            }
            diamond(x,y,2,pattern.kind == .sun ? honey:ivory)
            tile(x,y,1,1,pattern.kind == .sun ? ivory:pattern.fin)
        case .chevrons:
            for i in -1...1 {
                let u=x+5*i
                line(u-2,y,u+1,y-3,ivory);line(u-2,y,u+1,y+3,bright)
            }
        case .mosaic,.lattice:
            for i in -2...2 {
                let u=x+4*i, v=y+abs(i)%2*2
                diamond(u,v,2,bright)
                diamond(u,v,1,pattern.kind == .mosaic ? honey:dark)
                tile(u-1,v,1,1,ivory)
            }
        case .beats:
            for (i,h) in [2,4,3,6,2,4,2].enumerated() {
                tile(x-6+i*2,y+2-h,1,h,i%2==0 ? bright:ivory)
            }
        case .cross:
            line(x-3,y-3,x+3,y+3,ivory);line(x-3,y+3,x+3,y-3,bright)
            diamond(x,y,1,honey)
        case .tear:
            diamond(x,y,2,0x69c6f0);tile(x,y-2,1,2,mint);tile(x-1,y,1,1,ivory)
        }
    }

    private func bigTop() {
        let dark = 0x241731, maroon = 0x6b2035, burnt = 0xc34120, orange = 0xff7922
        let honey = 0xffb63b, cream = 0xfff4ca, shadow = 0x9b85a8, frost = 0xddd9e2
        let wine = 0x921534, red = 0xf22e43, pink = 0xff7362
        shape(dark,[(68,32),(82,30),(91,24),(97,24),(100,30),(100,45),(97,52),(91,52),(80,46),(68,45)])
        shape(burnt,[(79,34),(94,26),(97,29),(99,35),(98,45),(95,50),(81,44)])
        shape(orange,[(82,34),(94,27),(96,31),(97,41),(95,46),(83,42)])
        for y in [30,34,38,42,46] { line(83,38,95,y,y<39 ? honey:burnt) }
        shape(dark,[(71,29),(81,30),(83,37),(81,47),(70,48)])
        shape(frost,[(73,31),(79,32),(81,37),(79,45),(73,44)])
        shape(cream,[(73,31),(78,32),(80,37),(79,40),(74,39)])
        shape(dark,[(28,24),(37,13),(48,10),(55,11),(63,17),(69,17),(74,20),(75,33),(72,50),(66,56),(58,56),(51,51)])
        shape(burnt,[(34,23),(40,14),(49,12),(55,13),(62,19),(69,19),(72,22),(73,31),(70,49),(64,54),(58,54),(53,49)])
        shape(orange,[(36,22),(42,14),(50,13),(55,14),(61,20),(67,20),(71,23),(71,29),(66,27),(55,21)])
        for i in 0..<5 {line(41+3*i,20,43+3*i,14+i/3,honey)}
        line(59,52,65,50,orange)
        shape(dark,[(6,35),(12,27),(21,21),(33,18),(48,18),(63,22),(76,29),(78,37),(75,46),(65,51),(47,56),(28,56),(17,52),(9,47),(5,42)])
        for y in 20...53 {
            for x in 8...75 {
                let dx = Double(x-40)/33, dy = Double(y-37)/17
                let r = dx*dx+dy*dy
                if r>1 && !(x>49 && x<76 && abs(y-37)<(85-x)/2) { continue }
                let band = min(abs(x-30+Int(dy*dy*4))-4,abs(x-51-Int(dy*dy*6))-5)
                let base = y>49 ? burnt : y>45 ? 0xef5417 : y<28 ? honey:orange
                let pale = y>48 ? shadow : y>42 ? frost : 0xfff7e5
                tile(x,y,1,1,band<0 ? pale : band<2 ? dark:base)
            }
        }
        shape(honey,[(11,34),(15,28),(22,24),(25,25),(22,30),(17,30)])
        tile(18,27,4,1,cream)
        shape(honey,[(36,24),(39,22),(45,23),(45,26),(36,27)])
        tile(37,24,5,1,cream)
        for (x,y) in [(61,29),(65,31),(69,34),(62,33),(39,30)] { tile(x,y,2,1,0xffcc5a) }
        oval(19,35,5,6,dark); oval(19,35,4,5,maroon); oval(19,34,4,4,dark)
        tile(17,31,3,3,0xffffff); tile(20,36,2,2,0xffcca1)
        oval(21,43,3,2,0xeb4331); tile(19,42,2,1,pink)
        line(10,44,15,45,dark);line(15,45,17,43,dark)
        oval(7,40,6,6,dark);oval(7,40,5,5,wine);oval(6,39,4,4,red)
        tile(4,36,4,2,pink);tile(4,37,2,2,cream)
        shape(dark,[(35,38),(45,33),(53,35),(57,41),(55,46),(50,49),(44,48),(36,44)])
        shape(burnt,[(37,39),(46,35),(52,37),(55,42),(52,46),(47,47),(37,43)])
        shape(orange,[(36,39),(45,35),(51,37),(53,41),(50,44),(43,43)])
        line(39,39,49,37,honey);line(39,40,51,41,honey)
        shape(dark,[(33,52),(44,49),(47,53),(44,61),(40,63),(35,61)])
        shape(burnt,[(35,53),(43,51),(45,54),(42,60),(38,61)])
        line(37,54,39,59,orange);line(40,54,41,57,honey)
        for (x,y) in [(28,40),(27,44),(26,48),(28,52),(32,54),(36,54)] {
            oval(x,y,3,3,maroon);oval(x,y,2,2,frost);tile(x-1,y-1,3,2,cream)
        }
        for side in [-1,1] {
            func wing(_ tint:Int, _ points:[(Int,Int)]) { shape(tint,points.map{(30+side*$0.0,49+$0.1)}) }
            wing(dark,[(0,-2),(6,-6),(9,-5),(10,4),(7,6),(0,3)])
            wing(wine,[(1,-1),(6,-4),(8,-4),(8,4),(6,4),(1,2)])
            wing(red,[(1,0),(6,-4),(8,-3),(7,2),(6,3)])
            tile(30+side*6,46,2,2,pink)
            line(30+side*2,49,30+side*5,49,wine)
        }
        oval(30,49,3,3,maroon);oval(30,49,2,2,0xffb526);tile(29,48,2,2,cream)
        shape(dark,[(16,25),(22,5),(27,4),(40,19),(39,22),(34,22),(23,26),(18,27)])
        shape(wine,[(18,23),(23,7),(25,6),(37,19),(27,21)])
        shape(red,[(19,21),(23,7),(24,6),(32,19)])
        shape(cream,[(20,16),(29,12),(31,14),(19,19)])
        shape(0xffbb3e,[(17,23),(37,17),(38,20),(18,25)])
        line(18,23,35,18,cream)
        oval(23,5,4,4,dark);oval(23,5,3,3,0xff9921);oval(22,4,2,2,0xffdf52);tile(21,3,2,2,cream)
    }

    private func markings(_ source: CGContext, id: Int) {
        let rgba = source.data!.assumingMemoryBound(to:UInt8.self)
        for y in 0..<132 {
            for x in 0..<204 {
                let p = rgba + (y * 204 + x) * 4
                guard p[3] > 200 else { continue }
                let r = Int(p[0]), g = Int(p[1]), b = Int(p[2])
                let value = max(r,g,b)
                guard value > 58 else { continue }
                let tint: Int
                switch id {
                case 58:
                    guard b > r + 18 else { continue }
                    let fade = min(1, max(0, Double(x - 31) / 26))
                    let violet = max(Double(35-y)/18,Double(x-144)/24)
                    tint = mix(mix(0x2478ae,0x04caca,fade),0x7962ea,min(1,max(0,violet)))
                case 13:
                    guard b > r + 30 && y > 25 else { continue }
                    tint = y > 64 || x < 43 || x > 161 ? 0xff9242:0x11beb0
                case 100:
                    guard r > b + 20 && (x > 130 || (y < 42 && x > 108)) else { continue }
                    tint = x + y/2 > 184 ? 0xff834b:0xc12163
                case 10:
                    guard b > r + 38 else { continue }
                    tint = y < 69 ? 0x4265bd:0x14c6dd
                case 35:
                    guard r > g + 25 && x > 38 else { continue }
                    let band = [0xff5489,0xffb12c,0x52e58f,0x37cdff,0x9474fa]
                    let position = Double(x-38)/42
                    let i = Int(position)
                    tint = mix(band[i],band[i+1],position-Double(i))
                case 67:
                    guard y < 75 && x < 94 && x+y/2 < 111 && !(x < 20 && y > 62) else { continue }
                    tint = 0xffb522
                default:
                    guard let pattern, value > 70 else { continue }
                    let t = min(1,max(0,(Double(y) - 46)/49 + max(0,Double(x-135)/46)))
                    tint = mix(pattern.back,pattern.fin,t)
                }
                let alpha = Double(p[3])
                let v = Double(value)/alpha
                let shade = mix(0x130e38,tint,pattern == nil ? v*v : pow(v,1.42))
                let dyed = mix(shade,0xfff9ec,pow(Double(min(r,g,b))/alpha,pattern == nil ? 2:3.5))
                let rgb = pattern == nil ? dyed : mix((r<<16)|(g<<8)|b,dyed,0.85)
                p[0] = UInt8((rgb>>16)*Int(p[3])/255)
                p[1] = UInt8((rgb>>8 & 255)*Int(p[3])/255)
                p[2] = UInt8((rgb & 255)*Int(p[3])/255)
            }
        }
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(cgContext:source,flipped:true)
        source.translateBy(x:0,y:132)
        source.scaleBy(x:3,y:-3)
        source.setBlendMode(.sourceAtop)
        source.setShouldAntialias(false)
        if let pattern {
            source.setAlpha(0.82)
            return detail(pattern)
        }
        let pearl = 0xfff8d5, gold = 0xffc348
        switch id {
        case 58:
            shape(0x60f4ec,[(20,21),(29,17),(38,16),(45,18),(51,23),(44,20),(38,19),(32,19)])
            shape(pearl,[(22,21),(30,18),(37,17),(42,18),(36,18),(31,19)])
            for (x,y) in [(23,16),(27,14),(42,16),(48,20),(51,24)] {tile(x,y,1,1,pearl)}
            sparkle(35,13,2,pearl)
        case 13:
            tile(33,8,2,6,gold);tile(31,10,6,1,pearl)
            line(30,12,33,14,gold);line(37,12,34,14,gold)
            tile(30,11,1,2,pearl);tile(37,11,1,2,pearl)
        case 100:
            for i in 0...8 {
                let y = 9+i
                tile(41+i/2,y,2,1,gold)
                tile(43+i/2,y,1,1,0x650f3e)
            }
            oval(51,10,2,1,gold)
            sparkle(51,10,2,pearl)
            tile(55,8,2,1,gold);tile(58,7,1,1,pearl)
        case 10:
            for x in [38,41] {
                for y in 13...22 { tile(x+(y-13)/3,y,1,1,gold) }
            }
        case 35:
            for x in [31,36,41] { line(x,19,x-3,24,pearl) }
        case 67:
            for x in [17,21] {for i in 0...4 {tile(x-i/2,20+i,2,1,0x392e3e)}}
        default: break
        }
    }

    func dressed(_ image: CGImage, id: Int) -> Portrait {
        func surface() -> CGContext {
            CGContext(data:nil,width:204,height:132,bitsPerComponent:8,bytesPerRow:816,
                      space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        }
        if id == 2 {
            let art = surface()
            NSGraphicsContext.saveGraphicsState()
            defer { NSGraphicsContext.restoreGraphicsState() }
            NSGraphicsContext.current = NSGraphicsContext(cgContext:art,flipped:true)
            art.translateBy(x:0,y:132)
            art.scaleBy(x:2,y:-2)
            art.setShouldAntialias(false)
            bigTop()
            return Portrait(image:art.makeImage()!,scale:1)
        }
        let source = surface()
        source.draw(image, in:CGRect(x:0,y:0,width:204,height:132))
        // The squid and sunfish share a few stray pixels across their atlas boundary.
        if id == 88 { source.clear(CGRect(x:132,y:0,width:32,height:5)) }
        if id == 95 { source.clear(CGRect(x:0,y:128,width:105,height:4)) }
        markings(source,id:id)
        return Portrait(image:source.makeImage()!,scale:1)
    }
}
