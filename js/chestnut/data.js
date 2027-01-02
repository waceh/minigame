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
            bossEvery: 8, lateTurn: 20, lateGrowth: 0.05,
            perkEvery: 5, perkFirst: 4,   // 4턴, 9턴, 14턴… 에 재주 고르기
            maxHearts: 5
        },
        // from: 처음 나오는 턴, weight: 나올 비중, hp: 기본 체력 배수
        FOES: {
            mushroom: { name: '독버섯', row: 0, from: 1, weight: 6, hp: 1, score: 10 },
            snail: { name: '달팽이', row: 1, from: 3, weight: 2, hp: 1.8, score: 20 },
            wasp: { name: '말벌', row: 2, from: 5, weight: 2, hp: 0.8, score: 20 },
            stump: { name: '그루터기', row: 3, from: 10, weight: 1.5, hp: 2.6, score: 35 },
            // armor: 아래에서 맞으면 튕겨 낸다
            beetle: { name: '장수풍뎅이', row: 4, from: 6, weight: 2, hp: 1, score: 30, armor: true }
        },
        // 8턴마다 차례로 나온다. summon: 두 턴마다 불러내는 적
        BOSSES: [
            { kind: 'spore', name: '포자 임금', row: 0, hp: 6, score: 300, summon: 'mushroom' },
            { kind: 'queen', name: '여왕벌', row: 1, hp: 5, score: 400, summon: 'wasp', moves: true },
            { kind: 'elder', name: '고목 할아범', row: 2, hp: 5, score: 500, summon: 'stump', armor: true }
        ],
        // max: 겹쳐 고를 수 있는 횟수, icon: perks.png 칸
        PERKS: {
            fire: { name: '불밤송이', icon: 0, max: 3, desc: '처음 던지는 3개씩이 2배로 아파요' },
            pierce: { name: '뾰족 가시', icon: 1, max: 3, desc: '처음 2개씩이 첫 적을 뚫고 가요' },
            bank: { name: '벽 튕기기', icon: 2, max: 2, desc: '옆벽에 튕긴 뒤 첫 타격 +1' },
            more: { name: '밤송이 주머니', icon: 3, max: 99, desc: '밤송이 +3' },
            heart: { name: '도토리 수프', icon: 4, max: 99, desc: '하트 +1 (최대 5칸)' },
            guard: { name: '덤불 울타리', icon: 5, max: 99, desc: '마을에 닿는 적을 한 번 막아요' },
            lucky: { name: '밤톨 행운', icon: 6, max: 2, desc: '밤톨이 하나 더 나올 때가 많아져요' }
        },
        ITEMS: { nut: 0, bomb: 1, bolt: 2 }
    };
    if (typeof module !== 'undefined') module.exports = data;
    else root.ChestnutData = data;
})(this);
