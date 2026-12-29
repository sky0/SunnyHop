import SpriteKit
import UIKit

/// Generates crisp retro pixel-art `SKTexture` sprites programmatically at runtime.
/// All textures use nearest-neighbor filtering so pixel art stays razor sharp at any scale.
final class PixelArtFactory {
    static let shared = PixelArtFactory()

    private var cache: [String: SKTexture] = [:]

    private init() {}

    // MARK: - Color Helper

    private static let palette: [Character: UIColor] = [
        ".": .clear,
        "R": UIColor(red: 0.90, green: 0.16, blue: 0.14, alpha: 1.0), // bright red (cap/shirt)
        "r": UIColor(red: 0.65, green: 0.08, blue: 0.08, alpha: 1.0), // dark red
        "B": UIColor(red: 0.14, green: 0.40, blue: 0.92, alpha: 1.0), // overalls blue
        "b": UIColor(red: 0.08, green: 0.22, blue: 0.58, alpha: 1.0), // dark blue
        "S": UIColor(red: 1.00, green: 0.80, blue: 0.60, alpha: 1.0), // skin peach
        "s": UIColor(red: 0.88, green: 0.62, blue: 0.42, alpha: 1.0), // skin shadow
        "H": UIColor(red: 0.42, green: 0.22, blue: 0.08, alpha: 1.0), // hair/shoes brown
        "h": UIColor(red: 0.28, green: 0.14, blue: 0.04, alpha: 1.0), // dark brown
        "K": UIColor(red: 0.10, green: 0.10, blue: 0.12, alpha: 1.0), // near-black outline/eyes
        "W": UIColor(red: 1.00, green: 1.00, blue: 1.00, alpha: 1.0), // white
        "w": UIColor(red: 0.94, green: 0.90, blue: 0.78, alpha: 1.0), // cream
        "Y": UIColor(red: 1.00, green: 0.84, blue: 0.14, alpha: 1.0), // bright gold/yellow
        "y": UIColor(red: 0.86, green: 0.56, blue: 0.08, alpha: 1.0), // amber shade
        "G": UIColor(red: 0.22, green: 0.78, blue: 0.26, alpha: 1.0), // pipe/grass bright green
        "g": UIColor(red: 0.10, green: 0.52, blue: 0.16, alpha: 1.0), // pipe/grass mid green
        "L": UIColor(red: 0.56, green: 0.94, blue: 0.44, alpha: 1.0), // bright green highlight
        "d": UIColor(red: 0.05, green: 0.30, blue: 0.08, alpha: 1.0), // deep green shadow
        "T": UIColor(red: 0.78, green: 0.40, blue: 0.20, alpha: 1.0), // brick terracotta
        "t": UIColor(red: 0.52, green: 0.22, blue: 0.10, alpha: 1.0), // brick dark
        "M": UIColor(red: 0.68, green: 0.48, blue: 0.28, alpha: 1.0), // dirt light
        "m": UIColor(red: 0.48, green: 0.32, blue: 0.16, alpha: 1.0), // dirt dark
        "C": UIColor(red: 0.54, green: 0.58, blue: 0.64, alpha: 1.0), // stone grey
        "c": UIColor(red: 0.34, green: 0.38, blue: 0.44, alpha: 1.0), // stone shadow
        "P": UIColor(red: 0.76, green: 0.80, blue: 0.86, alpha: 1.0), // stone highlight
        "O": UIColor(red: 0.98, green: 0.54, blue: 0.12, alpha: 1.0), // orange accent
        "D": UIColor(red: 0.24, green: 0.22, blue: 0.32, alpha: 1.0), // castle dark stone
        "E": UIColor(red: 0.40, green: 0.38, blue: 0.52, alpha: 1.0), // castle mid stone
        "F": UIColor(red: 0.58, green: 0.56, blue: 0.70, alpha: 1.0), // castle highlight
        "U": UIColor(red: 0.66, green: 0.42, blue: 0.16, alpha: 1.0), // wood plank
        "u": UIColor(red: 0.44, green: 0.26, blue: 0.08, alpha: 1.0), // wood shadow
        "N": UIColor(red: 0.88, green: 0.66, blue: 0.34, alpha: 1.0)  // wood highlight
    ]

    private func texture(named key: String, grid: [String], pixelScale: Int = 3) -> SKTexture {
        if let cached = cache[key] {
            return cached
        }
        let rows = grid.count
        let cols = grid.first?.count ?? 1
        let width = cols * pixelScale
        let height = rows * pixelScale

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = false

        let renderer = UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format)
        let image = renderer.image { ctx in
            let cg = ctx.cgContext
            cg.interpolationQuality = .none
            for (r, rowString) in grid.enumerated() {
                for (c, ch) in rowString.enumerated() {
                    guard let color = Self.palette[ch], ch != "." else { continue }
                    cg.setFillColor(color.cgColor)
                    let rect = CGRect(
                        x: c * pixelScale,
                        y: r * pixelScale,
                        width: pixelScale,
                        height: pixelScale
                    )
                    cg.fill(rect)
                }
            }
        }

        let tex = SKTexture(image: image)
        tex.filteringMode = .nearest
        cache[key] = tex
        return tex
    }

    // MARK: - Hero (Small & Big)

    func heroIdle(big: Bool) -> SKTexture {
        big ? bigHeroIdle() : smallHeroIdle()
    }

    func heroRunFrames(big: Bool) -> [SKTexture] {
        big ? [bigHeroRun1(), bigHeroRun2()] : [smallHeroRun1(), smallHeroRun2()]
    }

    func heroJump(big: Bool) -> SKTexture {
        big ? bigHeroJump() : smallHeroJump()
    }

    private func smallHeroIdle() -> SKTexture {
        texture(named: "hero_small_idle", grid: [
            "....RRRRRR......",
            "...RRRRRRRRR....",
            "...HHHSSKS......",
            "..HSHSSSSKS.....",
            "..HSHHSSSHHH....",
            "..HHSSSSHHH.....",
            "....SSSSSS......",
            "...RRBRRBRR.....",
            "..RRRBBBBBRR....",
            "..SSBBBBBBSS....",
            "..SSBYBBYBSS....",
            "...BBBBBBBB.....",
            "...BBB..BBB.....",
            "..HHH....HHH....",
            "..HHHH..HHHH....",
            "................"
        ])
    }

    private func smallHeroRun1() -> SKTexture {
        texture(named: "hero_small_run1", grid: [
            "....RRRRRR......",
            "...RRRRRRRRR....",
            "...HHHSSKS......",
            "..HSHSSSSKS.....",
            "..HSHHSSSHHH....",
            "..HHSSSSHHH.....",
            "....SSSSSS......",
            "..RRRBRRBRR.....",
            ".SSBBBBBBBSS....",
            ".SSBYBBYBBSS....",
            "...BBBBBBBB.....",
            "...BBBB.BBB.....",
            "..HHH....HHH....",
            ".HHHH....HHHH...",
            "................",
            "................"
        ])
    }

    private func smallHeroRun2() -> SKTexture {
        texture(named: "hero_small_run2", grid: [
            "....RRRRRR......",
            "...RRRRRRRRR....",
            "...HHHSSKS......",
            "..HSHSSSSKS.....",
            "..HSHHSSSHHH....",
            "..HHSSSSHHH.....",
            "....SSSSSS......",
            "...RRRBRRR......",
            "...RRBBBBRR.....",
            "...SBBBBBBSS....",
            "...BBYBBYBB.....",
            "....BBBBBB......",
            "...HHH..HHH.....",
            "...HHHH.HHH.....",
            "................",
            "................"
        ])
    }

    private func smallHeroJump() -> SKTexture {
        texture(named: "hero_small_jump", grid: [
            "....RRRRRR..SS..",
            "...RRRRRRRRRSS..",
            "...HHHSSKS..RR..",
            "..HSHSSSSKSRR...",
            "..HSHHSSSHHHR...",
            "..HHSSSSHHH.....",
            "....SSSSSS......",
            "..RRRBRRBRR.....",
            ".SSBBBBBBBB.....",
            "...BBYBBYBB.....",
            "..BBBBBBBBBB....",
            "..BBB....HHH....",
            ".HHH.....HHHH...",
            ".HHHH...........",
            "................",
            "................"
        ])
    }

    private func bigHeroIdle() -> SKTexture {
        texture(named: "hero_big_idle", grid: [
            ".....RRRRRR.....",
            "....RRRRRRRRR...",
            "....RRRWWWRRR...",
            "....HHHSSKS.....",
            "...HSHSSSSKS....",
            "...HSHHSSSHHH...",
            "...HHSSSSHHH....",
            ".....SSSSSS.....",
            "....RRBRRBRR....",
            "...RRRBRRBRRR...",
            "..RRRRBBBBBRRR..",
            "..SSRRBBBBBRRS..",
            "..SSBYBBBBYBSS..",
            "...BBBBBBBBBB...",
            "...BBBBBBBBBB...",
            "...BBBB..BBBB...",
            "...BBB....BBB...",
            "..HHHH....HHHH..",
            "..HHHH....HHHH..",
            ".HHHHH....HHHHH."
        ])
    }

    private func bigHeroRun1() -> SKTexture {
        texture(named: "hero_big_run1", grid: [
            ".....RRRRRR.....",
            "....RRRRRRRRR...",
            "....RRRWWWRRR...",
            "....HHHSSKS.....",
            "...HSHSSSSKS....",
            "...HSHHSSSHHH...",
            "...HHSSSSHHH....",
            ".....SSSSSS.....",
            "...RRRBRRBRRR...",
            "..RRRRBBBBBRRR..",
            ".SSRRRBBBBBRRSS.",
            ".SSBBYBBBBYBBSS.",
            "...BBBBBBBBBB...",
            "...BBBBBBBBBB...",
            "..BBBB....BBBB..",
            "..BBB......BBB..",
            ".HHHH......HHHH.",
            ".HHHH......HHHH.",
            ".HHHHH....HHHHH.",
            "................"
        ])
    }

    private func bigHeroRun2() -> SKTexture {
        texture(named: "hero_big_run2", grid: [
            ".....RRRRRR.....",
            "....RRRRRRRRR...",
            "....RRRWWWRRR...",
            "....HHHSSKS.....",
            "...HSHSSSSKS....",
            "...HSHHSSSHHH...",
            "...HHSSSSHHH....",
            ".....SSSSSS.....",
            "....RRRBRRR.....",
            "...RRRBBBBRR....",
            "...SSBBBBBBSS...",
            "...SBBYBBYBBS...",
            "....BBBBBBBB....",
            "....BBBBBBBB....",
            "...BBBB..BBBB...",
            "...HHH....HHH...",
            "..HHHH....HHHH..",
            "..HHHH....HHHH..",
            "................",
            "................"
        ])
    }

    private func bigHeroJump() -> SKTexture {
        texture(named: "hero_big_jump", grid: [
            ".....RRRRRR..SS.",
            "....RRRRRRRRRSS.",
            "....RRRWWWRRR...",
            "....HHHSSKS.RR..",
            "...HSHSSSSKSRR..",
            "...HSHHSSSHHR...",
            "...HHSSSSHHH....",
            ".....SSSSSS.....",
            "...RRRBRRBRR....",
            "..RRRRBBBBBRR...",
            ".SSRRRBBBBBRR...",
            "...BBYBBBBYBB...",
            "...BBBBBBBBBB...",
            "..BBBBBBBBBBBB..",
            "..BBB.....BBBB..",
            ".HHHH.....HHHH..",
            ".HHHH.....HHHHH.",
            "................",
            "................",
            "................"
        ])
    }

    // MARK: - Enemies

    func shroomieFrames() -> [SKTexture] {
        [
            texture(named: "shroomie_1", grid: [
                "......HHHH......",
                "....HHHHHHHH....",
                "...HHHHHHHHHH...",
                "..HHHWWWWWHHHH..",
                ".HHHWWKKWKKWHHH.",
                ".HHHWWKKWKKWHHH.",
                "HHHHHWWWWWHHHHHH",
                "HHHHHHHHHHHHHHHH",
                ".hhhhSSSSSShhhh.",
                "...SSSSSSSSSS...",
                "...SSSSSSssss...",
                "..hhhSSSSSShhh..",
                ".hhhhh....hhhhh.",
                ".hhhhh....hhhhh.",
                "..hhh......hhh..",
                "................"
            ]),
            texture(named: "shroomie_2", grid: [
                "......HHHH......",
                "....HHHHHHHH....",
                "...HHHHHHHHHH...",
                "..HHHWWWWWHHHH..",
                ".HHHWWKKWKKWHHH.",
                ".HHHWWKKWKKWHHH.",
                "HHHHHWWWWWHHHHHH",
                "HHHHHHHHHHHHHHHH",
                ".hhhhSSSSSShhhh.",
                "...SSSSSSSSSS...",
                "...ssssSSSSSS...",
                "...hhhSSSShhh...",
                "...hhhh..hhhh...",
                "...hhhh..hhhh...",
                "....hh....hh....",
                "................"
            ])
        ]
    }

    func shroomieSquashed() -> SKTexture {
        texture(named: "shroomie_squash", grid: [
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "....HHHHHHHH....",
            "..HHHHHHHHHHHH..",
            ".HHHWWKKWKKWHHH.",
            "HHHHHHHHHHHHHHHH",
            ".hhhSSSSSSSShhh.",
            "..hhhhhhhhhhhh..",
            "................"
        ])
    }

    func shellyFrames() -> [SKTexture] {
        [
            texture(named: "shelly_1", grid: [
                "..........GGG...",
                ".........GGGGG..",
                "........GGWWKGG.",
                "........GGWWKGG.",
                ".........GGGGGG.",
                "....GGGGG.SSGG..",
                "..GGGLGLGG.SS...",
                ".GGLLGGLGGGSS...",
                ".GGGLGGGLGGGS...",
                "GGLGGGLGGGLGG...",
                "GGGGGGGGGGGGG...",
                "wwwwYYYYYYwww...",
                ".wwwYYwwYYww....",
                "..SSS....SSS....",
                ".HHHH....HHHH...",
                "................"
            ]),
            texture(named: "shelly_2", grid: [
                "..........GGG...",
                ".........GGGGG..",
                "........GGWWKGG.",
                "........GGWWKGG.",
                ".........GGGGGG.",
                "....GGGGG.SSGG..",
                "..GGGLGLGG.SS...",
                ".GGLLGGLGGGSS...",
                ".GGGLGGGLGGGS...",
                "GGLGGGLGGGLGG...",
                "GGGGGGGGGGGGG...",
                "wwwwYYYYYYwww...",
                ".wwwYYwwYYww....",
                "...SSS..SSS.....",
                "...HHH..HHH.....",
                "................"
            ])
        ]
    }

    func shellyShell() -> SKTexture {
        texture(named: "shelly_shell", grid: [
            "................",
            "................",
            "................",
            "................",
            "................",
            ".....GGGGGG.....",
            "...GGGLGLGGGG...",
            "..GGLLGGLGGGGG..",
            ".GGGLGGGLGGGLGG.",
            ".GGLGGGLGGGLGGG.",
            ".GGGGGGGGGGGGGG.",
            ".wwwYYYYYYYYwww.",
            "..wwYYYwwYYYww..",
            "...wwwwwwwwww...",
            "................",
            "................"
        ])
    }

    // MARK: - Items

    func coinFrames() -> [SKTexture] {
        [
            texture(named: "coin_1", grid: [
                ".....YYYYYY.....",
                "...YYYYWWYYYY...",
                "..YYYWYYYYWYYY..",
                "..YYWYYyYYYwYY..",
                ".YYWYYyYyYYYwYY.",
                ".YYWYYyYyYYYwYY.",
                ".YYWYYyYyYYYwYY.",
                ".YYWYYyYyYYYwYY.",
                ".YYWYYyYyYYYwYY.",
                ".YYWYYyYyYYYwYY.",
                ".YYWYYYYYYYYwYY.",
                "..YYWYYYYYYwYY..",
                "..YYYwYYYYwYYY..",
                "...YYYYwwYYYY...",
                ".....YYYYYY.....",
                "................"
            ]),
            texture(named: "coin_2", grid: [
                "......YYYY......",
                ".....YYWWYY.....",
                "....YYWYYwYY....",
                "....YWYyYwYY....",
                "....YWYyYwYY....",
                "....YWYyYwYY....",
                "....YWYyYwYY....",
                "....YWYyYwYY....",
                "....YWYyYwYY....",
                "....YWYyYwYY....",
                "....YWYYYwYY....",
                "....YYwYYwYY....",
                ".....YYwwYY.....",
                "......YYYY......",
                "................",
                "................"
            ]),
            texture(named: "coin_3", grid: [
                ".......YY.......",
                "......YWYY......",
                "......YWYY......",
                "......YWYY......",
                "......YWYY......",
                "......YWYY......",
                "......YWYY......",
                "......YWYY......",
                "......YWYY......",
                "......YWYY......",
                "......YWYY......",
                "......YWYY......",
                "......YwwY......",
                ".......YY.......",
                "................",
                "................"
            ]),
            texture(named: "coin_4", grid: [
                "......YYYY......",
                ".....YYWWYY.....",
                "....YYWYYwYY....",
                "....YWYyYwYY....",
                "....YWYyYwYY....",
                "....YWYyYwYY....",
                "....YWYyYwYY....",
                "....YWYyYwYY....",
                "....YWYyYwYY....",
                "....YWYyYwYY....",
                "....YWYYYwYY....",
                "....YYwYYwYY....",
                ".....YYwwYY.....",
                "......YYYY......",
                "................",
                "................"
            ])
        ]
    }

    func mushroom() -> SKTexture {
        texture(named: "mushroom", grid: [
            ".....RRRRRR.....",
            "...RRRRWWWRRR...",
            "..RRWWRWWWWRRR..",
            ".RRWWWRRWWWRRRR.",
            ".RRRRRRRRRRRRRR.",
            "RRRRRRWWWRRRWWRR",
            "RRWWRRWWWWRRWWWR",
            "RRWWRRWWWWRRWWWR",
            "RRRRRRRRRRRRRRRR",
            ".rrrwwwwwwwwrrr.",
            "...wwwKwwKwww...",
            "...wwwKwwKwww...",
            "...wwwwwwwwww...",
            "...wwwwwwwwww...",
            "....wwwwwwww....",
            "................"
        ])
    }

    // MARK: - Tiles

    func groundTile(dark: Bool) -> SKTexture {
        if dark {
            return texture(named: "ground_dark", grid: [
                "FFFFFFFFFFFFFFFF",
                "EEEEEEEEEEEEEEEE",
                "EDDDDDEEEEEDDDDE",
                "EDFFFFEEEEEDFFFE",
                "DDDDDDDDDDDDDDDD",
                "DDEEEEDDDDEEEEDD",
                "DEFFFFDDDDEFFFFD",
                "DEEEEEEDDDEEEEED",
                "DDDDDDDDDDDDDDDD",
                "EEEEDDDDDDEEEEDD",
                "EFFFDFFFFDEFFFDD",
                "EEEEDDDDDDEEEEDD",
                "DDDDDDDDDDDDDDDD",
                "DDEEEEDDDDEEEEDD",
                "DEEEEEDDDDEEEEED",
                "DDDDDDDDDDDDDDDD"
            ])
        }
        return texture(named: "ground_sunny", grid: [
            "LLLLLLLLLLLLLLLL",
            "GGGGGGGGGGGGGGGG",
            "GGLLGGGGLLGGGGGG",
            "ggGGggggGGgggggg",
            "ddddMMddddMMdddd",
            "MMMMMMMMmMMMMMMM",
            "MMmMMmMMMMMMmMMM",
            "MMMMmMMMMmMMMMMM",
            "MMmMMMMMmMMMMmMM",
            "MMMMMMmMMMMMMmMM",
            "MmMMMMMMMmMMMMMM",
            "MMMMmMMMMMMmMMMM",
            "MMmMMMMmMMMMMMmM",
            "MMMMmMMMMMMmMMMM",
            "mMMMMMMmMMMMMMmM",
            "MMMMMMMMmMMMMMMM"
        ])
    }

    func dirtTile(dark: Bool) -> SKTexture {
        if dark {
            return texture(named: "dirt_dark", grid: [
                "DDDDDDDDDDDDDDDD",
                "DDEEEEDDDDEEEEDD",
                "DEEEEEDDDDEEEEED",
                "DEEEEDDDDEEEEEED",
                "DDDDDDDDDDDDDDDD",
                "EEEEDDDDEEEEDDDD",
                "EEEEDDDDEEEEDDDD",
                "EEEEDDDDEEEEDDDD",
                "DDDDDDDDDDDDDDDD",
                "DDEEEEDDDDEEEEDD",
                "DEEEEEDDDDEEEEED",
                "DEEEEEDDDDEEEEED",
                "DDDDDDDDDDDDDDDD",
                "EEEEDDDDEEEEDDDD",
                "EEEEDDDDEEEEDDDD",
                "DDDDDDDDDDDDDDDD"
            ])
        }
        return texture(named: "dirt_sunny", grid: [
            "MMMMmMMMMMMmMMMM",
            "MMmMMMMmMMMMMMmM",
            "MMMMMMMMMMmMMMMM",
            "MMMMmMMMMMMMMmMM",
            "MmMMMMMMmMMMMMMM",
            "MMMMMMMMMMMmMMMM",
            "MMMMmMMMMmMMMMmM",
            "MMmMMMMMMMMMMMMM",
            "MMMMMMMMmMMMMmMM",
            "MMMMmMMMMMMmMMMM",
            "MmMMMMMmMMMMMMMM",
            "MMMMMMMMMMmMMMMM",
            "MMmMMmMMMMMMMMmM",
            "MMMMMMMmMMmMMMMM",
            "MmMMMMMMMMMMMmMM",
            "MMMMMMMMmMMMMMMM"
        ])
    }

    func brickTile(dark: Bool) -> SKTexture {
        if dark {
            return texture(named: "brick_dark", grid: [
                "FFFFFFFFFFFFFFFF",
                "FEEEEEEEFEEEEEEF",
                "FEEEEEEDFEEEEEED",
                "DDDDDDDDDDDDDDDD",
                "EEEFEEEEEEEFEEEE",
                "EEDFEEEEEDDFEEEE",
                "EEDFEEEEEDDFEEEE",
                "DDDDDDDDDDDDDDDD",
                "FEEEEEEEFEEEEEEF",
                "FEEEEEEDFEEEEEED",
                "FEEEEEEDFEEEEEED",
                "DDDDDDDDDDDDDDDD",
                "EEEFEEEEEEEFEEEE",
                "EEDFEEEEEDDFEEEE",
                "EEDFEEEEEDDFEEEE",
                "DDDDDDDDDDDDDDDD"
            ])
        }
        return texture(named: "brick_sunny", grid: [
            "TTTTTTTtTTTTTTTt",
            "TTTTTTTtTTTTTTTt",
            "TTTTTTTtTTTTTTTt",
            "tttttttttttttttt",
            "TTTtTTTTTTTtTTTT",
            "TTTtTTTTTTTtTTTT",
            "TTTtTTTTTTTtTTTT",
            "tttttttttttttttt",
            "TTTTTTTtTTTTTTTt",
            "TTTTTTTtTTTTTTTt",
            "TTTTTTTtTTTTTTTt",
            "tttttttttttttttt",
            "TTTtTTTTTTTtTTTT",
            "TTTtTTTTTTTtTTTT",
            "TTTtTTTTTTTtTTTT",
            "tttttttttttttttt"
        ])
    }

    func stoneTile(dark: Bool) -> SKTexture {
        if dark {
            return texture(named: "stone_dark", grid: [
                "FFFFFFFFFFFFFFFD",
                "FFEEEEEEEEEEEEED",
                "FEEFFFFFFFFFEEED",
                "FEEFEEEEEEEDEEED",
                "FEEFEEEEEEEDEEED",
                "FEEFEEEEEEEDEEED",
                "FEEFEEEEEEEDEEED",
                "FEEFEEEEEEEDEEED",
                "FEEFEEEEEEEDEEED",
                "FEEFEEEEEEEDEEED",
                "FEEFEEEEEEEDEEED",
                "FEEDDDDDDDDDEEED",
                "FEEEEEEEEEEEEEED",
                "FEEEEEEEEEEEEEED",
                "EDDDDDDDDDDDDDDD",
                "DDDDDDDDDDDDDDDD"
            ])
        }
        return texture(named: "stone_sunny", grid: [
            "PPPPPPPPPPPPPPPc",
            "PPCCCCCCCCCCCCCc",
            "PCCPCCCCCCCCPCCc",
            "PCCCPCCCCCCPCCCc",
            "PCCCCPCCCCPCCCCc",
            "PCCCCCPPPPCCCCCc",
            "PCCCCPCCCCPCCCCc",
            "PCCCCPCCCCPCCCCc",
            "PCCCCPCCCCPCCCCc",
            "PCCCCPCCCCPCCCCc",
            "PCCCCCPPPPCCCCCc",
            "PCCCCPCCCCPCCCCc",
            "PCCCPCCCCCCPCCCc",
            "PCCPCCCCCCCCPCCc",
            "PCCCCCCCCCCCCCCc",
            "cccccccccccccccc"
        ])
    }

    func questionBlockFrames() -> [SKTexture] {
        [
            texture(named: "qblock_1", grid: [
                "yyyyyyyyyyyyyyyy",
                "yYYYYYYYYYYYYYYy",
                "yYKWYYYYYYYYWKYy",
                "yYYYYWWWWWWYYYYy",
                "yYYYWWyyyyWWYYYy",
                "yYYYWWyYYyWWYYYy",
                "yYYYYYYYYyWWYYYy",
                "yYYYYYYWWWWYYYYy",
                "yYYYYYYWWyyYYYYy",
                "yYYYYYYWWyyYYYYy",
                "yYYYYYYYYYYYYYYy",
                "yYYYYYYWWYYYYYYy",
                "yYYYYYYWWyyYYYYy",
                "yYKWYYYYYYYYWKYy",
                "yYYYYYYYYYYYYYYy",
                "yyyyyyyyyyyyyyyy"
            ]),
            texture(named: "qblock_2", grid: [
                "yyyyyyyyyyyyyyyy",
                "yOOOOOOOOOOOOOOy",
                "yOKWOOOOOOOOOWKy",
                "yOOOOWWWWWWOOOOy",
                "yOOOWWyyyyWWOOOy",
                "yOOOWWyOOyWWOOOy",
                "yOOOOOOOOyWWOOOy",
                "yOOOOOOWWWWOOOOy",
                "yOOOOOOWWyyOOOOy",
                "yOOOOOOWWyyOOOOy",
                "yOOOOOOOOOOOOOOy",
                "yOOOOOOWWOOOOOOy",
                "yOOOOOOWWyyOOOOy",
                "yOKWOOOOOOOOOWKy",
                "yOOOOOOOOOOOOOOy",
                "yyyyyyyyyyyyyyyy"
            ])
        ]
    }

    func usedBlock() -> SKTexture {
        texture(named: "qblock_used", grid: [
            "hhhhhhhhhhhhhhhh",
            "hMMmmmmmmmmmmMMh",
            "hMKmmmmmmmmmmKMh",
            "hmmmmmmmmmmmmmmh",
            "hmmmmmmmmmmmmmmh",
            "hmmmmmmmmmmmmmmh",
            "hmmmmmmmmmmmmmmh",
            "hmmmmmmmmmmmmmmh",
            "hmmmmmmmmmmmmmmh",
            "hmmmmmmmmmmmmmmh",
            "hmmmmmmmmmmmmmmh",
            "hmmmmmmmmmmmmmmh",
            "hmmmmmmmmmmmmmmh",
            "hMKmmmmmmmmmmKMh",
            "hMMmmmmmmmmmmMMh",
            "hhhhhhhhhhhhhhhh"
        ])
    }

    func movingPlatformTile() -> SKTexture {
        texture(named: "moving_platform", grid: [
            "NNNNNNNNNNNNNNNN",
            "UUUUUUUUUUUUUUUU",
            "UUNNUUUUUUUUNNUU",
            "UUUUUUUUUUUUUUUU",
            "uuuuuuuuuuuuuuuu",
            "UUUUNNUUUUUUNNUU",
            "UUUUUUUUUUUUUUUU",
            "uUuUuUuUuUuUuUuU",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................"
        ])
    }

    // MARK: - Pipes

    func pipeTopLeft() -> SKTexture {
        texture(named: "pipe_tl", grid: [
            "dddddddddddddddd",
            "dLLGGGGGGLLLLGGg",
            "dLLGGGGGGLLLLGGg",
            "dLLGGGGGGLLLLGGg",
            "dLLGGGGGGLLLLGGg",
            "dLLGGGGGGLLLLGGg",
            "dLLGGGGGGLLLLGGg",
            "dLLGGGGGGLLLLGGg",
            "dLLGGGGGGLLLLGGg",
            "dLLGGGGGGLLLLGGg",
            "dLLGGGGGGLLLLGGg",
            "dggggggggggggggg",
            "dddddddddddddddd",
            ".dLLGGGGLLLLGGgg",
            ".dLLGGGGLLLLGGgg",
            ".dLLGGGGLLLLGGgg"
        ])
    }

    func pipeTopRight() -> SKTexture {
        texture(named: "pipe_tr", grid: [
            "dddddddddddddddd",
            "GGGggggggggggddd",
            "GGGggggggggggddd",
            "GGGggggggggggddd",
            "GGGggggggggggddd",
            "GGGggggggggggddd",
            "GGGggggggggggddd",
            "GGGggggggggggddd",
            "GGGggggggggggddd",
            "GGGggggggggggddd",
            "GGGggggggggggddd",
            "gggggggggggggddd",
            "dddddddddddddddd",
            "GGggggggggggddd.",
            "GGggggggggggddd.",
            "GGggggggggggddd."
        ])
    }

    func pipeBodyLeft() -> SKTexture {
        texture(named: "pipe_bl", grid: [
            ".dLLGGGGLLLLGGgg",
            ".dLLGGGGLLLLGGgg",
            ".dLLGGGGLLLLGGgg",
            ".dLLGGGGLLLLGGgg",
            ".dLLGGGGLLLLGGgg",
            ".dLLGGGGLLLLGGgg",
            ".dLLGGGGLLLLGGgg",
            ".dLLGGGGLLLLGGgg",
            ".dLLGGGGLLLLGGgg",
            ".dLLGGGGLLLLGGgg",
            ".dLLGGGGLLLLGGgg",
            ".dLLGGGGLLLLGGgg",
            ".dLLGGGGLLLLGGgg",
            ".dLLGGGGLLLLGGgg",
            ".dLLGGGGLLLLGGgg",
            ".dLLGGGGLLLLGGgg"
        ])
    }

    func pipeBodyRight() -> SKTexture {
        texture(named: "pipe_br", grid: [
            "GGggggggggggddd.",
            "GGggggggggggddd.",
            "GGggggggggggddd.",
            "GGggggggggggddd.",
            "GGggggggggggddd.",
            "GGggggggggggddd.",
            "GGggggggggggddd.",
            "GGggggggggggddd.",
            "GGggggggggggddd.",
            "GGggggggggggddd.",
            "GGggggggggggddd.",
            "GGggggggggggddd.",
            "GGggggggggggddd.",
            "GGggggggggggddd.",
            "GGggggggggggddd.",
            "GGggggggggggddd."
        ])
    }

    // MARK: - Flag & Scenery

    func flagPennant() -> SKTexture {
        texture(named: "flag_pennant", grid: [
            "RRRRRRRRRRRRRRRR",
            "RRWWWRRWWWRRWWWR",
            "RRWWWRRWWWRRWWWR",
            "RRRRRRRRRRRRRRRR",
            "RRRRRRRRRRWWRR..",
            "RRRRRRRRRRWWR...",
            "RRRRRRRRRRR.....",
            "RRRRRRRRR.......",
            "RRRRRRR.........",
            "RRRRR...........",
            "RRR.............",
            "R..............."
        ])
    }

    func cloudTexture() -> SKTexture {
        texture(named: "cloud", grid: [
            "........WWWWWW..........",
            "......WWWWWWWWWW........",
            ".....WWWWWWWWWWWW..WWW..",
            "..WWWWWWWWWWWWWWWWWWWWW.",
            ".WWWWWWWWWWWWWWWWWWWWWWW",
            "WWWWWWWWWWWWWWWWWWWWWWWW",
            "WWWWWWWWWWWWWWWWWWWWWWWW",
            ".wwwwwwwwwwwwwwwwwwwwww.",
            "..wwwwwwwwwwwwwwwwwwww.."
        ], pixelScale: 4)
    }

    func brickFragment() -> SKTexture {
        texture(named: "brick_frag", grid: [
            "TTTt",
            "TTTT",
            "tTTT",
            "tttt"
        ], pixelScale: 3)
    }
}
