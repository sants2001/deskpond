import AppKit

@main struct DockArt {
    static let folder = URL(fileURLWithPath: "Assets", isDirectory: true)

    static func sheet(_ name: String, _ width: Int, _ height: Int, _ columns: Int, _ count: Int,
                      _ frame: (Int) -> Void) throws {
        let w = width * columns, h = height * ((count + columns - 1) / columns)
        let image = NSBitmapImageRep(bitmapDataPlanes:nil, pixelsWide:w, pixelsHigh:h, bitsPerSample:8,
            samplesPerPixel:4, hasAlpha:true, isPlanar:false, colorSpaceName:.deviceRGB, bytesPerRow:0, bitsPerPixel:0)!
        NSGraphicsContext.saveGraphicsState()
        let c = NSGraphicsContext(bitmapImageRep:image)!.cgContext
        NSGraphicsContext.current = NSGraphicsContext(cgContext:c, flipped:true)
        c.translateBy(x:0, y:CGFloat(h))
        c.scaleBy(x:1,y:-1)
        for index in 0..<count {
            c.saveGState()
            c.translateBy(x:CGFloat(index % columns * width), y:CGFloat(index / columns * height))
            c.clip(to:CGRect(x:0,y:0,width:width,height:height))
            frame(index)
            c.restoreGState()
        }
        NSGraphicsContext.restoreGraphicsState()
        try image.representation(using:.png,properties:[:])!.write(to:folder.appendingPathComponent(name+".png"))
    }

    static func main() throws {
        let save = Save()
        var poses = [String]()
        try sheet("Corner",208,88,12,288) { i in
            let tide = Tide.allCases[i/96], index = i%96
            let cast = index < 16, idle = (16..<36).contains(index)
            let age = cast ? Double(index)/20 : idle ? Double(index-16)/5 : Double((index-36)%30)/20
            let lift = index >= 36 ? CatchLift(age) : nil
            lake(tide,age,save,lift:lift,emptyHook:index >= 66,castAge:cast ? age : nil) { x,y in
                if i < 96 {
                    let size = Int(((lift?.scale ?? 0)*1000).rounded())
                    let angle = Int(((lift?.angle ?? 0)*1000).rounded())
                    poses.append("{\(x),\(y),\(lift?.x ?? 0),\(lift?.y ?? 0),\(size),\(angle)}")
                }
            }
        }
        precondition(poses.count == 96)
        let data = "static class CornerFrames { public static readonly int[,] Pose = {\n" + poses.joined(separator:",\n") + "\n}; }\n"
        try data.write(toFile:"Windows/CornerFrames.cs",atomically:true,encoding:.utf8)
        try sheet("Dock",208,88,5,60) { i in
            lake(Tide.allCases[i/20],Double(i%20)/5,save,backdrop:true)
        }
        try sheet("DockCat",80,56,10,50) { i in
            pixels(-16,-8,1) { dockCat(i == 1 ? 22 : 0,greeting:i < 2 ? nil : i-2) }
        }
    }
}
