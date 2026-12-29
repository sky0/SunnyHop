import SwiftUI

/// Compact retro arcade HUD anchored to the top of the screen during gameplay.
struct HUDView: View {
    @EnvironmentObject private var gameState: GameState

    var body: some View {
        HStack(spacing: 14) {
            // Score
            hudStat(title: "SCORE", value: String(format: "%06d", gameState.score))

            // Coins
            HStack(spacing: 4) {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 1.0, green: 0.92, blue: 0.28), Color(red: 0.95, green: 0.62, blue: 0.08)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 14, height: 14)
                    .overlay(Circle().stroke(Color.white.opacity(0.85), lineWidth: 1.5))
                Text(String(format: "x%02d", gameState.coins))
                    .font(.system(size: 16, weight: .black, design: .monospaced))
                    .foregroundColor(.white)
            }
            .padding(.top, 10)

            // World
            hudStat(title: "WORLD", value: gameState.currentWorldLabel)

            // Time
            hudStat(
                title: "TIME",
                value: String(format: "%03d", gameState.timeRemaining),
                valueColor: gameState.timeRemaining <= 30 ? Color(red: 1.0, green: 0.42, blue: 0.36) : .white
            )

            // Lives
            VStack(alignment: .leading, spacing: 1) {
                Text("LIVES")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(.white.opacity(0.8))
                HStack(spacing: 3) {
                    ForEach(0..<max(0, gameState.lives), id: \.self) { _ in
                        Image(systemName: "heart.fill")
                            .font(.system(size: 12))
                            .foregroundColor(Color(red: 1.0, green: 0.28, blue: 0.28))
                    }
                    if gameState.isBig {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.system(size: 12))
                            .foregroundColor(Color(red: 1.0, green: 0.88, blue: 0.22))
                    }
                }
            }

            Spacer()

            // Mute button
            Button {
                gameState.toggleMute()
            } label: {
                Image(systemName: gameState.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 36, height: 36)
                    .background(Color.black.opacity(0.42))
                    .clipShape(Circle())
                    .overlay(Circle().stroke(Color.white.opacity(0.45), lineWidth: 1.5))
            }

            // Pause button
            Button {
                if gameState.phase == .playing {
                    gameState.pause()
                }
            } label: {
                Image(systemName: "pause.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 36, height: 36)
                    .background(Color.black.opacity(0.42))
                    .clipShape(Circle())
                    .overlay(Circle().stroke(Color.white.opacity(0.45), lineWidth: 1.5))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(
            LinearGradient(
                colors: [Color.black.opacity(0.48), Color.black.opacity(0.0)],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }

    private func hudStat(title: String, value: String, valueColor: Color = .white) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundColor(.white.opacity(0.8))
            Text(value)
                .font(.system(size: 16, weight: .black, design: .monospaced))
                .foregroundColor(valueColor)
                .shadow(color: .black.opacity(0.6), radius: 1, x: 1, y: 1)
        }
    }
}
