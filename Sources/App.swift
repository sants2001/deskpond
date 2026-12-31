import AppKit
import ServiceManagement
import WebKit
import UniformTypeIdentifiers

final class BossWindow: NSObject, NSWindowDelegate, WKScriptMessageHandler {
    let window: NSWindow
    let web: WKWebView
    private let progressStore: UserDefaults
    private let victoryKey: String
    private var credited = false
    let journal: Bool
    var daily: DailyClient?

    var finished: () -> Void = {}

    static func anglerPNG(_ outfit: Int) -> Data? {
        guard let bmp = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:800,pixelsHigh:840,bitsPerSample:8,
            samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0),
            let context = NSGraphicsContext(bitmapImageRep:bmp) else { return nil }
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        let g = context.cgContext
        NSGraphicsContext.current = NSGraphicsContext(cgContext:g,flipped:true)
        g.translateBy(x:0,y:840)
        g.scaleBy(x:1,y:-1)
        for i in 0..<143 {
            g.saveGState()
            g.translateBy(x:CGFloat(i%10*80),y:CGFloat(i/10*56))
            g.clip(to:CGRect(x:0,y:0,width:80,height:56))
            drawAnglerFrame(i,outfit)
            g.restoreGState()
        }
        return bmp.representation(using:.png,properties:[:])
    }

    init?(url: URL, tide: Tide, gain: Float, music: Float, screen: NSScreen?, progressStore: UserDefaults = .standard, journal: Bool = false, outfit: Int = 0) {
        guard var page = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        self.journal = journal
        if journal && url.lastPathComponent != "Daily.html" {
            let entries = Tide.allCases.map { boss in
                let count = progressStore.integer(forKey: boss.bossKey)
                return (1...5).map { n in n > count ? -1 : progressStore.integer(forKey: boss.bossKey + ".time.\(n)") }
            }
            page = page.replacingOccurrences(of: "JOURNAL_PROGRESS", with: String(describing: entries))
                .replacingOccurrences(of: "JOURNAL_TIDE", with: String(tide.rawValue))
            for (token, file) in [("WATER_PNG","Waters"),("ATLAS_PNG","BossSwim"),("PORTRAIT_PNG","BossPortraits")] {
                let asset = url.deletingLastPathComponent().appendingPathComponent(file + ".png")
                guard let data = try? Data(contentsOf: asset) else { return nil }
                page = page.replacingOccurrences(of: token, with: "data:image/png;base64," + data.base64EncodedString())
            }
        }
        for (file, mime) in journal ? [] : [("DockCat.png", "image/png"), ("TidePiers.png", "image/png"),
                             ("TideBeasts.png", "image/png"), ("TideDungeons.png", "image/png"),
                             ("BossEffects.wav", "audio/wav"),
                             ("Kraken.mp3", "audio/mpeg"), ("Megalodon.mp3", "audio/mpeg"), ("BossTheme.mp3", "audio/mpeg")] {
            let asset = url.deletingLastPathComponent().appendingPathComponent(file)
            guard let data = file == "DockCat.png" && outfit != 0
                ? Self.anglerPNG(outfit) : (try? Data(contentsOf:asset)) else { return nil }
            page = page.replacingOccurrences(of: "'\(file)'", with: "'data:\(mime);base64,\(data.base64EncodedString())'")
        }
        let area = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 800, height: 800)
        let size = NSSize(width: min(journal ? 992 : 828, area.width), height: min(journal ? 712 : 882, area.height - 46))
        let rect = NSRect(x: area.midX - size.width / 2, y: area.midY - size.height / 2 - 12,
                          width: size.width, height: size.height)
        window = NSWindow(contentRect: rect, styleMask: [.titled, .closable, .miniaturizable, .resizable],
                          backing: .buffered, defer: false)
        self.progressStore = progressStore
        victoryKey = tide.bossKey
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        configuration.mediaTypesRequiringUserActionForPlayback = []
        web = WKWebView(frame: NSRect(origin: .zero, size: size), configuration: configuration)
        super.init()
        window.isReleasedWhenClosed = false
        window.title = url.lastPathComponent == "Daily.html" ? "Deskpond · Leaderboard" : journal ? "Deskpond · Boss journal" : "Deskpond · Boss ripple"
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentMinSize = NSSize(width: min(640,size.width), height: min(600,size.height))
        window.contentView = web
        window.delegate = self
        web.configuration.userContentController.add(self, name: "leave")
        if !journal { web.configuration.userContentController.add(self, name: "bossWin") }
        let progress = Tide.allCases.map {
            "&amp;wins\($0.rawValue)=\(progressStore.integer(forKey: $0.bossKey))"
        }.joined()
        let options = "native&amp;boss=\(tide.rawValue)&amp;volume=\(gain)&amp;music=\(music)" + progress
        let html = page.replacingOccurrences(of: "data-options=\"\"", with: "data-options=\"\(options)\"")
        web.loadHTMLString(html, baseURL: nil)
    }

    func show() {
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(web)
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame, message.webView === web else { return }
        if message.name == "daily",let data = message.body as? [String:String] { daily?.handle(data);return }
        if message.name == "leave", message.body as? String == "leave" { window.close(); return }
        guard !journal, message.name == "bossWin", !credited,
              let count = message.body as? Int, (1...5).contains(count),
              count == progressStore.integer(forKey: victoryKey) + 1 else { return }
        credited = true
        progressStore.set(Int(Date().timeIntervalSince1970), forKey: victoryKey + ".time.\(count)")
        progressStore.set(count, forKey: victoryKey)
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        guard !journal, sender === window, !web.isLoading else { return true }
        web.evaluateJavaScript("requestExit()") { [weak self] _, error in
            if error != nil { self?.window.close() }
        }
        return false
    }

    func windowWillClose(_ notification: Notification) {
        if let daily { daily.web = nil }
        web.configuration.userContentController.removeScriptMessageHandler(forName: "daily")
        web.configuration.userContentController.removeScriptMessageHandler(forName: "bossWin")
        web.configuration.userContentController.removeScriptMessageHandler(forName: "leave")
        if !journal { web.evaluateJavaScript("mixer.close()") }
        web.stopLoading()
        finished()
    }
}

final class Spot: NSView {
    var cast: () -> Void = {}
    var boss: Tide?
    var elapsed = 0.0
    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func draw(_ dirtyRect: NSRect) {
        NSColor.clear.setFill()
        bounds.fill(using: .copy)
        ripple(elapsed, boss: boss)
    }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .pointingHand) }
    override func mouseDown(with event: NSEvent) { cast() }
}

func overlay(_ view: NSView) -> NSPanel {
    let window = NSPanel(contentRect: view.frame, styleMask: [.borderless, .nonactivatingPanel],
                         backing: .buffered, defer: false)
    window.isOpaque = false
    window.backgroundColor = .clear
    window.isReleasedWhenClosed = false
    window.hasShadow = view is Board
    window.ignoresMouseEvents = view is CatCorner
    window.hidesOnDeactivate = false
    window.level = .floating
    window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
    if let radio = view as? PierRadio {
        let wrapper: NSView
        if #available(macOS 26.0, *) {
            let glass = NSGlassEffectView(frame:radio.bounds)
            glass.cornerRadius = 21
            glass.style = .regular
            glass.appearance = NSAppearance(named:.darkAqua)
            glass.contentView = radio
            wrapper = glass
        } else {
            let blur = NSVisualEffectView(frame:radio.bounds)
            blur.blendingMode = .behindWindow
            blur.material = .hudWindow
            blur.state = .active
            blur.appearance = NSAppearance(named:.darkAqua)
            blur.addSubview(radio)
            wrapper = blur
        }
        wrapper.wantsLayer = true
        wrapper.layer?.cornerRadius = 21
        wrapper.layer?.masksToBounds = true
        window.contentView = wrapper
        radio.position()
        return window
    }
    if let board = view as? Board {
        let layer = NSView(frame: view.bounds)
        let blur = NSVisualEffectView(frame: view.bounds)
        blur.material = .hudWindow
        blur.blendingMode = .behindWindow
        blur.state = .active
        blur.appearance = NSAppearance(named: .darkAqua)
        blur.wantsLayer = true
        blur.layer?.masksToBounds = true
        blur.autoresizingMask = [.width, .height]
        blur.isHidden = true
        layer.addSubview(blur)
        board.blur = blur
        board.autoresizingMask = [.width, .height]
        layer.addSubview(board)
        window.contentView = layer
    } else {
        window.contentView = view
    }
    return window
}

final class PierRadio: NSView {
    static let title = "Ripple FM"
    static let size = NSSize(width:324,height:192)
    static let tracks = [
        ("Morning","Sunrise",0xff9d52), ("Afternoon","Lazy afternoon",0x69dabc),
        ("Night","Moonlit lake",0xaf9afa), ("Lake","Old pier",0xff8176),
        ("Petals","Petals on the Line",0xff98bd), ("Stars","Shooting Stars",0x98baff),
        ("Maple","Maple Glow",0xffad58), ("Cove","Quiet Cove",0x65cddd),
        ("Reeds","Water Reeds",0x8ad89a), ("Daybreak","First Light",0xffdc81)
    ]
    static let visibleKey = "deskpond.radio.visible"
    static let positionKey = "deskpond.radio.position"
    static let trackKey = "deskpond.radio.track"
    static let pausedKey = "deskpond.radio.paused"
    let board: Board
    let prefs: UserDefaults
    private(set) var index: Int
    private(set) var paused: Bool
    weak var catchPreview: CatCorner?
    var clock = 0.0
    var changed: () -> Void = {}
    var hide: () -> Void = {}
    private var drag: (pointer:NSPoint, origin:NSPoint)?
    private var pressed: Int?
    static let controls = [NSRect(x:196,y:146,width:36,height:38), NSRect(x:236,y:146,width:38,height:38),
                           NSRect(x:278,y:146,width:36,height:38), NSRect(x:290,y:8,width:26,height:26)]
    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    var station: Sound.Radio { paused ? .paused : .tuned(Self.tracks[index].0) }

    init(board: Board, prefs: UserDefaults = .standard) {
        self.board = board
        self.prefs = prefs
        let savedTrack = prefs.string(forKey: Self.trackKey)
        index = Self.tracks.firstIndex { $0.0 == savedTrack } ?? board.tide.rawValue
        if savedTrack != nil && savedTrack != Self.tracks[index].0 {
            prefs.set(Self.tracks[index].0, forKey: Self.trackKey)
        }
        paused = prefs.bool(forKey:Self.pausedKey)
        super.init(frame:NSRect(origin:.zero,size:Self.size))
        addToolTip(bounds,owner:self,userData:nil)
    }
    required init?(coder:NSCoder) { fatalError() }

    @objc func view(_ view:NSView,stringForToolTip tag:NSView.ToolTipTag,point:NSPoint,userData:UnsafeMutableRawPointer?) -> String {
        if let i = Self.controls.firstIndex(where: { $0.contains(point) }) {
            return ["Previous track",board.save.silent(.music) ? "Open music settings" : paused ? "Play" : "Pause","Next track","Hide \(Self.title)"][i]
        }
        return "Drag the lake to move \(Self.title)"
    }

    override func resetCursorRects() {
        addCursorRect(NSRect(x:0,y:0,width:324,height:141),cursor:.openHand)
        for rect in Self.controls { addCursorRect(rect,cursor:.pointingHand) }
    }

    static func fitted(_ origin:NSPoint?,in area:NSRect) -> NSPoint {
        let x = area.maxX-size.width, y = area.maxY-size.height
        return NSPoint(x:max(area.minX,min(x,origin?.x ?? x-16)), y:max(area.minY,min(y,origin?.y ?? y-16)))
    }

    func position(_ point:NSPoint? = nil) {
        let saved = point ?? prefs.string(forKey:Self.positionKey).map(NSPointFromString)
        let display = saved.flatMap { p in
            let center = CGPoint(x:p.x+Self.size.width/2,y:p.y+Self.size.height/2)
            return NSScreen.screens.first { $0.frame.contains(center) }
        }
        guard let area = (display ?? NSScreen.main)?.visibleFrame else { return }
        let origin = Self.fitted(display == nil && point == nil ? nil : saved,in:area)
        window?.setFrameOrigin(origin)
        if point != nil { prefs.set(NSStringFromPoint(origin),forKey:Self.positionKey) }
    }

    override func mouseDown(with event:NSEvent) {
        let p = convert(event.locationInWindow,from:nil)
        pressed = catchPreview == nil ? Self.controls.firstIndex { $0.contains(p) } : nil
        if pressed == nil, let window {
            drag = (window.convertPoint(toScreen:event.locationInWindow),window.frame.origin)
            NSCursor.closedHand.set()
        }
        needsDisplay = true
    }

    override func mouseDragged(with event:NSEvent) {
        guard let drag, let window else { return }
        let p = window.convertPoint(toScreen:event.locationInWindow)
        window.setFrameOrigin(NSPoint(x:drag.origin.x+p.x-drag.pointer.x,y:drag.origin.y+p.y-drag.pointer.y))
    }

    override func mouseUp(with event:NSEvent) {
        defer { pressed = nil; needsDisplay = true }
        if drag != nil, let window {
            drag = nil
            position(window.frame.origin)
            NSCursor.openHand.set()
            return
        }
        guard let pressed, Self.controls[pressed].contains(convert(event.locationInWindow,from:nil)) else { return }
        control(pressed)
    }

    func control(_ n:Int) {
        if n == 3 { hide(); return }
        if n == 1 { paused = !board.save.silent(.music) && !paused }
        else {
            index = (index + (n == 0 ? -1 : 1) + Self.tracks.count) % Self.tracks.count
            paused = false
        }
        prefs.set(Self.tracks[index].0,forKey:Self.trackKey)
        prefs.set(paused,forKey:Self.pausedKey)
        changed()
        needsDisplay = true
    }

    override func draw(_ rect:NSRect) {
        NSColor.clear.setFill()
        bounds.fill(using:.copy)
        let silent = board.save.silent(.music)
        let playing = !paused && !silent
        let glass = NSBezierPath(roundedRect:bounds.insetBy(dx:0.6,dy:0.6),xRadius:21,yRadius:21)
        glass.addClip()
        color(0x0d203b).withAlphaComponent(NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency ? 1 : 0.31).setFill()
        glass.fill()
        NSGradient(starting:NSColor.white.withAlphaComponent(0.18),ending:NSColor.white.withAlphaComponent(0.025))?.draw(in:glass,angle:80)
        NSColor.white.withAlphaComponent(0.46).setStroke()
        glass.stroke()
        let photo = NSBezierPath(roundedRect:NSRect(x:6,y:6,width:312,height:132),xRadius:16,yRadius:16)
        NSGraphicsContext.saveGraphicsState()
        photo.addClip()
        let context = NSGraphicsContext.current!.cgContext
        context.translateBy(x:6,y:6)
        context.scaleBy(x:1.5,y:1.5)
        context.setShouldAntialias(false)
        if let catchPreview { catchPreview.drawScene(day:Date()) }
        else { lake(board.tide,clock,board.save,day:Date()) }
        NSGraphicsContext.restoreGraphicsState()
        NSColor.white.withAlphaComponent(0.31).setStroke()
        photo.stroke()
        if let live = catchPreview {
            let caption = live.resultAge.map { $0 < CatCorner.revealAt ? "Reeling in…" : live.caught?.name ?? "Got away" } ?? "Fish on!"
            label(caption,162,154,15,light,.center)
            return
        }
        let close = NSBezierPath(ovalIn:NSRect(x:291,y:9,width:24,height:24))
        NSColor.black.withAlphaComponent(pressed == 3 ? 0.72 : 0.38).setFill()
        close.fill()
        NSColor.white.withAlphaComponent(0.36).setStroke()
        close.stroke()
        func icon(_ name:String, _ center:CGPoint, _ size:CGFloat, _ tint:NSColor) {
            let config = NSImage.SymbolConfiguration(pointSize:size,weight:.semibold)
                .applying(.init(paletteColors:[tint]))
            guard let image = NSImage(systemSymbolName:name,accessibilityDescription:nil)?.withSymbolConfiguration(config) else {return}
            image.draw(in:NSRect(x:center.x-image.size.width/2,y:center.y-image.size.height/2,width:image.size.width,height:image.size.height),from:.zero,operation:.sourceOver,fraction:1,respectFlipped:true,hints:nil)
        }
        icon("xmark",CGPoint(x:303,y:21),11,.white)
        pixels(11,145,2) {
            oval(10,10,10,10,0x170f27)
            for r in [9,7] { oval(10,10,r,r,0x55425c);oval(10,10,r-1,r-1,0x27213b) }
            let a = playing ? clock*2.3 : 0
            for sign in [-1,1] {
                let x = 10+sign*Int((cos(a)*7).rounded()), y = 10+sign*Int((sin(a)*7).rounded())
                tile(x-1,y,3,1,0x95829a)
            }
            oval(10,10,4,4,Self.tracks[index].2)
            tile(9,9,2,2,ink)
        }
        let wave = playing ? (clock / 1.65).truncatingRemainder(dividingBy:1) : 0.35
        let tint = playing ? mint : light
        let radius = 7+Int(wave*4)
        ring(71,156,radius,tint)
        let bob = 152-Int((2*sin(wave*2*Double.pi)).rounded())
        tile(70,bob-3,2,3,gold)
        tile(68,bob,6,4,0xff8159)
        tile(69,bob-1,4,2,0xff8159)
        tile(68,bob+2,6,2,light)
        label(Self.title.uppercased(),86,147,10,tint)
        if !playing { label(silent ? "MUTED" : "PAUSED",150,147,10,gold) }
        else {
            for k in 0..<5 {
                let h = 3+Int(6*abs(sin(clock*4+Double(k)*1.3)))
                tile(150+k*4,158-h,2,h,mint)
            }
        }
        let title = Self.tracks[index].1
        label(title,60,162,title.count > 14 ? 11 : 14,light)
        for i in 0...2 {
            let rect = Self.controls[i]
            let circle = NSBezierPath(ovalIn:rect.insetBy(dx:1,dy:i == 1 ? 1 : 2))
            let tint = i == 1 ? NSColor.white : NSColor.white.withAlphaComponent(0.12)
            (pressed == i ? NSColor.white.withAlphaComponent(0.48) : tint).setFill()
            circle.fill()
            NSColor.white.withAlphaComponent(0.3).setStroke()
            circle.stroke()
            let mark = ["backward.end.fill",playing ? "pause.fill" : "play.fill","forward.end.fill"][i]
            icon(mark,CGPoint(x:rect.midX,y:rect.midY),i == 1 ? 15 : 13,i == 1 ? color(ink) : .white)
        }
    }
}

final class CatCorner: NSView {
    override var isFlipped: Bool { true }
    let board: Board
    init(board: Board) {
        self.board = board
        super.init(frame:NSRect(x:0,y:0,width:208,height:88))
    }
    required init?(coder: NSCoder) { nil }

    var began = 0.0
    static let liftDelay = 0.48, revealAt = 1.55, finishAt = 2.95
    static func liftAge(_ elapsed: Double) -> Double { max(0, elapsed-liftDelay)*0.78 }
    var finishedAt: Double?
    var resultAge: Double? { finishedAt.map { max(0,board.time-$0) } }
    var caught: Species?
    var cycle: SwimCycle?

    static func frame(in area: NSRect) -> NSRect {
        NSRect(x:area.maxX-224,y:area.maxY-104,width:208,height:88)
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.clear.setFill()
        bounds.fill(using:.copy)
        let outline = NSBezierPath(roundedRect:bounds.insetBy(dx:0.5,dy:0.5),xRadius:13,yRadius:13)
        outline.addClip()
        drawScene()
        NSColor.white.withAlphaComponent(0.38).setStroke()
        outline.stroke()
    }

    func drawScene(day:Date? = nil) {
        if let elapsed = resultAge, elapsed >= Self.liftDelay {
            let age = Self.liftAge(elapsed)
            let lift = PierLift(age)
            lake(board.tide,age,board.save,lift:lift,emptyHook:caught == nil,day:day,event:0,pose:0)
            if let caught { lift.drawFishOnLine(caught,cycle:cycle) }
        } else {
            let t = board.time-began
            lake(board.tide,t,board.save,castAge:t,day:day,event:0,pose:0)
        }
    }
}

final class Deskpond: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let board = Board(frame: NSRect(origin: .zero, size: Board.fullSize))
    let spot = Spot(frame: NSRect(x: 0, y: 0, width: 144, height: 68))
    let tank = Aquarium(frame: NSRect(origin: .zero, size: Aquarium.size))
    lazy var corner = CatCorner(board:board)
    lazy var cornerWindow = overlay(corner)
    lazy var tankWindow = overlay(tank)
    lazy var lakeWindow = overlay(board)
    lazy var spotWindow = overlay(spot)
    let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    let sound = Sound()
    private lazy var radio: PierRadio = {
        let view = PierRadio(board:board)
        view.changed = { [weak self] in
            guard let self else { return }
            if self.board.save.silent(.music) && !self.radio.paused {
                self.openLake()
                self.handle(.page(.settings))
            }
            self.updateAudio()
        }
        view.hide = { [weak self] in self?.toggleRadio() }
        return view
    }()
    private lazy var radioWindow: NSPanel = {
        let panel = overlay(radio)
        panel.hasShadow = true
        return panel
    }()
    private var radioEnabled = false
    private var lastRadioDraw = 0.0

    @objc private func repositionRadio() {
        if radioEnabled { radio.position() }
    }

    @objc func toggleRadio() {
        radioEnabled.toggle()
        UserDefaults.standard.set(radioEnabled,forKey:PierRadio.visibleKey)
        if !radioEnabled { radio.catchPreview = nil; radioWindow.orderOut(nil) }
        setMenuPier(pierMode)
        updateFrames()
    }

    private var classicIcon: NSImage?
    private var pierTimer: Timer?
    private var pierMode = MenuPier.classic
    private var menuScene: MenuPierScene?
    private var menuFrames: [Int:NSImage] = [:]
    private var lastMenuFrame = -1
    private static let pierKey = "deskpond.menu-pier"

    @objc private func selectMenuPier(_ item:NSMenuItem) {
        guard let choice = MenuPier(rawValue:item.title) else { return }
        UserDefaults.standard.set(choice.rawValue,forKey:Self.pierKey)
        if radioEnabled { toggleRadio() }
        setMenuPier(choice)
    }

    func setMenuPier(_ mode:MenuPier) {
        pierTimer?.invalidate()
        pierTimer = nil
        menuScene = nil
        menuFrames.removeAll()
        pierMode = mode
        guard !sleeping, let button = status.button else { return }
        button.setAccessibilityLabel("Deskpond")
        if radioEnabled {
            button.title = ""
            button.image = classicIcon
            button.toolTip = "Deskpond · \(PierRadio.title)"
            return
        }
        button.title = mode == .classic ? " Pier" : ""
        if mode == .classic {
            button.image = classicIcon
            button.toolTip = "Deskpond"
            return
        }
        refreshMenuPier()
        let timer = Timer.scheduledTimer(withTimeInterval:0.25,repeats:true) { [weak self] _ in
            self?.refreshMenuPier()
        }
        timer.tolerance = 0.04
        pierTimer = timer
    }

    private func refreshMenuPier() {
        guard let button = status.button else { return }
        let scene = MenuPierScene(pierMode,save:board.save,at:Date(),bite:board.rippleVisible)
        if menuScene != scene {
            menuScene = scene
            menuFrames.removeAll(keepingCapacity:true)
            lastMenuFrame = -1
            button.toolTip = scene.bite ? "Deskpond · A ripple appeared!" : "Deskpond · "+scene.tide.name+" pier"
        }
        let still = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion || ProcessInfo.processInfo.isLowPowerModeEnabled
        let frame = still ? 0 : Int(ProcessInfo.processInfo.systemUptime*4)%30
        guard frame != lastMenuFrame else { return }
        if menuFrames[frame] == nil { MainActor.assumeIsolated { menuFrames[frame] = scene.icon(frame) } }
        button.image = menuFrames[frame] ?? classicIcon
        lastMenuFrame = frame
    }

    let daily = DailyClient()
    let updates = UpdateChecker()
    var bossWindow: BossWindow?
    var bossURL: URL? { Bundle.main.url(forResource: "BossTides", withExtension: "html") }

    @objc func showBoss() { bossWindow?.show() }

    func beginBoss(_ tide: Tide, journal: Bool = false, standings: Bool = false) {
        guard let url = journal ? Bundle.main.url(forResource: standings ? "Daily" : "BossJournal", withExtension: "html") : bossURL, bossWindow == nil, !board.playing else { return }
        guard let dialog = BossWindow(url: url, tide: tide,
                                      gain: board.save.gain(.effects) * 0.45,
                                      music: board.save.gain(.music) * 0.21, screen: screen, journal: journal,
                                      outfit: board.save.pierStyle?.outfit ?? 0) else { return }
        if !journal && radioEnabled { radioWindow.orderOut(nil) }
        if standings {
            dialog.daily = daily
            daily.web = dialog.web
            dialog.web.configuration.userContentController.add(dialog,name:"daily")
        }
        bossWindow = dialog
        updateAudio()
        let restore = lakeWindow.isVisible
        alarm?.invalidate()
        lakeWindow.orderOut(nil)
        hideSpot()
        dialog.finished = { [weak self] in
            guard let self else { return }
            self.bossWindow = nil
            self.board.bosses = BossStock()
            self.tank.stock(self.board.save)
            self.board.needsDisplay = true
            if restore { self.lakeWindow.orderFrontRegardless() }
            self.schedule()
            self.updateFrames()
        }
        dialog.show()
    }
    var alarm: Timer?
    var animation: Timer?
    var lastFrame = 0.0
    var sleeping = false
    var spotDuration = 0.0
    var mix = ReelMix()
    var resultTime = 0.0
    var screen: NSScreen? {
        NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        #if MAC_APP_STORE
        startGame()
        #else
        Task { @MainActor in
            if await Relocation.offer() { NSApp.terminate(nil) }
            else { startGame() }
        }
        #endif
    }

    private func startGame() {
        do {
            board.save = try Save.load(from: .standard, version: updates.version)
        } catch {
            let alert = NSAlert()
            alert.messageText = "Deskpond couldn’t read your save"
            alert.informativeText = "Your data was left untouched. Quit and check the support page before continuing."
            alert.addButton(withTitle: "Quit")
            alert.addButton(withTitle: "Support")
            if alert.runModal() == .alertSecondButtonReturn {
                NSWorkspace.shared.open(URL(string: "https://deskpond.app/support#updates")!)
            }
            NSApp.terminate(nil)
            return
        }
        updates.canRestart = { [weak self] in
            guard let board = self?.board else { return false }
            return self?.bossWindow == nil && !board.playing
        }
        daily.start(self)
        updates.start { [weak self] version in
            self?.board.updateVersion = version
            self?.board.needsDisplay = true
        }
        let icon = NSImage(size: NSSize(width: 22, height: 22), flipped: true) { _ in
            pixels(0, 0, 2) {
                sprite([".....#.....", "....###....", ".....#.....", "...#####...", "..#######..",
                        "..#.....#..", "...#####...", ".#.......#.", "#..#####..#", ".##.....##.", "...#####..."], ["#": 0x000000])
            }
            return true
        }
        icon.isTemplate = true
        status.button?.image = icon
        status.button?.toolTip = "Deskpond"
        let menu = NSMenu()
        menu.delegate = self
        status.menu = menu
        board.onAction = { [weak self] action in self?.handle(action) }
        tank.onPlace = { [weak self] item, position in
            guard let self else { return }
            self.board.save.place(item, at: position)
            self.board.save.persist()
            self.board.needsDisplay = true
        }
        tank.onArrange = { [weak self] in self?.arrangeDecor() }
        tank.chooseFish = { [weak self] in self?.chooseFish() }
        tank.finishInteraction = { [weak self] in self?.tank.interactive = false }
        spot.cast = { [weak self] in self?.cast() }
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.screensDidSleepNotification,
                     NSWorkspace.sessionDidResignActiveNotification] {
            center.addObserver(self, selector: #selector(sleep), name: name, object: nil)
        }
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification,
                     NSWorkspace.sessionDidBecomeActiveNotification] {
            center.addObserver(self, selector: #selector(wake), name: name, object: nil)
        }
        status.button?.toolTip = "Deskpond"
        status.length = NSStatusItem.variableLength
        classicIcon = icon
        radioEnabled = UserDefaults.standard.bool(forKey:PierRadio.visibleKey)
        NotificationCenter.default.addObserver(self,selector:#selector(repositionRadio),name:NSApplication.didChangeScreenParametersNotification,object:nil)
        setMenuPier(MenuPier(rawValue:UserDefaults.standard.string(forKey:Self.pierKey) ?? "") ?? .classic)
        if !radioEnabled || board.save.total == 0 { openLake() }
        updateFrames()
        if CommandLine.arguments.contains("--aquarium") { toggleTank() }
        if CommandLine.arguments.contains("--practice") { practice(.rings) } else { schedule() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openLake()
        return true
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func add(_ title: String, _ action: Selector) {
            menu.addItem(withTitle: title, action: action, keyEquivalent: "").target = self
        }
        if bossWindow != nil {
            add("Return to encounter", #selector(showBoss))
            add("Quit Deskpond", #selector(quit))
            return
        }
        add("Open Deskpond", #selector(openLake))
        if board.page != .fight {
            add("Tackle Shop…", #selector(openShop))
            add("Best Scores", #selector(openScores))
            add("Wardrobe", #selector(openWardrobe))
            menu.addItem(withTitle:"My lake",action:nil,keyEquivalent:"").submenu = lakeMenu()
        }
        if (board.page != .fight || board.fight?.practice == true) {
            let practiceMenu = NSMenu()
            for (index, mode) in ReelGame.allCases.enumerated() {
                let item = practiceMenu.addItem(withTitle: mode.rawValue, action: #selector(tryGame), keyEquivalent: "")
                item.target = self
                item.tag = index
            }
            menu.addItem(withTitle: "Practice", action: nil, keyEquivalent: "").submenu = practiceMenu
        }
        menu.addItem(.separator())
        add(radioEnabled ? "Hide \(PierRadio.title)" : "Show \(PierRadio.title)", #selector(toggleRadio))
        let barMenu = NSMenu()
        for mode in MenuPier.allCases {
            let option = barMenu.addItem(withTitle:mode.rawValue,action:#selector(selectMenuPier(_:)),keyEquivalent:"")
            option.target = self
            option.state = !radioEnabled && mode == pierMode ? .on : .off
        }
        menu.addItem(withTitle:"Menu Bar",action:nil,keyEquivalent:"").submenu = barMenu
        add(tankWindow.isVisible ? "Hide Aquarium" : "Show Aquarium", #selector(toggleTank))
        let musicTitle = board.save.silent(.music) ? "Aquarium Music (muted)" : "Aquarium Music"
        let music = menu.addItem(withTitle: musicTitle, action: #selector(toggleAquariumMusic), keyEquivalent: "")
        music.target = self
        music.state = board.save.aquariumMusic == true ? .on : .off
        if board.page != .fight {
            add("Choose Fish…", #selector(chooseFish))
            add(tank.editing ? "Finish Arranging" : "Arrange Decorations…", #selector(arrangeDecor))
        }
        if tankWindow.isVisible && !tank.editing {
            let sizes = NSMenu()
            for (title, width) in [("Min", 280), ("Corner", 360), ("Standard", 560), ("Large", 840), ("Max", 1120)] {
                let item = sizes.addItem(withTitle: title, action: #selector(sizeTank), keyEquivalent: "")
                item.target = self
                item.tag = width
                if Int(tankWindow.frame.width) == width { item.state = .on }
            }
            menu.addItem(withTitle: "Aquarium Size", action: nil, keyEquivalent: "").submenu = sizes
            let corners = NSMenu()
            for (index, title) in ["Top Left", "Top Right", "Bottom Left", "Bottom Right"].enumerated() {
                let item = corners.addItem(withTitle: title, action: #selector(moveTank), keyEquivalent: "")
                item.target = self
                item.tag = index
            }
            menu.addItem(withTitle: "Move to Corner", action: nil, keyEquivalent: "").submenu = corners
            let themes = NSMenu()
            for theme in TankTheme.allCases {
                let unlocked = board.save.currentRank.rank >= theme.rank
                let title = unlocked ? theme.name : "\(theme.name)  (Rank \(theme.rank))"
                let item = themes.addItem(withTitle: title, action: unlocked ? #selector(colorTank) : nil, keyEquivalent: "")
                item.target = self
                item.tag = theme.rawValue
                if (board.save.theme ?? 0) == theme.rawValue { item.state = .on }
            }
            menu.addItem(withTitle: "Aquarium Color", action: nil, keyEquivalent: "").submenu = themes
            add(tank.interactive ? "Click Through Aquarium" : "Interact with Aquarium", #selector(toggleInteraction))
            add(tank.glassVisible ? "Hide Aquarium Glass" : "Show Aquarium Glass", #selector(toggleGlass))
        }
        if spotWindow.isVisible { add("Cast now", #selector(cast)) }
        add(board.save.paused ? "Resume ripples" : "Pause ripples", #selector(togglePause))
        menu.addItem(.separator())
        add(board.updateVersion.map { "Update Deskpond to " + $0 + "…" } ?? "Check for Updates…", #selector(checkUpdates))
        let auto = menu.addItem(withTitle: "Check Automatically", action: #selector(toggleUpdates), keyEquivalent: "")
        auto.target = self
        auto.state = updates.enabled ? .on : .off
        menu.addItem(.separator())
        add("Quit Deskpond", #selector(quit))
    }

    @objc func checkUpdates() {
        if board.updateVersion != nil { handle(.getUpdate) }
        else { updates.check(manual: true) }
    }

    @objc func toggleUpdates() {
        updates.enabled.toggle()
        if updates.enabled { updates.check() }
    }

    @objc func quit() { NSApp.terminate(nil) }
    @objc func togglePause() { handle(.pause) }
    @objc func sleep() {
        sleeping = true
        setMenuPier(pierMode)
        alarm?.invalidate()
        hideSpot()
        board.held = false
        updateFrames()
    }
    @objc func wake() {
        sleeping = false
        setMenuPier(pierMode)
        schedule()
        updateFrames()
    }

    func schedule() {
        alarm?.invalidate()
        board.firstRippleAt = nil
        guard bossWindow == nil && !sleeping && !board.save.paused else { return }
        let intro = board.save.firstRippleDelay(at: Date())
        if intro != nil && lakeWindow.isVisible && board.page != .lake { return }
        let delay = intro ?? board.save.waitTime()
        alarm = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
            guard let self else { return }
            self.board.firstRippleAt = nil
            if intro != nil && self.lakeWindow.isVisible && self.board.page != .lake { return }
            if self.board.save.allows(Date()) && !self.board.playing {
                self.surface(scheduled: true)
            } else {
                self.schedule()
            }
        }
        if intro != nil { board.firstRippleAt = alarm?.fireDate }
    }

    func surface(scheduled: Bool = false) {
        guard bossWindow == nil else { return }
        guard let area = screen?.visibleFrame.insetBy(dx: 28, dy: 30) else { schedule(); return }
        alarm?.invalidate()
        let widget = radioEnabled ? radioWindow.frame : nil
        guard let origin = randomSpot(in: area, size: spot.frame.size, pointer: NSEvent.mouseLocation,
                                      avoiding: lakeWindow.isVisible ? lakeWindow.frame : nil,
                                      tank: tankWindow.isVisible ? tankWindow.frame : nil, widget: widget) else {
            schedule()
            return
        }
        spot.boss = nil
        if scheduled && !board.save.needsFirstRipple && bossURL != nil {
            if board.save.bossRoll(Int.random(in:0..<50)) { spot.boss = Tide.at(Date()) }
            board.save.persist()
        }
        spot.elapsed = 0
        spotDuration = Double.random(in: 22...38)
        spotWindow.setFrameOrigin(origin)
        spotWindow.alphaValue = 0.1
        spotWindow.orderFrontRegardless()
        if let tide=spot.boss {
            spotDuration += 2.2
            if lakeWindow.isVisible || (tankWindow.isVisible && board.save.aquariumMusic==true) {
                sound.arrival(tide,save:board.save)
            }
        }
        board.rippleVisible = true
        if board.save.needsFirstRipple {
            board.save.firstRippleShown = true
            board.save.persist()
        }
        schedule()
        updateFrames()
    }

    func hideSpot() {
        spotWindow.orderOut(nil)
        board.rippleVisible = false
        updateFrames()
    }

    @objc func cast() {
        guard spotWindow.isVisible else { return }
        if let boss = spot.boss {
            beginBoss(boss)
            return
        }
        let seen: Set<String> = board.save.activeRod == .scout ? Set(board.save.book.keys) : []
        let current = board.save.current
        let fish = Catch.roll(tide: Tide.at(Date()), avoiding: seen, current: current, bait: board.save.bait(at: Date())?.kind)
        let encounter = Fight(fish: fish, rod: board.save.rod, mode: mix.next(), current: current)
        start(encounter, near: spotWindow.frame, in: spotWindow.screen?.visibleFrame)
    }

    @objc func tryGame(_ sender: NSMenuItem) {
        practice(ReelGame.allCases[sender.tag])
    }

    var practiceGrade = Grade.common

    func practice(_ mode: ReelGame) {
        guard board.page != .fight || board.fight?.practice == true else { return }
        guard let area = screen?.visibleFrame else { return }
        let index = [2, 10, 16, 25, 32][practiceGrade.rawValue]
        let range = Species.catalog[0][index].length
        let fish = Catch(tide: .morning, index: index, mm: (range.lowerBound + range.upperBound) * 5)
        let origin = lakeWindow.isVisible ? lakeWindow.frame : area
        start(Fight(fish: fish, rod: board.save.rod, mode: mode, practice: true, current: board.save.current), near: origin, in: area)
    }

    func start(_ round: Fight, near origin: NSRect, in area: NSRect?) {
        if tank.editing { tank.interactive = false }
        alarm?.invalidate()
        hideSpot()
        sound.wind(false, save: board.save)
        board.started = round.mode.timing
        board.held = false
        var encounter = round
        if encounter.target.x < Board.reelSize.width / 2 {
            encounter.lure.x = Board.reelSize.width - encounter.lure.x
        }
        board.displayedAge = nil
        board.displayedOffset = nil
        board.result = RoundResult()
        board.displayedBubble = nil
        corner.began = board.time
        board.fight = encounter
        board.page = .fight
        sound.play(.cast, save: board.save)
        placePanel(size: Board.reelSize, near: origin, in: area)
        lakeWindow.orderFrontRegardless()
        updateFrames()
    }

    func placePanel(size: NSSize, near origin: NSRect, in area: NSRect?) {
        var frame = NSRect(x: origin.midX - size.width / 2, y: origin.midY - size.height / 2,
                           width: size.width, height: size.height)
        if let area {
            frame.origin.x = min(max(frame.minX, area.minX + 8), area.maxX - size.width - 8)
            frame.origin.y = min(max(frame.minY, area.minY + 8), area.maxY - size.height - 8)
        }
        if board.page == .fight, let area, CatCorner.frame(in:area).intersects(frame) {
            frame.origin.y = max(area.minY+8, CatCorner.frame(in:area).minY-size.height-8)
        }
        lakeWindow.setFrame(frame.integral, display: true)
    }

    @objc func moveTank(_ sender: NSMenuItem) {
        tank.moveToCorner(sender.tag)
    }

    @objc func sizeTank(_ sender: NSMenuItem) {
        tank.resize(to: CGFloat(sender.tag))
    }

    @objc func colorTank(_ sender: NSMenuItem) {
        guard let theme = TankTheme(rawValue: sender.tag), board.save.currentRank.rank >= theme.rank else { return }
        board.save.theme = theme.rawValue
        board.save.persist()
        tank.glassVisible = true
        UserDefaults.standard.set(false, forKey: "hide-aquarium-glass")
        tank.stock(board.save)
    }

    @objc func arrangeDecor() {
        if tank.editing {
            tank.interactive = false
        } else if board.page != .fight {
            handle(.editDecor)
        }
    }

    @objc func openShop() {
        guard board.page != .fight else { return }
        openLake()
        handle(.page(.gear))
    }

    @objc func chooseFish() {
        guard board.page != .fight else { return }
        openLake()
        handle(.page(.lineup))
    }

    @objc func toggleAquariumMusic() {
        board.save.aquariumMusic = board.save.aquariumMusic != true
        board.save.persist()
        updateAudio()
    }

    @objc func toggleGlass() {
        tank.glassVisible.toggle()
        UserDefaults.standard.set(!tank.glassVisible, forKey: "hide-aquarium-glass")
    }

    @objc func toggleInteraction() {
        tank.interactive.toggle()
        if tank.interactive { tankWindow.orderFrontRegardless() }
    }

    @objc func toggleTank() {
        tank.interactive = false
        if tankWindow.isVisible {
            tankWindow.orderOut(nil)
        } else if let area = screen?.visibleFrame {
            tank.stock(board.save)
            tank.restore(in: area)
            tankWindow.orderFrontRegardless()
        }
        updateFrames()
    }


    @objc func openScores() {
        guard board.page != .fight else { return }
        openLake()
        handle(.scores(false))
    }

    @objc func openLake() {
        board.arrived = board.time
        if let bossWindow { bossWindow.show(); return }
        if tank.editing { tank.interactive = false }
        if !lakeWindow.isVisible || [.landed, .escaped].contains(board.page) {
            board.page = .lake
            lakeWindow.setContentSize(Board.fullSize)
            if let area = screen?.visibleFrame {
                lakeWindow.setFrameOrigin(NSPoint(x: area.midX - 216, y: area.midY - 254))
            }
        }
        board.tide = Tide.at(Date())
        lakeWindow.orderFrontRegardless()
        updateFrames()
    }

    func handle(_ action: Action) {
        board.notice = ""
        switch action {
        case .getUpdate:
            if let version = board.updateVersion { updates.download(version) }
        case .postponeUpdate:
            updates.later()
        case .close, .first:
            if case .first = action, spotWindow.isVisible { cast(); return }
            let cancel = board.page == .fight
            board.page = .lake
            board.held = false
            lakeWindow.orderOut(nil)
            if cancel { schedule() }
            if case .first = action { surface() }
        case .records(let today, let sort, let page):
            board.todayOnly = today
            board.recordSort = sort
            board.recordPage = page
            board.page = .records
        case .speciesRecord(let id):
            board.page = .journal
            board.sheet = Species.byID[id].tide.rawValue
            board.selection = Species.byID[id].poolIndex
            board.historyPage = 0
        case .current(let choice):
            board.save.select(choice)
            board.save.persist()
            board.page = .lake
        case .scores(let practice):
            if board.frame.size != Board.fullSize { openLake() }
            board.practiceScores = practice
            board.page = .scores
        case .tankVisibility:
            toggleTank()
            lakeWindow.orderFrontRegardless()
        case .previewFrame(let frame):
            board.frameChoice = frame
        case .wearFrame(let frame):
            guard board.save.wearFrame(frame) else { return }
            board.save.persist()
            sound.play(.pop,save:board.save)
        case .dashboard(let theme):
            board.save.dashboardTheme = theme
            board.save.persist()
        case .browseLake(let item):
            board.lakeSelection = item
            board.page = .gear
        case .equipLake(let item):
            guard board.save.equipLake(item,stock:board.bosses) else { return }
            board.save.persist()
            sound.play(.pop, save:board.save)
        case .baitShop:
            board.page = .gear
            board.lakeSelection = nil
            board.showBait = true
        case .buyBait(let kind):
            guard board.save.buyBait(kind, at: Date()) else { return }
            board.save.persist()
            sound.play(.pop, save: board.save)
        case .daily:
            beginBoss(.morning, journal:true, standings:true)
            return
        case .bossJournal:
            beginBoss(Tide.allCases[board.sheet], journal: true)
            return
        case .bossPage(let show):
            board.showBosses = show
        case .toggleBoss(let tide):
            board.bosses.toggle(tide, in: &board.save)
            board.save.persist()
            tank.stock(board.save)
        case .stockPage(let delta):
            board.stockPage += delta
        case .pick(let id):
            var chosen = board.save.lineup ?? []
            if let index = chosen.firstIndex(of: id) {
                chosen.remove(at: index)
            } else if chosen.count < Aquarium.capacity && board.save.collected.contains(where: { $0.sprite == id }) {
                chosen.append(id)
            }
            board.save.lineup = chosen.isEmpty ? nil : chosen
            board.save.persist()
            tank.stock(board.save)
        case .autoStock:
            board.save.lineup = nil
            board.save.persist()
            tank.stock(board.save)
        case .editDecor:
            if board.save.ornaments.isEmpty {
                tank.interactive = false
                openShop()
                handle(.shop(.decor))
                return
            }
            let focus = board.page == .gear ? board.shopItem : nil
            handle(.aquarium)
            if !tank.glassVisible { toggleGlass() }
            tank.edit(focus)
        case .aquarium:
            tank.interactive = false
            board.page = .lake
            lakeWindow.orderOut(nil)
            if tankWindow.isVisible {
                tankWindow.orderFrontRegardless()
                updateFrames()
            } else {
                toggleTank()
            }
        case .nextTier:
            practiceGrade = Grade.allCases[(practiceGrade.rawValue + 1) % Grade.allCases.count]
            practice(board.fight!.mode)
            return
        case .practice(let mode):
            practice(mode)
            return
        case .reel:
            let game = board.fight!
            if game.mode == .bubbles && !board.started {
                board.started = true
                updateFrames()
                return
            }
            if game.mode != .chase {
                sound.play(game.hit ? (game.mode.timing ? .hook : .pop) : .miss, save: board.save)
                return
            }
            sound.play(.hook, save: board.save)
            board.held = true
            if board.started { return }
            board.started = true
        case .page(let page):
            let result = board.page == .landed ? board.fight?.fish : nil
            if board.frame.size != Board.fullSize { openLake() }
            board.page = page
            board.lakeSelection = nil
            if page == .frames { board.frameChoice = board.save.lakeFrame ?? .classic }
            if page == .lake { board.arrived = board.time }
            if page == .lineup { board.showBosses=false }
            if page == .gear { board.showBait = false; board.shopItem = board.save.activeRod }
            if page == .lineup {
                board.stockPage = 0
                tank.interactive = false
                lakeWindow.orderFrontRegardless()
            }
            if page == .journal {
                board.sheet = (result?.tide ?? board.tide).rawValue
                board.selection = result?.index
                board.historyPage = 0
            }
            if page == .settings { board.login = SMAppService.mainApp.status }
        case .pool(let pool):
            board.sheet = pool
            board.selection = nil
        case .inspect(let index):
            board.selection = index
            board.historyPage = 0
        case .outfit:
            if let i = board.selection {
                let name = Species.catalog[board.sheet][i].name
                guard let current = board.save.book[name]?.wearing else { return }
                board.save.book[name]?.wearing = !current
                board.save.persist()
                tank.stock(board.save)
            }
        case .share(let card):
            card.show()
            resultTime = board.time
        case .cat:
            guard let current = board.save.anglerCat else { return }
            board.save.anglerCat = !current
            board.save.persist()
            tank.stock(board.save)
        case .history(let delta):
            board.historyPage += delta
        case .volume(let channel, let percent, let finished):
            board.save.setVolume(channel, percent)
            updateAudio()
            board.needsDisplay = true
            if finished {
                board.save.persist()
                if channel == .effects { sound.play(.pop, save: board.save) }
            }
            return
        case .mute(let channel):
            board.save.toggleMute(channel)
            board.save.persist()
            if channel == .effects { sound.play(.pop, save: board.save) }
        case .shop(let tab):
            board.showBait = false
            board.lakeSelection = nil
            board.shopItem = tab.items.first(where: board.save.equipped) ?? tab.items[0]
        case .preview(let item):
            board.shopItem = item
        case .item(let item):
            guard board.save.equip(item.rawValue) else { return }
            board.save.persist()
            if item.tab == .scenes || item.tab == .decor {
                tank.style(board.save)
                if board.save.equipped(item) && !tank.glassVisible { toggleGlass() }
            }
            sound.play(.pop, save: board.save)
        case .pause, .quiet, .pace:
            switch action {
            case .pause: board.save.paused.toggle()
            case .quiet: board.save.quiet.toggle()
            default: board.save.pace = (board.save.pace + 1) % Save.rates.count
            }
            board.save.persist()
            if !board.save.allows(Date()) { hideSpot() }
            schedule()
        case .login:
            let service = SMAppService.mainApp
            do {
                switch service.status {
                case .enabled: try service.unregister()
                case .requiresApproval: SMAppService.openSystemSettingsLoginItems()
                default: try service.register()
                }
            } catch { board.notice = "Check Login Items in System Settings." }
            board.login = service.status
        }
        if board.page == .lake && board.save.needsFirstRipple && alarm?.isValid != true && !board.save.paused {
            schedule()
        }
        updateFrames()
    }

    private func updateAudio() {
        board.tide = Tide.at(Date())
        let ambient = !sleeping && bossWindow == nil
        let source: Sound.Radio = (ambient || (!sleeping && bossWindow?.journal == true)) && radioEnabled ? radio.station : .off
        sound.update(visible: ambient && lakeWindow.isVisible,
                     aquariumVisible: ambient && tankWindow.isVisible, board: board, radio: source)
    }

    private var showingCorner: Bool {
        if radioEnabled && radio.catchPreview != nil { return true }
        return cornerWindow.isVisible
    }

    func syncCorner() {
        let fishing = board.page == .fight
        let result = board.page == .landed || board.page == .escaped
        let age = corner.resultAge ?? 0
        guard !sleeping, lakeWindow.isVisible, fishing || (result && showingCorner && age < CatCorner.finishAt),
              let area = lakeWindow.screen?.visibleFrame else {
            if cornerWindow.isVisible { cornerWindow.orderOut(nil) }
            if radioEnabled { radio.catchPreview = nil; radio.needsDisplay = true }
            corner.finishedAt = nil
            corner.cycle = nil
            corner.caught = nil
            return
        }
        if fishing {
            if !showingCorner || corner.resultAge != nil { corner.began = board.time }
            corner.finishedAt = nil
            corner.cycle = nil
            corner.caught = nil
        } else if corner.finishedAt == nil {
            corner.finishedAt = board.time
            if board.page == .landed, let fish = board.fight?.fish.species {
                corner.caught = fish
                corner.cycle = Swimmer(fish,slot:0).cycle
            }
        }
        if radioEnabled {
            if cornerWindow.isVisible { cornerWindow.orderOut(nil) }
            radio.catchPreview = corner
            radio.needsDisplay = true
            return
        }
        let frame = CatCorner.frame(in:area)
        if frame != cornerWindow.frame { cornerWindow.setFrame(frame,display:false) }
        cornerWindow.alphaValue = fishing ? min(1,0.4+(board.time-corner.began)*5) : min(1,(CatCorner.finishAt-age)*3)
        if !cornerWindow.isVisible { cornerWindow.orderFrontRegardless() }
        corner.needsDisplay = true
    }

    func updateFrames() {
        board.tankShowing = tankWindow.isVisible
        syncCorner()
        var showingGame = lakeWindow.isVisible || tankWindow.isVisible || bossWindow != nil
        if radioEnabled {
            let show = !sleeping && bossWindow == nil
            if show && !radioWindow.isVisible {
                radio.position()
                radioWindow.orderFrontRegardless()
            }
            if !show && radioWindow.isVisible { radioWindow.orderOut(nil) }
            if show { showingGame = true; radio.needsDisplay = true }
        }
        updateAudio()
        board.blur?.isHidden = !board.playing
        board.blur?.layer?.cornerRadius = board.page == .fight ? 18 : 22
        animation?.invalidate()
        board.needsDisplay = true
        guard !sleeping && (showingGame || spotWindow.isVisible) else { return }
        lastFrame = ProcessInfo.processInfo.systemUptime
        let idleFPS = tankWindow.isVisible ? 24.0 : 10.0
        let animatingResult = corner.resultAge != nil
        let fps = animatingResult ? 30.0 : board.page == .fight ? (board.started ? 60.0 : 24.0) : idleFPS
        animation = Timer(timeInterval: 1 / fps, repeats: true) { [weak self] _ in self?.frame() }
        RunLoop.main.add(animation!, forMode: .common)
    }

    func frame() {
        let now = ProcessInfo.processInfo.systemUptime
        let dt = now - lastFrame
        lastFrame = now
        if board.tide != Tide.at(Date()) { updateAudio() }
        sound.advanceMusic(dt)
        if radioEnabled && radioWindow.isVisible && radio.catchPreview == nil && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            radio.clock += dt
            if radio.clock - lastRadioDraw >= 0.095 {
                lastRadioDraw = radio.clock
                radio.needsDisplay = true
            }
        }
        if tankWindow.isVisible { tank.advance(dt) }
        if spotWindow.isVisible {
            spot.elapsed += dt
            spotWindow.alphaValue = max(0, min(1, spot.elapsed * 3, spotDuration - spot.elapsed))
            spot.needsDisplay = true
            if spot.elapsed >= spotDuration || board.save.paused {
                hideSpot()
                if alarm?.isValid != true { schedule() }
            }
        }
        guard lakeWindow.isVisible else { return }
        board.time += dt
        let cue = board.liftStarted + CatCorner.liftDelay + 0.42
        if board.page == .landed && board.time-dt < cue && board.time >= cue {
            sound.play(.caught, save: board.save)
        }
        if showingCorner {
            let fading = corner.resultAge != nil
            syncCorner()
            if fading && !showingCorner { updateFrames() }
        }
        if board.playing && board.page != .fight && board.time - resultTime > (12) {
            handle(.close)
            return
        }
        if board.page == .fight && board.started {
            let misses = board.fight!.misses
            board.fight!.tick(min(0.1, dt), held: board.held)
            let game = board.fight!
            if game.misses > misses { sound.play(.miss, save: board.save) }
            if game.mode == .chase {
                sound.wind(board.held && game.onTarget && !game.finished, save: board.save)
                if game.finished && !game.won { sound.play(.miss, save: board.save) }
            }
            if game.finished {
                board.result = board.save.complete(game)
                board.liftStarted = board.time
                if board.result.total > 0 && tankWindow.isVisible {
                    tank.stock(board.save, showing: game.fish.species)
                }
                board.save.persist()
                daily.flush()
                resultTime = board.time
                board.page = game.won ? .landed : .escaped
                board.held = false
                placePanel(size: Board.playSize, near: lakeWindow.frame, in: lakeWindow.screen?.visibleFrame)
                schedule()
                updateFrames()
            }
        }
        if board.page == .frames { board.needsDisplay = true }
        if [.lake, .gear, .currents, .fight, .landed, .escaped].contains(board.page) { board.needsDisplay = true }
    }
}

private final class LakeItem: NSMenuItem {
    var run: () -> Void = {}
    @objc func invoke() { run() }
}
extension Deskpond {
    @objc func openWardrobe() {
        openLake()
        handle(.browseLake(.outfit(board.save.pierStyle?.outfit ?? 0)))
    }

    func lakeMenu() -> NSMenu {
        let menu=NSMenu()
        let save=board.save, style=save.pierStyle ?? PierStyle()
        let stock=board.bosses
        func entry(_ list:NSMenu, _ name:String, _ selected:Bool = false, enabled: Bool = true, action:@escaping ()->Void) {
            let item=LakeItem(title:name,action:enabled ? #selector(LakeItem.invoke):nil,keyEquivalent:"")
            item.run=action
            item.target=item
            item.state=selected ? .on : .off
            list.addItem(item)
        }
        func group(_ name:String) -> NSMenu {
            let list=NSMenu()
            menu.addItem(withTitle:name,action:nil,keyEquivalent:"").submenu=list
            return list
        }
        func change(_ edit:(inout PierStyle)->Void) {
            var value=board.save.pierStyle ?? PierStyle()
            edit(&value)
            board.save.pierStyle=value
            board.save.persist()
            tank.style(board.save)
            openLake()
            board.needsDisplay=true
        }
        menu.addItem(withTitle:"\(PierStyle.licenses[save.license]) · \(save.total) landed",action:nil,keyEquivalent:"")
        for section in LakeSection.allCases {
            entry(menu,section.rawValue+"…") {
                self.openLake()
                let current = self.board.save.pierStyle ?? PierStyle()
                if let item = section.items.first(where: { $0.active(current) }) {
                    self.handle(.browseLake(item))
                }
            }
        }
        menu.addItem(.separator())
        let gear=group("Boss rewards")
        for tide in Tide.allCases {
            let i=tide.rawValue, n=stock.count(tide)
            entry(gear,PierStyle.gear[i]+(n<5 ? " · \(tide.bossName) \(n)/5":""),style.bossGear.contains(i),enabled:n==5){
                change { if !$0.bossGear.insert(i).inserted { $0.bossGear.remove(i) } }
            }
        }
        let sets=group("Aquarium exhibits")
        entry(sets,"None",style.exhibit==0){change{$0.exhibit=0}}
        for tide in Tide.allCases {
            let i=tide.rawValue+1, n=save.exhibitCount(tide)
            let goal=Species.catalog[tide.rawValue].filter{$0.grade == .common}.count
            entry(sets,PierStyle.exhibits[i]+" · \(tide.name) Commons \(n)/\(goal)",style.exhibit==i,enabled:n==goal){change{$0.exhibit=i}}
        }
        menu.addItem(.separator())
        let card=TankPostcard(save,page:tank.page,bosses:stock,date:Date())
        menu.addItem(withTitle:card.goal(),action:nil,keyEquivalent:"")
        entry(menu,"Save aquarium invitation…") {
            self.saveArt("Deskpond-visit",.json){try JSONEncoder().encode(card)}
        }
        entry(menu,"Visit a friend's aquarium…") { self.visitAquarium(card) }
        let photos=group("Photo mode")
        entry(photos,"Fishing cat postcard…") {
            self.saveArt("Deskpond-postcard",.png){try LakePhoto.postcard(save,recap:false)}
        }
        entry(photos,"My year in Deskpond…") {
            self.saveArt("Deskpond-year",.png){try LakePhoto.postcard(save,recap:true)}
        }
        for (title,animated) in [("Aquarium wallpaper…",false),("Animated aquarium · GIF…",true)] {
            entry(photos,title) { self.saveArt("Deskpond-aquarium",animated ? .gif:.png) {
                try await LakePhoto.wallpaper(card,animated:animated)
            }}
        }
        return menu
    }

    private func saveArt(_ name:String, _ kind:UTType, render:@escaping @MainActor () async throws ->Data) {
        let panel=NSSavePanel()
        panel.allowedContentTypes=[kind]
        panel.nameFieldStringValue=name+"."+(kind.preferredFilenameExtension ?? "")
        if kind == .json {panel.message="Share only the displayed tank, current week and species found this week. No profile or save file."}
        panel.level = .floating
        NSApp.activate(ignoringOtherApps:true)
        guard panel.runModal() == .OK, let url=panel.url else {return}
        Task { @MainActor in
            do { try await render().write(to:url,options:.atomic) }
            catch { NSApp.presentError(error) }
        }
    }

    private func visitAquarium(_ own:TankPostcard) {
        let panel=NSOpenPanel()
        panel.allowedContentTypes=[.json]
        panel.level = .floating
        NSApp.activate(ignoringOtherApps:true)
        guard panel.runModal() == .OK, let url=panel.url else {return}
        do {
            let handle=try FileHandle(forReadingFrom:url)
            defer {try? handle.close()}
            guard let data=try handle.read(upToCount:32769),data.count<=32768,
                  let guest=try? JSONDecoder().decode(TankPostcard.self,from:data),guest.valid else {
                throw CocoaError(.fileReadCorruptFile)
            }
            presentTank(guest,own:own,friend:nil)
        } catch {NSApp.presentError(error)}
    }

    func boardSnapshot() -> TankPostcard {
        TankPostcard(board.save,page:tank.page,bosses:board.bosses,date:Date())
    }

    func presentTank(_ guest:TankPostcard,own:TankPostcard,friend:String?) {
        let preview=Aquarium(frame:NSRect(origin:.zero,size:Aquarium.size))
        preview.visit(guest)
        let dialog=NSAlert()
        dialog.messageText=friend.map { "Visiting " + $0 } ?? own.goal(with:guest)
        dialog.informativeText=friend != nil ? "Shared aquarium · Your own tank stays unchanged." : guest.week==own.week ? "Different species landed together this week. Your tank stays unchanged." : "This invitation is from another week. Only this week’s catches count."
        dialog.accessoryView=preview
        dialog.addButton(withTitle:friend == nil ? "Return to my lake" : "Back to leaderboard")
        dialog.window.level = .floating
        dialog.window.ignoresMouseEvents=false
        let clock=Timer(timeInterval:1.0/24,repeats:true){_ in preview.advance(1.0/24)}
        RunLoop.main.add(clock,forMode:.common)
        defer {clock.invalidate()}
        dialog.runModal()
    }
}
