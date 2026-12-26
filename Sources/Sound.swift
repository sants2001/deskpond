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

    private let background = player("Lake", "m4a", 0.21)
    private let effects = Dictionary(uniqueKeysWithValues: Cue.allCases.map {
        ($0, player($0.rawValue, "wav", $0 == .reel ? 0.18 : 0.45))
    })

    init() {
        background?.numberOfLoops = -1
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

    func update(visible: Bool, save: Save) {
        if visible && save.muteMusic != true {
            if background?.isPlaying == false { background?.play() }
        } else {
            background?.pause()
        }
        if !visible || save.muteEffects == true {
            for effect in effects.values { effect?.stop() }
        }
    }
}
