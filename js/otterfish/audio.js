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
        g.gain.setValueAtTime(vol || 0.06, t);
        g.gain.exponentialRampToValueAtTime(0.001, t + dur);
        o.connect(g).connect(ctx.destination);
        o.start(t);
        o.stop(t + dur);
    }
    const SOUNDS = {
        cast: () => tone(300, 0.35, 'triangle', 0, 900),
        splash: () => tone(500, 0.2, 'sine', 0, 120, 0.09),
        nibble: () => tone(420, 0.07, 'sine'),
        bite: () => { tone(880, 0.09); tone(1320, 0.14, 'square', 0.09); },
        hook: () => tone(220, 0.15, 'sawtooth', 0, 440),
        surge: () => tone(140, 0.4, 'sawtooth', 0, 80),
        tick: () => tone(1200, 0.025, 'square', 0, 0, 0.02),
        catch: () => [523, 659, 784, 1047].forEach((f, i) => tone(f, 0.16, 'square', i * 0.09)),
        snap: () => tone(700, 0.25, 'sawtooth', 0, 60, 0.09),
        miss: () => { tone(330, 0.18, 'triangle'); tone(220, 0.3, 'triangle', 0.18); },
        clear: () => [392, 523, 659, 784, 1047].forEach((f, i) => tone(f, 0.22, 'triangle', i * 0.11, 0, 0.09)),
        over: () => [392, 330, 262, 196].forEach((f, i) => tone(f, 0.3, 'triangle', i * 0.18, 0, 0.09))
    };
    root.OtterAudio = {
        unlock,
        play(name) {
            if (!ctx || !SOUNDS[name] || (root.MinigameMute && root.MinigameMute.isMuted())) return;
            SOUNDS[name]();
        }
    };
})(this);
