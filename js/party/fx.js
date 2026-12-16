/* 파티 도구 공용 효과: 효과음(WebAudio)·꽃가루·저장 */
(function (root) {
    'use strict';
    let audio = null;
    let muted = false;
    try { muted = localStorage.getItem('minigame.party.muted') === '1'; } catch {}
    function ctx() {
        if (!audio) {
            const AC = root.AudioContext || root.webkitAudioContext;
            if (!AC) return null;
            audio = new AC();
        }
        if (audio.state === 'suspended') audio.resume();
        return audio;
    }
    function tone(freq, dur = 0.08, type = 'square', vol = 0.06, delay = 0, slide = 0) {
        if (muted) return;
        const a = ctx(); if (!a) return;
        const t = a.currentTime + delay, osc = a.createOscillator(), gain = a.createGain();
        osc.type = type; osc.frequency.setValueAtTime(freq, t);
        if (slide) osc.frequency.linearRampToValueAtTime(freq + slide, t + dur);
        gain.gain.setValueAtTime(vol, t); gain.gain.exponentialRampToValueAtTime(0.0001, t + dur);
        osc.connect(gain).connect(a.destination); osc.start(t); osc.stop(t + dur + 0.02);
    }
    const sounds = {
        tick: () => tone(1400, 0.03, 'square', 0.035),
        step: () => tone(660, 0.05, 'triangle', 0.07),
        click: () => tone(880, 0.05, 'square', 0.04),
        drum: () => { for (let i = 0; i < 6; i++) tone(180 + i * 20, 0.06, 'triangle', 0.08, i * 0.07); },
        win: () => [523, 659, 784, 1046].forEach((f, i) => tone(f, i === 3 ? 0.5 : 0.14, 'triangle', 0.12, i * 0.12)),
        lose: () => { tone(392, 0.25, 'triangle', 0.1, 0, -80); tone(294, 0.45, 'triangle', 0.1, 0.25, -60); },
    };
    function play(name) { try { sounds[name] && sounds[name](); } catch {} }
    function setMuted(on) { muted = on; try { localStorage.setItem('minigame.party.muted', on ? '1' : '0'); } catch {} }
    function confetti(count = 140) {
        const c = document.createElement('canvas');
        c.className = 'party-confetti'; c.width = innerWidth; c.height = innerHeight;
        document.body.append(c);
        const g = c.getContext('2d'), colors = ['#ffd166', '#ef476f', '#06d6a0', '#4cc9f0', '#f8f9fa', '#b388ff'];
        const bits = Array.from({ length: count }, () => ({ x: innerWidth / 2 + (Math.random() - .5) * 200, y: innerHeight * .35, vx: (Math.random() - .5) * 16, vy: -Math.random() * 14 - 4, r: Math.random() * 6.28, vr: (Math.random() - .5) * .4, s: 5 + Math.random() * 6, c: colors[Math.floor(Math.random() * colors.length)] }));
        let frame = 0;
        (function loop() {
            g.clearRect(0, 0, c.width, c.height);
            for (const b of bits) {
                b.vy += .35; b.vx *= .99; b.x += b.vx; b.y += b.vy; b.r += b.vr;
                g.save(); g.translate(b.x, b.y); g.rotate(b.r); g.fillStyle = b.c; g.fillRect(-b.s / 2, -b.s / 4, b.s, b.s / 2); g.restore();
            }
            if (++frame < 160) requestAnimationFrame(loop); else c.remove();
        })();
    }
    function load(key, fallback) { try { const v = JSON.parse(localStorage.getItem(key)); return v ?? fallback; } catch { return fallback; } }
    function store(key, value) { try { localStorage.setItem(key, JSON.stringify(value)); } catch {} }
    function bindSoundButton(button) {
        const sync = () => { button.textContent = muted ? '🔇 소리 꺼짐' : '🔊 소리 켜짐'; button.setAttribute('aria-pressed', String(!muted)); };
        button.addEventListener('click', () => { setMuted(!muted); sync(); if (!muted) play('click'); });
        sync();
    }
    root.PartyFX = { play, confetti, load, store, bindSoundButton, isMuted: () => muted };
})(globalThis);
