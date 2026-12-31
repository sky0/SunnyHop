# SunnyHop (iOS)

A retro-inspired 2D side-scrolling platformer for iPhone and iPad built with **Swift**, **SwiftUI**, **SpriteKit**, and **AVFoundation**.

No external image or audio files are required — all pixel-art sprites, tiles, app icon, and 8-bit chiptune sound effects are generated procedurally.

## Play Online (PWA via GitHub Pages)

The full game is also available as an installable Progressive Web App in `docs/`, synced from the iOS levels, pixel-art sprites, and 8-bit audio:

- **Live URL:** https://sky0.github.io/SunnyHop/
- Installable on iPhone/iPad (**Share → Add to Home Screen**), Android (**Install app**), and desktop browsers. Works offline via the service worker (`docs/sw.js`).

## Features

- **3 Handcrafted Worlds** (`LevelData.swift`)
  - `1-1 Sunny Meadows` — classic daytime course with coin arcs, `?` blocks, pipes, Shroomies, Shelly, and a flagpole finish.
  - `1-2 Sunset Bridges` — sunset theme with vertical & horizontal moving platforms and elevated bonus blocks.
  - `1-3 Starlight Keep` — night castle course with bigger gaps, twin pipes, stairs, and tougher enemy placement.
- **Tight Platformer Physics** (`GameScene.swift`)
  - Deterministic AABB tile collision (zero tile-seam snagging)
  - Coyote time (`0.10s`) and jump buffering (`0.12s`)
  - Variable jump height (short tap vs. full hold)
  - Riding moving platforms cleanly
- **Classic Mechanics**
  - `?` blocks with popping coins and **Super Mushroom** power-ups (Small → Big)
  - Breakable brick blocks (Big hero shatters bricks into flying debris)
  - **Shroomie** (stomp to squash) and **Shelly** (stomp into shell, kick shell to knock out other enemies!)
  - Invulnerability frames when shrinking from Big to Small
  - 100 coins = `+1 UP`, high score persisted in `UserDefaults`
  - Flagpole slide with height bonus + walk-into-castle finale
- **Procedural Pixel Art & 8-Bit Audio**
  - `PixelArtFactory.swift` generates crisp nearest-neighbor pixel sprites (hero idle/run/jump in Small & Big sizes, enemies, coins, mushrooms, pipes, animated `?` blocks, terrain tiles, clouds, flag pennant).
  - `SoundManager.swift` synthesizes retro square/triangle/noise effects in memory using `AVAudioEngine` with a mute toggle.
- **Screen-Only Touch & Keyboard Controls**
  - Direct full-screen gestures with **no obstructing buttons**: drag `◀`/`▶` anywhere to walk or run smoothly, swipe/drag `▲` (or tap anywhere) to bounce/jump, and tap with a second finger while running to bounce instantly.
  - Hardware keyboard support for desktop browsers, Xcode Simulator, and iPad (`Arrow keys` / `A`/`D`, `Space` / `W` / `Up` / `Z` to Jump, `Shift` / `X` to Run, `Esc` / `P` to Pause).

## Running in Xcode (macOS)

1. Open `SunnyHop/SunnyHop.xcodeproj` in **Xcode 15 or later**.
2. Select an iOS Simulator (e.g., **iPhone 16** — rotate to landscape if needed, the app locks to landscape) or your own iPhone/iPad (set your signing Team under **Signing & Capabilities** if deploying to a device).
3. Press **⌘R** to build and run.

### Optional: Regenerate with XcodeGen

If you add or reorganize files and prefer [XcodeGen](https://github.com/yonaskolb/XcodeGen):

```bash
cd SunnyHop
xcodegen generate
```

## Project Structure

```
SunnyHop/
├── SunnyHop.xcodeproj/              # Ready-to-open Xcode project & shared scheme
├── project.yml                      # Optional XcodeGen spec
├── SunnyHop/
│   ├── App/
│   │   ├── SunnyHopApp.swift        # @main SwiftUI entry point
│   │   └── ContentView.swift        # SpriteView host, keyboard bridge, overlays
│   ├── Models/
│   │   ├── GameState.swift          # Observable state, scoring, high score, InputState
│   │   └── LevelData.swift          # Tile maps, themes & moving platforms (1-1 to 1-3)
│   ├── Graphics/
│   │   └── PixelArtFactory.swift    # Procedural nearest-neighbor pixel-art SKTextures
│   ├── Audio/
│   │   └── SoundManager.swift       # Synthesized 8-bit SFX via AVAudioEngine
│   ├── Game/
│   │   └── GameScene.swift          # Main loop, AABB physics, enemies, camera, flagpole
│   ├── Views/
│   │   ├── HUDView.swift            # Score, coins, world, time, lives, mute/pause
│   │   ├── TouchControlsView.swift  # Multi-touch D-pad + B/A arcade buttons
│   │   ├── OverlayViews.swift       # Title, Pause, Stage Clear, Game Over, Victory
│   │   └── KeyboardInputView.swift  # Simulator / iPad keyboard support
│   ├── Assets.xcassets/
│   │   └── AppIcon.appiconset/      # 1024x1024 generated pixel-art AppIcon.png
│   └── Info.plist                   # Landscape fullscreen configuration
└── README.md
```

## Requirements

- macOS with **Xcode 15+**
- **iOS 16.0+** (iPhone or iPad, landscape orientation)

> **Note:** This project was authored in a Linux environment without Xcode or Swift installed, so it has not been compiled with `xcodebuild` here. Level geometry, pixel-art grid widths/palettes, bracket balance, XML manifests, and the `.xcodeproj` structure have all been validated programmatically.
