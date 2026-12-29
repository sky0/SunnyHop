import SwiftUI

@main
struct SunnyHopApp: App {
    @StateObject private var gameState = GameState()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(gameState)
                .statusBarHidden(true)
                .preferredColorScheme(.dark)
        }
    }
}
