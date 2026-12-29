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
    window.ignoresMouseEvents = view is CatCorner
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

final class CatCorner: NSView {
    override var isFlipped: Bool { true }
    let board: Board
    init(board: Board) {
        self.board = board
        super.init(frame:NSRect(x:0,y:0,width:208,height:88))
    }
    required init?(coder: NSCoder) { nil }

    var began = 0.0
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
        if let age = resultAge {
            let lift = CatchLift(age)
            lake(board.tide,age,board.save,lift:lift,emptyHook:caught == nil)
            if let caught { lift.drawFishOnLine(caught,cycle:cycle) }
        } else {
            let t = board.time-began
            lake(board.tide,t,board.save,castAge:t)
        }
        NSColor.white.withAlphaComponent(0.38).setStroke()
        outline.stroke()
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
    let updates = UpdateChecker()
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
        updates.canRestart = { [weak self] in self?.board.playing == false }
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
        if board.save.total == 0 {
            openLake()
        } else {
            status.length = NSStatusItem.variableLength
            status.button?.title = " Deskpond"
            DispatchQueue.main.asyncAfter(deadline: .now() + 6) { [weak self] in
                self?.status.button?.title = ""
                self?.status.length = NSStatusItem.squareLength
            }
        }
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
        add("Open Deskpond", #selector(openLake))
        if board.page != .fight {
            add("Tackle Shop…", #selector(openShop))
            add("Best Scores", #selector(openScores))
        }
        if board.page != .fight || board.fight?.practice == true {
            let practiceMenu = NSMenu()
            for (index, mode) in ReelGame.allCases.enumerated() {
                let item = practiceMenu.addItem(withTitle: mode.rawValue, action: #selector(tryGame), keyEquivalent: "")
                item.target = self
                item.tag = index
            }
            menu.addItem(withTitle: "Practice", action: nil, keyEquivalent: "").submenu = practiceMenu
        }
        menu.addItem(.separator())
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
        add(board.updateVersion.map { "Update to Deskpond " + $0 + "…" } ?? "Check for Updates…", #selector(checkUpdates))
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
        board.firstRippleAt = nil
        guard !sleeping && !board.save.paused else { return }
        let intro = board.save.firstRippleDelay(at: Date())
        if intro != nil && lakeWindow.isVisible && board.page != .lake { return }
        let delay = intro ?? board.save.waitTime()
        alarm = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
            guard let self else { return }
            self.board.firstRippleAt = nil
            if intro != nil && self.lakeWindow.isVisible && self.board.page != .lake { return }
            if self.board.save.allows(Date()) && !self.board.playing {
                self.surface()
            } else {
                self.schedule()
            }
        }
        if intro != nil { board.firstRippleAt = alarm?.fireDate }
    }

    func surface() {
        guard let area = screen?.visibleFrame.insetBy(dx: 28, dy: 30) else { schedule(); return }
        alarm?.invalidate()
        guard let origin = randomSpot(in: area, size: spot.frame.size, pointer: NSEvent.mouseLocation,
                                      avoiding: lakeWindow.isVisible ? lakeWindow.frame : nil,
                                      tank: tankWindow.isVisible ? tankWindow.frame : nil) else {
            schedule()
            return
        }
        spot.elapsed = 0
        spotDuration = Double.random(in: 22...38)
        spotWindow.setFrameOrigin(origin)
        spotWindow.alphaValue = 0.1
        spotWindow.orderFrontRegardless()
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
        let seen: Set<String> = board.save.activeRod == .scout ? Set(board.save.book.keys) : []
        let encounter = Fight(fish: Catch.roll(tide: Tide.at(Date()), avoiding: seen), rod: board.save.rod, mode: mix.next())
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
        start(Fight(fish: fish, rod: board.save.rod, mode: mode, practice: true), near: origin, in: area)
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
        case .scores(let practice):
            if board.frame.size != Board.fullSize { openLake() }
            board.practiceScores = practice
            board.page = .scores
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
            if page == .gear { board.shopItem = board.save.activeRod }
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
        sound.update(visible: !sleeping && lakeWindow.isVisible,
                     aquariumVisible: !sleeping && tankWindow.isVisible, board: board)
    }

    func syncCorner() {
        let fishing = board.page == .fight
        let result = board.page == .landed || board.page == .escaped
        let age = corner.resultAge ?? 0
        guard !sleeping, lakeWindow.isVisible, fishing || (result && cornerWindow.isVisible && age < 1.5),
              let area = lakeWindow.screen?.visibleFrame else {
            if cornerWindow.isVisible { cornerWindow.orderOut(nil) }
            corner.finishedAt = nil
            corner.cycle = nil
            corner.caught = nil
            return
        }
        if fishing {
            if !cornerWindow.isVisible || corner.resultAge != nil { corner.began = board.time }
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
        let frame = CatCorner.frame(in:area)
        if frame != cornerWindow.frame { cornerWindow.setFrame(frame,display:false) }
        cornerWindow.alphaValue = fishing ? min(1,0.4+(board.time-corner.began)*5) : min(1,(1.5-age)*3)
        if !cornerWindow.isVisible { cornerWindow.orderFrontRegardless() }
        corner.needsDisplay = true
    }

    func updateFrames() {
        syncCorner()
        let showingGame = lakeWindow.isVisible || tankWindow.isVisible
        updateAudio()
        board.blur?.isHidden = !board.playing
        board.blur?.layer?.cornerRadius = board.page == .fight ? 18 : 22
        animation?.invalidate()
        board.needsDisplay = true
        guard !sleeping && (showingGame || spotWindow.isVisible) else { return }
        lastFrame = ProcessInfo.processInfo.systemUptime
        let idleFPS = tankWindow.isVisible ? 24.0 : 10.0
        let fps = corner.resultAge != nil ? 30.0 : board.page == .fight ? (board.started ? 60.0 : 24.0) : idleFPS
        animation = Timer(timeInterval: 1 / fps, repeats: true) { [weak self] _ in self?.frame() }
        RunLoop.main.add(animation!, forMode: .common)
    }

    func frame() {
        let now = ProcessInfo.processInfo.systemUptime
        let dt = now - lastFrame
        lastFrame = now
        if board.tide != Tide.at(Date()) { updateAudio() }
        sound.advanceMusic(dt)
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
        if cornerWindow.isVisible {
            let fading = corner.resultAge != nil
            syncCorner()
            if fading && !cornerWindow.isVisible { updateFrames() }
        }
        if board.playing && board.page != .fight && board.time - resultTime > 12 {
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
                if game.won { sound.play(.caught, save: board.save) }
                if board.result.total > 0 && tankWindow.isVisible {
                    tank.stock(board.save, showing: game.fish.species)
                }
                board.save.persist()
                resultTime = board.time
                board.page = game.won ? .landed : .escaped
                board.held = false
                placePanel(size: Board.playSize, near: lakeWindow.frame, in: lakeWindow.screen?.visibleFrame)
                schedule()
                updateFrames()
            }
        }
        if [.lake, .gear, .fight, .landed, .escaped].contains(board.page) { board.needsDisplay = true }
    }
}
