// WebAudio 효과음과 절차적 배경음악 (외부 파일 없음)
let ctx = null;
let master = null;
let musicGain = null;
let sfxGain = null;
let musicTimer = null;
let musicStep = 0;
let currentTrack = -1;
const settings = { music: 0.5, sfx: 0.7 };
const lastPlay = {};

export function loadAudioSettings(saved) {
    if (saved) Object.assign(settings, saved);
    applyVolumes();
}
export function audioSettings() { return settings; }

function ensure() {
    if (ctx) return ctx;
    const AC = window.AudioContext || window.webkitAudioContext;
    if (!AC) return null;
    ctx = new AC();
    master = ctx.createGain();
    master.connect(ctx.destination);
    musicGain = ctx.createGain();
    sfxGain = ctx.createGain();
    musicGain.connect(master);
    sfxGain.connect(master);
    applyVolumes();
    return ctx;
}

const pageMuted = () => { try { return localStorage.getItem('minigame.muted') === '1'; } catch { return false; } };
window.addEventListener('minigame-mute', () => applyVolumes());
function applyVolumes() {
    if (!ctx) return;
    master.gain.value = pageMuted() ? 0 : 1;
    musicGain.gain.value = settings.music * 0.35;
    sfxGain.gain.value = settings.sfx * 0.5;
}
export function setVolume(kind, value) {
    settings[kind] = value;
    applyVolumes();
}

export function unlockAudio() {
    const c = ensure();
    if (c && c.state === 'suspended') c.resume();
}

function tone(freq, dur, type = 'square', vol = 0.3, slide = 0, delay = 0, dest = null) {
    if (!ctx) return;
    const t = ctx.currentTime + delay;
    const o = ctx.createOscillator();
    const g = ctx.createGain();
    o.type = type;
    o.frequency.setValueAtTime(freq, t);
    if (slide) o.frequency.exponentialRampToValueAtTime(Math.max(20, freq + slide), t + dur);
    g.gain.setValueAtTime(vol, t);
    g.gain.exponentialRampToValueAtTime(0.001, t + dur);
    o.connect(g);
    g.connect(dest || sfxGain);
    o.start(t);
    o.stop(t + dur + 0.02);
}

function noise(dur, vol = 0.3, filterFreq = 1200, delay = 0) {
    if (!ctx) return;
    const t = ctx.currentTime + delay;
    const len = Math.floor(ctx.sampleRate * dur);
    const buf = ctx.createBuffer(1, len, ctx.sampleRate);
    const data = buf.getChannelData(0);
    for (let i = 0; i < len; i++) data[i] = (Math.random() * 2 - 1) * (1 - i / len);
    const src = ctx.createBufferSource();
    src.buffer = buf;
    const f = ctx.createBiquadFilter();
    f.type = 'lowpass';
    f.frequency.value = filterFreq;
    const g = ctx.createGain();
    g.gain.value = vol;
    src.connect(f);
    f.connect(g);
    g.connect(sfxGain);
    src.start(t);
}

// 같은 소리가 한 프레임에 수십 번 겹치지 않도록 최소 간격을 둔다
function throttle(name, ms) {
    const now = performance.now();
    if (lastPlay[name] && now - lastPlay[name] < ms) return false;
    lastPlay[name] = now;
    return true;
}

let gemPitch = 0;
let gemPitchTime = 0;
export const sfx = {
    hit() { if (throttle('hit', 45)) noise(0.05, 0.18, 2500); },
    kill() { if (throttle('kill', 40)) tone(180 + Math.random() * 60, 0.08, 'square', 0.08, -100); },
    gem() {
        if (!throttle('gem', 30)) return;
        const now = performance.now();
        gemPitch = now - gemPitchTime < 400 ? Math.min(gemPitch + 1, 14) : 0;
        gemPitchTime = now;
        tone(660 * Math.pow(2, gemPitch / 24), 0.07, 'sine', 0.12);
    },
    gold() { if (throttle('gold', 50)) { tone(1320, 0.06, 'square', 0.08); tone(1760, 0.1, 'square', 0.08, 0, 0.05); } },
    hurt() { if (throttle('hurt', 120)) { tone(220, 0.18, 'sawtooth', 0.2, -140); noise(0.12, 0.2, 800); } },
    levelUp() { [523, 659, 784, 1046].forEach((f, i) => tone(f, 0.18, 'triangle', 0.22, 0, i * 0.07)); },
    select() { tone(880, 0.06, 'square', 0.12); },
    chest() { [392, 523, 659, 784, 1046, 1318].forEach((f, i) => tone(f, 0.25, 'triangle', 0.2, 0, i * 0.09)); },
    evolve() { [261, 329, 392, 523, 659, 784, 1046].forEach((f, i) => tone(f, 0.4, 'sawtooth', 0.12, 0, i * 0.08)); },
    boss() { tone(110, 0.9, 'sawtooth', 0.25, -40); tone(116, 0.9, 'sawtooth', 0.2, -40, 0.05); noise(0.8, 0.15, 400); },
    bolt() { if (throttle('bolt', 60)) tone(900, 0.06, 'sine', 0.06, -500); },
    swing() { if (throttle('swing', 80)) noise(0.12, 0.12, 3500); },
    thunder() { if (throttle('thunder', 90)) { noise(0.35, 0.3, 900); tone(80, 0.3, 'sawtooth', 0.1, -40); } },
    splash() { if (throttle('splash', 100)) noise(0.2, 0.12, 1800); },
    explode() { noise(0.6, 0.4, 600); tone(70, 0.5, 'sine', 0.3, -40); },
    heal() { tone(523, 0.15, 'sine', 0.15); tone(784, 0.2, 'sine', 0.15, 0, 0.08); },
    shoot() { if (throttle('eshoot', 120)) tone(400, 0.08, 'square', 0.05, -200); },
    victory() { [523, 659, 784, 1046, 784, 1046, 1318].forEach((f, i) => tone(f, 0.3, 'triangle', 0.22, 0, i * 0.13)); },
    defeat() { [392, 349, 311, 261].forEach((f, i) => tone(f, 0.4, 'triangle', 0.2, 0, i * 0.25)); }
};

// 스테이지별 음계와 템포. 단순 베이스 + 아르페지오 + 드럼
const TRACKS = [
    { bpm: 118, scale: [0, 3, 5, 7, 10], root: 57, prog: [0, 0, 5, 3] },
    { bpm: 110, scale: [0, 2, 3, 7, 8], root: 52, prog: [0, 3, 5, 0] },
    { bpm: 96, scale: [0, 1, 5, 7, 8], root: 50, prog: [0, 5, 1, 0] },
    { bpm: 124, scale: [0, 2, 5, 7, 9], root: 59, prog: [0, 5, 3, 7] },
    { bpm: 132, scale: [0, 1, 3, 6, 7], root: 48, prog: [0, 1, 6, 0] },
    { bpm: 84, scale: [0, 4, 7, 11, 14], root: 60, prog: [0, 5, 9, 7] } // 타이틀
];

function midi(n) { return 440 * Math.pow(2, (n - 69) / 12); }

export function playMusic(index) {
    if (!ensure()) return;
    if (currentTrack === index && musicTimer) return;
    stopMusic();
    currentTrack = index;
    const tr = TRACKS[index] || TRACKS[0];
    const stepDur = 60 / tr.bpm / 2;
    musicStep = 0;
    const tick = () => {
        if (!ctx || ctx.state !== 'running') return;
        const bar = Math.floor(musicStep / 8) % tr.prog.length;
        const chordRoot = tr.root + tr.prog[bar];
        const s = musicStep % 8;
        if (s === 0 || s === 4) tone(midi(chordRoot - 24), stepDur * 3.5, 'triangle', 0.5, 0, 0, musicGain);
        const deg = tr.scale[(s * 2 + bar) % tr.scale.length];
        tone(midi(chordRoot + deg + (s % 4 === 3 ? 12 : 0)), stepDur * 0.9, index === 5 ? 'sine' : 'square', 0.09, 0, 0, musicGain);
        if (index !== 5) {
            if (s % 4 === 0) kick();
            if (s % 4 === 2) hat();
        }
        musicStep++;
    };
    musicTimer = setInterval(tick, stepDur * 1000);
}

function kick() {
    const t = ctx.currentTime;
    const o = ctx.createOscillator();
    const g = ctx.createGain();
    o.frequency.setValueAtTime(140, t);
    o.frequency.exponentialRampToValueAtTime(40, t + 0.12);
    g.gain.setValueAtTime(0.5, t);
    g.gain.exponentialRampToValueAtTime(0.001, t + 0.15);
    o.connect(g);
    g.connect(musicGain);
    o.start(t);
    o.stop(t + 0.16);
}

function hat() {
    const t = ctx.currentTime;
    const len = Math.floor(ctx.sampleRate * 0.04);
    const buf = ctx.createBuffer(1, len, ctx.sampleRate);
    const d = buf.getChannelData(0);
    for (let i = 0; i < len; i++) d[i] = (Math.random() * 2 - 1) * (1 - i / len);
    const src = ctx.createBufferSource();
    src.buffer = buf;
    const f = ctx.createBiquadFilter();
    f.type = 'highpass';
    f.frequency.value = 6000;
    const g = ctx.createGain();
    g.gain.value = 0.12;
    src.connect(f);
    f.connect(g);
    g.connect(musicGain);
    src.start(t);
}

export function stopMusic() {
    if (musicTimer) clearInterval(musicTimer);
    musicTimer = null;
    currentTrack = -1;
}
