/* SunnyHop PWA Engine — faithfully ported from SunnyHop/Game/GameScene.swift
   World coordinate system matches SpriteKit: y = 0 at bottom, increasing upward.
   Canvas projection flips y cleanly inside render(). */

(function () {
  'use strict';

  const TILE = 48;
  const GRAVITY = 1850;
  const FALL_GRAVITY_MULT = 1.25;
  const MAX_FALL_SPEED = -980;
  const WALK_SPEED = 240;
  const RUN_SPEED = 355;
  const GROUND_ACCEL = 2100;
  const AIR_ACCEL = 1450;
  const GROUND_FRICTION = 1900;
  const JUMP_VEL = 795;
  const STOMP_BOUNCE = 460;
  const STOMP_HIGH_BOUNCE = 680;
  const COYOTE_TIME = 0.10;
  const JUMP_BUFFER = 0.12;
  const INVULN_DURATION = 1.6;
  const VISIBLE_WORLD_HEIGHT = 13.5 * TILE; // 648 world units
  const MAX_LIVES = 5;
  const HIGH_SCORE_KEY = 'SunnyHop.HighScore';

  const levels = window.SUNNY_LEVELS;
  const palette = window.SUNNY_PALETTE;
  const spriteGrids = window.SUNNY_SPRITES;
  const audio = new window.SunnyAudio();

  // --- Pre-bake sprite pixel grids onto offscreen canvases ---
  const spriteCanvases = {};
  function bakeSprites() {
    for (const [name, rows] of Object.entries(spriteGrids)) {
      const h = rows.length;
      const w = rows[0].length;
      const c = document.createElement('canvas');
      c.width = w;
      c.height = h;
      const cx = c.getContext('2d');
      for (let r = 0; r < h; r++) {
        const line = rows[r];
        for (let col = 0; col < line.length; col++) {
          const color = palette[line[col]];
          if (!color) continue;
          cx.fillStyle = color;
          cx.fillRect(col, r, 1, 1);
        }
      }
      spriteCanvases[name] = c;
    }
  }
  bakeSprites();

  // --- DOM Elements ---
  const canvas = document.getElementById('gameCanvas');
  const ctx = canvas.getContext('2d');
  const hudEl = document.getElementById('hud');
  const gestureHintEl = document.getElementById('gestureHint');
  const hudScore = document.getElementById('hudScore');
  const hudCoins = document.getElementById('hudCoins');
  const hudWorld = document.getElementById('hudWorld');
  const hudTime = document.getElementById('hudTime');
  const hudLives = document.getElementById('hudLives');
  const hudMuteBtn = document.getElementById('hudMuteBtn');
  const hudPauseBtn = document.getElementById('hudPauseBtn');

  const titleOverlay = document.getElementById('titleOverlay');
  const pauseOverlay = document.getElementById('pauseOverlay');
  const clearOverlay = document.getElementById('clearOverlay');
  const gameOverOverlay = document.getElementById('gameOverOverlay');
  const victoryOverlay = document.getElementById('victoryOverlay');
  const levelSelectEl = document.getElementById('levelSelect');
  const titleBest = document.getElementById('titleBest');
  const titleMuteBtn = document.getElementById('titleMuteBtn');

  // --- State ---
  let phase = 'title'; // title | playing | paused | levelClear | gameOver | victory
  let sceneMode = 'title'; // title | playing | paused | flagpole | dying | levelClear | gameOver
  let selectedLevel = 0;
  let currentLevelIndex = 0;
  let level = levels[0];

  let score = 0;
  let highScore = Number(localStorage.getItem(HIGH_SCORE_KEY) || 0);
  let isNewHighScore = false;
  let coinsCount = 0;
  let lives = 3;
  let timeRemaining = 300;
  let countdownTimer = 0;
  let elapsed = 0;
  let lastTs = 0;
  let deathTimer = 0;

  let blockGrid = [];
  let movingPlatforms = [];
  let coinEntities = [];
  let mushrooms = [];
  let enemies = [];
  let popups = [];
  let fragments = [];
  let popCoins = [];
  let clouds = [];
  let hills = [];
  let bushes = [];
  let stars = [];
  let flagState = null;
  let castleState = null;
  let spawnPoint = { x: 120, y: 120 };
  let worldW = 0;
  let worldH = 0;

  const player = {
    x: 0,
    y: 0,
    vx: 0,
    vy: 0,
    facingRight: true,
    grounded: false,
    isBig: false,
    invuln: 0,
    coyote: 0,
    jumpBuffer: 0,
    animTimer: 0,
    animFrame: 0,
    standingPlatform: null,
    visible: true,
    alpha: 1,
    get w() { return this.isBig ? 34 : 30; },
    get h() { return this.isBig ? 58 : 40; },
  };

  const input = {
    left: false,
    right: false,
    run: false,
    jumpHeld: false,
    jumpJustPressed: false,
    jumpJustReleased: false,
    setJump(pressed) {
      if (pressed && !this.jumpHeld) this.jumpJustPressed = true;
      else if (!pressed && this.jumpHeld) this.jumpJustReleased = true;
      this.jumpHeld = pressed;
    },
    consumeJumpEdges() {
      const e = { pressed: this.jumpJustPressed, released: this.jumpJustReleased };
      this.jumpJustPressed = false;
      this.jumpJustReleased = false;
      return e;
    },
    reset() {
      this.left = this.right = this.run = this.jumpHeld = false;
      this.jumpJustPressed = this.jumpJustReleased = false;
    },
  };

  // Camera
  let camX = 0;
  let camY = VISIBLE_WORLD_HEIGHT * 0.5;
  let viewW = 844;
  let viewH = 390;
  let dpr = Math.min(window.devicePixelRatio || 1, 2);

  function resize() {
    viewW = window.innerWidth;
    viewH = window.innerHeight;
    dpr = Math.min(window.devicePixelRatio || 1, 2);
    canvas.width = Math.max(1, Math.floor(viewW * dpr));
    canvas.height = Math.max(1, Math.floor(viewH * dpr));
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    ctx.imageSmoothingEnabled = false;
  }
  window.addEventListener('resize', resize);
  resize();

  function scaleFactor() {
    return viewH / VISIBLE_WORLD_HEIGHT;
  }

  function visibleHalfWorldWidth() {
    return (viewW / scaleFactor()) * 0.5;
  }

  // --- Helpers ---
  function rectsOverlap(a, b) {
    return a.x < b.x + b.w && a.x + a.w > b.x && a.y < b.y + b.h && a.y + a.h > b.y;
  }

  function addScore(pts) {
    score += pts;
    if (score > highScore) {
      highScore = score;
      isNewHighScore = true;
      localStorage.setItem(HIGH_SCORE_KEY, String(highScore));
    }
    syncHUD();
  }

  function addCoin(count = 1) {
    coinsCount += count;
    addScore(100 * count);
    if (coinsCount >= 100) {
      coinsCount -= 100;
      if (lives < MAX_LIVES) lives += 1;
      audio.play('oneUp');
    }
    syncHUD();
  }

  function syncMuteUI() {
    const icon = audio.muted ? '🔇' : '🔊';
    hudMuteBtn.textContent = icon;
    hudMuteBtn.setAttribute('aria-label', audio.muted ? 'Unmute audio' : 'Mute audio');
    titleMuteBtn.textContent = audio.muted ? '🔇 SOUND OFF' : '🔊 SOUND ON';
  }

  function syncHUD() {
    hudScore.textContent = String(score).padStart(6, '0');
    hudCoins.textContent = '×' + String(coinsCount).padStart(2, '0');
    hudWorld.textContent = level.worldLabel;
    hudTime.textContent = String(Math.max(0, timeRemaining)).padStart(3, '0');
    hudTime.classList.toggle('low', timeRemaining <= 30);

    let heartsHtml = '';
    for (let i = 0; i < Math.max(0, lives); i++) {
      heartsHtml += '<span class="heart" aria-hidden="true">❤</span>';
    }
    if (player.isBig) {
      heartsHtml += '<span class="big-badge" title="Super Mushroom Active">▲</span>';
    }
    hudLives.innerHTML = heartsHtml;
    titleBest.textContent = `BEST ${highScore}`;
  }

  let hintTimeout = null;
  function hideGestureHint() {
    if (!gestureHintEl) return;
    gestureHintEl.classList.add('fade-out');
    if (hintTimeout) { clearTimeout(hintTimeout); hintTimeout = null; }
  }
  function showGestureHint() {
    if (!gestureHintEl) return;
    gestureHintEl.classList.remove('hidden', 'fade-out');
    if (hintTimeout) clearTimeout(hintTimeout);
    hintTimeout = setTimeout(hideGestureHint, 4500);
  }

  function setOverlay(nextPhase) {
    const prevPhase = phase;
    phase = nextPhase;
    const playing = phase === 'playing';
    hudEl.classList.toggle('hidden', !playing);
    if (playing && prevPhase !== 'playing') {
      showGestureHint();
    } else if (!playing) {
      gestureHintEl.classList.add('hidden');
      if (hintTimeout) { clearTimeout(hintTimeout); hintTimeout = null; }
      if (typeof clearScreenTouch === 'function') clearScreenTouch();
    }
    titleOverlay.classList.toggle('hidden', phase !== 'title');
    pauseOverlay.classList.toggle('hidden', phase !== 'paused');
    clearOverlay.classList.toggle('hidden', phase !== 'levelClear');
    gameOverOverlay.classList.toggle('hidden', phase !== 'gameOver');
    victoryOverlay.classList.toggle('hidden', phase !== 'victory');
    syncHUD();
  }

  // --- Level Builder ---
  function loadLevel(idx, keepBig, nextMode) {
    currentLevelIndex = Math.max(0, Math.min(idx, levels.length - 1));
    level = levels[currentLevelIndex];
    const rowCount = level.rows.length;
    const colCount = level.rows[0].length;
    worldW = colCount * TILE;
    worldH = rowCount * TILE;

    blockGrid = Array.from({ length: rowCount }, () => Array(colCount).fill(null));
    movingPlatforms = [];
    coinEntities = [];
    mushrooms = [];
    enemies = [];
    popups = [];
    fragments = [];
    popCoins = [];
    clouds = [];
    hills = [];
    bushes = [];
    stars = [];
    flagState = null;
    castleState = null;

    // Scenery
    for (let i = 0; i < 20; i++) {
      clouds.push({
        x: i * 260 + ((i * 53) % 90),
        y: worldH - (100 + ((i * 41) % 150)),
        scale: i % 3 === 0 ? 1.15 : i % 2 === 0 ? 0.9 : 0.72,
      });
    }
    for (let i = 0; i < 14; i++) {
      hills.push({
        x: i * 310 + 120,
        w: i % 2 === 0 ? 340 : 220,
        h: i % 2 === 0 ? 175 : 120,
      });
    }
    for (let i = 0; i < 16; i++) {
      bushes.push({ x: i * 320 + 210 });
    }
    if (level.theme.usesDarkStone) {
      for (let i = 0; i < 48; i++) {
        stars.push({
          x: (i * 197) % Math.max(1, worldW),
          y: worldH - (30 + ((i * 79) % 290)),
          a: 0.45 + (i % 5) * 0.12,
        });
      }
    }

    let flagCol = null;
    let flagBaseRow = 2;
    let castleCol = null;
    let castleBaseRow = 2;

    for (let r = 0; r < rowCount; r++) {
      const rowFromTop = rowCount - 1 - r;
      const line = level.rows[rowFromTop];
      for (let c = 0; c < colCount; c++) {
        const ch = line[c];
        const x = c * TILE;
        const y = r * TILE;
        if ('GDSBMQpq[]'.includes(ch)) {
          let kind = 'solid';
          if (ch === 'B') kind = 'brick';
          else if (ch === 'Q') kind = 'questionCoin';
          else if (ch === 'M') kind = 'questionMushroom';
          blockGrid[r][c] = {
            col: c,
            row: r,
            ch,
            kind,
            used: false,
            broken: false,
            bumpOffset: 0,
            bumpTimer: 0,
          };
        } else if (ch === 'C') {
          coinEntities.push({ x: x + 8, y: y + 8, w: 32, h: 32, collected: false, phase: c * 0.4 });
        } else if (ch === 'E' || ch === 'K') {
          enemies.push({
            kind: ch === 'E' ? 'shroomie' : 'shelly',
            state: 'walking',
            x: x + 6,
            y,
            w: 36,
            h: 34,
            vx: -78,
            vy: 0,
            active: false,
            removeTimer: 0,
            rot: 0,
            deadAnim: null,
          });
        } else if (ch === 'P') {
          spawnPoint = { x: x + 9, y };
        } else if (ch === 'F') {
          flagCol = c;
          flagBaseRow = r;
        } else if (ch === 'H') {
          castleCol = c;
          castleBaseRow = r;
        }
      }
    }

    if (flagCol !== null) {
      const targetCastleX = (castleCol !== null ? castleCol : flagCol + 5) * TILE + TILE / 2;
      flagState = {
        poleX: flagCol * TILE + TILE / 2,
        baseY: flagBaseRow * TILE,
        topY: flagBaseRow * TILE + TILE * 7.5,
        pennantY: flagBaseRow * TILE + TILE * 7.5 - 4,
        slidingDown: false,
        walkingToCastle: false,
        targetCastleX,
      };
    }
    if (castleCol !== null) {
      castleState = {
        centerX: castleCol * TILE + TILE / 2,
        baseY: castleBaseRow * TILE,
      };
    }

    for (const def of level.movingPlatforms) {
      const ox = def.startCol * TILE;
      const oy = def.startRow * TILE;
      movingPlatforms.push({
        def,
        originX: ox,
        originY: oy,
        x: ox,
        y: oy,
        w: def.widthTiles * TILE,
        h: 24,
        dx: 0,
        dy: 0,
      });
    }

    player.isBig = keepBig;
    player.x = spawnPoint.x;
    player.y = spawnPoint.y;
    player.vx = 0;
    player.vy = 0;
    player.facingRight = true;
    player.grounded = false;
    player.invuln = 0;
    player.coyote = 0;
    player.jumpBuffer = 0;
    player.animTimer = 0;
    player.animFrame = 0;
    player.standingPlatform = null;
    player.visible = true;
    player.alpha = 1;

    timeRemaining = level.timeLimit;
    countdownTimer = 0;
    deathTimer = 0;
    input.reset();
    sceneMode = nextMode;
    snapCamera();
    syncHUD();
  }

  function snapCamera() {
    const halfW = visibleHalfWorldWidth();
    const desired = player.x + player.w / 2 + TILE * 1.5;
    const minX = Math.min(halfW, worldW / 2);
    const maxX = Math.max(minX, worldW - halfW);
    camX = Math.min(Math.max(desired, minX), maxX);
  }

  // --- Gameplay Actions ---
  function startNewGame(idx) {
    audio.unlock();
    score = 0;
    coinsCount = 0;
    lives = 3;
    isNewHighScore = false;
    loadLevel(idx, false, 'playing');
    setOverlay('playing');
  }

  function restartLevel() {
    audio.unlock();
    loadLevel(currentLevelIndex, false, 'playing');
    setOverlay('playing');
  }

  function advanceToNextLevel() {
    audio.unlock();
    if (currentLevelIndex + 1 < levels.length) {
      loadLevel(currentLevelIndex + 1, player.isBig, 'playing');
      setOverlay('playing');
    } else {
      setOverlay('victory');
    }
  }

  function togglePause() {
    if (phase === 'playing' && sceneMode === 'playing') {
      sceneMode = 'paused';
      input.reset();
      audio.play('pause');
      setOverlay('paused');
    } else if (phase === 'paused') {
      sceneMode = 'playing';
      lastTs = 0;
      setOverlay('playing');
    }
  }

  function returnToTitle() {
    loadLevel(selectedLevel, false, 'title');
    setOverlay('title');
  }

  // --- Physics & Simulation ---
  function update(dt) {
    elapsed += dt;

    if (sceneMode === 'title' || sceneMode === 'levelClear' || sceneMode === 'gameOver') {
      updateMovingPlatforms(dt);
      if (sceneMode === 'title') snapCamera();
      return;
    }
    if (sceneMode === 'paused') return;

    if (sceneMode === 'dying') {
      updateDying(dt);
      return;
    }

    if (sceneMode === 'flagpole') {
      updateFlagpole(dt);
      updatePopupsAndFx(dt);
      updateCamera(dt);
      return;
    }

    // Countdown timer
    countdownTimer += dt;
    if (countdownTimer >= 1) {
      countdownTimer -= 1;
      if (timeRemaining > 0) {
        timeRemaining -= 1;
        syncHUD();
      } else {
        triggerDeath();
        return;
      }
    }

    updateMovingPlatforms(dt);
    updateBlockBumps(dt);
    updatePlayer(dt);
    updateMushrooms(dt);
    updateEnemies(dt);
    checkCoins();
    checkFlagpole();
    updatePopupsAndFx(dt);
    updateCamera(dt);
  }

  function updateMovingPlatforms(dt) {
    for (const p of movingPlatforms) {
      const s = Math.sin(elapsed * p.def.speed * Math.PI * 2);
      const norm = (s + 1) * 0.5;
      const nx = p.originX + norm * p.def.moveX * TILE;
      const ny = p.originY + norm * p.def.moveY * TILE;
      p.dx = nx - p.x;
      p.dy = ny - p.y;
      p.x = nx;
      p.y = ny;
    }
  }

  function updateBlockBumps(dt) {
    for (const row of blockGrid) {
      for (const b of row) {
        if (!b || b.bumpTimer <= 0) continue;
        b.bumpTimer = Math.max(0, b.bumpTimer - dt);
        const t = 1 - b.bumpTimer / 0.17;
        b.bumpOffset = Math.sin(t * Math.PI) * 12;
      }
    }
  }

  function updatePlayer(dt) {
    if (player.standingPlatform && player.grounded) {
      player.x += player.standingPlatform.dx;
      player.y += player.standingPlatform.dy;
    }
    player.standingPlatform = null;

    if (player.invuln > 0) {
      player.invuln = Math.max(0, player.invuln - dt);
      player.alpha = Math.floor(player.invuln * 18) % 2 === 0 ? 0.35 : 1.0;
    } else {
      player.alpha = 1.0;
    }

    const { pressed, released } = input.consumeJumpEdges();
    if (pressed) player.jumpBuffer = JUMP_BUFFER;
    else player.jumpBuffer = Math.max(0, player.jumpBuffer - dt);

    if (player.grounded) player.coyote = COYOTE_TIME;
    else player.coyote = Math.max(0, player.coyote - dt);

    const dir = (input.right ? 1 : 0) - (input.left ? 1 : 0);
    const maxSpeed = input.run ? RUN_SPEED : WALK_SPEED;
    const accel = player.grounded ? GROUND_ACCEL : AIR_ACCEL;

    if (dir !== 0) {
      player.facingRight = dir > 0;
      player.vx += dir * accel * dt;
      if (Math.abs(player.vx) > maxSpeed) {
        const approach = player.grounded ? GROUND_FRICTION * dt : accel * 0.5 * dt;
        if (Math.abs(player.vx) - approach < maxSpeed) {
          player.vx = dir * maxSpeed;
        } else {
          player.vx -= (player.vx > 0 ? 1 : -1) * approach;
        }
      }
    } else if (player.grounded) {
      const decel = GROUND_FRICTION * dt;
      if (Math.abs(player.vx) <= decel) player.vx = 0;
      else player.vx -= (player.vx > 0 ? 1 : -1) * decel;
    }

    if (player.jumpBuffer > 0 && player.coyote > 0) {
      player.vy = JUMP_VEL;
      player.grounded = false;
      player.coyote = 0;
      player.jumpBuffer = 0;
      audio.play('jump');
    }

    if (released && player.vy > 220) {
      player.vy *= 0.48;
    }

    const g = player.vy < 0 || !input.jumpHeld ? GRAVITY * FALL_GRAVITY_MULT : GRAVITY;
    player.vy = Math.max(MAX_FALL_SPEED, player.vy - g * dt);

    // Move X
    player.x += player.vx * dt;
    if (player.x < 0) { player.x = 0; player.vx = 0; }
    else if (player.x + player.w > worldW) { player.x = worldW - player.w; player.vx = 0; }
    resolvePlayerX();

    // Move Y
    const prevBottom = player.y;
    player.y += player.vy * dt;
    player.grounded = false;
    resolvePlayerY();
    resolvePlayerMovingPlatforms(prevBottom);

    if (player.y < -TILE * 2.5) {
      triggerDeath();
      return;
    }

    if (player.grounded && Math.abs(player.vx) > 20) {
      const frameDur = Math.abs(player.vx) > WALK_SPEED + 20 ? 0.08 : 0.13;
      player.animTimer += dt;
      if (player.animTimer >= frameDur) {
        player.animTimer = 0;
        player.animFrame = (player.animFrame + 1) % 2;
      }
    } else {
      player.animTimer = 0;
    }
  }

  function resolvePlayerX() {
    const minC = Math.max(0, Math.floor(player.x / TILE));
    const maxC = Math.min(blockGrid[0].length - 1, Math.floor((player.x + player.w - 0.01) / TILE));
    const minR = Math.max(0, Math.floor((player.y + 2) / TILE));
    const maxR = Math.min(blockGrid.length - 1, Math.floor((player.y + player.h - 2) / TILE));
    for (let r = minR; r <= maxR; r++) {
      for (let c = minC; c <= maxC; c++) {
        const b = blockGrid[r][c];
        if (!b || b.broken) continue;
        const left = c * TILE;
        const right = left + TILE;
        if (player.vx > 0) { player.x = left - player.w; player.vx = 0; }
        else if (player.vx < 0) { player.x = right; player.vx = 0; }
      }
    }
  }

  function resolvePlayerY() {
    const minC = Math.max(0, Math.floor((player.x + 2) / TILE));
    const maxC = Math.min(blockGrid[0].length - 1, Math.floor((player.x + player.w - 2) / TILE));
    const minR = Math.max(0, Math.floor(player.y / TILE));
    const maxR = Math.min(blockGrid.length - 1, Math.floor((player.y + player.h - 0.01) / TILE));

    if (player.vy <= 0) {
      for (let r = minR; r <= maxR; r++) {
        for (let c = minC; c <= maxC; c++) {
          const b = blockGrid[r][c];
          if (!b || b.broken) continue;
          const tileTop = (r + 1) * TILE;
          if (player.y <= tileTop && player.y >= tileTop - 28) {
            player.y = tileTop;
            player.vy = 0;
            player.grounded = true;
            return;
          }
        }
      }
    } else {
      const centerCol = Math.min(blockGrid[0].length - 1, Math.max(0, Math.floor((player.x + player.w / 2) / TILE)));
      const cols = [];
      for (let c = minC; c <= maxC; c++) cols.push(c);
      cols.sort((a, b) => Math.abs(a - centerCol) - Math.abs(b - centerCol));
      for (let r = maxR; r >= minR; r--) {
        for (const c of cols) {
          const b = blockGrid[r][c];
          if (!b || b.broken) continue;
          const tileBottom = r * TILE;
          if (player.y + player.h >= tileBottom && player.y + player.h <= tileBottom + 28) {
            player.y = tileBottom - player.h;
            player.vy = -40;
            bumpBlock(b);
            return;
          }
        }
      }
    }
  }

  function resolvePlayerMovingPlatforms(prevBottom) {
    if (player.vy > 0) return;
    const pLeft = player.x + 2;
    const pRight = player.x + player.w - 2;
    for (const p of movingPlatforms) {
      const top = p.y + p.h;
      if (pRight > p.x && pLeft < p.x + p.w && prevBottom >= top - 10 && player.y <= top + 6) {
        player.y = top;
        player.vy = 0;
        player.grounded = true;
        player.standingPlatform = p;
        return;
      }
    }
  }

  function bumpBlock(b) {
    if (b.kind === 'solid') {
      audio.play('bump');
    } else if (b.kind === 'brick') {
      if (player.isBig) {
        b.broken = true;
        audio.play('breakBlock');
        addScore(50);
        const cx = b.col * TILE + TILE / 2;
        const cy = b.row * TILE + TILE / 2;
        [
          [-10, 10, -180, 420],
          [10, 10, 180, 420],
          [-10, -10, -120, 260],
          [10, -10, 120, 260],
        ].forEach(([ox, oy, vx, vy]) => {
          fragments.push({ x: cx + ox, y: cy + oy, vx, vy, rot: 0, vr: vx > 0 ? -9 : 9, life: 0.7 });
        });
      } else {
        b.bumpTimer = 0.17;
        audio.play('bump');
      }
    } else if (b.kind === 'questionCoin') {
      if (!b.used) {
        b.used = true;
        b.bumpTimer = 0.17;
        audio.play('coin');
        addCoin(1);
        const cx = b.col * TILE + TILE / 2;
        const cy = (b.row + 1) * TILE;
        popCoins.push({ x: cx, y: cy, vy: 360, life: 0.45 });
        spawnPopup('+100', cx, cy + 28);
      } else {
        audio.play('bump');
      }
    } else if (b.kind === 'questionMushroom') {
      if (!b.used) {
        b.used = true;
        b.bumpTimer = 0.17;
        audio.play('powerUp');
        mushrooms.push({
          x: b.col * TILE + 5,
          y: b.row * TILE + 12,
          w: 38,
          h: 38,
          vx: 110,
          vy: 0,
          emerge: TILE - 12,
          collected: false,
        });
      } else {
        audio.play('bump');
      }
    }

    // Knock enemies standing on top of bumped block
    const blockTop = (b.row + 1) * TILE;
    const blockLeft = b.col * TILE;
    for (const e of enemies) {
      if ((e.state === 'walking' || e.state === 'shellIdle') &&
          e.x + e.w > blockLeft && e.x < blockLeft + TILE && Math.abs(e.y - blockTop) < 12) {
        defeatEnemy(e);
      }
    }
  }

  function spawnPopup(text, x, y) {
    popups.push({ text, x, y, life: 0.65, maxLife: 0.65 });
  }

  function updateMushrooms(dt) {
    for (const m of mushrooms) {
      if (m.collected) continue;
      if (m.emerge > 0) {
        const step = Math.min(m.emerge, 85 * dt);
        m.y += step;
        m.emerge -= step;
      } else {
        m.vy = Math.max(MAX_FALL_SPEED, m.vy - GRAVITY * dt);
        m.x += m.vx * dt;
        resolveEntityX(m);
        m.y += m.vy * dt;
        resolveEntityY(m);
        if (m.y < -TILE * 2) { m.collected = true; continue; }
      }
      if (rectsOverlap(player, m)) {
        m.collected = true;
        audio.play('powerUp');
        spawnPopup('+1000', player.x + player.w / 2, player.y + player.h + 12);
        player.isBig = true;
        addScore(1000);
      }
    }
  }

  function updateEnemies(dt) {
    const halfW = visibleHalfWorldWidth();
    const rightEdge = camX + halfW + TILE * 3;
    const leftEdge = camX - halfW - TILE * 5;

    for (const e of enemies) {
      if (e.state === 'dead') {
        if (e.deadAnim) {
          e.deadAnim.vy -= GRAVITY * 0.85 * dt;
          e.deadAnim.x += e.deadAnim.vx * dt;
          e.deadAnim.y += e.deadAnim.vy * dt;
          e.deadAnim.rot += 8 * dt;
          e.deadAnim.life -= dt;
          if (e.deadAnim.life <= 0) e.deadAnim = null;
        }
        continue;
      }
      if (!e.active && e.x < rightEdge) e.active = true;
      if (!e.active) continue;

      if (e.state === 'squashed') {
        e.removeTimer += dt;
        if (e.removeTimer >= 0.45) e.state = 'dead';
        continue;
      }
      if (e.x < leftEdge || e.y < -TILE * 2) {
        e.state = 'dead';
        continue;
      }

      e.vy = Math.max(MAX_FALL_SPEED, e.vy - GRAVITY * dt);
      if (e.state !== 'shellIdle') {
        e.x += e.vx * dt;
        resolveEntityX(e);
      }
      e.y += e.vy * dt;
      resolveEntityY(e);

      if (e.state === 'shellSliding') {
        e.rot -= e.vx * dt * 0.04;
        for (const o of enemies) {
          if (o !== e && (o.state === 'walking' || o.state === 'shellIdle') && rectsOverlap(e, o)) {
            defeatEnemy(o);
          }
        }
      }

      if (!rectsOverlap(player, e)) continue;
      const fallingOnto = player.vy < -40 && player.y >= e.y + e.h * 0.5 - 8;
      if (fallingOnto && e.state !== 'shellSliding') {
        stompEnemy(e);
      } else if (e.state === 'shellIdle') {
        const kickRight = player.x + player.w / 2 <= e.x + e.w / 2;
        e.state = 'shellSliding';
        e.vx = kickRight ? 390 : -390;
        e.x += kickRight ? 6 : -6;
        audio.play('kick');
        spawnPopup('+200', e.x + e.w / 2, e.y + e.h + 10);
        addScore(200);
      } else if (player.invuln <= 0) {
        hurtPlayer();
      }
    }
  }

  function stompEnemy(e) {
    player.y = e.y + e.h;
    player.vy = input.jumpHeld ? STOMP_HIGH_BOUNCE : STOMP_BOUNCE;
    player.grounded = false;
    audio.play('stomp');
    if (e.kind === 'shroomie') {
      e.state = 'squashed';
      e.removeTimer = 0;
      spawnPopup('+100', e.x + e.w / 2, e.y + 42);
      addScore(100);
    } else {
      e.state = 'shellIdle';
      e.vx = 0;
      e.h = 28;
      e.rot = 0;
      spawnPopup('+150', e.x + e.w / 2, e.y + 42);
      addScore(150);
    }
  }

  function defeatEnemy(e) {
    e.state = 'dead';
    e.deadAnim = { x: e.x, y: e.y, vx: 90, vy: 340, rot: 0, life: 0.75 };
    audio.play('kick');
    spawnPopup('+200', e.x + e.w / 2, e.y + 40);
    addScore(200);
  }

  function resolveEntityX(ent) {
    if (ent.x < 0) { ent.x = 0; ent.vx = Math.abs(ent.vx); return; }
    if (ent.x + ent.w > worldW) { ent.x = worldW - ent.w; ent.vx = -Math.abs(ent.vx); return; }
    const minC = Math.max(0, Math.floor(ent.x / TILE));
    const maxC = Math.min(blockGrid[0].length - 1, Math.floor((ent.x + ent.w - 0.01) / TILE));
    const minR = Math.max(0, Math.floor((ent.y + 4) / TILE));
    const maxR = Math.min(blockGrid.length - 1, Math.floor((ent.y + ent.h - 4) / TILE));
    for (let r = minR; r <= maxR; r++) {
      for (let c = minC; c <= maxC; c++) {
        const b = blockGrid[r][c];
        if (!b || b.broken) continue;
        if (ent.vx > 0) { ent.x = c * TILE - ent.w; ent.vx = -Math.abs(ent.vx); }
        else { ent.x = (c + 1) * TILE; ent.vx = Math.abs(ent.vx); }
        return;
      }
    }
  }

  function resolveEntityY(ent) {
    if (ent.vy > 0) return;
    const minC = Math.max(0, Math.floor((ent.x + 2) / TILE));
    const maxC = Math.min(blockGrid[0].length - 1, Math.floor((ent.x + ent.w - 2) / TILE));
    const minR = Math.max(0, Math.floor(ent.y / TILE));
    const maxR = Math.min(blockGrid.length - 1, Math.floor((ent.y + ent.h - 0.01) / TILE));
    for (let r = minR; r <= maxR; r++) {
      for (let c = minC; c <= maxC; c++) {
        const b = blockGrid[r][c];
        if (!b || b.broken) continue;
        const tileTop = (r + 1) * TILE;
        if (ent.y <= tileTop && ent.y >= tileTop - 28) {
          ent.y = tileTop;
          ent.vy = 0;
          return;
        }
      }
    }
  }

  function hurtPlayer() {
    if (player.isBig) {
      player.isBig = false;
      player.invuln = INVULN_DURATION;
      player.vy = 360;
      audio.play('hurt');
      syncHUD();
    } else {
      triggerDeath();
    }
  }

  function triggerDeath() {
    if (sceneMode !== 'playing') return;
    sceneMode = 'dying';
    deathTimer = 0;
    input.reset();
    player.vx = 0;
    player.vy = 580;
    player.alpha = 1;
    audio.play('hurt');
  }

  function updateDying(dt) {
    deathTimer += dt;
    if (deathTimer > 0.15) {
      player.vy -= GRAVITY * 0.85 * dt;
      player.y += player.vy * dt;
    }
    if (deathTimer >= 1.5) {
      lives -= 1;
      if (lives > 0) {
        loadLevel(currentLevelIndex, false, 'playing');
        setOverlay('playing');
      } else {
        sceneMode = 'gameOver';
        audio.play('gameOver');
        document.getElementById('goScore').textContent = score;
        document.getElementById('goBest').textContent = highScore;
        setOverlay('gameOver');
      }
    }
  }

  function checkCoins() {
    for (const c of coinEntities) {
      if (!c.collected && rectsOverlap(player, c)) {
        c.collected = true;
        audio.play('coin');
        spawnPopup('+100', c.x + c.w / 2, c.y + c.h + 8);
        addCoin(1);
      }
    }
  }

  function checkFlagpole() {
    if (!flagState) return;
    if (player.x + player.w >= flagState.poleX - 8 &&
        player.x <= flagState.poleX + 12 &&
        player.y >= flagState.baseY - 4) {
      sceneMode = 'flagpole';
      flagState.slidingDown = true;
      player.x = flagState.poleX - player.w * 0.65;
      player.vx = 0;
      player.vy = 0;
      player.facingRight = true;
      player.alpha = 1;
      audio.play('stageClear');

      const frac = Math.max(0, Math.min(1, (player.y - flagState.baseY) / Math.max(1, flagState.topY - flagState.baseY)));
      const bonus = Math.floor(200 + frac * 800);
      spawnPopup(`+${bonus}`, flagState.poleX + 36, player.y + 40);
      addScore(bonus);
    }
  }

  function updateFlagpole(dt) {
    if (!flagState) return;
    if (flagState.slidingDown) {
      const sp = 240;
      if (player.y > flagState.baseY) player.y = Math.max(flagState.baseY, player.y - sp * dt);
      if (flagState.pennantY > flagState.baseY + TILE * 0.9) {
        flagState.pennantY = Math.max(flagState.baseY + TILE * 0.9, flagState.pennantY - sp * dt);
      }
      if (player.y <= flagState.baseY + 1) {
        flagState.slidingDown = false;
        flagState.walkingToCastle = true;
        player.y = flagState.baseY;
      }
    } else if (flagState.walkingToCastle) {
      player.x += 145 * dt;
      player.grounded = true;
      player.animTimer += dt;
      if (player.animTimer >= 0.12) {
        player.animTimer = 0;
        player.animFrame = (player.animFrame + 1) % 2;
      }
      if (player.x >= flagState.targetCastleX - 10) {
        flagState.walkingToCastle = false;
        player.visible = false;
        sceneMode = 'levelClear';
        const timeBonus = timeRemaining * 10;
        addScore(timeBonus);
        if (currentLevelIndex + 1 < levels.length) {
          document.getElementById('clearWorld').textContent = level.worldLabel;
          document.getElementById('clearBonus').textContent = `+${timeBonus}`;
          document.getElementById('clearScore').textContent = score;
          setOverlay('levelClear');
        } else {
          document.getElementById('vicScore').textContent = score;
          document.getElementById('vicBestLabel').textContent = isNewHighScore ? 'NEW BEST!' : 'BEST';
          document.getElementById('vicBest').textContent = highScore;
          setOverlay('victory');
        }
      }
    }
  }

  function updatePopupsAndFx(dt) {
    for (let i = popups.length - 1; i >= 0; i--) {
      popups[i].y += 72 * dt;
      popups[i].life -= dt;
      if (popups[i].life <= 0) popups.splice(i, 1);
    }
    for (let i = fragments.length - 1; i >= 0; i--) {
      const f = fragments[i];
      f.vy -= GRAVITY * 0.9 * dt;
      f.x += f.vx * dt;
      f.y += f.vy * dt;
      f.rot += f.vr * dt;
      f.life -= dt;
      if (f.life <= 0) fragments.splice(i, 1);
    }
    for (let i = popCoins.length - 1; i >= 0; i--) {
      const pc = popCoins[i];
      pc.vy -= 1200 * dt;
      pc.y += pc.vy * dt;
      pc.life -= dt;
      if (pc.life <= 0) popCoins.splice(i, 1);
    }
  }

  function updateCamera(dt) {
    const halfW = visibleHalfWorldWidth();
    const lookAhead = player.facingRight ? TILE * 2.2 : TILE * 0.5;
    const desired = player.x + player.w / 2 + lookAhead;
    const minX = Math.min(halfW, worldW / 2);
    const maxX = Math.max(minX, worldW - halfW);
    const clamped = Math.min(Math.max(desired, minX), maxX);
    const smooth = Math.min(1, dt * 7.5);
    camX += (clamped - camX) * smooth;
  }

  // --- Rendering ---
  function render() {
    const s = scaleFactor();
    const theme = level.theme;

    // Sky gradient
    const grad = ctx.createLinearGradient(0, 0, 0, viewH);
    grad.addColorStop(0, `rgb(${theme.skyTop.join(',')})`);
    grad.addColorStop(1, `rgb(${theme.skyBottom.join(',')})`);
    ctx.fillStyle = grad;
    ctx.fillRect(0, 0, viewW, viewH);

    // Transform world -> screen
    const toScreenX = (wx) => (wx - camX) * s + viewW * 0.5;
    const toScreenY = (wy) => (camY - wy) * s + viewH * 0.5;

    ctx.imageSmoothingEnabled = false;

    // Stars (castle theme)
    if (theme.usesDarkStone) {
      for (const st of stars) {
        const sx = (st.x - camX * 0.15) * s + viewW * 0.5;
        const sy = toScreenY(st.y);
        if (sx < -10 || sx > viewW + 10) continue;
        ctx.fillStyle = `rgba(255,255,255,${st.a})`;
        ctx.fillRect(sx, sy, Math.max(2, 4 * s), Math.max(2, 4 * s));
      }
    }

    // Parallax clouds (move slower than foreground for true depth)
    const cloudDrift = (elapsed * 14) % 360;
    const cloudTex = spriteCanvases['cloud'];
    ctx.save();
    ctx.globalAlpha = theme.usesDarkStone ? 0.24 : 0.94;
    for (const cl of clouds) {
      const cw = cloudTex.width * 4 * cl.scale * s;
      const ch = cloudTex.height * 4 * cl.scale * s;
      const drawX = (cl.x - camX * 0.25 - cloudDrift) * s;
      const drawY = toScreenY(cl.y) - ch * 0.5;
      if (drawX + cw < -40 || drawX - cw > viewW + 40) continue;
      ctx.drawImage(cloudTex, drawX - cw * 0.5, drawY, cw, ch);
    }
    ctx.restore();

    // Parallax hills (mid-depth scroll)
    const hillFill = `rgb(${theme.hillColor.join(',')})`;
    const hillHi = `rgb(${theme.hillHighlight.join(',')})`;
    for (const h of hills) {
      const hx = (h.x - camX * 0.45) * s + viewW * 0.2;
      const baseY = toScreenY(TILE * 2 - 4);
      const hw = h.w * s;
      const hh = h.h * s;
      if (hx + hw < 0 || hx - hw > viewW) continue;
      ctx.beginPath();
      ctx.moveTo(hx - hw / 2, baseY);
      ctx.quadraticCurveTo(hx, baseY - hh * 1.9, hx + hw / 2, baseY);
      ctx.closePath();
      ctx.fillStyle = hillFill;
      ctx.fill();
      ctx.lineWidth = Math.max(2, 4 * s);
      ctx.strokeStyle = hillHi;
      ctx.stroke();
    }

    // Bushes
    ctx.fillStyle = `rgb(${theme.bushColor.join(',')})`;
    for (const b of bushes) {
      const bx = toScreenX(b.x);
      const by = toScreenY(TILE * 2 + 8);
      if (bx < -120 || bx > viewW + 120) continue;
      ctx.beginPath();
      ctx.ellipse(bx, by, 48 * s, 21 * s, 0, 0, Math.PI * 2);
      ctx.fill();
    }

    // Castle (behind player)
    if (castleState) {
      const cx = toScreenX(castleState.centerX);
      const baseY = toScreenY(castleState.baseY);
      const wall = theme.usesDarkStone ? 'rgb(92,87,122)' : 'rgb(209,117,71)';
      const trim = theme.usesDarkStone ? 'rgb(143,138,179)' : 'rgb(158,77,41)';
      ctx.fillStyle = wall;
      ctx.fillRect(cx - TILE * 1.7 * s, baseY - TILE * 3 * s, TILE * 3.4 * s, TILE * 3 * s);
      ctx.fillRect(cx - TILE * 1.0 * s, baseY - TILE * 4.4 * s, TILE * 2.0 * s, TILE * 1.6 * s);
      ctx.fillStyle = trim;
      for (let i = -2; i <= 2; i++) {
        ctx.fillRect(cx + (i * 32 - 9) * s, baseY - (TILE * 3.1 + 9) * s, 18 * s, 18 * s);
      }
      for (let i = -1; i <= 1; i++) {
        ctx.fillRect(cx + (i * 32 - 9) * s, baseY - (TILE * 4.5 + 9) * s, 18 * s, 18 * s);
      }
      ctx.fillStyle = '#141414';
      ctx.fillRect(cx - 22 * s, baseY - 68 * s, 44 * s, 68 * s);
      ctx.fillStyle = '#eb2e29';
      ctx.fillRect(cx, baseY - (TILE * 5.1 + 9) * s, 28 * s, 18 * s);
    }

    // Flagpole
    if (flagState) {
      const px = toScreenX(flagState.poleX);
      const topY = toScreenY(flagState.topY);
      const botY = toScreenY(flagState.baseY);
      ctx.fillStyle = '#ebebeb';
      ctx.fillRect(px - 4 * s, topY, 8 * s, botY - topY);
      // Pennant
      ctx.drawImage(spriteCanvases['flag_pennant'], px + 3 * s, toScreenY(flagState.pennantY), 56 * s, 42 * s);
      // Gold finial ball
      ctx.beginPath();
      ctx.arc(px, toScreenY(flagState.topY + 6), 11 * s, 0, Math.PI * 2);
      ctx.fillStyle = '#ffd926';
      ctx.fill();
      ctx.lineWidth = Math.max(1.5, 2 * s);
      ctx.strokeStyle = '#b8730d';
      ctx.stroke();
    }

    // Tiles
    const dark = theme.usesDarkStone;
    const qIdx = Math.floor(elapsed / 0.28) % 2;
    const tileDrawSize = TILE * s + 0.5;
    for (let r = 0; r < blockGrid.length; r++) {
      for (let c = 0; c < blockGrid[r].length; c++) {
        const b = blockGrid[r][c];
        if (!b || b.broken) continue;
        const sx = toScreenX(c * TILE);
        if (sx > viewW + TILE * s || sx + tileDrawSize < 0) continue;
        const sy = toScreenY((r + 1) * TILE + b.bumpOffset);
        let tex = null;
        switch (b.ch) {
          case 'G': tex = spriteCanvases[dark ? 'ground_dark' : 'ground_sunny']; break;
          case 'D': tex = spriteCanvases[dark ? 'dirt_dark' : 'dirt_sunny']; break;
          case 'S': tex = spriteCanvases[dark ? 'stone_dark' : 'stone_sunny']; break;
          case 'B': tex = spriteCanvases[dark ? 'brick_dark' : 'brick_sunny']; break;
          case 'Q':
          case 'M':
            tex = b.used ? spriteCanvases['qblock_used'] : spriteCanvases[qIdx === 0 ? 'qblock_1' : 'qblock_2'];
            break;
          case 'p': tex = spriteCanvases['pipe_tl']; break;
          case 'q': tex = spriteCanvases['pipe_tr']; break;
          case '[': tex = spriteCanvases['pipe_bl']; break;
          case ']': tex = spriteCanvases['pipe_br']; break;
        }
        if (tex) ctx.drawImage(tex, sx, sy, tileDrawSize, tileDrawSize);
      }
    }

    // Moving platforms
    const mpTex = spriteCanvases['moving_platform'];
    for (const p of movingPlatforms) {
      const sy = toScreenY(p.y + p.h);
      for (let i = 0; i < p.def.widthTiles; i++) {
        ctx.drawImage(mpTex, toScreenX(p.x + i * TILE), sy, TILE * s + 0.5, TILE * s);
      }
    }

    // Coins
    const coinFrame = ['coin_1', 'coin_2', 'coin_3', 'coin_4'][Math.floor(elapsed / 0.14) % 4];
    const coinTex = spriteCanvases[coinFrame];
    for (const c of coinEntities) {
      if (c.collected) continue;
      const bob = Math.sin(elapsed * 5.6 + c.phase) * 5;
      const sx = toScreenX(c.x + c.w / 2);
      const sy = toScreenY(c.y + c.h / 2 + bob);
      ctx.drawImage(coinTex, sx - 17 * s, sy - 17 * s, 34 * s, 34 * s);
    }

    // Mushrooms
    const mushTex = spriteCanvases['mushroom'];
    for (const m of mushrooms) {
      if (m.collected) continue;
      const sx = toScreenX(m.x + m.w / 2);
      const sy = toScreenY(m.y + 42);
      ctx.drawImage(mushTex, sx - 21 * s, sy, 42 * s, 42 * s);
    }

    // Enemies
    const walkIdx = Math.floor(elapsed * 5) % 2;
    for (const e of enemies) {
      if (e.state === 'dead') {
        if (e.deadAnim) {
          const tex = spriteCanvases[e.kind === 'shroomie' ? 'shroomie_1' : 'shelly_1'];
          ctx.save();
          ctx.translate(toScreenX(e.deadAnim.x + e.w / 2), toScreenY(e.deadAnim.y + 22));
          ctx.rotate(e.deadAnim.rot);
          ctx.drawImage(tex, -22 * s, -22 * s, 44 * s, 44 * s);
          ctx.restore();
        }
        continue;
      }
      if (!e.active && e.x > camX + visibleHalfWorldWidth() + TILE * 4) continue;
      let texName;
      if (e.kind === 'shroomie') {
        texName = e.state === 'squashed' ? 'shroomie_squash' : walkIdx === 0 ? 'shroomie_1' : 'shroomie_2';
      } else {
        texName = e.state === 'walking' ? (walkIdx === 0 ? 'shelly_1' : 'shelly_2') : 'shelly_shell';
      }
      const tex = spriteCanvases[texName];
      const cx = toScreenX(e.x + e.w / 2);
      const cyBottom = toScreenY(e.y);
      ctx.save();
      ctx.translate(cx, cyBottom - 22 * s);
      if (e.state === 'walking' && e.vx > 0) ctx.scale(-1, 1);
      if (e.state === 'shellSliding') ctx.rotate(-e.rot);
      ctx.drawImage(tex, -22 * s, -22 * s, 44 * s, 44 * s);
      ctx.restore();
    }

    // Hero
    if (player.visible) {
      const sizeKey = player.isBig ? 'big' : 'small';
      let pTexName = `hero_${sizeKey}_idle`;
      if (sceneMode === 'dying' || sceneMode === 'flagpole' || !player.grounded) {
        pTexName = `hero_${sizeKey}_jump`;
      } else if (Math.abs(player.vx) > 20) {
        pTexName = `hero_${sizeKey}_run${player.animFrame + 1}`;
      }
      const pTex = spriteCanvases[pTexName];
      const dw = (player.isBig ? 48 : 44) * s;
      const dh = (player.isBig ? 64 : 44) * s;
      const cx = toScreenX(player.x + player.w / 2);
      const botY = toScreenY(player.y);
      ctx.save();
      ctx.globalAlpha = player.alpha;
      ctx.translate(cx, botY);
      if (!player.facingRight) ctx.scale(-1, 1);
      ctx.drawImage(pTex, -dw / 2, -dh, dw, dh);
      ctx.restore();
    }

    // Brick fragments
    const fragTex = spriteCanvases['brick_frag'];
    for (const f of fragments) {
      ctx.save();
      ctx.translate(toScreenX(f.x), toScreenY(f.y));
      ctx.rotate(f.rot);
      ctx.drawImage(fragTex, -7 * s, -7 * s, 14 * s, 14 * s);
      ctx.restore();
    }

    // Pop coins
    const popTex = spriteCanvases[['coin_1', 'coin_2', 'coin_3', 'coin_4'][Math.floor(elapsed / 0.07) % 4]];
    for (const pc of popCoins) {
      ctx.save();
      ctx.globalAlpha = Math.max(0, pc.life / 0.45);
      ctx.drawImage(popTex, toScreenX(pc.x) - 15 * s, toScreenY(pc.y) - 15 * s, 30 * s, 30 * s);
      ctx.restore();
    }

    // Floating score popups
    ctx.save();
    ctx.font = `900 ${Math.max(12, Math.round(18 * s))}px ui-monospace, Menlo, monospace`;
    ctx.textAlign = 'center';
    for (const p of popups) {
      ctx.globalAlpha = Math.max(0, p.life / p.maxLife);
      ctx.fillStyle = '#000';
      ctx.fillText(p.text, toScreenX(p.x) + 1.5, toScreenY(p.y) + 1.5);
      ctx.fillStyle = '#fff';
      ctx.fillText(p.text, toScreenX(p.x), toScreenY(p.y));
    }
    ctx.restore();
    // Subtle active touch indicator (no persistent buttons!)
    if (phase === 'playing' && screenTouch.primaryId !== null) {
      ctx.save();
      const ax = screenTouch.anchorX;
      const ay = screenTouch.anchorY;
      const cx = screenTouch.currX;
      const cy = screenTouch.currY;
      // Outer anchor ring
      ctx.beginPath();
      ctx.arc(ax, ay, 34, 0, Math.PI * 2);
      ctx.fillStyle = 'rgba(255,255,255,0.08)';
      ctx.fill();
      ctx.lineWidth = 2;
      ctx.strokeStyle = 'rgba(255,255,255,0.34)';
      ctx.stroke();
      // Inner thumb knob
      const kx = ax + Math.max(-34, Math.min(34, cx - ax));
      const ky = ay + Math.max(-34, Math.min(34, cy - ay));
      ctx.beginPath();
      ctx.arc(kx, ky, 14, 0, Math.PI * 2);
      ctx.fillStyle = screenTouch.jumping ? 'rgba(255,220,70,0.68)' : 'rgba(255,255,255,0.48)';
      ctx.fill();
      ctx.restore();
    }
  }

  function loop(ts) {
    if (!lastTs) lastTs = ts;
    const dt = Math.min(0.0333, Math.max(0, (ts - lastTs) / 1000));
    lastTs = ts;
    update(dt);
    // Keep bouncing playfully whenever the finger stays dragged UP or tapped on landing
    if (sceneMode === 'playing' && screenTouch.holdingUp && player.grounded) {
      input.setJump(false);
      input.setJump(true);
    }
    render();
    requestAnimationFrame(loop);
  }

  // --- Wire UI Buttons ---
  levels.forEach((lv, idx) => {
    const btn = document.createElement('button');
    btn.type = 'button';
    btn.className = 'level-pill' + (idx === 0 ? ' active' : '');
    btn.textContent = `${lv.worldLabel}  ${lv.name}`;
    btn.addEventListener('click', () => {
      audio.unlock();
      selectedLevel = idx;
      document.querySelectorAll('.level-pill').forEach((el, i) => el.classList.toggle('active', i === idx));
      loadLevel(idx, false, 'title');
    });
    levelSelectEl.appendChild(btn);
  });

  document.getElementById('playBtn').addEventListener('click', () => startNewGame(selectedLevel));
  document.getElementById('resumeBtn').addEventListener('click', togglePause);
  document.getElementById('restartBtn').addEventListener('click', restartLevel);
  document.getElementById('pauseTitleBtn').addEventListener('click', returnToTitle);
  document.getElementById('nextLevelBtn').addEventListener('click', advanceToNextLevel);
  document.getElementById('retryBtn').addEventListener('click', () => startNewGame(currentLevelIndex));
  document.getElementById('goTitleBtn').addEventListener('click', returnToTitle);
  document.getElementById('playAgainBtn').addEventListener('click', () => startNewGame(0));
  document.getElementById('vicTitleBtn').addEventListener('click', returnToTitle);
  hudPauseBtn.addEventListener('click', togglePause);

  const onMute = () => {
    audio.toggleMute();
    syncMuteUI();
  };
  hudMuteBtn.addEventListener('click', onMute);
  titleMuteBtn.addEventListener('click', onMute);

  // --- Direct Full-Screen Gesture Controls (zero buttons!) ---
  // Drag left/right anywhere -> walk/run smoothly
  // Drag/swipe up anywhere (or quick tap / second finger tap) -> bounce/jump!
  const screenTouch = {
    primaryId: null,
    anchorX: 0,
    anchorY: 0,
    currX: 0,
    currY: 0,
    startTime: 0,
    maxMove: 0,
    holdingUp: false,
    jumping: false,
    jumpTapTimer: null,
  };

  function clearScreenTouch() {
    screenTouch.primaryId = null;
    screenTouch.holdingUp = false;
    screenTouch.jumping = false;
    input.left = false;
    input.right = false;
    input.run = false;
    input.setJump(false);
  }

  function triggerBouncePulse(durationMs = 220) {
    input.setJump(false);
    input.setJump(true);
    screenTouch.jumping = true;
    if (screenTouch.jumpTapTimer) clearTimeout(screenTouch.jumpTapTimer);
    screenTouch.jumpTapTimer = setTimeout(() => {
      if (!screenTouch.holdingUp) {
        input.setJump(false);
        screenTouch.jumping = false;
      }
      screenTouch.jumpTapTimer = null;
    }, durationMs);
  }

  function applyPrimaryDrag() {
    let dx = screenTouch.currX - screenTouch.anchorX;
    let dy = screenTouch.currY - screenTouch.anchorY;
    const dist = Math.hypot(dx, dy);
    if (dist > screenTouch.maxMove) screenTouch.maxMove = dist;

    // Gently follow horizontal drags past 105px so changing direction feels instant
    if (Math.abs(dx) > 105) {
      screenTouch.anchorX = screenTouch.currX - Math.sign(dx) * 105;
      dx = screenTouch.currX - screenTouch.anchorX;
    }

    if (dx <= -12) {
      input.left = true;
      input.right = false;
      input.run = Math.abs(dx) >= 48;
    } else if (dx >= 12) {
      input.right = true;
      input.left = false;
      input.run = Math.abs(dx) >= 48;
    } else {
      input.left = false;
      input.right = false;
      input.run = false;
    }

    // Pull/swipe upward -> bounce/jump!
    if (dy <= -26) {
      if (!screenTouch.holdingUp) {
        screenTouch.holdingUp = true;
        screenTouch.jumping = true;
        input.setJump(true);
      }
    } else if (dy > -12 && screenTouch.holdingUp) {
      screenTouch.holdingUp = false;
      screenTouch.jumping = false;
      input.setJump(false);
      // Re-center vertical anchor softly if dragged far downward
      if (dy > 60) {
        screenTouch.anchorY = screenTouch.currY - 60;
      }
    }
  }

  canvas.addEventListener('pointerdown', (e) => {
    if (phase !== 'playing' || sceneMode !== 'playing') return;
    e.preventDefault();
    audio.unlock();
    hideGestureHint();

    if (screenTouch.primaryId === null) {
      screenTouch.primaryId = e.pointerId;
      screenTouch.anchorX = e.clientX;
      screenTouch.anchorY = e.clientY;
      screenTouch.currX = e.clientX;
      screenTouch.currY = e.clientY;
      screenTouch.startTime = performance.now();
      screenTouch.maxMove = 0;
      screenTouch.holdingUp = false;
      screenTouch.jumping = false;
      try { canvas.setPointerCapture(e.pointerId); } catch (_) {}
    } else {
      // Second finger tap anywhere -> instant jump/bounce while running!
      triggerBouncePulse(240);
    }
  });

  canvas.addEventListener('pointermove', (e) => {
    if (e.pointerId !== screenTouch.primaryId) return;
    e.preventDefault();
    screenTouch.currX = e.clientX;
    screenTouch.currY = e.clientY;
    applyPrimaryDrag();
  });

  function onPointerFinish(e) {
    if (e.pointerId !== screenTouch.primaryId) return;
    const elapsedMs = performance.now() - screenTouch.startTime;
    const wasQuickTap = elapsedMs < 240 && screenTouch.maxMove < 18;
    const wasQuickFlickUp = screenTouch.holdingUp && elapsedMs < 260;
    clearScreenTouch();
    if ((wasQuickTap || wasQuickFlickUp) && sceneMode === 'playing') {
      // Quick tap or upward flick gives a full lively bounce!
      triggerBouncePulse(260);
    }
  }
  canvas.addEventListener('pointerup', onPointerFinish);
  canvas.addEventListener('pointercancel', onPointerFinish);

  // --- Keyboard Controls (desktop / Simulator) ---
  window.addEventListener('keydown', (e) => {
    if (['ArrowLeft', 'ArrowRight', 'ArrowUp', 'ArrowDown', 'Space'].includes(e.code)) {
      e.preventDefault();
    }
    if (e.repeat) return;
    audio.unlock();
    switch (e.code) {
      case 'ArrowLeft': case 'KeyA': input.left = true; hideGestureHint(); break;
      case 'ArrowRight': case 'KeyD': input.right = true; hideGestureHint(); break;
      case 'Space': case 'ArrowUp': case 'KeyW': case 'KeyZ':
        if (phase === 'title') { startNewGame(selectedLevel); return; }
        input.setJump(true);
        hideGestureHint();
        break;
      case 'ShiftLeft': case 'ShiftRight': case 'KeyX': input.run = true; break;
      case 'Escape': case 'KeyP': togglePause(); break;
    }
  });
  window.addEventListener('keyup', (e) => {
    switch (e.code) {
      case 'ArrowLeft': case 'KeyA': input.left = false; break;
      case 'ArrowRight': case 'KeyD': input.right = false; break;
      case 'Space': case 'ArrowUp': case 'KeyW': case 'KeyZ': input.setJump(false); break;
      case 'ShiftLeft': case 'ShiftRight': case 'KeyX': input.run = false; break;
    }
  });

  // Auto-pause when tab/app goes to background
  document.addEventListener('visibilitychange', () => {
    if (document.hidden && phase === 'playing' && sceneMode === 'playing') {
      togglePause();
    }
  });

  // --- Service Worker & Install Prompt ---
  if ('serviceWorker' in navigator) {
    window.addEventListener('load', () => {
      navigator.serviceWorker.register('./sw.js').catch(() => {});
    });
  }

  let deferredInstallPrompt = null;
  const installBtn = document.getElementById('installBtn');
  window.addEventListener('beforeinstallprompt', (e) => {
    e.preventDefault();
    deferredInstallPrompt = e;
    installBtn.classList.remove('hidden');
  });
  installBtn.addEventListener('click', async () => {
    if (!deferredInstallPrompt) return;
    deferredInstallPrompt.prompt();
    await deferredInstallPrompt.userChoice;
    deferredInstallPrompt = null;
    installBtn.classList.add('hidden');
  });

  // --- Boot ---
  syncMuteUI();
  loadLevel(0, false, 'title');
  setOverlay('title');
  requestAnimationFrame(loop);
})();
