/* 최고 기록과 도감. 키는 minigame.otterfish.v1 */
(function (root) {
    'use strict';
    const KEY = 'minigame.otterfish.v1';
    const num = v => Number.isFinite(v) && v > 0 ? Math.floor(v) : 0;
    function parse(text) {
        const save = { bestScore: 0, bestNight: 0, bestStreak: 0, dex: {} };
        try {
            const raw = JSON.parse(text);
            save.bestScore = num(raw.bestScore);
            save.bestNight = num(raw.bestNight);
            save.bestStreak = num(raw.bestStreak);
            for (const [id, n] of Object.entries(raw.dex || {})) if (num(n)) save.dex[id] = num(n);
        } catch { /* 없거나 깨진 저장은 새로 시작 */ }
        return save;
    }
    function record(save, score, night) {
        const isBest = score > save.bestScore;
        save.bestScore = Math.max(save.bestScore, score);
        save.bestNight = Math.max(save.bestNight, night);
        return isBest;
    }
    function load() {
        try { return parse(root.localStorage.getItem(KEY)); } catch { return parse(null); }
    }
    function store(save) {
        try { root.localStorage.setItem(KEY, JSON.stringify(save)); } catch { /* 저장이 막힌 브라우저 */ }
    }
    const api = { KEY, parse, record, load, store };
    if (typeof module !== 'undefined') module.exports = api;
    else root.OtterSave = api;
})(this);
