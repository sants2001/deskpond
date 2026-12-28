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
        try sheet("Dock",208,88,5,60) { i in
            lake(Tide.allCases[i/20],Double(i%20)/5,save,backdrop:true)
        }
        try sheet("DockCat",80,56,10,50) { i in
            pixels(-16,-8,1) { dockCat(i == 1 ? 22 : 0,greeting:i < 2 ? nil : i-2) }
        }
    }
}
