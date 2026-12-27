import AVFoundation

final class Sound {
    enum Cue: String, CaseIterable { case cast, reel, hook, pop, miss, caught = "catch" }

    private static func player(_ name: String, _ ext: String, _ volume: Float) -> AVAudioPlayer? {
        guard let url = Bundle.main.url(forResource: name, withExtension: ext),
              let player = try? AVAudioPlayer(contentsOf: url) else { return nil }
        player.volume = volume
        player.prepareToPlay()
        return player
    }

    static func theme(for board: Board, visible: Bool) -> String? {
        guard visible && board.save.muteMusic != true else { return nil }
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
        ($0, player($0.rawValue, "wav", $0 == .reel ? 0.18 : 0.45))
    })

    init() {
        (effects[.reel] ?? nil)?.numberOfLoops = -1
    }

    func wind(_ active: Bool, save: Save) {
        guard let reel = effects[.reel] ?? nil else { return }
        let shouldPlay = active && save.muteEffects != true
        guard reel.isPlaying != shouldPlay else { return }
        if shouldPlay { reel.play() } else { reel.pause() }
    }

    func play(_ cue: Cue, save: Save) {
        guard save.muteEffects != true, let sound = effects[cue] ?? nil else { return }
        if cue == .hook || cue == .pop {
            sound.enableRate = true
            sound.rate = Float.random(in: 0.93...1.10)
        }
        sound.currentTime = 0
        sound.play()
    }

    func update(visible: Bool, board: Board) {
        let save = board.save
        let name = Self.theme(for: board, visible: visible)
        if let name, themes[name] == nil {
            themes[name] = Self.player(name, "m4a", 0)
            themes[name]?.numberOfLoops = -1
        }
        let next = name.flatMap { themes[$0] }
        if next !== background {
            background?.pause()
            background = next
            next?.volume = 0
        }
        if let next, !next.isPlaying {
            next.play()
            next.setVolume(0.21, fadeDuration: 0.12)
        }
        if !visible || save.muteEffects == true {
            for effect in effects.values { effect?.stop() }
        }
    }
}
