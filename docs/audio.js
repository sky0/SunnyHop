// Retro 8-bit Web Audio synthesizer ported from SunnyHop/Audio/SoundManager.swift
class SunnyAudio {
  constructor() {
    this.ctx = null;
    this.muted = localStorage.getItem('SunnyHop.Muted') === 'true';
    this.sequences = {
      jump: [{ s: 260, e: 680, d: 0.14, v: 0.24, w: 'square' }],
      coin: [
        { s: 988, e: 988, d: 0.065, v: 0.22, w: 'square' },
        { s: 1319, e: 1319, d: 0.18, v: 0.20, w: 'square' },
      ],
      bump: [{ s: 180, e: 80, d: 0.09, v: 0.28, w: 'triangle' }],
      breakBlock: [
        { s: 240, e: 90, d: 0.06, v: 0.24, w: 'noise' },
        { s: 180, e: 65, d: 0.09, v: 0.18, w: 'noise' },
      ],
      powerUp: [
        { s: 392, e: 392, d: 0.07, v: 0.20, w: 'square' },
        { s: 523, e: 523, d: 0.07, v: 0.20, w: 'square' },
        { s: 659, e: 659, d: 0.07, v: 0.20, w: 'square' },
        { s: 784, e: 784, d: 0.07, v: 0.20, w: 'square' },
        { s: 1046, e: 1046, d: 0.18, v: 0.22, w: 'square' },
      ],
      stomp: [
        { s: 380, e: 150, d: 0.08, v: 0.26, w: 'square' },
        { s: 520, e: 700, d: 0.06, v: 0.16, w: 'triangle' },
      ],
      kick: [{ s: 320, e: 110, d: 0.09, v: 0.28, w: 'square' }],
      hurt: [
        { s: 420, e: 240, d: 0.10, v: 0.24, w: 'square' },
        { s: 240, e: 110, d: 0.18, v: 0.20, w: 'square' },
      ],
      oneUp: [
        { s: 659, e: 659, d: 0.07, v: 0.20, w: 'square' },
        { s: 784, e: 784, d: 0.07, v: 0.20, w: 'square' },
        { s: 1319, e: 1319, d: 0.07, v: 0.20, w: 'square' },
        { s: 1046, e: 1046, d: 0.07, v: 0.20, w: 'square' },
        { s: 1175, e: 1175, d: 0.07, v: 0.20, w: 'square' },
        { s: 1568, e: 1568, d: 0.16, v: 0.22, w: 'square' },
      ],
      stageClear: [
        { s: 523, e: 523, d: 0.09, v: 0.20, w: 'square' },
        { s: 659, e: 659, d: 0.09, v: 0.20, w: 'square' },
        { s: 784, e: 784, d: 0.09, v: 0.20, w: 'square' },
        { s: 1046, e: 1046, d: 0.12, v: 0.22, w: 'square' },
        { s: 784, e: 784, d: 0.09, v: 0.20, w: 'square' },
        { s: 1046, e: 1046, d: 0.34, v: 0.22, w: 'square' },
      ],
      gameOver: [
        { s: 523, e: 523, d: 0.14, v: 0.22, w: 'triangle' },
        { s: 392, e: 392, d: 0.14, v: 0.22, w: 'triangle' },
        { s: 330, e: 330, d: 0.18, v: 0.22, w: 'triangle' },
        { s: 262, e: 220, d: 0.36, v: 0.24, w: 'triangle' },
      ],
      pause: [
        { s: 659, e: 659, d: 0.06, v: 0.16, w: 'square' },
        { s: 523, e: 523, d: 0.06, v: 0.16, w: 'square' },
      ],
    };
  }

  unlock() {
    if (!this.ctx) {
      const AudioCtx = window.AudioContext || window.webkitAudioContext;
      if (!AudioCtx) return;
      this.ctx = new AudioCtx();
    }
    if (this.ctx.state === 'suspended') {
      this.ctx.resume().catch(() => {});
    }
  }

  toggleMute() {
    this.muted = !this.muted;
    localStorage.setItem('SunnyHop.Muted', String(this.muted));
    return this.muted;
  }

  play(effect) {
    if (this.muted) return;
    this.unlock();
    const ctx = this.ctx;
    if (!ctx) return;
    const notes = this.sequences[effect];
    if (!notes) return;

    const sampleRate = ctx.sampleRate;
    const totalSamples = notes.reduce((acc, n) => acc + Math.max(1, Math.floor(n.d * sampleRate)), 0);
    const buffer = ctx.createBuffer(1, totalSamples, sampleRate);
    const data = buffer.getChannelData(0);

    let offset = 0;
    let phase = 0;
    for (const n of notes) {
      const count = Math.max(1, Math.floor(n.d * sampleRate));
      for (let i = 0; i < count; i++) {
        const t = i / count;
        const freq = n.s + (n.e - n.s) * t;
        phase += freq / sampleRate;
        if (phase >= 1) phase -= 1;

        let raw = 0;
        if (n.w === 'square') {
          raw = phase < 0.5 ? 1 : -1;
        } else if (n.w === 'triangle') {
          raw = 1 - 4 * Math.abs(phase - 0.5);
        } else {
          raw = Math.random() * 2 - 1;
        }

        const env = t < 0.06 ? t / 0.06 : 1 - Math.pow(t, 1.8) * 0.7;
        data[offset + i] = raw * n.v * env;
      }
      offset += count;
    }

    const src = ctx.createBufferSource();
    src.buffer = buffer;
    src.connect(ctx.destination);
    src.start();
  }
}

window.SunnyAudio = SunnyAudio;
