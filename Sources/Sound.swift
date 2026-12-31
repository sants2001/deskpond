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

    enum Radio: Equatable {
        case off, paused, tuned(String)
    }

    static func theme(for board: Board, visible: Bool, aquariumVisible: Bool = false, radio: Radio = .off) -> String? {
        guard !board.save.silent(.music) else { return nil }
        let game = visible && (board.page == .fight)
        if !game, case .tuned(let track) = radio { return track }
        if radio == .paused && !game { return nil }
        if !visible { return aquariumVisible && board.save.aquariumMusic == true ? board.tide.name : nil }
        guard board.page == .fight, let mode = board.fight?.mode else { return board.tide.name }
        switch mode {
        case .rings: return "Rings"
        case .chase: return "Chase"
        case .bubbles: return "Bubbles"
        case .dial: return "Dial"
        }
    }

    static func mix(for board: Board, visible: Bool, aquariumVisible: Bool = false, radio: Radio = .off) -> (name: String?, volume: Float) {
        let name = theme(for: board, visible: visible, aquariumVisible: aquariumVisible, radio: radio)
        if case .tuned(let station) = radio, name == station {
            return ("Radio" + station, Float(board.save.level(.music)) / 100)
        }
        return (name, 0.21 * board.save.gain(.music))
    }

    private var themes: [String: AVAudioPlayer] = [:]
    private var background: AVAudioPlayer?
    private var outgoing: AVAudioPlayer?
    private var outgoingVolume: Float = 0
    private var fade: Float = 0
    private var musicVolume: Float = 0
    private var tuned = false
    private var retryAfter: Double = 0

    func advanceMusic(_ dt: Double) {
        if tuned {
            retryAfter -= dt
            if retryAfter <= 0 {
                retryAfter = 1
                if let background, !background.isPlaying {
                    background.play()
                    background.volume = outgoing == nil ? musicVolume : musicVolume * fade
                }
            }
        }
        guard let outgoing else { return }
        fade = min(1, fade + Float(dt) / 2)
        outgoing.volume = outgoingVolume * (1 - fade)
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

    private var arrivalSound: AVAudioPlayer?
    func arrival(_ tide: Tide, save: Save) {
        guard !save.silent(.effects),let sound=Self.player("BossEffects","wav") else {return}
        let clip=[(2.71,1.26),(31.263,1.77),(26.673,2.18)][tide.rawValue]
        arrivalSound=sound
        sound.volume=0.19*save.gain(.effects)
        sound.currentTime=clip.0
        sound.play()
        DispatchQueue.main.asyncAfter(deadline:.now()+clip.1) { [weak sound] in sound?.stop() }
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

    func update(visible: Bool, aquariumVisible: Bool, board: Board, radio: Radio = .off) {
        let save = board.save
        let (name, volume) = Self.mix(for: board, visible: visible, aquariumVisible: aquariumVisible, radio: radio)
        if let name, themes[name] == nil {
            themes[name] = Self.player(name, "m4a")
            themes[name]?.numberOfLoops = -1
        }
        let next = name.flatMap { themes[$0] }
        musicVolume = volume
        tuned = name?.hasPrefix("Radio") == true
        if next !== background {
            outgoing?.pause()
            outgoing = nil
            let ambient = ["Morning","Afternoon","Night","Lake"] + themes.keys.filter { $0.hasPrefix("Radio") }
            if let next, let background, ambient.contains(where: { themes[$0] === background }),
               ambient.contains(where: { themes[$0] === next }) {
                outgoing = background
                outgoingVolume = background.volume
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
