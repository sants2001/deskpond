import AVFoundation

final class Sound {
    enum Cue: String, CaseIterable { case cast, reel, hook, pop, miss, caught = "catch" }

    private static func player(_ name: String, _ ext: String) -> AVAudioPlayer? {
        guard let url = Bundle.main.url(forResource: name, withExtension: ext),
              let player = try? AVAudioPlayer(contentsOf: url) else { return nil }
        player.volume = 0
        player.prepareToPlay()
        return player
    }

    static func theme(for board: Board, visible: Bool, aquariumVisible: Bool = false) -> String? {
        guard !board.save.silent(.music) else { return nil }
        if !visible { return aquariumVisible && board.save.aquariumMusic == true ? board.tide.name : nil }
        guard board.page == .fight, let mode = board.fight?.mode else { return board.tide.name }
        switch mode {
        case .rings: return "Rings"
        case .chase: return "Chase"
        case .bubbles: return "Bubbles"
        case .dial: return "Dial"
        }
    }

    private var themes: [String: AVAudioPlayer] = [:]
    private var background: AVAudioPlayer?
    private var outgoing: AVAudioPlayer?
    private var fade: Float = 0
    private var musicVolume: Float = 0

    func advanceMusic(_ dt: Double) {
        guard let outgoing else { return }
        fade = min(1, fade + Float(dt) / 2)
        outgoing.volume = musicVolume * (1 - fade)
        background?.volume = musicVolume * fade
        if fade == 1 {
            outgoing.pause()
            self.outgoing = nil
        }
    }
    private let effects = Dictionary(uniqueKeysWithValues: Cue.allCases.map {
        ($0, player($0.rawValue, "wav"))
    })

    init() {
        (effects[.reel] ?? nil)?.numberOfLoops = -1
    }

    func wind(_ active: Bool, save: Save) {
        guard let reel = effects[.reel] ?? nil else { return }
        let shouldPlay = active && !save.silent(.effects)
        guard reel.isPlaying != shouldPlay else { return }
        if shouldPlay { reel.volume = 0.18 * save.gain(.effects); reel.play() } else { reel.pause() }
    }

    func play(_ cue: Cue, save: Save) {
        guard !save.silent(.effects), let sound = effects[cue] ?? nil else { return }
        sound.volume = 0.45 * save.gain(.effects)
        if cue == .hook || cue == .pop {
            sound.enableRate = true
            sound.rate = Float.random(in: 0.93...1.10)
        }
        sound.currentTime = 0
        sound.play()
    }

    func update(visible: Bool, aquariumVisible: Bool, board: Board) {
        let save = board.save
        let name = Self.theme(for: board, visible: visible, aquariumVisible: aquariumVisible)
        if let name, themes[name] == nil {
            themes[name] = Self.player(name, "m4a")
            themes[name]?.numberOfLoops = -1
        }
        let next = name.flatMap { themes[$0] }
        musicVolume = 0.21 * save.gain(.music)
        if next !== background {
            outgoing?.pause()
            outgoing = nil
            if let next, let background, Tide.allCases.contains(where: { themes[$0.name] === background }),
               themes[board.tide.name] === next {
                outgoing = background
                fade = 0
            } else {
                background?.pause()
            }
            background = next
            next?.volume = 0
        }
        if let next, !next.isPlaying {
            next.play()
            if outgoing == nil { next.setVolume(musicVolume, fadeDuration: 0.12) }
        } else if outgoing == nil && next?.volume != musicVolume {
            next?.volume = musicVolume
        }
        for (cue, player) in effects {
            if !visible || save.silent(.effects) { player?.stop() }
            else { player?.volume = (cue == .reel ? 0.18 : 0.45) * save.gain(.effects) }
        }
    }
}
