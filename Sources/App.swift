import AppKit
import ServiceManagement

final class Spot: NSView {
    var cast: () -> Void = {}
    var elapsed = 0.0
    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func draw(_ dirtyRect: NSRect) {
        NSColor.clear.setFill()
        bounds.fill(using: .copy)
        ripple(elapsed)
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
    window.hidesOnDeactivate = false
    window.level = .floating
    window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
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

final class Deskpond: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let board = Board(frame: NSRect(origin: .zero, size: Board.fullSize))
    let spot = Spot(frame: NSRect(x: 0, y: 0, width: 144, height: 68))
    lazy var lakeWindow = overlay(board)
    lazy var spotWindow = overlay(spot)
    let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    let sound = Sound()
    var alarm: Timer?
    var animation: Timer?
    var lastFrame = 0.0
    var sleeping = false
    var spotDuration = 0.0
    var resultTime = 0.0
    var screen: NSScreen? {
        NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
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
        if CommandLine.arguments.contains("--test-ripples") {
            board.save.pace = 3
            board.save.persist()
        } else if board.save.total == 0 {
            openLake()
        }
        schedule()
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
        add("Open Deskpond", #selector(openLake))
        if spotWindow.isVisible { add("Cast now", #selector(cast)) }
        add(board.save.paused ? "Resume ripples" : "Pause ripples", #selector(togglePause))
        menu.addItem(.separator())
        add("Quit Deskpond", #selector(quit))
    }

    @objc func quit() { NSApp.terminate(nil) }
    @objc func togglePause() { handle(.pause) }
    @objc func sleep() {
        sleeping = true
        alarm?.invalidate()
        hideSpot()
        board.held = false
        updateFrames()
    }
    @objc func wake() {
        sleeping = false
        schedule()
        updateFrames()
    }

    func schedule() {
        alarm?.invalidate()
        guard !sleeping && !board.save.paused else { return }
        let delay = board.save.waitTime()
        alarm = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
            guard let self else { return }
            if self.board.save.allows(Date()) && !self.board.playing {
                self.surface()
            } else {
                self.schedule()
            }
        }
        alarm?.tolerance = board.save.testing ? 0 : min(5, delay * 0.02)
    }

    func surface() {
        guard let area = screen?.visibleFrame.insetBy(dx: 28, dy: 30) else { schedule(); return }
        alarm?.invalidate()
        guard let origin = randomSpot(in: area, size: spot.frame.size, pointer: NSEvent.mouseLocation,
                                      avoiding: lakeWindow.isVisible ? lakeWindow.frame : nil) else {
            schedule()
            return
        }
        spot.elapsed = 0
        spotDuration = board.save.testing ? 9 : Double.random(in: 22...38)
        spotWindow.setFrameOrigin(origin)
        spotWindow.alphaValue = 0.1
        spotWindow.orderFrontRegardless()
        if board.save.testing { schedule() }
        updateFrames()
    }

    func hideSpot() {
        spotWindow.orderOut(nil)
        updateFrames()
    }

    @objc func cast() {
        guard spotWindow.isVisible else { return }
        alarm?.invalidate()
        let origin = spotWindow.frame
        let area = spotWindow.screen?.visibleFrame
        hideSpot()
        board.started = false
        board.held = false
        board.fight = Fight(fish: Catch.roll(tide: Tide.at(Date())), rod: board.save.rod)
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
        lakeWindow.setFrame(frame.integral, display: true)
    }

    @objc func openLake() {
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
        case .close, .first:
            let cancel = board.page == .fight
            board.page = .lake
            board.held = false
            lakeWindow.orderOut(nil)
            if cancel { schedule() }
            if case .first = action { surface() }
        case .reel:
            sound.play(.reel, save: board.save)
            board.held = true
            if board.started { return }
            board.started = true
        case .page(let page):
            let result = board.page == .landed ? board.fight?.fish : nil
            if board.frame.size != Board.fullSize { openLake() }
            board.page = page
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
        case .history(let delta):
            board.historyPage += delta
        case .music:
            board.save.muteMusic = board.save.muteMusic != true
            board.save.persist()
        case .effects:
            board.save.muteEffects = board.save.muteEffects != true
            board.save.persist()
            sound.play(.reel, save: board.save)
        case .item(let index):
            board.save.equip(index)
            board.save.persist()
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
        updateFrames()
    }

    func updateFrames() {
        sound.update(visible: !sleeping && lakeWindow.isVisible, save: board.save)
        board.blur?.isHidden = !board.playing
        board.blur?.layer?.cornerRadius = board.page == .fight ? 26 : 22
        animation?.invalidate()
        board.needsDisplay = true
        guard !sleeping && (lakeWindow.isVisible || spotWindow.isVisible) else { return }
        lastFrame = ProcessInfo.processInfo.systemUptime
        let fps = board.page == .fight && board.started ? 40.0 : 10.0
        animation = Timer(timeInterval: 1 / fps, repeats: true) { [weak self] _ in self?.frame() }
        RunLoop.main.add(animation!, forMode: .common)
    }

    func frame() {
        let now = ProcessInfo.processInfo.systemUptime
        let dt = now - lastFrame
        lastFrame = now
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
        board.tide = Tide.at(Date())
        if board.playing && board.page != .fight && board.time - resultTime > (board.save.testing ? 9 : 12) {
            handle(.close)
            return
        }
        if board.page == .fight && board.started {
            board.fight!.tick(min(0.1, dt), held: board.held)
            let game = board.fight!
            if game.finished {
                if game.won {
                    sound.play(.caught, save: board.save)
                    board.save.land(game.fish)
                    board.save.persist()
                }
                resultTime = board.time
                board.page = game.won ? .landed : .escaped
                board.held = false
                placePanel(size: Board.playSize, near: lakeWindow.frame, in: lakeWindow.screen?.visibleFrame)
                schedule()
                updateFrames()
            }
        }
        if [.lake, .fight, .landed, .escaped].contains(board.page) { board.needsDisplay = true }
    }
}
