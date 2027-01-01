/* 밤송이 수비대 — 적·아이템·규칙 수치 */
(function (root) {
    'use strict';
    const data = {
        RULES: {
            cols: 6, rows: 8, cw: 30, ch: 28, width: 180,
            floor: 240,        // 밤송이가 땅에 닿는 높이
            radius: 3, speed: 330, gap: 0.07, step: 1 / 240,
            startBalls: 4, lives: 3,
            minRise: 0.14,     // 가장 낮게 던질 수 있는 각도(라디안)
            bossEvery: 8, lateTurn: 20, lateGrowth: 0.05
        },
        // from: 처음 나오는 턴, weight: 나올 비중, hp: 기본 체력 배수
        FOES: {
            mushroom: { name: '독버섯', row: 0, from: 1, weight: 6, hp: 1, score: 10 },
            snail: { name: '달팽이', row: 1, from: 3, weight: 2, hp: 1.8, score: 20 },
            wasp: { name: '말벌', row: 2, from: 5, weight: 2, hp: 0.8, score: 20 },
            stump: { name: '그루터기', row: 3, from: 10, weight: 1.5, hp: 2.6, score: 35 }
        },
        BOSS: { name: '포자 임금', hp: 6, score: 300 },
        ITEMS: { nut: 0, bomb: 1, bolt: 2 }
    };
    if (typeof module !== 'undefined') module.exports = data;
    else root.ChestnutData = data;
})(this);
