import AppKit

enum CostumeScene: Int, CaseIterable {
    case cloud = 15, moon = 92

    func render(_ fish: Species, swimmer: SwimCycle? = nil, phase: Double = 0) -> CGImage {
        let moving = swimmer != nil
        let w = moving ? 240 : 204, h = moving ? 180 : 132
        let c = CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,
            space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(cgContext:c,flipped:true)
        c.translateBy(x:CGFloat(w-204)/2,y:CGFloat(h+132)/2)
        c.scaleBy(x:2,y:-2)
        c.setShouldAntialias(false)
        draw(phase) { x,y,width in
            c.saveGState()
            c.translateBy(x:CGFloat(x),y:CGFloat(y))
            let scale = CGFloat(width)/34
            c.scaleBy(x:scale,y:scale)
            c.translateBy(x:-17,y:-11)
            if let swimmer {
                c.translateBy(x:17,y:11)
                swimmer.draw(phase)
            } else { drawFish(fish) }
            c.restoreGState()
        }
        return c.makeImage()!
    }

    private var edge: Int { 0x1d1536 }
    private var cream: Int { 0xfff6d2 }
    private var amber: Int { 0xffba39 }
    private var coral: Int { 0xff485b }
    private var foam: Int { 0xbffaff }

    private func star(_ x:Int,_ y:Int,_ r:Int,_ tint:Int) {
        for i in -r...r {
            let a = max(0,(r-abs(i))*(r-abs(i))/r-1)
            tile(x-a,y+i,2*a+1,1,tint)
        }
        sparkle(x,y,r/3,cream)
    }

    private func moon(_ x:Int,_ y:Int,_ r:Int, _ tint:Int = 0xffcc55) {
        for j in -r...r {
            for i in -r...r {
                let a = i*i+j*j
                let b = (i-r/2)*(i-r/2)+(j+r/3)*(j+r/3)
                let cut = r*9/10
                if a>r*r || b<cut*cut { continue }
                let outline = a>(r-2)*(r-2) || b<(cut+2)*(cut+2)
                let inner = a>(r-4)*(r-4) || b<(cut+4)*(cut+4)
                tile(x+i,y+j,1,1,outline ? edge:inner ? 0xe57a38:j < 0 ? cream:tint)
            }
        }
    }

    private func puff(_ x:Int,_ y:Int,_ width:Int) {
        let lumps = [(-31,2,8),(-23,-2,11),(-12,0,12),(0,-4,15),(15,0,12),(27,-2,10),(34,2,7)]
        for pass in 0...3 {
            for (i,j,r) in lumps {
                let radius = r*width/82
                let rx = radius-[0,2,3,5][pass]
                guard rx>0 else { continue }
                oval(x+i*width/82,y+j-[0,0,2,3][pass],rx,max(1,rx*7/10),[edge,0x656bc1,0xaad8ff,0xfffbea][pass])
            }
        }
        for i in [-24,3,22] {
            let px=x+i*width/82
            oval(px,y,4,3,0x808fe1)
            oval(px-1,y-1,3,2,0xe5faff)
            tile(px-2,y,4,1,0xe5faff)
        }
    }

    private func rainbow(_ x:Int,_ y:Int,_ width:Int,_ drop:Int,_ phase:Double) {
        for i in 0..<width {
            let py = y+drop*i/width+Int(3*sin(Double(i)*0.11+phase))
            for (k,c) in [edge,coral,amber,0xffef8a,0x5de8ad,0x46bcff,0x9463ed,edge].enumerated() {
                if i<width-abs(k-3)*2 { tile(x+i,py+k*2,1,3,c) }
            }
        }
    }

    private func bolt(_ x:Int,_ y:Int,_ tint:Int) {
        pixels(x,y,1) {
            sprite(["......###",".....#yy#","....#hy#","...#hy#","..#hyy####",".#hyyyyyy#","####yyyd#","...#yyd#","..#yyd#","..#yd#",".#yd#",".#d#","###"],
                   ["#":edge,"h":cream,"y":tint,"d":mix(tint,0x632699,0.43)])
        }
    }

    private func cloudRay(_ time:Double) {
        let flap = Int((3*sin(time)).rounded())
        let curl = Int((2*cos(time)).rounded())
        let deep=0x3948a5, mid=0x597fe4, blue=0x89c9ff
        for r in [2,1] {
            for i in 0...144 {
                let a = Double(i) / 144
                let x = 60+Int(26*sin(a*2.71))
                let y = 32-Int(21*(1-cos(a*4.35))/2 + 3*sin(a*3.3+time)*a)
                let size = a > 0.84 ? r-1:r
                oval(x,y,size,size,r==2 ? edge:blue)
            }
        }
        shape(edge,[(21,25),(32,14),(46+curl,5+flap),(54+curl,3+flap),(50,16),(53,24),(62,29),(69,27),(65,34),(56,37),(53,41),(59,49-flap),(52,51-flap),(38,48-flap),(21,39),(15,40),(16,35),(14,31),(8,33),(7,30),(13,25)])
        shape(deep,[(24,25),(36,14),(51+curl,6+flap),(48,16),(51,25),(61,30),(65,30),(62,33),(54,36),(46,42),(19,32)])
        shape(mid,[(25,25),(38,14),(49+curl,8+flap),(43,19),(46,24),(33,28)])
        shape(mid,[(12,28),(27,22),(42,22),(55,30),(63,31),(51,36),(48,40),(26,37)])
        shape(blue,[(10,30),(15,26),(27,23),(40,25),(54,33),(50,40),(55,47-flap),(45,47-flap),(27,40),(19,35)])
        shape(foam,[(10,30),(15,27),(24,27),(29,31),(38,40),(53,47-flap),(43,46-flap),(27,40),(21,37),(17,38),(18,34),(15,29)])
        shape(0xfffaec,[(12,29),(19,27),(23,28),(18,31),(16,29)])
        oval(25,33,4,4,edge);oval(25,33,3,3,0x212459)
        tile(23,31,3,2,cream);tile(26,34,2,1,blue)
        oval(18,25,3,2,edge);tile(17,24,2,1,cream)
        tile(30,37,4,1,0xff8297);tile(30,38,3,1,0xffbac5)
        for (x,y) in [(32,20),(38,17),(44,13+flap/2),(44,20),(37,25),(31,27),(42,29),(47,26),(51,31),(36,33),(42,38),(47,42-flap/2)] {
            oval(x,y,1,1,foam); tile(x,y,1,1,cream)
        }
        star(42,23,4,0xffdf7d)
    }

    private func draw(_ time: Double, fish:(Int,Int,Int)->Void) {
        let t = Int((2*sin(time)).rounded())
        func glints(_ tint:Int = 0xffcd52) {
            for (x,y,r) in [(10,19,4),(26,8,3),(79,9,4),(92,21,3),(84,53,5),(13,49,3)] {
                star(x,y,max(2,r+(x%2==0 ? t:-t)/2),tint)
            }
        }
        switch self {
        case .cloud:
            rainbow(54,40,47,-22,time)
            star(13,15,4,amber);star(62,12+t,4,cream);star(93,24,3,cream)
            puff(48,53,87)
            cloudRay(time)
            puff(39,55,62)
            bolt(67,51,amber)
            star(13,40,4,foam)
        case .moon:
            moon(39,31,30)
            glints(0xffdc63)
            fish(56,28+t,88)
            for (x,y) in [(47,54),(62,58),(75,55),(88,45)] { star(x,y+t,4,amber) }
        }
    }
}
