import AppKit
import UniformTypeIdentifiers

enum CatchCard {
    case cat(Date?)
    case fish(Species, Landing)

    private static let sheet = NSImage(contentsOf: Bundle.main.resourceURL!.appendingPathComponent("Cards.png"))!
    private static let date: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.dateFormat = "dd MMM yyyy"
        return f
    }()

    func renderPNG() -> Data {
        let bitmap = NSBitmapImageRep(bitmapDataPlanes:nil, pixelsWide:1080, pixelsHigh:1350, bitsPerSample:8,
            samplesPerPixel:4, hasAlpha:true, isPlanar:false, colorSpaceName:.deviceRGB, bytesPerRow:0, bitsPerPixel:0)!
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        let ctx = NSGraphicsContext(bitmapImageRep:bitmap)!.cgContext
        NSGraphicsContext.current = NSGraphicsContext(cgContext:ctx,flipped:true)
        ctx.translateBy(x:0,y:1350)
        ctx.scaleBy(x:5,y:-5)
        ctx.setShouldAntialias(false)
        func part(_ x:Int,_ y:Int,_ w:Int,_ h:Int,_ left:Int,_ top:Int) {
            Self.sheet.draw(in:NSRect(x:left,y:top,width:w,height:h),
                            from:NSRect(x:x,y:Int(Self.sheet.size.height)-y-h,width:w,height:h),
                            operation:.sourceOver,fraction:1,respectFlipped:true,hints:[.interpolation:NSImageInterpolation.none.rawValue])
        }
        func value(_ str: String, _ x:Int, _ width:Int) {
            let chars = Array(str.uppercased().utf8)
            let step = min(30,width*5/chars.count)
            let glyph = step-5
            let left = x*5-(step*(chars.count-1)+glyph)/2
            ctx.saveGState()
            ctx.scaleBy(x:0.2,y:1)
            for (i,b) in chars.enumerated() where (32...90).contains(b) {
                Self.sheet.draw(in:NSRect(x:left+i*step,y:233,width:glyph,height:7),
                    from:NSRect(x:6*(Int(b)-32),y:1,width:5,height:7),operation:.sourceOver,fraction:1,
                    respectFlipped:true,hints:[.interpolation:NSImageInterpolation.none.rawValue])
            }
            ctx.restoreGState()
        }
        switch self {
        case .cat(let unlocked):
            part(0,0,216,270,0,0)
            value(unlocked.map { Self.date.string(from:$0) } ?? "Undated",157,86)
        case .fish(let species,let event):
            let special = event.costume == true
            part(216,0,216,270,0,0)
            part(special ? 216:0,270+48*species.sprite,216,48,0,35)
            pixels(40,99,4) { drawFish(species,dressed:special) }
            value(sizeLabel(event.mm),42,60)
            value(event.weightMG.map(weightLabel) ?? "-",104,60)
            value(Self.date.string(from:event.date),170,67)
        }
        return bitmap.representation(using:.png,properties:[:])!
    }

    func show() {
        let png = renderPNG()
        let preview = NSImageView(frame:NSRect(x:0,y:0,width:288,height:360))
        preview.image = NSImage(data:png)
        let alert = NSAlert()
        alert.messageText = "Share catch card"
        alert.accessoryView = preview
        alert.addButton(withTitle:"Copy image")
        alert.addButton(withTitle:"Save PNG…")
        alert.addButton(withTitle:"Cancel").keyEquivalent = "\u{1b}"
        alert.window.level = .floating
        NSApp.activate(ignoringOtherApps:true)
        switch alert.runModal() {
        case .alertFirstButtonReturn:
            NSPasteboard.general.clearContents()
            if !NSPasteboard.general.setData(png,forType:.png) { NSSound.beep() }
        case .alertSecondButtonReturn:
            let panel = NSSavePanel()
            panel.allowedContentTypes = [.png]
            panel.nameFieldStringValue = "Deskpond.png"
            panel.level = .floating
            if panel.runModal() == .OK, let url = panel.url {
                do { try png.write(to:url,options:.atomic) }
                catch { NSApp.presentError(error) }
            }
        default: break
        }
    }
}

import ImageIO

@MainActor enum LakePhoto {
    static func image(_ w:Int,_ h:Int,scale:Int,draw:()->Void) throws ->NSBitmapImageRep {
        guard let b=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:w*scale,pixelsHigh:h*scale,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:32),
              let g=NSGraphicsContext(bitmapImageRep:b)?.cgContext else { throw CocoaError(.fileWriteUnknown) }
        NSGraphicsContext.saveGraphicsState()
        defer {NSGraphicsContext.restoreGraphicsState()}
        NSGraphicsContext.current=NSGraphicsContext(cgContext:g,flipped:true)
        g.translateBy(x:0,y:CGFloat(h*scale))
        g.scaleBy(x:CGFloat(scale),y:-CGFloat(scale))
        draw()
        return b
    }
    static func postcard(_ save: Save,recap: Bool,date:Date=Date()) throws ->Data {
        let tide=Tide.at(date)
        let body=recap ? save.yearbook(at:date) : ["Greetings from "+PierStyle.coves[save.pierStyle?.cove ?? 0],"A quiet \(tide.name.lowercased()) on the pier"]
        let h=recap ? 244+24*body.count : 293
        let b=try image(448,h,scale:3) {
            tile(0,0,448,h,ink)
            bevel(3,3,442,h-6,gold)
            bevel(5,5,438,h-10,panelColor)
            pixels(16,16,2) {
                NSBezierPath(rect:NSRect(x:0,y:0,width:208,height:88)).addClip()
                lake(tide,2.5,save,day:date,pose:0)
            }
            for (i,text) in body.enumerated() {
                label(text,224,207+24*i,i==0 ? 18:14,i==0 ? gold:light,.center)
            }
            label("DESKPOND.APP",224,h-29,12,mint,.center)
            for x in [26,422] {sparkle(x,h-22,4,gold)}
        }
        guard let data=b.representation(using:.png,properties:[:]) else {throw CocoaError(.fileWriteUnknown)}
        return data
    }

    static func wallpaper(_ invitation: TankPostcard, animated: Bool) async throws ->Data {
        let view=Aquarium(frame:NSRect(origin:.zero,size:Aquarium.size))
        view.visit(invitation)
        let data=NSMutableData()
        let frames=animated ? 64:1
        guard let dst=CGImageDestinationCreateWithData(data, (animated ? UTType.gif : UTType.png).identifier as CFString,frames,nil) else {throw CocoaError(.fileWriteUnknown)}
        if animated {
            CGImageDestinationSetProperties(dst,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFLoopCount:0]] as CFDictionary)
        }
        for i in 0..<frames {
            try autoreleasepool {
                if i>0 { view.advance(0.08) }
                let b=try image(560,258,scale:animated ? 1:4) {
                    tile(0,0,560,258,ink)
                    view.draw(view.bounds)
                }
                guard let frame=b.cgImage else {throw CocoaError(.fileWriteUnknown)}
                CGImageDestinationAddImage(dst,frame,animated ? [kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFDelayTime:0.08]] as CFDictionary:nil)
            }
            if animated {try await Task.sleep(nanoseconds:1_000_000)}
        }
        guard CGImageDestinationFinalize(dst) else { throw CocoaError(.fileWriteUnknown) }
        return data as Data
    }
}
