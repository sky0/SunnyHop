import Foundation
import SwiftUI

/// High-level screen state for the SunnyHop app.
enum GamePhase: Equatable {
    case title
    case playing
    case paused
    case levelClear
    case gameOver
    case victory
}

/// Shared observable state bridging SpriteKit game loop and SwiftUI overlays.
@MainActor
final class GameState: ObservableObject {
    static let highScoreKey = "SunnyHop.HighScore"
    static let mutedKey = "SunnyHop.Muted"
    static let maxLives = 5

    @Published var phase: GamePhase = .title
    @Published var score: Int = 0
    @Published var highScore: Int = 0
    @Published var coins: Int = 0
    @Published var lives: Int = 3
    @Published var levelIndex: Int = 0
    @Published var timeRemaining: Int = 300
    @Published var isBig: Bool = false
    @Published var isMuted: Bool = false
    @Published var levelBonus: Int = 0
    @Published var isNewHighScore: Bool = false

    /// Incremented to tell the SpriteKit scene to rebuild/restart the current level.
    @Published var sceneCommandID: Int = 0
    var pendingCommand: SceneCommand = .none

    enum SceneCommand {
        case none
        case startNewGame(levelIndex: Int)
        case restartLevel
        case nextLevel
        case returnToTitle
        case resume
    }

    var currentWorldLabel: String {
        let levels = LevelLibrary.all
        guard levels.indices.contains(levelIndex) else { return "1-1" }
        return levels[levelIndex].worldLabel
    }

    var hasNextLevel: Bool {
        levelIndex + 1 < LevelLibrary.all.count
    }

    init() {
        let defaults = UserDefaults.standard
        highScore = defaults.integer(forKey: Self.highScoreKey)
        isMuted = defaults.bool(forKey: Self.mutedKey)
    }

    func toggleMute() {
        isMuted.toggle()
        UserDefaults.standard.set(isMuted, forKey: Self.mutedKey)
        SoundManager.shared.isMuted = isMuted
    }

    func addScore(_ points: Int) {
        score += points
        if score > highScore {
            highScore = score
            isNewHighScore = true
            UserDefaults.standard.set(highScore, forKey: Self.highScoreKey)
        }
    }

    func addCoin(count: Int = 1) {
        coins += count
        addScore(100 * count)
        if coins >= 100 {
            coins -= 100
            if lives < Self.maxLives {
                lives += 1
            }
            SoundManager.shared.play(.oneUp)
        }
    }

    func startGame(at level: Int = 0) {
        levelIndex = max(0, min(level, LevelLibrary.all.count - 1))
        score = 0
        coins = 0
        lives = 3
        isBig = false
        levelBonus = 0
        isNewHighScore = false
        timeRemaining = LevelLibrary.all[levelIndex].timeLimit
        phase = .playing
        send(.startNewGame(levelIndex: levelIndex))
    }

    func restartLevel() {
        isBig = false
        timeRemaining = LevelLibrary.all[levelIndex].timeLimit
        phase = .playing
        send(.restartLevel)
    }

    func advanceToNextLevel() {
        guard hasNextLevel else {
            phase = .victory
            return
        }
        levelIndex += 1
        timeRemaining = LevelLibrary.all[levelIndex].timeLimit
        phase = .playing
        send(.nextLevel)
    }

    func pause() {
        guard phase == .playing else { return }
        phase = .paused
        SoundManager.shared.play(.pause)
    }

    func resume() {
        guard phase == .paused else { return }
        phase = .playing
        send(.resume)
    }

    func returnToTitle() {
        phase = .title
        send(.returnToTitle)
    }

    func handleLevelClear(timeBonus: Int) {
        levelBonus = timeBonus
        addScore(timeBonus)
        if hasNextLevel {
            phase = .levelClear
        } else {
            phase = .victory
        }
    }

    func handleGameOver() {
        phase = .gameOver
    }

    private func send(_ command: SceneCommand) {
        pendingCommand = command
        sceneCommandID += 1
    }
}

/// Real-time touch and keyboard input flags read every frame by `GameScene`.
final class InputState {
    var left: Bool = false
    var right: Bool = false
    var run: Bool = false
    var jumpHeld: Bool = false
    private(set) var jumpJustPressed: Bool = false
    private(set) var jumpJustReleased: Bool = false

    func setJump(_ pressed: Bool) {
        if pressed && !jumpHeld {
            jumpJustPressed = true
        } else if !pressed && jumpHeld {
            jumpJustReleased = true
        }
        jumpHeld = pressed
    }

    func consumeJumpEdges() -> (justPressed: Bool, justReleased: Bool) {
        let edges = (jumpJustPressed, jumpJustReleased)
        jumpJustPressed = false
        jumpJustReleased = false
        return edges
    }

    func reset() {
        left = false
        right = false
        run = false
        jumpHeld = false
        jumpJustPressed = false
        jumpJustReleased = false
    }
}
