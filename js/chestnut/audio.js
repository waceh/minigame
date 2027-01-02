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
        throw: () => tone(520, 0.05, 'square', 0, 780, 0.025),
        hit: () => tone(190, 0.04, 'square', 0, 130, 0.025),
        kill: () => { tone(420, 0.1, 'square', 0, 840, 0.04); },
        nut: () => [784, 1175].forEach((f, i) => tone(f, 0.1, 'sine', i * 0.06, 0, 0.09)),
        bomb: () => tone(130, 0.35, 'sawtooth', 0, 40, 0.09),
        bolt: () => tone(1400, 0.1, 'sawtooth', 0, 300, 0.03),
        clank: () => tone(900, 0.06, 'triangle', 0, 1500, 0.05),
        perk: () => [523, 659, 784, 1047].forEach((f, i) => tone(f, 0.12, 'square', i * 0.07, 0, 0.035)),
        hurt: () => tone(220, 0.3, 'sawtooth', 0, 70, 0.08),
        boss: () => [196, 185, 175].forEach((f, i) => tone(f, 0.3, 'sawtooth', i * 0.22)),
        over: () => [392, 330, 262, 196].forEach((f, i) => tone(f, 0.3, 'triangle', i * 0.18, 0, 0.09))
    };
    root.ChestnutAudio = {
        unlock,
        play(name, arg) {
            if (!ctx || !SOUNDS[name] || (root.MinigameMute && root.MinigameMute.isMuted())) return;
            SOUNDS[name](arg);
        }
    };
})(this);
