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
        if !visible { return aquariumVisible && board.save.aquariumMusic == true ? "Lake" : nil }
        guard board.page == .fight, let mode = board.fight?.mode else { return "Lake" }
        switch mode {
        case .rings: return "Rings"
        case .chase: return "Chase"
        case .bubbles: return "Bubbles"
        case .dial: return "Dial"
        }
    }

    private var themes: [String: AVAudioPlayer] = [:]
    private var background: AVAudioPlayer?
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
        if next !== background {
            background?.pause()
            background = next
            next?.volume = 0
        }
        let volume = 0.21 * save.gain(.music)
        if let next, !next.isPlaying {
            next.play()
            next.setVolume(volume, fadeDuration: 0.12)
        } else if next?.volume != volume {
            next?.volume = volume
        }
        for (cue, player) in effects {
            if !visible || save.silent(.effects) { player?.stop() }
            else { player?.volume = (cue == .reel ? 0.18 : 0.45) * save.gain(.effects) }
        }
    }
}
