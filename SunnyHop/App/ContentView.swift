import SpriteKit
import SwiftUI

/// Keeps a single persistent `GameScene` instance alive across SwiftUI state updates.
final class SceneHolder: ObservableObject {
    let scene: GameScene

    init() {
        let s = GameScene(size: CGSize(width: 844, height: 390))
        s.scaleMode = .resizeFill
        self.scene = s
    }
}

struct ContentView: View {
    @EnvironmentObject private var gameState: GameState
    @StateObject private var holder = SceneHolder()
    @Environment(\.scenePhase) private var appScenePhase

    var body: some View {
        ZStack {
            // Full-screen SpriteKit game canvas
            SpriteView(
                scene: holder.scene,
                preferredFramesPerSecond: 60,
                options: [.ignoresSiblingOrder]
            )
            .ignoresSafeArea()

            // Hardware keyboard support (Simulator & iPad)
            KeyboardInputView(
                input: holder.scene.input,
                onPauseToggle: {
                    if gameState.phase == .playing {
                        gameState.pause()
                    } else if gameState.phase == .paused {
                        gameState.resume()
                    }
                }
            )
            .frame(width: 0, height: 0)
            .allowsHitTesting(false)

            // Active gameplay full-screen gesture controls + HUD
            if gameState.phase == .playing {
                TouchControlsView(input: holder.scene.input)
                    .ignoresSafeArea()
                VStack(spacing: 0) {
                    HUDView()
                    Spacer()
                }
            }

            // Title / Pause / Clear / Game Over / Victory overlays
            OverlayViews()
        }
        .onAppear {
            holder.scene.gameState = gameState
            SoundManager.shared.isMuted = gameState.isMuted
        }
        .onChange(of: gameState.sceneCommandID) { _ in
            holder.scene.handleCommand(gameState.pendingCommand, currentLevel: gameState.levelIndex)
            gameState.pendingCommand = .none
        }
        .onChange(of: gameState.phase) { newPhase in
            holder.scene.setPausedByUI(newPhase == .paused)
        }
        .onChange(of: appScenePhase) { newAppPhase in
            if newAppPhase != .active && gameState.phase == .playing {
                gameState.pause()
            }
        }
        .persistentSystemOverlays(.hidden)
    }
}
