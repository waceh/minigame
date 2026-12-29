/* 수달의 달빛 낚시 — 물고기·강화·밤 목표 데이터. 업그레이드는 주로 이 파일을 늘린다. */
(function (root) {
    'use strict';
    // row: img/otterfish/fish.png 의 줄. str: 줄을 당기는 힘. weights: [가까움, 중간, 멀리]
    const FISH = [
        { id: 'minnow', name: '은빛 송사리', row: 0, value: 9, str: 0.7, weights: [50, 18, 5] },
        { id: 'crucian', name: '통통 붕어', row: 1, value: 16, str: 1.0, weights: [28, 30, 14] },
        { id: 'goldfish', name: '비단 금붕어', row: 2, value: 24, str: 0.95, weights: [12, 20, 14] },
        { id: 'puffer', name: '삐진 복어', row: 3, value: 33, str: 1.25, weights: [2, 18, 24] },
        { id: 'eel', name: '미끌 장어', row: 4, value: 44, str: 1.45, weights: [0, 8, 26] },
        { id: 'mooncarp', name: '초승달 잉어', row: 5, value: 80, str: 1.6, weights: [0, 3, 12] },
        { id: 'boot', name: '낡은 장화', row: 6, value: 2, str: 0.5, weights: [8, 3, 5] }
    ];
    // 세 번째 밤마다 나타나는 대장. row: bosses.png 의 줄
    const BOSSES = [
        { id: 'catking', name: '메기 임금님', row: 0, value: 150, str: 1.5, boss: true },
        { id: 'dragonkoi', name: '용수염 비단잉어', row: 1, value: 220, str: 1.65, boss: true }
    ];
    const UPGRADES = [
        { id: 'line', name: '질긴 낚싯줄', desc: '줄이 끊어지는 한계 +20' },
        { id: 'reel', name: '빠른 릴', desc: '감는 속도 +18%' },
        { id: 'float', name: '밝은 찌', desc: '입질 챔질 시간 +0.12초' },
        { id: 'bait', name: '넉넉한 미끼통', desc: '밤마다 미끼 +1' },
        { id: 'hook', name: '은 낚싯바늘', desc: '물고기 값 +15%' }
    ];
    const RULES = {
        baitPerNight: 6,
        bossEvery: 3,
        bossPower: 0.75, // 대장의 밤에 이 힘 이상으로 던지면 대장이 문다
        maxTension: 100,
        quota: n => 80 + 55 * (n - 1) + 8 * (n - 1) * (n - 1)
    };
    const data = { FISH, BOSSES, UPGRADES, RULES };
    if (typeof module !== 'undefined') module.exports = data;
    else root.OtterData = data;
})(this);
