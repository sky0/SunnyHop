import SpriteKit
import UIKit

/// Main SpriteKit scene implementing SunnyHop with deterministic AABB physics,
/// coyote time, jump buffering, variable jump height, breakable blocks,
/// power-ups, patrolling enemies, moving platforms, and flagpole finish.
final class GameScene: SKScene {
    // MARK: - Tuning Constants

    private let tileSize: CGFloat = LevelLibrary.tileSize
    private let gravity: CGFloat = 1850.0
    private let fallGravityMultiplier: CGFloat = 1.25
    private let maxFallSpeed: CGFloat = -980.0

    private let walkSpeed: CGFloat = 240.0
    private let runSpeed: CGFloat = 355.0
    private let groundAccel: CGFloat = 2100.0
    private let airAccel: CGFloat = 1450.0
    private let groundFriction: CGFloat = 1900.0
    private let jumpVelocity: CGFloat = 795.0
    private let stompBounceVelocity: CGFloat = 460.0
    private let stompHighBounceVelocity: CGFloat = 680.0

    private let coyoteDuration: TimeInterval = 0.10
    private let jumpBufferDuration: TimeInterval = 0.12
    private let invulnerabilityDuration: TimeInterval = 1.6

    // MARK: - External References

    weak var gameState: GameState?
    let input = InputState()
    private let art = PixelArtFactory.shared

    // MARK: - Scene Modes & Nodes

    private enum SceneMode {
        case title
        case playing
        case paused
        case flagpole
        case dying
        case levelClear
        case gameOver
    }

    private var mode: SceneMode = .title
    private var currentLevelIndex: Int = 0
    private var level: LevelDefinition = LevelLibrary.all[0]

    private let worldNode = SKNode()
    private let bgNode = SKNode()
    private let parallaxHillsNode = SKNode()
    private let parallaxCloudsNode = SKNode()
    private let cameraNode = SKCameraNode()
    private var skySprite: SKSpriteNode?

    // MARK: - Timing

    private var lastUpdateTime: TimeInterval = 0
    private var elapsedTime: TimeInterval = 0
    private var countdownTimer: TimeInterval = 0
    private var timeRemaining: Int = 300
    private var localLives: Int = 3
    private var deathTimer: TimeInterval = 0
    private var clearTimer: TimeInterval = 0

    // MARK: - Entities

    private enum BlockKind {
        case solid
        case brick
        case questionCoin
        case questionMushroom
    }

    private final class BlockEntity {
        let col: Int
        let row: Int
        var kind: BlockKind
        var used: Bool = false
        var broken: Bool = false
        let sprite: SKSpriteNode
        let baseY: CGFloat
        var isBumping: Bool = false

        init(col: Int, row: Int, kind: BlockKind, sprite: SKSpriteNode, baseY: CGFloat) {
            self.col = col
            self.row = row
            self.kind = kind
            self.sprite = sprite
            self.baseY = baseY
        }
    }

    private final class MovingPlatformEntity {
        let def: MovingPlatformDef
        let originX: CGFloat
        let originY: CGFloat
        let width: CGFloat
        let height: CGFloat
        var x: CGFloat
        var y: CGFloat
        var deltaX: CGFloat = 0
        var deltaY: CGFloat = 0
        let container: SKNode

        var rect: CGRect {
            CGRect(x: x, y: y, width: width, height: height)
        }

        init(def: MovingPlatformDef, originX: CGFloat, originY: CGFloat, width: CGFloat, height: CGFloat, container: SKNode) {
            self.def = def
            self.originX = originX
            self.originY = originY
            self.width = width
            self.height = height
            self.x = originX
            self.y = originY
            self.container = container
        }
    }

    private final class CoinEntity {
        let sprite: SKSpriteNode
        let rect: CGRect
        var collected: Bool = false

        init(sprite: SKSpriteNode, rect: CGRect) {
            self.sprite = sprite
            self.rect = rect
        }
    }

    private final class MushroomEntity {
        var x: CGFloat
        var y: CGFloat
        let width: CGFloat = 38
        let height: CGFloat = 38
        var vx: CGFloat = 110
        var vy: CGFloat = 0
        var emergingRemaining: CGFloat
        var collected: Bool = false
        let sprite: SKSpriteNode

        var rect: CGRect {
            CGRect(x: x, y: y, width: width, height: height)
        }

        init(x: CGFloat, y: CGFloat, emergeDistance: CGFloat, sprite: SKSpriteNode) {
            self.x = x
            self.y = y
            self.emergingRemaining = emergeDistance
            self.sprite = sprite
        }
    }

    private enum EnemyKind {
        case shroomie
        case shelly
    }

    private enum EnemyState {
        case walking
        case shellIdle
        case shellSliding
        case squashed
        case dead
    }

    private final class EnemyEntity {
        let kind: EnemyKind
        var state: EnemyState = .walking
        var x: CGFloat
        var y: CGFloat
        let width: CGFloat = 36
        var height: CGFloat = 34
        var vx: CGFloat = -78
        var vy: CGFloat = 0
        var active: Bool = false
        var removeTimer: TimeInterval = 0
        let sprite: SKSpriteNode
        let walkFrames: [SKTexture]

        var rect: CGRect {
            CGRect(x: x, y: y, width: width, height: height)
        }

        init(kind: EnemyKind, x: CGFloat, y: CGFloat, sprite: SKSpriteNode, walkFrames: [SKTexture]) {
            self.kind = kind
            self.x = x
            self.y = y
            self.sprite = sprite
            self.walkFrames = walkFrames
        }
    }

    private final class FlagState {
        let poleX: CGFloat
        let baseY: CGFloat
        let topY: CGFloat
        let pennant: SKSpriteNode
        var slidingDown: Bool = false
        var walkingToCastle: Bool = false
        var targetCastleX: CGFloat

        init(poleX: CGFloat, baseY: CGFloat, topY: CGFloat, pennant: SKSpriteNode, targetCastleX: CGFloat) {
            self.poleX = poleX
            self.baseY = baseY
            self.topY = topY
            self.pennant = pennant
            self.targetCastleX = targetCastleX
        }
    }

    // MARK: - Player State

    private var playerSprite = SKSpriteNode()
    private var playerX: CGFloat = 0
    private var playerY: CGFloat = 0
    private var playerVX: CGFloat = 0
    private var playerVY: CGFloat = 0
    private var playerFacingRight: Bool = true
    private var playerGrounded: Bool = false
    private var playerIsBig: Bool = false
    private var invulnerabilityTimer: TimeInterval = 0
    private var coyoteTimer: TimeInterval = 0
    private var jumpBufferTimer: TimeInterval = 0
    private var animTimer: TimeInterval = 0
    private var animFrame: Int = 0
    private var standingPlatform: MovingPlatformEntity?

    private var playerWidth: CGFloat { playerIsBig ? 34 : 30 }
    private var playerHeight: CGFloat { playerIsBig ? 58 : 40 }

    private var playerRect: CGRect {
        CGRect(x: playerX, y: playerY, width: playerWidth, height: playerHeight)
    }

    // MARK: - World Data

    private var blockGrid: [[BlockEntity?]] = []
    private var movingPlatforms: [MovingPlatformEntity] = []
    private var coins: [CoinEntity] = []
    private var mushrooms: [MushroomEntity] = []
    private var enemies: [EnemyEntity] = []
    private var flagState: FlagState?
    private var spawnPoint: CGPoint = CGPoint(x: 120, y: 120)
    private var worldWidth: CGFloat = 0
    private var worldHeight: CGFloat = 0

    // MARK: - Lifecycle

    override func didMove(to view: SKView) {
        scaleMode = .resizeFill
        anchorPoint = .zero
        backgroundColor = UIColor(red: 0.29, green: 0.56, blue: 0.96, alpha: 1.0)

        if camera == nil {
            camera = cameraNode
            addChild(cameraNode)
            addChild(bgNode)
            addChild(parallaxHillsNode)
            addChild(parallaxCloudsNode)
            addChild(worldNode)
        }

        loadLevel(index: 0, keepBig: false, newMode: .title)
        updateCameraScale(for: size)
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        updateCameraScale(for: size)
    }

    private func updateCameraScale(for viewSize: CGSize) {
        guard viewSize.height > 0 else { return }
        let visibleWorldHeight: CGFloat = 13.5 * tileSize
        let scale = visibleWorldHeight / viewSize.height
        cameraNode.setScale(scale)

        if let sky = skySprite {
            sky.size = CGSize(width: viewSize.width * scale + 8, height: viewSize.height * scale + 8)
            sky.position = CGPoint.zero
        }
    }

    // MARK: - Command Dispatch

    func handleCommand(_ command: GameState.SceneCommand, currentLevel: Int) {
        switch command {
        case .none:
            break
        case .startNewGame(let idx):
            localLives = 3
            loadLevel(index: idx, keepBig: false, newMode: .playing)
        case .restartLevel:
            loadLevel(index: currentLevel, keepBig: false, newMode: .playing)
        case .nextLevel:
            loadLevel(index: currentLevel, keepBig: playerIsBig, newMode: .playing)
        case .returnToTitle:
            loadLevel(index: 0, keepBig: false, newMode: .title)
        case .resume:
            mode = .playing
            lastUpdateTime = 0
        }
    }

    func setPausedByUI(_ paused: Bool) {
        if paused && mode == .playing {
            mode = .paused
            input.reset()
        } else if !paused && mode == .paused {
            mode = .playing
            lastUpdateTime = 0
        }
    }

    // MARK: - Level Loading

    private func loadLevel(index: Int, keepBig: Bool, newMode: SceneMode) {
        currentLevelIndex = max(0, min(index, LevelLibrary.all.count - 1))
        level = LevelLibrary.all[currentLevelIndex]
        worldWidth = CGFloat(level.columnCount) * tileSize
        worldHeight = CGFloat(level.rowCount) * tileSize

        worldNode.removeAllChildren()
        bgNode.removeAllChildren()
        parallaxHillsNode.removeAllChildren()
        parallaxCloudsNode.removeAllChildren()
        cameraNode.removeAllChildren()

        blockGrid = Array(
            repeating: Array(repeating: nil, count: level.columnCount),
            count: level.rowCount
        )
        movingPlatforms.removeAll()
        coins.removeAll()
        mushrooms.removeAll()
        enemies.removeAll()
        flagState = nil
        standingPlatform = nil
        input.reset()

        buildSkyAndScenery()
        buildTiles()
        buildMovingPlatforms()
        buildPlayer(isBig: keepBig)

        timeRemaining = level.timeLimit
        countdownTimer = 0
        elapsedTime = 0
        deathTimer = 0
        clearTimer = 0
        invulnerabilityTimer = 0
        coyoteTimer = 0
        jumpBufferTimer = 0
        lastUpdateTime = 0
        mode = newMode

        updateCameraScale(for: size)
        snapCameraToPlayer()
    }

    private func buildSkyAndScenery() {
        let theme = level.theme
        let gradSize = CGSize(width: 4, height: 256)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true
        let image = UIGraphicsImageRenderer(size: gradSize, format: format).image { ctx in
            let cg = ctx.cgContext
            let colors = [
                UIColor(red: theme.skyTop.0, green: theme.skyTop.1, blue: theme.skyTop.2, alpha: 1).cgColor,
                UIColor(red: theme.skyBottom.0, green: theme.skyBottom.1, blue: theme.skyBottom.2, alpha: 1).cgColor
            ] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                cg.drawLinearGradient(
                    gradient,
                    start: CGPoint(x: 0, y: 0),
                    end: CGPoint(x: 0, y: gradSize.height),
                    options: []
                )
            }
        }
        let skyTex = SKTexture(image: image)
        let sky = SKSpriteNode(texture: skyTex)
        sky.zPosition = -100
        cameraNode.addChild(sky)
        skySprite = sky

        // Decorative clouds (parallax layer)
        let cloudTex = art.cloudTexture()
        for i in 0..<18 {
            let cloud = SKSpriteNode(texture: cloudTex)
            let s = CGFloat(i % 3 == 0 ? 1.15 : (i % 2 == 0 ? 0.9 : 0.72))
            cloud.setScale(s)
            cloud.alpha = theme.usesDarkStone ? 0.25 : 0.94
            cloud.position = CGPoint(
                x: CGFloat(i) * 260 + CGFloat((i * 53) % 90),
                y: worldHeight - CGFloat(100 + (i * 41) % 150)
            )
            cloud.zPosition = -50
            parallaxCloudsNode.addChild(cloud)
        }

        // Distant hills (parallax layer)
        let hillFill = UIColor(red: theme.hillColor.0, green: theme.hillColor.1, blue: theme.hillColor.2, alpha: 1)
        let hillHi = UIColor(red: theme.hillHighlight.0, green: theme.hillHighlight.1, blue: theme.hillHighlight.2, alpha: 1)
        for i in 0..<12 {
            let hillWidth: CGFloat = i % 2 == 0 ? 340 : 220
            let hillHeight: CGFloat = i % 2 == 0 ? 175 : 120
            let path = CGMutablePath()
            path.move(to: CGPoint(x: -hillWidth / 2, y: 0))
            path.addQuadCurve(
                to: CGPoint(x: hillWidth / 2, y: 0),
                control: CGPoint(x: 0, y: hillHeight * 1.9)
            )
            path.closeSubpath()

            let shape = SKShapeNode(path: path)
            shape.fillColor = hillFill
            shape.strokeColor = hillHi
            shape.lineWidth = 4
            shape.position = CGPoint(x: CGFloat(i) * 310 + 120, y: tileSize * 2 - 4)
            shape.zPosition = -40
            parallaxHillsNode.addChild(shape)
        }

        // Bushes anchored to ground level
        let bushFill = UIColor(red: theme.bushColor.0, green: theme.bushColor.1, blue: theme.bushColor.2, alpha: 1)
        for i in 0..<16 {
            let bx = CGFloat(i) * 320 + 210
            let bush = SKShapeNode(ellipseOf: CGSize(width: 96, height: 42))
            bush.fillColor = bushFill
            bush.strokeColor = .clear
            bush.position = CGPoint(x: bx, y: tileSize * 2 + 8)
            bush.zPosition = -10
            worldNode.addChild(bush)
        }

        // Stars in dark castle theme
        if theme.usesDarkStone {
            for i in 0..<45 {
                let star = SKShapeNode(rectOf: CGSize(width: 4, height: 4))
                star.fillColor = UIColor(white: 1.0, alpha: CGFloat(0.45 + Double(i % 5) * 0.12))
                star.strokeColor = .clear
                star.position = CGPoint(
                    x: CGFloat((i * 197) % Int(max(1, worldWidth))),
                    y: worldHeight - CGFloat(30 + (i * 79) % 290)
                )
                star.zPosition = -80
                parallaxCloudsNode.addChild(star)
            }
        }
    }

    private func buildTiles() {
        let dark = level.theme.usesDarkStone
        let groundTex = art.groundTile(dark: dark)
        let dirtTex = art.dirtTile(dark: dark)
        let brickTex = art.brickTile(dark: dark)
        let stoneTex = art.stoneTile(dark: dark)
        let qFrames = art.questionBlockFrames()
        let coinFrames = art.coinFrames()
        let pipeTL = art.pipeTopLeft()
        let pipeTR = art.pipeTopRight()
        let pipeBL = art.pipeBodyLeft()
        let pipeBR = art.pipeBodyRight()

        var flagCol: Int?
        var flagBaseRow: Int = 2
        var castleCol: Int?
        var castleBaseRow: Int = 2

        for r in 0..<level.rowCount {
            for c in 0..<level.columnCount {
                let ch = level.tile(col: c, rowFromBottom: r)
                let x = CGFloat(c) * tileSize
                let y = CGFloat(r) * tileSize
                let center = CGPoint(x: x + tileSize / 2, y: y + tileSize / 2)

                switch ch {
                case "G":
                    let s = makeTileSprite(groundTex, at: center)
                    blockGrid[r][c] = BlockEntity(col: c, row: r, kind: .solid, sprite: s, baseY: center.y)
                case "D":
                    let s = makeTileSprite(dirtTex, at: center)
                    blockGrid[r][c] = BlockEntity(col: c, row: r, kind: .solid, sprite: s, baseY: center.y)
                case "S":
                    let s = makeTileSprite(stoneTex, at: center)
                    blockGrid[r][c] = BlockEntity(col: c, row: r, kind: .solid, sprite: s, baseY: center.y)
                case "B":
                    let s = makeTileSprite(brickTex, at: center)
                    blockGrid[r][c] = BlockEntity(col: c, row: r, kind: .brick, sprite: s, baseY: center.y)
                case "Q":
                    let s = makeTileSprite(qFrames[0], at: center)
                    let anim = SKAction.repeatForever(SKAction.animate(with: qFrames, timePerFrame: 0.28))
                    s.run(anim, withKey: "shimmer")
                    blockGrid[r][c] = BlockEntity(col: c, row: r, kind: .questionCoin, sprite: s, baseY: center.y)
                case "M":
                    let s = makeTileSprite(qFrames[0], at: center)
                    let anim = SKAction.repeatForever(SKAction.animate(with: qFrames, timePerFrame: 0.28))
                    s.run(anim, withKey: "shimmer")
                    blockGrid[r][c] = BlockEntity(col: c, row: r, kind: .questionMushroom, sprite: s, baseY: center.y)
                case "p":
                    let s = makeTileSprite(pipeTL, at: center, z: 4)
                    blockGrid[r][c] = BlockEntity(col: c, row: r, kind: .solid, sprite: s, baseY: center.y)
                case "q":
                    let s = makeTileSprite(pipeTR, at: center, z: 4)
                    blockGrid[r][c] = BlockEntity(col: c, row: r, kind: .solid, sprite: s, baseY: center.y)
                case "[":
                    let s = makeTileSprite(pipeBL, at: center, z: 4)
                    blockGrid[r][c] = BlockEntity(col: c, row: r, kind: .solid, sprite: s, baseY: center.y)
                case "]":
                    let s = makeTileSprite(pipeBR, at: center, z: 4)
                    blockGrid[r][c] = BlockEntity(col: c, row: r, kind: .solid, sprite: s, baseY: center.y)
                case "C":
                    let s = SKSpriteNode(texture: coinFrames[0])
                    s.size = CGSize(width: 34, height: 34)
                    s.position = center
                    s.zPosition = 3
                    s.run(SKAction.repeatForever(SKAction.animate(with: coinFrames, timePerFrame: 0.14)))
                    let bob = SKAction.sequence([
                        SKAction.moveBy(x: 0, y: 5, duration: 0.55),
                        SKAction.moveBy(x: 0, y: -5, duration: 0.55)
                    ])
                    s.run(SKAction.repeatForever(bob))
                    worldNode.addChild(s)
                    let rect = CGRect(x: center.x - 16, y: center.y - 16, width: 32, height: 32)
                    coins.append(CoinEntity(sprite: s, rect: rect))
                case "E":
                    spawnEnemy(kind: .shroomie, x: x + 6, y: y)
                case "K":
                    spawnEnemy(kind: .shelly, x: x + 6, y: y)
                case "P":
                    spawnPoint = CGPoint(x: x + 9, y: y)
                case "F":
                    flagCol = c
                    flagBaseRow = r
                case "H":
                    castleCol = c
                    castleBaseRow = r
                default:
                    break
                }
            }
        }

        if let fCol = flagCol {
            let castleX = CGFloat(castleCol ?? (fCol + 5)) * tileSize + tileSize / 2
            buildFlagpole(col: fCol, baseRow: flagBaseRow, targetCastleX: castleX)
        }
        if let cCol = castleCol {
            buildCastle(col: cCol, baseRow: castleBaseRow)
        }
    }

    private func makeTileSprite(_ texture: SKTexture, at point: CGPoint, z: CGFloat = 2) -> SKSpriteNode {
        let s = SKSpriteNode(texture: texture)
        s.size = CGSize(width: tileSize, height: tileSize)
        s.position = point
        s.zPosition = z
        worldNode.addChild(s)
        return s
    }

    private func buildMovingPlatforms() {
        let tileTex = art.movingPlatformTile()
        for def in level.movingPlatforms {
            let container = SKNode()
            container.zPosition = 3
            let totalW = CGFloat(def.widthTiles) * tileSize
            let h: CGFloat = 24
            for i in 0..<def.widthTiles {
                let s = SKSpriteNode(texture: tileTex)
                s.size = CGSize(width: tileSize, height: tileSize)
                s.anchorPoint = CGPoint(x: 0, y: 1)
                s.position = CGPoint(x: CGFloat(i) * tileSize, y: h)
                container.addChild(s)
            }
            let ox = CGFloat(def.startCol) * tileSize
            let oy = CGFloat(def.startRow) * tileSize
            container.position = CGPoint(x: ox, y: oy)
            worldNode.addChild(container)
            movingPlatforms.append(
                MovingPlatformEntity(def: def, originX: ox, originY: oy, width: totalW, height: h, container: container)
            )
        }
    }

    private func buildFlagpole(col: Int, baseRow: Int, targetCastleX: CGFloat) {
        let poleX = CGFloat(col) * tileSize + tileSize / 2
        let baseY = CGFloat(baseRow) * tileSize
        let poleHeight = tileSize * 7.5
        let topY = baseY + poleHeight

        // Pole shaft
        let pole = SKSpriteNode(color: UIColor(white: 0.92, alpha: 1), size: CGSize(width: 8, height: poleHeight))
        pole.position = CGPoint(x: poleX, y: baseY + poleHeight / 2)
        pole.zPosition = 1
        worldNode.addChild(pole)

        // Gold finial ball
        let ball = SKShapeNode(circleOfRadius: 11)
        ball.fillColor = UIColor(red: 1.0, green: 0.85, blue: 0.15, alpha: 1)
        ball.strokeColor = UIColor(red: 0.72, green: 0.45, blue: 0.05, alpha: 1)
        ball.lineWidth = 2
        ball.position = CGPoint(x: poleX, y: topY + 6)
        ball.zPosition = 3
        worldNode.addChild(ball)

        // Checkered pennant flag
        let pennant = SKSpriteNode(texture: art.flagPennant())
        pennant.size = CGSize(width: 56, height: 42)
        pennant.anchorPoint = CGPoint(x: 0, y: 1)
        pennant.position = CGPoint(x: poleX + 3, y: topY - 4)
        pennant.zPosition = 3
        worldNode.addChild(pennant)

        flagState = FlagState(poleX: poleX, baseY: baseY, topY: topY, pennant: pennant, targetCastleX: targetCastleX)
    }

    private func buildCastle(col: Int, baseRow: Int) {
        let centerX = CGFloat(col) * tileSize + tileSize / 2
        let baseY = CGFloat(baseRow) * tileSize

        let wallColor = level.theme.usesDarkStone
            ? UIColor(red: 0.36, green: 0.34, blue: 0.48, alpha: 1)
            : UIColor(red: 0.82, green: 0.46, blue: 0.28, alpha: 1)
        let trimColor = level.theme.usesDarkStone
            ? UIColor(red: 0.56, green: 0.54, blue: 0.70, alpha: 1)
            : UIColor(red: 0.62, green: 0.30, blue: 0.16, alpha: 1)

        // Main keep
        let keep = SKSpriteNode(color: wallColor, size: CGSize(width: tileSize * 3.4, height: tileSize * 3.0))
        keep.position = CGPoint(x: centerX, y: baseY + tileSize * 1.5)
        keep.zPosition = 0
        worldNode.addChild(keep)

        // Upper turret
        let turret = SKSpriteNode(color: wallColor, size: CGSize(width: tileSize * 2.0, height: tileSize * 1.6))
        turret.position = CGPoint(x: centerX, y: baseY + tileSize * 3.6)
        turret.zPosition = 0
        worldNode.addChild(turret)

        // Battlements
        for i in -2...2 {
            let merlon = SKSpriteNode(color: trimColor, size: CGSize(width: 18, height: 18))
            merlon.position = CGPoint(x: centerX + CGFloat(i) * 32, y: baseY + tileSize * 3.1)
            merlon.zPosition = 0.5
            worldNode.addChild(merlon)
        }
        for i in -1...1 {
            let merlon = SKSpriteNode(color: trimColor, size: CGSize(width: 18, height: 18))
            merlon.position = CGPoint(x: centerX + CGFloat(i) * 32, y: baseY + tileSize * 4.5)
            merlon.zPosition = 0.5
            worldNode.addChild(merlon)
        }

        // Archway door
        let door = SKSpriteNode(color: UIColor(white: 0.08, alpha: 1), size: CGSize(width: 44, height: 68))
        door.position = CGPoint(x: centerX, y: baseY + 34)
        door.zPosition = 0.5
        worldNode.addChild(door)

        // Small banner above castle
        let flag = SKSpriteNode(color: UIColor(red: 0.92, green: 0.18, blue: 0.16, alpha: 1), size: CGSize(width: 28, height: 18))
        flag.position = CGPoint(x: centerX + 14, y: baseY + tileSize * 5.1)
        flag.zPosition = 0.5
        worldNode.addChild(flag)
    }

    private func spawnEnemy(kind: EnemyKind, x: CGFloat, y: CGFloat) {
        let frames = kind == .shroomie ? art.shroomieFrames() : art.shellyFrames()
        let sprite = SKSpriteNode(texture: frames[0])
        sprite.size = CGSize(width: 44, height: 44)
        sprite.anchorPoint = CGPoint(x: 0.5, y: 0.0)
        sprite.position = CGPoint(x: x + 18, y: y)
        sprite.zPosition = 5
        worldNode.addChild(sprite)
        enemies.append(EnemyEntity(kind: kind, x: x, y: y, sprite: sprite, walkFrames: frames))
    }

    private func buildPlayer(isBig: Bool) {
        playerIsBig = isBig
        playerX = spawnPoint.x
        playerY = spawnPoint.y
        playerVX = 0
        playerVY = 0
        playerFacingRight = true
        playerGrounded = false
        animTimer = 0
        animFrame = 0

        playerSprite = SKSpriteNode(texture: art.heroIdle(big: isBig))
        updatePlayerSpriteSize()
        playerSprite.anchorPoint = CGPoint(x: 0.5, y: 0.0)
        playerSprite.zPosition = 8
        syncPlayerSprite()
        worldNode.addChild(playerSprite)
    }

    private func updatePlayerSpriteSize() {
        playerSprite.size = playerIsBig
            ? CGSize(width: 48, height: 64)
            : CGSize(width: 44, height: 44)
    }

    // MARK: - Main Game Loop

    override func update(_ currentTime: TimeInterval) {
        if lastUpdateTime == 0 {
            lastUpdateTime = currentTime
            return
        }
        let rawDt = currentTime - lastUpdateTime
        lastUpdateTime = currentTime
        let dt = min(max(rawDt, 0.0), 1.0 / 30.0)
        elapsedTime += dt

        switch mode {
        case .title:
            updateParallaxCloudsOnly(dt: dt)
            updateMovingPlatforms(dt: dt)
            snapCameraToPlayer()
        case .paused:
            break
        case .playing:
            updateCountdown(dt: dt)
            updateMovingPlatforms(dt: dt)
            updatePlayer(dt: dt)
            updateMushrooms(dt: dt)
            updateEnemies(dt: dt)
            checkCoinCollection()
            checkFlagpoleTouch()
            updateCamera(dt: dt)
        case .flagpole:
            updateFlagpoleSequence(dt: dt)
            updateCamera(dt: dt)
        case .dying:
            updateDyingSequence(dt: dt)
        case .levelClear, .gameOver:
            updateParallaxCloudsOnly(dt: dt)
        }
    }

    private func updateParallaxCloudsOnly(dt: TimeInterval) {
        let drift = CGFloat(elapsedTime * 14.0).truncatingRemainder(dividingBy: 360)
        parallaxCloudsNode.position.x = -cameraNode.position.x * 0.14 - drift
    }

    private func updateCountdown(dt: TimeInterval) {
        countdownTimer += dt
        if countdownTimer >= 1.0 {
            countdownTimer -= 1.0
            if timeRemaining > 0 {
                timeRemaining -= 1
                let value = timeRemaining
                Task { @MainActor [weak gameState] in
                    gameState?.timeRemaining = value
                }
            } else {
                triggerPlayerDeath()
            }
        }
    }

    // MARK: - Moving Platforms

    private func updateMovingPlatforms(dt: TimeInterval) {
        for p in movingPlatforms {
            let phase = sin(elapsedTime * Double(p.def.speed) * 2.0 * .pi)
            let norm = CGFloat((phase + 1.0) * 0.5) // 0...1
            let newX = p.originX + norm * p.def.moveX * tileSize
            let newY = p.originY + norm * p.def.moveY * tileSize
            p.deltaX = newX - p.x
            p.deltaY = newY - p.y
            p.x = newX
            p.y = newY
            p.container.position = CGPoint(x: p.x, y: p.y)
        }
    }

    // MARK: - Player Physics & Controls

    private func updatePlayer(dt: TimeInterval) {
        let dtCG = CGFloat(dt)

        // Ride moving platform before applying player velocity
        if let plat = standingPlatform, playerGrounded {
            playerX += plat.deltaX
            playerY += plat.deltaY
        }
        standingPlatform = nil

        // Invulnerability blink
        if invulnerabilityTimer > 0 {
            invulnerabilityTimer = max(0, invulnerabilityTimer - dt)
            playerSprite.alpha = (Int(invulnerabilityTimer * 18) % 2 == 0) ? 0.35 : 1.0
        } else {
            playerSprite.alpha = 1.0
        }

        // Input edges
        let (jumpJustPressed, jumpJustReleased) = input.consumeJumpEdges()
        if jumpJustPressed {
            jumpBufferTimer = jumpBufferDuration
        } else {
            jumpBufferTimer = max(0, jumpBufferTimer - dt)
        }

        if playerGrounded {
            coyoteTimer = coyoteDuration
        } else {
            coyoteTimer = max(0, coyoteTimer - dt)
        }

        // Horizontal movement
        let dir: CGFloat = (input.right ? 1 : 0) - (input.left ? 1 : 0)
        let targetMaxSpeed = input.run ? runSpeed : walkSpeed
        let accel = playerGrounded ? groundAccel : airAccel

        if dir != 0 {
            playerFacingRight = dir > 0
            playerVX += dir * accel * dtCG
            if abs(playerVX) > targetMaxSpeed {
                let approach = playerGrounded ? groundFriction * dtCG : accel * 0.5 * dtCG
                if abs(playerVX) - approach < targetMaxSpeed {
                    playerVX = dir * targetMaxSpeed
                } else {
                    playerVX -= (playerVX > 0 ? 1 : -1) * approach
                }
            }
        } else if playerGrounded {
            let decel = groundFriction * dtCG
            if abs(playerVX) <= decel {
                playerVX = 0
            } else {
                playerVX -= (playerVX > 0 ? 1 : -1) * decel
            }
        }

        // Jumping (supports coyote time + jump buffer)
        if jumpBufferTimer > 0 && coyoteTimer > 0 {
            playerVY = jumpVelocity
            playerGrounded = false
            coyoteTimer = 0
            jumpBufferTimer = 0
            SoundManager.shared.play(.jump)
        }

        // Variable jump height when button released early
        if jumpJustReleased && playerVY > 220 {
            playerVY *= 0.48
        }

        // Gravity
        let g = (playerVY < 0 || !input.jumpHeld) ? gravity * fallGravityMultiplier : gravity
        playerVY = max(maxFallSpeed, playerVY - g * dtCG)

        // Move & resolve X collisions
        playerX += playerVX * dtCG
        if playerX < 0 {
            playerX = 0
            playerVX = 0
        } else if playerX + playerWidth > worldWidth {
            playerX = worldWidth - playerWidth
            playerVX = 0
        }
        resolveHorizontalTilesForPlayer()

        // Move & resolve Y collisions
        let prevBottom = playerY
        playerY += playerVY * dtCG
        playerGrounded = false
        resolveVerticalTilesForPlayer()
        resolveMovingPlatformsForPlayer(prevBottom: prevBottom)

        // Fall into pit
        if playerY < -tileSize * 2.5 {
            triggerPlayerDeath()
            return
        }

        updatePlayerAnimation(dt: dt)
        syncPlayerSprite()
    }

    private func resolveHorizontalTilesForPlayer() {
        let minCol = max(0, Int(floor(playerX / tileSize)))
        let maxCol = min(level.columnCount - 1, Int(floor((playerX + playerWidth - 0.01) / tileSize)))
        let minRow = max(0, Int(floor((playerY + 2) / tileSize)))
        let maxRow = min(level.rowCount - 1, Int(floor((playerY + playerHeight - 2) / tileSize)))

        guard minCol <= maxCol, minRow <= maxRow else { return }

        for r in minRow...maxRow {
            for c in minCol...maxCol {
                guard let block = blockGrid[r][c], !block.broken else { continue }
                let tileLeft = CGFloat(c) * tileSize
                let tileRight = tileLeft + tileSize
                if playerVX > 0 {
                    playerX = tileLeft - playerWidth
                    playerVX = 0
                } else if playerVX < 0 {
                    playerX = tileRight
                    playerVX = 0
                }
            }
        }
    }

    private func resolveVerticalTilesForPlayer() {
        let minCol = max(0, Int(floor((playerX + 2) / tileSize)))
        let maxCol = min(level.columnCount - 1, Int(floor((playerX + playerWidth - 2) / tileSize)))
        let minRow = max(0, Int(floor(playerY / tileSize)))
        let maxRow = min(level.rowCount - 1, Int(floor((playerY + playerHeight - 0.01) / tileSize)))

        guard minCol <= maxCol, minRow <= maxRow else { return }

        if playerVY <= 0 {
            for r in minRow...maxRow {
                for c in minCol...maxCol {
                    guard let block = blockGrid[r][c], !block.broken else { continue }
                    let tileTop = CGFloat(r + 1) * tileSize
                    if playerY <= tileTop && playerY >= tileTop - 28 {
                        playerY = tileTop
                        playerVY = 0
                        playerGrounded = true
                        return
                    }
                }
            }
        } else {
            // Pick the block closest to the player's horizontal center when head-bumping two at once.
            let centerCol = min(level.columnCount - 1, max(0, Int(floor((playerX + playerWidth / 2) / tileSize))))
            let orderedCols = (minCol...maxCol).sorted { abs($0 - centerCol) < abs($1 - centerCol) }
            for r in (minRow...maxRow).reversed() {
                for c in orderedCols {
                    guard let block = blockGrid[r][c], !block.broken else { continue }
                    let tileBottom = CGFloat(r) * tileSize
                    if playerY + playerHeight >= tileBottom && playerY + playerHeight <= tileBottom + 28 {
                        playerY = tileBottom - playerHeight
                        playerVY = -40
                        bumpBlock(block)
                        return
                    }
                }
            }
        }
    }

    private func resolveMovingPlatformsForPlayer(prevBottom: CGFloat) {
        guard playerVY <= 0 else { return }
        let pLeft = playerX + 2
        let pRight = playerX + playerWidth - 2
        for plat in movingPlatforms {
            let platTop = plat.y + plat.height
            let horizontalOverlap = pRight > plat.x && pLeft < plat.x + plat.width
            if horizontalOverlap && prevBottom >= platTop - 10 && playerY <= platTop + 6 {
                playerY = platTop
                playerVY = 0
                playerGrounded = true
                standingPlatform = plat
                return
            }
        }
    }

    private func bumpBlock(_ block: BlockEntity) {
        switch block.kind {
        case .solid:
            SoundManager.shared.play(.bump)
        case .brick:
            if playerIsBig {
                breakBrick(block)
            } else {
                bounceBlockSprite(block)
                SoundManager.shared.play(.bump)
            }
        case .questionCoin:
            if !block.used {
                block.used = true
                block.sprite.removeAction(forKey: "shimmer")
                block.sprite.texture = art.usedBlock()
                bounceBlockSprite(block)
                spawnPopCoin(at: CGPoint(x: block.sprite.position.x, y: block.baseY + tileSize * 0.8))
                SoundManager.shared.play(.coin)
                Task { @MainActor [weak gameState] in
                    gameState?.addCoin(count: 1)
                }
            } else {
                SoundManager.shared.play(.bump)
            }
        case .questionMushroom:
            if !block.used {
                block.used = true
                block.sprite.removeAction(forKey: "shimmer")
                block.sprite.texture = art.usedBlock()
                bounceBlockSprite(block)
                spawnMushroom(from: block)
                SoundManager.shared.play(.powerUp)
            } else {
                SoundManager.shared.play(.bump)
            }
        }
        // Knock any enemy standing directly on top of the bumped block
        let blockTop = CGFloat(block.row + 1) * tileSize
        let blockLeft = CGFloat(block.col) * tileSize
        for enemy in enemies where enemy.state == .walking || enemy.state == .shellIdle {
            if enemy.x + enemy.width > blockLeft && enemy.x < blockLeft + tileSize && abs(enemy.y - blockTop) < 12 {
                defeatEnemyByImpact(enemy)
            }
        }
    }

    private func bounceBlockSprite(_ block: BlockEntity) {
        guard !block.isBumping else { return }
        block.isBumping = true
        let up = SKAction.moveTo(y: block.baseY + 12, duration: 0.08)
        let down = SKAction.moveTo(y: block.baseY, duration: 0.09)
        block.sprite.run(SKAction.sequence([up, down])) {
            block.isBumping = false
        }
    }

    private func breakBrick(_ block: BlockEntity) {
        block.broken = true
        block.sprite.removeFromParent()
        SoundManager.shared.play(.breakBlock)
        Task { @MainActor [weak gameState] in
            gameState?.addScore(50)
        }

        let fragTex = art.brickFragment()
        let offsets: [(CGFloat, CGFloat, CGFloat)] = [
            (-10, 10, -140), (10, 10, 140), (-10, -10, -90), (10, -10, 90)
        ]
        for (ox, oy, dx) in offsets {
            let frag = SKSpriteNode(texture: fragTex)
            frag.size = CGSize(width: 14, height: 14)
            frag.position = CGPoint(x: block.sprite.position.x + ox, y: block.baseY + oy)
            frag.zPosition = 9
            worldNode.addChild(frag)
            let arc = SKAction.sequence([
                SKAction.group([
                    SKAction.moveBy(x: dx, y: 120, duration: 0.22),
                    SKAction.rotate(byAngle: dx > 0 ? -4 : 4, duration: 0.55)
                ]),
                SKAction.moveBy(x: dx * 0.6, y: -380, duration: 0.35),
                SKAction.removeFromParent()
            ])
            frag.run(arc)
        }
    }

    private func spawnPopCoin(at position: CGPoint) {
        let frames = art.coinFrames()
        let coin = SKSpriteNode(texture: frames[0])
        coin.size = CGSize(width: 30, height: 30)
        coin.position = position
        coin.zPosition = 9
        worldNode.addChild(coin)
        coin.run(SKAction.repeatForever(SKAction.animate(with: frames, timePerFrame: 0.08)))
        let seq = SKAction.sequence([
            SKAction.moveBy(x: 0, y: 68, duration: 0.24),
            SKAction.group([
                SKAction.moveBy(x: 0, y: -24, duration: 0.16),
                SKAction.fadeOut(withDuration: 0.16)
            ]),
            SKAction.removeFromParent()
        ])
        coin.run(seq)
        spawnScorePopup("+100", at: CGPoint(x: position.x, y: position.y + 42))
    }

    private func spawnMushroom(from block: BlockEntity) {
        let sprite = SKSpriteNode(texture: art.mushroom())
        sprite.size = CGSize(width: 42, height: 42)
        sprite.anchorPoint = CGPoint(x: 0.5, y: 0.0)
        let x = CGFloat(block.col) * tileSize + 5
        let y = CGFloat(block.row) * tileSize + 12
        sprite.position = CGPoint(x: x + 19, y: y)
        sprite.zPosition = 1
        worldNode.addChild(sprite)
        mushrooms.append(MushroomEntity(x: x, y: y, emergeDistance: tileSize - 12, sprite: sprite))
    }

    private func spawnScorePopup(_ text: String, at point: CGPoint) {
        let label = SKLabelNode(text: text)
        label.fontName = "Menlo-Bold"
        label.fontSize = 18
        label.fontColor = .white
        label.position = point
        label.zPosition = 20
        worldNode.addChild(label)
        label.run(SKAction.sequence([
            SKAction.group([
                SKAction.moveBy(x: 0, y: 42, duration: 0.55),
                SKAction.fadeOut(withDuration: 0.55)
            ]),
            SKAction.removeFromParent()
        ]))
    }

    private func updatePlayerAnimation(dt: TimeInterval) {
        playerSprite.xScale = playerFacingRight ? 1.0 : -1.0
        if !playerGrounded {
            playerSprite.texture = art.heroJump(big: playerIsBig)
        } else if abs(playerVX) > 20 {
            let speedFactor = abs(playerVX) > walkSpeed + 20 ? 0.08 : 0.13
            animTimer += dt
            if animTimer >= speedFactor {
                animTimer = 0
                animFrame = (animFrame + 1) % 2
            }
            let frames = art.heroRunFrames(big: playerIsBig)
            playerSprite.texture = frames[animFrame]
        } else {
            playerSprite.texture = art.heroIdle(big: playerIsBig)
            animTimer = 0
        }
    }

    private func syncPlayerSprite() {
        playerSprite.position = CGPoint(x: playerX + playerWidth / 2, y: playerY)
    }

    // MARK: - Mushrooms

    private func updateMushrooms(dt: TimeInterval) {
        let dtCG = CGFloat(dt)
        for m in mushrooms where !m.collected {
            if m.emergingRemaining > 0 {
                let step = min(m.emergingRemaining, 85 * dtCG)
                m.y += step
                m.emergingRemaining -= step
                if m.emergingRemaining <= 0 {
                    m.sprite.zPosition = 6
                }
            } else {
                m.vy = max(maxFallSpeed, m.vy - gravity * dtCG)
                m.x += m.vx * dtCG
                resolveHorizontalEntity(&m.x, y: m.y, w: m.width, h: m.height, vx: &m.vx)
                m.y += m.vy * dtCG
                resolveVerticalEntity(x: m.x, &m.y, w: m.width, h: m.height, vy: &m.vy)
                if m.y < -tileSize * 2 {
                    m.collected = true
                    m.sprite.removeFromParent()
                    continue
                }
            }
            m.sprite.position = CGPoint(x: m.x + m.width / 2, y: m.y)

            if playerRect.intersects(m.rect) {
                m.collected = true
                m.sprite.removeFromParent()
                SoundManager.shared.play(.powerUp)
                spawnScorePopup("+1000", at: CGPoint(x: playerX + playerWidth / 2, y: playerY + playerHeight + 12))
                if !playerIsBig {
                    playerIsBig = true
                    updatePlayerSpriteSize()
                    let grow = SKAction.sequence([
                        SKAction.scale(to: 1.25, duration: 0.08),
                        SKAction.scale(to: 1.0, duration: 0.08)
                    ])
                    playerSprite.run(grow)
                }
                Task { @MainActor [weak gameState] in
                    gameState?.isBig = true
                    gameState?.addScore(1000)
                }
            }
        }
    }

    // MARK: - Enemies

    private func updateEnemies(dt: TimeInterval) {
        let dtCG = CGFloat(dt)
        let activeRightEdge = cameraNode.position.x + visibleHalfWidth() + tileSize * 3
        let activeLeftEdge = cameraNode.position.x - visibleHalfWidth() - tileSize * 5

        for e in enemies where e.state != .dead {
            if !e.active && e.x < activeRightEdge {
                e.active = true
            }
            guard e.active else { continue }

            if e.state == .squashed {
                e.removeTimer += dt
                if e.removeTimer >= 0.45 {
                    e.state = .dead
                    e.sprite.removeFromParent()
                }
                continue
            }

            if e.x < activeLeftEdge || e.y < -tileSize * 2 {
                e.state = .dead
                e.sprite.removeFromParent()
                continue
            }

            e.vy = max(maxFallSpeed, e.vy - gravity * dtCG)
            if e.state != .shellIdle {
                e.x += e.vx * dtCG
                resolveHorizontalEntity(&e.x, y: e.y, w: e.width, h: e.height, vx: &e.vx)
            }
            e.y += e.vy * dtCG
            resolveVerticalEntity(x: e.x, &e.y, w: e.width, h: e.height, vy: &e.vy)

            // Flip sprite direction
            if e.state == .walking {
                let idx = Int(elapsedTime * 5.0) % e.walkFrames.count
                e.sprite.texture = e.walkFrames[idx]
                e.sprite.xScale = e.vx > 0 ? -1 : 1
            } else if e.state == .shellSliding {
                e.sprite.zRotation -= e.vx * dtCG * 0.04
            }
            e.sprite.position = CGPoint(x: e.x + e.width / 2, y: e.y)

            // Sliding shell knocks out other enemies
            if e.state == .shellSliding {
                for other in enemies where other !== e && (other.state == .walking || other.state == .shellIdle) {
                    if e.rect.intersects(other.rect) {
                        defeatEnemyByImpact(other)
                    }
                }
            }

            // Player vs enemy collision
            let pRect = playerRect
            guard pRect.intersects(e.rect) else { continue }

            let playerFallingOntoEnemy = playerVY < -40 && (pRect.minY >= e.rect.midY - 8)
            if playerFallingOntoEnemy && e.state != .shellSliding {
                handleStomp(on: e)
            } else if e.state == .shellIdle {
                // Kick shell away from player
                let kickRight = pRect.midX <= e.rect.midX
                e.state = .shellSliding
                e.vx = kickRight ? 390 : -390
                e.x += kickRight ? 6 : -6
                SoundManager.shared.play(.kick)
                spawnScorePopup("+200", at: CGPoint(x: e.x + e.width / 2, y: e.y + e.height + 10))
                Task { @MainActor [weak gameState] in
                    gameState?.addScore(200)
                }
            } else if invulnerabilityTimer <= 0 {
                handlePlayerHurt()
            }
        }
    }

    private func handleStomp(on enemy: EnemyEntity) {
        playerY = enemy.rect.maxY
        playerVY = input.jumpHeld ? stompHighBounceVelocity : stompBounceVelocity
        playerGrounded = false
        SoundManager.shared.play(.stomp)

        switch enemy.kind {
        case .shroomie:
            enemy.state = .squashed
            enemy.removeTimer = 0
            enemy.sprite.texture = art.shroomieSquashed()
            spawnScorePopup("+100", at: CGPoint(x: enemy.x + enemy.width / 2, y: enemy.y + 42))
            Task { @MainActor [weak gameState] in
                gameState?.addScore(100)
            }
        case .shelly:
            enemy.state = .shellIdle
            enemy.vx = 0
            enemy.height = 28
            enemy.sprite.texture = art.shellyShell()
            enemy.sprite.zRotation = 0
            spawnScorePopup("+150", at: CGPoint(x: enemy.x + enemy.width / 2, y: enemy.y + 42))
            Task { @MainActor [weak gameState] in
                gameState?.addScore(150)
            }
        }
    }

    private func defeatEnemyByImpact(_ enemy: EnemyEntity) {
        enemy.state = .dead
        SoundManager.shared.play(.kick)
        spawnScorePopup("+200", at: CGPoint(x: enemy.x + enemy.width / 2, y: enemy.y + 40))
        Task { @MainActor [weak gameState] in
            gameState?.addScore(200)
        }
        let flip = SKAction.sequence([
            SKAction.group([
                SKAction.moveBy(x: 30, y: 80, duration: 0.22),
                SKAction.rotate(byAngle: .pi, duration: 0.22)
            ]),
            SKAction.moveBy(x: 20, y: -320, duration: 0.45),
            SKAction.removeFromParent()
        ])
        enemy.sprite.run(flip)
    }

    private func handlePlayerHurt() {
        if playerIsBig {
            playerIsBig = false
            updatePlayerSpriteSize()
            invulnerabilityTimer = invulnerabilityDuration
            playerVY = 360
            SoundManager.shared.play(.hurt)
            Task { @MainActor [weak gameState] in
                gameState?.isBig = false
            }
        } else {
            triggerPlayerDeath()
        }
    }

    private func triggerPlayerDeath() {
        guard mode == .playing else { return }
        mode = .dying
        deathTimer = 0
        input.reset()
        playerVX = 0
        playerVY = 580
        playerSprite.texture = art.heroJump(big: false)
        playerSprite.zPosition = 20
        playerSprite.alpha = 1.0
        SoundManager.shared.play(.hurt)
    }

    private func updateDyingSequence(dt: TimeInterval) {
        deathTimer += dt
        if deathTimer > 0.15 {
            playerVY -= gravity * 0.85 * CGFloat(dt)
            playerY += playerVY * CGFloat(dt)
            syncPlayerSprite()
        }
        if deathTimer >= 1.5 {
            localLives -= 1
            let remaining = localLives
            if remaining > 0 {
                Task { @MainActor [weak gameState] in
                    gameState?.lives = remaining
                    gameState?.isBig = false
                    gameState?.timeRemaining = LevelLibrary.all[self.currentLevelIndex].timeLimit
                }
                loadLevel(index: currentLevelIndex, keepBig: false, newMode: .playing)
            } else {
                mode = .gameOver
                SoundManager.shared.play(.gameOver)
                Task { @MainActor [weak gameState] in
                    gameState?.lives = 0
                    gameState?.handleGameOver()
                }
            }
        }
    }

    // MARK: - Entity Tile Collisions

    private func resolveHorizontalEntity(_ x: inout CGFloat, y: CGFloat, w: CGFloat, h: CGFloat, vx: inout CGFloat) {
        if x < 0 {
            x = 0
            vx = abs(vx)
            return
        }
        if x + w > worldWidth {
            x = worldWidth - w
            vx = -abs(vx)
            return
        }
        let minCol = max(0, Int(floor(x / tileSize)))
        let maxCol = min(level.columnCount - 1, Int(floor((x + w - 0.01) / tileSize)))
        let minRow = max(0, Int(floor((y + 4) / tileSize)))
        let maxRow = min(level.rowCount - 1, Int(floor((y + h - 4) / tileSize)))
        guard minCol <= maxCol, minRow <= maxRow else { return }

        for r in minRow...maxRow {
            for c in minCol...maxCol {
                guard let block = blockGrid[r][c], !block.broken else { continue }
                let tileLeft = CGFloat(c) * tileSize
                let tileRight = tileLeft + tileSize
                if vx > 0 {
                    x = tileLeft - w
                    vx = -abs(vx)
                } else {
                    x = tileRight
                    vx = abs(vx)
                }
                return
            }
        }
    }

    private func resolveVerticalEntity(x: CGFloat, _ y: inout CGFloat, w: CGFloat, h: CGFloat, vy: inout CGFloat) {
        let minCol = max(0, Int(floor((x + 2) / tileSize)))
        let maxCol = min(level.columnCount - 1, Int(floor((x + w - 2) / tileSize)))
        let minRow = max(0, Int(floor(y / tileSize)))
        let maxRow = min(level.rowCount - 1, Int(floor((y + h - 0.01) / tileSize)))
        guard minCol <= maxCol, minRow <= maxRow else { return }

        if vy <= 0 {
            for r in minRow...maxRow {
                for c in minCol...maxCol {
                    guard let block = blockGrid[r][c], !block.broken else { continue }
                    let tileTop = CGFloat(r + 1) * tileSize
                    if y <= tileTop && y >= tileTop - 28 {
                        y = tileTop
                        vy = 0
                        return
                    }
                }
            }
        }
    }

    // MARK: - Coins & Flagpole

    private func checkCoinCollection() {
        let pRect = playerRect
        for coin in coins where !coin.collected {
            if pRect.intersects(coin.rect) {
                coin.collected = true
                coin.sprite.removeFromParent()
                SoundManager.shared.play(.coin)
                spawnScorePopup("+100", at: CGPoint(x: coin.rect.midX, y: coin.rect.maxY + 8))
                Task { @MainActor [weak gameState] in
                    gameState?.addCoin(count: 1)
                }
            }
        }
    }

    private func checkFlagpoleTouch() {
        guard let flag = flagState else { return }
        let pRect = playerRect
        if pRect.maxX >= flag.poleX - 8 && pRect.minX <= flag.poleX + 12 && pRect.minY >= flag.baseY - 4 {
            mode = .flagpole
            flag.slidingDown = true
            playerX = flag.poleX - playerWidth * 0.65
            playerVX = 0
            playerVY = 0
            playerFacingRight = true
            clearTimer = 0
            SoundManager.shared.play(.stageClear)

            // Height bonus (higher grab = more points!)
            let heightFraction = max(0, min(1, (playerY - flag.baseY) / max(1, flag.topY - flag.baseY)))
            let grabBonus = Int(200 + heightFraction * 800)
            spawnScorePopup("+\(grabBonus)", at: CGPoint(x: flag.poleX + 36, y: playerY + 40))
            Task { @MainActor [weak gameState] in
                gameState?.addScore(grabBonus)
            }
        }
    }

    private func updateFlagpoleSequence(dt: TimeInterval) {
        guard let flag = flagState else { return }
        let dtCG = CGFloat(dt)
        if flag.slidingDown {
            let slideSpeed: CGFloat = 240
            if playerY > flag.baseY {
                playerY = max(flag.baseY, playerY - slideSpeed * dtCG)
            }
            if flag.pennant.position.y > flag.baseY + tileSize * 0.9 {
                flag.pennant.position.y = max(flag.baseY + tileSize * 0.9, flag.pennant.position.y - slideSpeed * dtCG)
            }
            if playerY <= flag.baseY + 1 {
                flag.slidingDown = false
                flag.walkingToCastle = true
                playerY = flag.baseY
            }
            playerSprite.texture = art.heroJump(big: playerIsBig)
            syncPlayerSprite()
        } else if flag.walkingToCastle {
            playerX += 145 * dtCG
            updatePlayerAnimation(dt: dt)
            syncPlayerSprite()
            if playerX >= flag.targetCastleX - 10 {
                flag.walkingToCastle = false
                playerSprite.alpha = 0
                mode = .levelClear
                let timeBonus = timeRemaining * 10
                Task { @MainActor [weak gameState] in
                    gameState?.handleLevelClear(timeBonus: timeBonus)
                }
            }
        }
    }

    // MARK: - Camera

    private func visibleHalfWidth() -> CGFloat {
        (size.width * cameraNode.xScale) * 0.5
    }

    private func snapCameraToPlayer() {
        let halfW = visibleHalfWidth()
        let desiredX = playerX + playerWidth / 2 + tileSize * 1.5
        let minX = min(halfW, worldWidth / 2)
        let maxX = max(minX, worldWidth - halfW)
        cameraNode.position.x = min(max(desiredX, minX), maxX)
        cameraNode.position.y = (13.5 * tileSize) * 0.5 - tileSize * 0.25
        updateParallax()
    }

    private func updateCamera(dt: TimeInterval) {
        let halfW = visibleHalfWidth()
        let lookAhead: CGFloat = playerFacingRight ? tileSize * 2.2 : tileSize * 0.5
        let desiredX = playerX + playerWidth / 2 + lookAhead
        let minX = min(halfW, worldWidth / 2)
        let maxX = max(minX, worldWidth - halfW)
        let clampedX = min(max(desiredX, minX), maxX)

        let smooth = min(1.0, CGFloat(dt) * 7.5)
        cameraNode.position.x += (clampedX - cameraNode.position.x) * smooth
        cameraNode.position.y = (13.5 * tileSize) * 0.5 - tileSize * 0.25
        updateParallax()
    }

    private func updateParallax() {
        parallaxHillsNode.position.x = -cameraNode.position.x * 0.28
        let drift = CGFloat(elapsedTime * 14.0).truncatingRemainder(dividingBy: 360)
        parallaxCloudsNode.position.x = -cameraNode.position.x * 0.14 - drift
    }
}
