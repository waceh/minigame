/* 최고 기록. 키는 minigame.witchlink.v1 */
(function (root) {
    'use strict';
    const KEY = 'minigame.witchlink.v1';
    const num = v => Number.isFinite(v) && v > 0 ? Math.floor(v) : 0;
    function parse(text) {
        const save = { bestScore: 0, bestTurn: 0, bestChain: 0, bossKills: 0 };
        try {
            const raw = JSON.parse(text);
            for (const k of Object.keys(save)) save[k] = num(raw[k]);
        } catch { /* 없거나 깨진 저장은 새로 시작 */ }
        return save;
    }
    function record(save, run) {
        const isBest = run.score > save.bestScore;
        save.bestScore = Math.max(save.bestScore, run.score);
        save.bestTurn = Math.max(save.bestTurn, run.turn);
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
    else root.WitchSave = api;
})(this);
