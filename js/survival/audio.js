// 칩튠 효과음과 배경음악 (외부 파일 없음). 음악은 미리 예약하는 방식이라 박자가 흔들리지 않는다.
let ctx = null, master = null, musicGain = null, sfxGain = null;
const settings = { music: 0.5, sfx: 0.7 };
const lastPlay = {};
let pulse12 = null, pulse25 = null, noiseBuf = null;

export function loadAudioSettings(saved) {
    if (saved) Object.assign(settings, saved);
    applyVolumes();
}

function ensure() {
    if (ctx) return ctx;
    const AC = typeof window !== 'undefined' && (window.AudioContext || window.webkitAudioContext);
    if (!AC) return null;
    ctx = new AC();
    master = ctx.createGain();
    const comp = ctx.createDynamicsCompressor();
    comp.threshold.value = -14; comp.ratio.value = 4;
    master.connect(comp); comp.connect(ctx.destination);
    musicGain = ctx.createGain(); sfxGain = ctx.createGain();
    musicGain.connect(master); sfxGain.connect(master);
    pulse12 = makePulse(0.125);
    pulse25 = makePulse(0.25);
    noiseBuf = ctx.createBuffer(1, ctx.sampleRate, ctx.sampleRate);
    const d = noiseBuf.getChannelData(0);
    for (let i = 0; i < d.length; i++) d[i] = Math.random() * 2 - 1;
    applyVolumes();
    return ctx;
}

// 펄스파 (패미컴 소리)
function makePulse(duty) {
    const n = 64, re = new Float32Array(n), im = new Float32Array(n);
    for (let k = 1; k < n; k++) im[k] = (2 / (k * Math.PI)) * Math.sin(k * Math.PI * duty);
    return ctx.createPeriodicWave(re, im);
}

const pageMuted = () => { try { return localStorage.getItem('minigame.muted') === '1'; } catch { return false; } };
if (typeof window !== 'undefined') window.addEventListener('minigame-mute', () => applyVolumes());
function applyVolumes() {
    if (!ctx) return;
    master.gain.value = pageMuted() ? 0 : 1;
    musicGain.gain.value = settings.music * 0.32;
    sfxGain.gain.value = settings.sfx * 0.45;
}
export function setVolume(kind, value) { settings[kind] = value; applyVolumes(); }
export function unlockAudio() {
    const c = ensure();
    if (c && c.state === 'suspended') c.resume();
}

function osc(type, freq, t, dur, vol, dest, slide = 0, attack = 0.003) {
    const o = ctx.createOscillator();
    const g = ctx.createGain();
    if (type === 'p12') o.setPeriodicWave(pulse12);
    else if (type === 'p25') o.setPeriodicWave(pulse25);
    else o.type = type;
    o.frequency.setValueAtTime(freq, t);
    if (slide) o.frequency.exponentialRampToValueAtTime(Math.max(20, freq * slide), t + dur);
    g.gain.setValueAtTime(0.0001, t);
    g.gain.linearRampToValueAtTime(vol, t + attack);
    g.gain.exponentialRampToValueAtTime(0.0008, t + dur);
    o.connect(g); g.connect(dest);
    o.start(t); o.stop(t + dur + 0.03);
}
function nz(t, dur, vol, dest, freq = 3000, type = 'lowpass') {
    const s = ctx.createBufferSource();
    s.buffer = noiseBuf;
    const f = ctx.createBiquadFilter();
    f.type = type; f.frequency.value = freq;
    const g = ctx.createGain();
    g.gain.setValueAtTime(vol, t);
    g.gain.exponentialRampToValueAtTime(0.0008, t + dur);
    s.connect(f); f.connect(g); g.connect(dest);
    s.start(t, Math.random() * 0.5); s.stop(t + dur + 0.02);
}
const hz = n => 440 * Math.pow(2, (n - 69) / 12);

function throttle(name, ms) {
    const now = performance.now();
    if (lastPlay[name] && now - lastPlay[name] < ms) return false;
    lastPlay[name] = now;
    return true;
}

let gemStep = 0, gemTime = 0;
const SFX = {
    hit(t) { nz(t, 0.04, 0.16, sfxGain, 4000); },
    kill(t) { osc('p25', 330 + Math.random() * 80, t, 0.07, 0.07, sfxGain, 0.5); },
    gem(t) {
        const now = performance.now();
        gemStep = now - gemTime < 350 ? Math.min(gemStep + 1, 16) : 0;
        gemTime = now;
        osc('p12', hz(84 + [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24, 26, 28, 31, 33, 36, 38][gemStep]), t, 0.06, 0.07, sfxGain);
    },
    coin(t) { osc('p25', hz(88), t, 0.05, 0.07, sfxGain); osc('p25', hz(95), t + 0.05, 0.12, 0.07, sfxGain); },
    hurt(t) { osc('p25', 220, t, 0.18, 0.16, sfxGain, 0.4); nz(t, 0.1, 0.18, sfxGain, 900); },
    levelup(t) { [72, 76, 79, 84, 88].forEach((n, i) => osc('p25', hz(n), t + i * 0.06, 0.14, 0.12, sfxGain)); },
    select(t) { osc('p12', hz(88), t, 0.05, 0.08, sfxGain); },
    click(t) { osc('p12', hz(76), t, 0.03, 0.06, sfxGain); },
    pick(t) { osc('p25', hz(84), t, 0.06, 0.1, sfxGain); osc('p25', hz(91), t + 0.06, 0.12, 0.1, sfxGain); },
    deny(t) { osc('p25', hz(50), t, 0.12, 0.1, sfxGain); },
    reel(t) { osc('p12', hz(84 + Math.floor(Math.random() * 12)), t, 0.04, 0.05, sfxGain); },
    chest(t) { [67, 71, 74, 79, 83, 86, 91].forEach((n, i) => osc('p25', hz(n), t + i * 0.07, 0.2, 0.1, sfxGain)); },
    evolve(t) { [60, 64, 67, 72, 76, 79, 84, 88, 91, 96].forEach((n, i) => { osc('p25', hz(n), t + i * 0.07, 0.3, 0.09, sfxGain); osc('triangle', hz(n - 12), t + i * 0.07, 0.3, 0.1, sfxGain); }); },
    boss(t) { osc('sawtooth', 55, t, 1.2, 0.2, sfxGain, 0.8); osc('sawtooth', 58, t, 1.2, 0.16, sfxGain, 0.8); nz(t, 1, 0.14, sfxGain, 400); },
    bossdown(t) { nz(t, 1.2, 0.3, sfxGain, 900); osc('sawtooth', 110, t, 1, 0.2, sfxGain, 0.2); [72, 79, 84].forEach((n, i) => osc('p25', hz(n), t + 0.4 + i * 0.12, 0.3, 0.1, sfxGain)); },
    bolt(t) { osc('p12', 1100, t, 0.06, 0.05, sfxGain, 0.4); },
    swing(t) { nz(t, 0.1, 0.12, sfxGain, 5000, 'highpass'); },
    thunder(t) { nz(t, 0.3, 0.25, sfxGain, 1200); osc('sawtooth', 90, t, 0.25, 0.08, sfxGain, 0.5); },
    splash(t) { nz(t, 0.18, 0.1, sfxGain, 2400); },
    throw(t) { osc('triangle', 400, t, 0.1, 0.08, sfxGain, 2); },
    ice(t) { osc('p12', 1800, t, 0.08, 0.04, sfxGain, 0.7); nz(t, 0.06, 0.05, sfxGain, 7000, 'highpass'); },
    orbit(t) { osc('triangle', hz(79), t, 0.2, 0.06, sfxGain, 1.5); },
    spirit(t) { [88, 91, 96].forEach((n, i) => osc('p12', hz(n), t + i * 0.04, 0.08, 0.04, sfxGain)); },
    explode(t) { nz(t, 0.7, 0.35, sfxGain, 700); osc('sine', 80, t, 0.5, 0.3, sfxGain, 0.4); },
    boom(t) { nz(t, 0.25, 0.18, sfxGain, 900); },
    slam(t) { nz(t, 0.4, 0.3, sfxGain, 500); osc('sine', 70, t, 0.35, 0.3, sfxGain, 0.5); },
    heal(t) { osc('triangle', hz(76), t, 0.12, 0.12, sfxGain); osc('triangle', hz(83), t + 0.07, 0.18, 0.12, sfxGain); },
    eshot(t) { osc('p25', 500, t, 0.07, 0.04, sfxGain, 0.6); },
    dash(t) { nz(t, 0.25, 0.14, sfxGain, 2500, 'bandpass'); },
    warp(t) { osc('p12', 300, t, 0.35, 0.07, sfxGain, 4); },
    summon(t) { osc('sawtooth', 120, t, 0.4, 0.08, sfxGain, 1.8); },
    warn(t) { [0, 0.12].forEach(d => osc('p25', hz(81), t + d, 0.08, 0.08, sfxGain)); },
    alarm(t) { [0, 0.15, 0.3].forEach(d => osc('p25', hz(69), t + d, 0.1, 0.08, sfxGain)); },
    magnet(t) { osc('triangle', 300, t, 0.5, 0.1, sfxGain, 3); },
    freeze(t) { [96, 91, 88, 84].forEach((n, i) => osc('p12', hz(n), t + i * 0.05, 0.15, 0.06, sfxGain)); },
    break(t) { nz(t, 0.12, 0.16, sfxGain, 2000); osc('p25', 700, t, 0.06, 0.05, sfxGain, 0.5); },
    revive(t) { [60, 67, 72, 79, 84].forEach((n, i) => osc('p25', hz(n), t + i * 0.1, 0.4, 0.1, sfxGain)); },
    buy(t) { osc('p25', hz(84), t, 0.05, 0.08, sfxGain); osc('p25', hz(88), t + 0.05, 0.05, 0.08, sfxGain); osc('p25', hz(91), t + 0.1, 0.15, 0.08, sfxGain); },
    victory(t) { [[72, 0], [76, 0.15], [79, 0.3], [84, 0.45], [79, 0.7], [84, 0.85], [88, 1.0]].forEach(([n, d]) => { osc('p25', hz(n), t + d, 0.3, 0.12, sfxGain); osc('triangle', hz(n - 24), t + d, 0.3, 0.14, sfxGain); }); },
    defeat(t) { [[67, 0], [66, 0.3], [65, 0.6], [64, 0.9]].forEach(([n, d]) => osc('p25', hz(n), t + d, 0.45, 0.1, sfxGain)); },
    achieve(t) { [79, 83, 86, 91].forEach((n, i) => osc('p12', hz(n), t + i * 0.08, 0.2, 0.08, sfxGain)); }
};
const GAPS = { hit: 40, kill: 35, gem: 28, coin: 45, hurt: 110, bolt: 55, swing: 70, thunder: 80, splash: 90, throw: 80, ice: 70, eshot: 90, boom: 60, reel: 40, click: 30, warn: 200, break: 60 };

export function sfx(name) {
    if (!ctx || ctx.state !== 'running') return;
    const fn = SFX[name];
    if (!fn) return;
    if (GAPS[name] && !throttle(name, GAPS[name])) return;
    fn(ctx.currentTime + 0.005);
}

// ───────────────────────── 음악 ─────────────────────────
// 곡마다 조성·화음 진행·박자를 정하고, 씨앗 값으로 선율을 지어 4마디 동기를 되풀이한다
const SONGS = [
    { name: 'field', bpm: 132, root: 57, mode: 'aeolian', prog: [0, 5, 3, 4, 0, 5, 6, 4], seed: 3, drums: 'drive', lead: 'p25' },
    { name: 'forest', bpm: 116, root: 52, mode: 'dorian', prog: [0, 3, 0, 4, 5, 3, 6, 4], seed: 11, drums: 'shuffle', lead: 'p12' },
    { name: 'grave', bpm: 100, root: 50, mode: 'phrygian', prog: [0, 1, 0, 6, 5, 1, 4, 4], seed: 21, drums: 'slow', lead: 'p25' },
    { name: 'snow', bpm: 126, root: 59, mode: 'dorian', prog: [0, 6, 5, 6, 0, 3, 4, 4], seed: 31, drums: 'drive', lead: 'p12' },
    { name: 'void', bpm: 146, root: 48, mode: 'harmonic', prog: [0, 5, 1, 4, 0, 5, 6, 4], seed: 41, drums: 'drive', lead: 'p25' },
    { name: 'title', bpm: 84, root: 60, mode: 'ionian', prog: [0, 4, 5, 3, 0, 4, 3, 4], seed: 51, drums: 'none', lead: 'p12' },
    { name: 'boss', bpm: 158, root: 50, mode: 'harmonic', prog: [0, 0, 5, 5, 3, 3, 4, 4], seed: 61, drums: 'boss', lead: 'p25' },
    { name: 'menu', bpm: 96, root: 55, mode: 'mixolydian', prog: [0, 3, 6, 3, 0, 3, 4, 4], seed: 71, drums: 'soft', lead: 'p12' }
];
const MODES = {
    ionian: [0, 2, 4, 5, 7, 9, 11], aeolian: [0, 2, 3, 5, 7, 8, 10], dorian: [0, 2, 3, 5, 7, 9, 10],
    phrygian: [0, 1, 3, 5, 7, 8, 10], harmonic: [0, 2, 3, 5, 7, 8, 11], mixolydian: [0, 2, 4, 5, 7, 9, 10]
};
function rng(seed) {
    let s = seed * 9301 + 49297;
    return () => { s = (s * 9301 + 49297) % 233280; return s / 233280; };
}
const RHYTHMS = [
    [1, 0, 0, 1, 0, 0, 1, 0, 1, 0, 1, 0, 1, 0, 0, 0],
    [1, 0, 1, 0, 1, 0, 0, 1, 0, 0, 1, 0, 1, 0, 1, 0],
    [1, 0, 0, 0, 1, 0, 1, 0, 1, 0, 0, 1, 0, 0, 1, 0],
    [1, 0, 0, 1, 0, 1, 0, 0, 1, 0, 0, 0, 1, 1, 1, 0]
];
function compose(def) {
    const R = rng(def.seed);
    const scale = MODES[def.mode];
    const deg = d => { const o = Math.floor(d / 7); return scale[((d % 7) + 7) % 7] + o * 12; };
    // 4마디 동기 두 개 (A, B)를 만들고 A A' B A로 잇는다
    const motif = () => {
        const bars = [];
        for (let b = 0; b < 4; b++) {
            const rhy = RHYTHMS[Math.floor(R() * RHYTHMS.length)];
            const notes = [];
            let d = 7 + Math.floor(R() * 5);
            for (let s = 0; s < 16; s++) {
                if (!rhy[s]) { notes.push(null); continue; }
                d += Math.floor(R() * 5) - 2;
                d = Math.max(4, Math.min(14, d));
                notes.push(d);
            }
            bars.push(notes);
        }
        return bars;
    };
    const A = motif(), B = motif();
    const A2 = A.map((bar, i) => i === 3 ? bar.map(n => n === null ? null : n + (R() < 0.5 ? 2 : -1)) : bar);
    const melody = [...A, ...A2, ...B, ...A];
    return { def, deg, melody };
}
const songs = SONGS.map(compose);

let current = -1, timer = null, nextTime = 0, step = 0;
export function playMusic(index) {
    if (!ensure()) return;
    if (current === index && timer) return;
    stopMusic();
    current = index;
    step = 0;
    nextTime = ctx.currentTime + 0.08;
    timer = setInterval(scheduler, 25);
}
export function stopMusic() {
    if (timer) clearInterval(timer);
    timer = null;
    current = -1;
}
export function musicIndex(name) { return SONGS.findIndex(s => s.name === name); }

function scheduler() {
    if (!ctx || ctx.state !== 'running') { if (ctx) nextTime = ctx.currentTime + 0.05; return; }
    const song = songs[current];
    if (!song) return;
    const sd = 60 / song.def.bpm / 4;
    while (nextTime < ctx.currentTime + 0.15) {
        playStep(song, step, nextTime, sd);
        nextTime += sd;
        step++;
    }
}

function playStep(song, st, t, sd) {
    const { def, deg, melody } = song;
    const barIdx = Math.floor(st / 16) % 16;
    const s = st % 16;
    const chord = def.prog[barIdx % def.prog.length];
    const root = def.root;
    const chordTones = [deg(chord), deg(chord + 2), deg(chord + 4)];
    // 베이스: 8분음표 근음·옥타브
    if (s % 2 === 0) {
        const n = root - 12 + chordTones[0] + (s % 8 === 6 ? 12 : 0) + (def.drums === 'slow' && s % 4 ? 7 : 0);
        osc('triangle', hz(n), t, sd * 1.8, 0.5, musicGain);
    }
    // 아르페지오: 16분음표로 화음을 오르내린다
    if (def.name !== 'grave' || s % 2 === 0) {
        const arp = [0, 1, 2, 1, 0, 2, 1, 2][s % 8];
        osc('p12', hz(root + 12 + chordTones[arp]), t, sd * 0.9, 0.05, musicGain);
    }
    // 선율
    const note = melody[barIdx][s];
    if (note !== null && note !== undefined) {
        // 화음에 어울리는 음으로 살짝 당긴다
        let n = root + deg(note);
        const pc = ((n - root) % 12 + 12) % 12;
        if (s % 4 === 0 && !chordTones.some(c => ((c % 12) + 12) % 12 === pc)) n += 1;
        let len = 1;
        while (len < 4 && melody[barIdx][s + len] === null) len++;
        osc(def.lead, hz(n), t, sd * len * 0.95, 0.11, musicGain, 0, 0.008);
        if (def.name === 'title' || def.name === 'menu') osc('triangle', hz(n + 12), t, sd * len, 0.05, musicGain);
    }
    // 북
    const D = def.drums;
    if (D === 'none') return;
    const kick = D === 'boss' ? s % 4 === 0 || s === 10 : D === 'shuffle' ? s === 0 || s === 6 || s === 10 : D === 'slow' ? s === 0 || s === 10 : D === 'soft' ? s === 0 || s === 8 : s % 8 === 0 || s === 6 || s === 10;
    if (kick) { osc('sine', 150, t, 0.13, 0.5, musicGain, 0.3); }
    if (s % 8 === 4) nz(t, D === 'soft' ? 0.06 : 0.12, D === 'soft' ? 0.08 : 0.18, musicGain, 2500, 'bandpass');
    if (D !== 'slow' && s % 2 === 1) nz(t, 0.03, 0.05, musicGain, 8000, 'highpass');
    if (D === 'boss' && s % 2 === 0) nz(t, 0.02, 0.06, musicGain, 9000, 'highpass');
}
