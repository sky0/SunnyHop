import SwiftUI

/// Title, Pause, Level Clear, Game Over, and Victory overlay screens.
struct OverlayViews: View {
    @EnvironmentObject private var gameState: GameState
    @State private var selectedLevel: Int = 0

    var body: some View {
        switch gameState.phase {
        case .title:
            titleOverlay
        case .paused:
            pauseOverlay
        case .levelClear:
            levelClearOverlay
        case .gameOver:
            gameOverOverlay
        case .victory:
            victoryOverlay
        case .playing:
            EmptyView()
        }
    }

    // MARK: - Title Screen

    private var titleOverlay: some View {
        ZStack {
            Color.black.opacity(0.22).ignoresSafeArea()

            VStack(spacing: 16) {
                Spacer()

                // Title Logo
                VStack(spacing: 4) {
                    Text("SUNNY HOP")
                        .font(.system(size: 52, weight: .black, design: .rounded))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Color(red: 1.0, green: 0.95, blue: 0.35), Color(red: 1.0, green: 0.56, blue: 0.12)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .shadow(color: Color(red: 0.45, green: 0.12, blue: 0.02), radius: 0, x: 4, y: 4)
                        .shadow(color: .black.opacity(0.45), radius: 8, x: 0, y: 5)

                    Text("SUPER PIXEL PLATFORMER")
                        .font(.system(size: 13, weight: .heavy, design: .monospaced))
                        .foregroundColor(.white)
                        .tracking(2.5)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 4)
                        .background(Color.black.opacity(0.45))
                        .clipShape(Capsule())
                }

                // Level selector pills
                HStack(spacing: 10) {
                    ForEach(Array(LevelLibrary.all.enumerated()), id: \.offset) { idx, level in
                        Button {
                            selectedLevel = idx
                        } label: {
                            Text("\(level.worldLabel)  \(level.name)")
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                .foregroundColor(selectedLevel == idx ? .black : .white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(selectedLevel == idx ? Color(red: 1.0, green: 0.86, blue: 0.22) : Color.black.opacity(0.48))
                                .clipShape(Capsule())
                                .overlay(
                                    Capsule()
                                        .stroke(Color.white.opacity(selectedLevel == idx ? 0.95 : 0.4), lineWidth: 1.5)
                                )
                        }
                    }
                }

                // Primary Play button
                Button {
                    gameState.startGame(at: selectedLevel)
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "play.fill")
                        Text("PLAY")
                    }
                    .font(.system(size: 24, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .padding(.horizontal, 48)
                    .padding(.vertical, 13)
                    .background(
                        LinearGradient(
                            colors: [Color(red: 0.96, green: 0.26, blue: 0.20), Color(red: 0.78, green: 0.10, blue: 0.10)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(Color.white, lineWidth: 3))
                    .shadow(color: .black.opacity(0.45), radius: 6, x: 0, y: 4)
                }

                // Bottom info bar
                HStack(spacing: 18) {
                    Label("BEST \(gameState.highScore)", systemImage: "trophy.fill")
                        .font(.system(size: 13, weight: .heavy, design: .monospaced))
                        .foregroundColor(Color(red: 1.0, green: 0.88, blue: 0.28))

                    Button {
                        gameState.toggleMute()
                    } label: {
                        Label(
                            gameState.isMuted ? "SOUND OFF" : "SOUND ON",
                            systemImage: gameState.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill"
                        )
                        .font(.system(size: 13, weight: .heavy, design: .monospaced))
                        .foregroundColor(.white)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 6)
                .background(Color.black.opacity(0.45))
                .clipShape(Capsule())

                Spacer()
            }
        }
    }

    // MARK: - Pause Overlay

    private var pauseOverlay: some View {
        cardOverlay(title: "PAUSED", accent: Color(red: 1.0, green: 0.84, blue: 0.20)) {
            VStack(spacing: 12) {
                modalButton("RESUME", icon: "play.fill", color: Color(red: 0.20, green: 0.72, blue: 0.30)) {
                    gameState.resume()
                }
                modalButton("RESTART LEVEL", icon: "arrow.counterclockwise", color: Color(red: 0.94, green: 0.56, blue: 0.14)) {
                    gameState.restartLevel()
                }
                modalButton("TITLE SCREEN", icon: "house.fill", color: Color(red: 0.42, green: 0.46, blue: 0.56)) {
                    gameState.returnToTitle()
                }
            }
        }
    }

    // MARK: - Level Clear Overlay

    private var levelClearOverlay: some View {
        cardOverlay(title: "STAGE CLEAR!", accent: Color(red: 0.32, green: 0.92, blue: 0.44)) {
            VStack(spacing: 10) {
                statRow("WORLD", gameState.currentWorldLabel)
                statRow("TIME BONUS", "+\(gameState.levelBonus)")
                statRow("SCORE", "\(gameState.score)")

                modalButton("NEXT WORLD", icon: "arrow.right.circle.fill", color: Color(red: 0.20, green: 0.72, blue: 0.30)) {
                    gameState.advanceToNextLevel()
                }
                .padding(.top, 6)
            }
        }
    }

    // MARK: - Game Over Overlay

    private var gameOverOverlay: some View {
        cardOverlay(title: "GAME OVER", accent: Color(red: 0.98, green: 0.30, blue: 0.28)) {
            VStack(spacing: 10) {
                statRow("SCORE", "\(gameState.score)")
                statRow("BEST", "\(gameState.highScore)")

                modalButton("PLAY AGAIN", icon: "arrow.counterclockwise", color: Color(red: 0.94, green: 0.26, blue: 0.22)) {
                    gameState.startGame(at: gameState.levelIndex)
                }
                .padding(.top, 6)

                modalButton("TITLE SCREEN", icon: "house.fill", color: Color(red: 0.42, green: 0.46, blue: 0.56)) {
                    gameState.returnToTitle()
                }
            }
        }
    }

    // MARK: - Victory Overlay

    private var victoryOverlay: some View {
        cardOverlay(title: "YOU WIN!", accent: Color(red: 1.0, green: 0.86, blue: 0.22)) {
            VStack(spacing: 10) {
                Text("ALL WORLDS CLEARED")
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundColor(.white.opacity(0.85))
                statRow("FINAL SCORE", "\(gameState.score)")
                statRow(gameState.isNewHighScore ? "NEW BEST!" : "BEST", "\(gameState.highScore)")

                modalButton("PLAY AGAIN", icon: "sparkles", color: Color(red: 0.20, green: 0.72, blue: 0.30)) {
                    gameState.startGame(at: 0)
                }
                .padding(.top, 6)

                modalButton("TITLE SCREEN", icon: "house.fill", color: Color(red: 0.42, green: 0.46, blue: 0.56)) {
                    gameState.returnToTitle()
                }
            }
        }
    }

    // MARK: - Reusable Styling

    private func cardOverlay<Content: View>(
        title: String,
        accent: Color,
        @ViewBuilder content: () -> Content
    ) -> some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 14) {
                Text(title)
                    .font(.system(size: 30, weight: .black, design: .rounded))
                    .foregroundColor(accent)
                    .shadow(color: .black.opacity(0.6), radius: 2, x: 2, y: 2)
                content()
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 22)
            .frame(width: 310)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Color(red: 0.12, green: 0.14, blue: 0.22).opacity(0.95))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(accent.opacity(0.85), lineWidth: 3)
            )
            .shadow(color: .black.opacity(0.6), radius: 16, x: 0, y: 8)
        }
    }

    private func statRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 13, weight: .bold, design: .monospaced))
                .foregroundColor(.white.opacity(0.75))
            Spacer()
            Text(value)
                .font(.system(size: 15, weight: .black, design: .monospaced))
                .foregroundColor(.white)
        }
    }

    private func modalButton(_ title: String, icon: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                Text(title)
            }
            .font(.system(size: 15, weight: .black, design: .rounded))
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 11)
            .background(color)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.white.opacity(0.55), lineWidth: 1.5)
            )
        }
    }
}
