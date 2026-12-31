/* WebAudio 효과음. 공용 소리 끄기(MinigameMute)를 따른다. */
(function (root) {
    'use strict';
    let ctx = null;
    function unlock() {
        const AC = root.AudioContext || root.webkitAudioContext;
        if (!ctx && AC) ctx = new AC();
        if (ctx && ctx.state === 'suspended') ctx.resume();
    }
    function tone(freq, dur, type, at, slide, vol) {
        const t = ctx.currentTime + (at || 0);
        const o = ctx.createOscillator(), g = ctx.createGain();
        o.type = type || 'square';
        o.frequency.setValueAtTime(freq, t);
        if (slide) o.frequency.exponentialRampToValueAtTime(slide, t + dur);
        g.gain.setValueAtTime(vol || 0.05, t);
        g.gain.exponentialRampToValueAtTime(0.001, t + dur);
        o.connect(g).connect(ctx.destination);
        o.start(t);
        o.stop(t + dur);
    }
    const SOUNDS = {
        link: n => tone(330 * Math.pow(2, Math.min(n, 14) / 12), 0.08, 'square'),
        attack: () => { tone(700, 0.18, 'sawtooth', 0, 120); tone(160, 0.16, 'square', 0.08, 60); },
        potion: () => [523, 659, 880].forEach((f, i) => tone(f, 0.14, 'sine', i * 0.07, 0, 0.09)),
        shield: () => { tone(240, 0.12, 'square'); tone(480, 0.2, 'triangle', 0.06, 0, 0.08); },
        gem: () => [1047, 1319, 1568].forEach((f, i) => tone(f, 0.1, 'square', i * 0.05, 0, 0.035)),
        hurt: () => tone(220, 0.3, 'sawtooth', 0, 70, 0.08),
        bomb: () => { tone(120, 0.35, 'sawtooth', 0, 40, 0.09); [880, 1175, 1480].forEach((f, i) => tone(f, 0.08, 'square', 0.05 + i * 0.04, 0, 0.035)); },
        cast: () => [440, 554, 659, 880, 1109].forEach((f, i) => tone(f, 0.16, 'triangle', i * 0.05, 0, 0.08)),
        boss: () => [196, 185, 175].forEach((f, i) => tone(f, 0.3, 'sawtooth', i * 0.22)),
        level: () => [392, 523, 659, 784, 1047].forEach((f, i) => tone(f, 0.2, 'triangle', i * 0.09, 0, 0.09)),
        over: () => [392, 330, 262, 196].forEach((f, i) => tone(f, 0.3, 'triangle', i * 0.18, 0, 0.09))
    };
    root.WitchAudio = {
        unlock,
        play(name, arg) {
            if (!ctx || !SOUNDS[name] || (root.MinigameMute && root.MinigameMute.isMuted())) return;
            SOUNDS[name](arg);
        }
    };
})(this);
