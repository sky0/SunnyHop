import CoreGraphics
import Foundation

/// Theme palette for each level's sky and scenery.
struct LevelTheme {
    let skyTop: (CGFloat, CGFloat, CGFloat)
    let skyBottom: (CGFloat, CGFloat, CGFloat)
    let hillColor: (CGFloat, CGFloat, CGFloat)
    let hillHighlight: (CGFloat, CGFloat, CGFloat)
    let bushColor: (CGFloat, CGFloat, CGFloat)
    let usesDarkStone: Bool
}

/// Definition of a moving platform placed in a level.
struct MovingPlatformDef {
    let startCol: Int
    let startRow: Int // Row index from bottom (0 = bottom row of map)
    let widthTiles: Int
    let moveX: CGFloat // Total travel in tiles along X
    let moveY: CGFloat // Total travel in tiles along Y
    let speed: CGFloat // Cycles per second
}

/// Definition of one handcrafted tile-based level.
struct LevelDefinition {
    let worldLabel: String
    let name: String
    let timeLimit: Int
    let theme: LevelTheme
    /// Rows from top (index 0) to bottom. All rows are padded to equal width.
    let rows: [String]
    let movingPlatforms: [MovingPlatformDef]

    var columnCount: Int {
        rows.first?.count ?? 0
    }

    var rowCount: Int {
        rows.count
    }

    func tile(col: Int, rowFromBottom: Int) -> Character {
        let rowFromTop = rowCount - 1 - rowFromBottom
        guard rowFromTop >= 0, rowFromTop < rowCount else { return "." }
        let row = rows[rowFromTop]
        guard col >= 0, col < row.count else { return "." }
        let idx = row.index(row.startIndex, offsetBy: col)
        return row[idx]
    }
}

/// Tile legend used in `LevelLibrary`:
/// - `.` : empty air
/// - `G` : grass-topped ground block
/// - `D` : subsurface dirt block
/// - `B` : breakable brick block
/// - `Q` : question block (coin)
/// - `M` : question block (Super Mushroom power-up)
/// - `S` : solid stone / stair block
/// - `C` : floating coin
/// - `E` : Shroomie (Goomba-style patrolling enemy)
/// - `K` : Shelly (Koopa-style shell enemy)
/// - `p` : pipe top-left, `q` : pipe top-right
/// - `[` : pipe body-left, `]` : pipe body-right
/// - `P` : player spawn point
/// - `F` : flagpole bottom marker (pole extends upward automatically)
/// - `H` : castle marker (visual finish structure)
enum LevelLibrary {
    static let tileSize: CGFloat = 48.0

    private static let sunnyTheme = LevelTheme(
        skyTop: (0.29, 0.56, 0.96),
        skyBottom: (0.63, 0.85, 1.00),
        hillColor: (0.22, 0.64, 0.29),
        hillHighlight: (0.34, 0.78, 0.36),
        bushColor: (0.16, 0.55, 0.24),
        usesDarkStone: false
    )

    private static let sunsetTheme = LevelTheme(
        skyTop: (0.28, 0.34, 0.72),
        skyBottom: (0.98, 0.66, 0.45),
        hillColor: (0.26, 0.48, 0.42),
        hillHighlight: (0.40, 0.64, 0.52),
        bushColor: (0.18, 0.38, 0.30),
        usesDarkStone: false
    )

    private static let castleTheme = LevelTheme(
        skyTop: (0.12, 0.14, 0.26),
        skyBottom: (0.30, 0.24, 0.44),
        hillColor: (0.24, 0.22, 0.36),
        hillHighlight: (0.35, 0.33, 0.48),
        bushColor: (0.20, 0.28, 0.28),
        usesDarkStone: true
    )

    static let all: [LevelDefinition] = [level1, level2, level3]

    /// World 1-1: Sunny Meadows (classic welcoming layout with coin arcs, ? blocks, pipes, pit, stairs & flagpole)
    private static let level1 = makeLevel(
        worldLabel: "1-1",
        name: "Sunny Meadows",
        timeLimit: 300,
        theme: sunnyTheme,
        rawRows: [
            "..................................................................................................",
            "..................................................................................................",
            "..................................................................................................",
            "..................................................................................................",
            "..............Q...................................C.C.C...........................................",
            "..................................................B.B.B...........................................",
            "...................................................................................S..............",
            "..................................................................................SS..............",
            "..........Q..BMQBQ...........C..C..............C.C..............C.C..............SSS..............",
            "............................pq..pq.....pq.....B.M.B....S..S.....B.Q.B...........SSSS..............",
            "............................[]..[].....[]..............SS.SS...................SSSSS..............",
            "...P........E.............E.[]..[]..K..[]..E..........SSS.SSS.....E...K.E.....SSSSSS....F....H....",
            "GGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGG..GGGGGGGGGGGGGGGG..GGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGG",
            "DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD..DDDDDDDDDDDDDDDD..DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD"
        ],
        movingPlatforms: []
    )

    /// World 1-2: Sunset Bridges (elevated bricks, moving platforms, coins, Shelly turtles)
    private static let level2 = makeLevel(
        worldLabel: "1-2",
        name: "Sunset Bridges",
        timeLimit: 300,
        theme: sunsetTheme,
        rawRows: [
            "....................................................................................................",
            "....................................................................................................",
            "....................................................................................................",
            "....................................................................................................",
            "...........................C.C.C................................C.C.C.C.............................",
            "...........................B.Q.B................................B.M.Q.B.............................",
            "....................................................................................................",
            "...............C.C.C...................................................................S............",
            "..........Q..B.M.B.Q.......................C.C.C....................C.C...............SS............",
            "..........................pq.........pq....SSSSS......pq..pq.......pq..pq............SSS............",
            "..........................[].........[]...............[]..[].......[]..[]...........SSSS............",
            "...P.....E..E...........E.[]K...E....[]...E....K......[]..[].....E.[]..[]..E..E....SSSSS....F...H...",
            "GGGGGGGGGGGGGGGGGG...GGGGGGGGGGGG...GGGGGGGGGGGGGGG...GGGGGGG...GGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGG",
            "DDDDDDDDDDDDDDDDDD...DDDDDDDDDDDD...DDDDDDDDDDDDDDD...DDDDDDD...DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD"
        ],
        movingPlatforms: [
            MovingPlatformDef(startCol: 18, startRow: 4, widthTiles: 3, moveX: 0, moveY: 2.0, speed: 0.35),
            MovingPlatformDef(startCol: 33, startRow: 5, widthTiles: 3, moveX: 2.0, moveY: 0, speed: 0.30),
            MovingPlatformDef(startCol: 51, startRow: 4, widthTiles: 3, moveX: 0, moveY: 2.5, speed: 0.40)
        ]
    )

    /// World 1-3: Starlight Keep (bigger gaps, twin moving platforms, stacked pipes & brick pyramid)
    private static let level3 = makeLevel(
        worldLabel: "1-3",
        name: "Starlight Keep",
        timeLimit: 320,
        theme: castleTheme,
        rawRows: [
            "........................................................................................................",
            "........................................................................................................",
            "........................................................................................................",
            "........................................................................................................",
            "..................C.C.C...................................C.C.C.C.......................................",
            "..................B.Q.B..................C.C..............B.Q.Q.B.......................................",
            ".........................................SSS............................................S...............",
            "..................................C.C...................................S.S............SS...............",
            "........Q.M.Q...............S.S...SSS...............C.C................SS.SS..........SSS...............",
            ".................pq........SS.SS...........pq..pq..B.M.B...pq..pq.....SSS.SSS........SSSS...............",
            ".................[].......SSS.SSS..........[]..[]..........[]..[]....SSSS.SSSS.......SSSSS..............",
            "...P......K..E...[]....E.SSSS.SSSS....E.K..[]..[].....EK...[]..[]..K.SSSS.SSSS..E...SSSSSS....F....H....",
            "GGGGGGGGGGGGGGGGGGGG...GGGGGGGGGGGG...GGGGGGGGGGGG...GGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGG",
            "DDDDDDDDDDDDDDDDDDDD...DDDDDDDDDDDD...DDDDDDDDDDDD...DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD"
        ],
        movingPlatforms: [
            MovingPlatformDef(startCol: 20, startRow: 5, widthTiles: 2, moveX: 1.5, moveY: 1.5, speed: 0.38),
            MovingPlatformDef(startCol: 35, startRow: 5, widthTiles: 3, moveX: 0, moveY: 2.0, speed: 0.42),
            MovingPlatformDef(startCol: 50, startRow: 4, widthTiles: 2, moveX: 2.0, moveY: 0, speed: 0.45)
        ]
    )

    private static func makeLevel(
        worldLabel: String,
        name: String,
        timeLimit: Int,
        theme: LevelTheme,
        rawRows: [String],
        movingPlatforms: [MovingPlatformDef]
    ) -> LevelDefinition {
        let maxWidth = rawRows.map(\.count).max() ?? 0
        let padded = rawRows.map { row in
            row.count < maxWidth ? row + String(repeating: ".", count: maxWidth - row.count) : row
        }
        return LevelDefinition(
            worldLabel: worldLabel,
            name: name,
            timeLimit: timeLimit,
            theme: theme,
            rows: padded,
            movingPlatforms: movingPlatforms
        )
    }
}
