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
        { id: 'boot', name: '낡은 장화', row: 6, value: 2, str: 0.5, weights: [8, 3, 5] },
        { id: 'jelly', name: '별사탕 해파리', row: 7, value: 30, str: 0.8, weights: [4, 12, 10] },
        { id: 'angler', name: '등불 아귀', row: 8, value: 60, str: 1.5, weights: [0, 4, 15] },
        // gift: 낚으면 그 밤의 미끼가 늘어난다
        { id: 'chest', name: '가라앉은 보물상자', row: 9, value: 40, str: 1.1, weights: [1, 3, 5], gift: 1 }
    ];
    // 세 번째 밤마다 나타나는 대장. row: bosses.png 의 줄
    const BOSSES = [
        { id: 'catking', name: '메기 임금님', row: 0, value: 150, str: 1.5, boss: true },
        { id: 'dragonkoi', name: '용수염 비단잉어', row: 1, value: 220, str: 1.65, boss: true },
        // surgeTime: 버티는 시간 배수
        { id: 'turtle', name: '달거북 할아범', row: 2, value: 300, str: 1.2, surgeTime: 1.4, boss: true }
    ];
    const UPGRADES = [
        { id: 'line', name: '질긴 낚싯줄', desc: '줄이 끊어지는 한계 +20' },
        { id: 'reel', name: '빠른 릴', desc: '감는 속도 +18%' },
        { id: 'float', name: '밝은 찌', desc: '입질 챔질 시간 +0.12초' },
        { id: 'bait', name: '넉넉한 미끼통', desc: '밤마다 미끼 +1' },
        { id: 'hook', name: '은 낚싯바늘', desc: '물고기 값 +15%' },
        { id: 'paw', name: '날쌘 앞발', desc: '완벽 챔질 시간 +0.07초' },
        { id: 'charm', name: '조개 부적', desc: '보물상자와 귀한 물고기가 더 자주' }
    ];
    // 둘째 밤부터 바뀌는 날씨. wait: 입질 대기 배수, str: 힘 배수, value: 값 배수
    const WEATHERS = [
        { id: 'clear', name: '맑음', desc: '잔잔한 달밤', wait: 1, str: 1, value: 1 },
        { id: 'rain', name: '비', desc: '입질이 빨라지고 물고기가 힘차요', wait: 0.55, str: 1.12, value: 1.1 },
        { id: 'fog', name: '안개', desc: '그림자가 안 보여요. 값 +25%', wait: 1, str: 1, value: 1.25, hide: true },
        { id: 'meteor', name: '별똥별', desc: '값 +50%, 대신 버티기가 잦아요', wait: 1, str: 1.05, value: 1.5, calm: 0.75 }
    ];
    const RULES = {
        baitPerNight: 6,
        bossEvery: 3,
        bossPower: 0.75, // 대장의 밤에 이 힘 이상으로 던지면 대장이 문다
        maxTension: 100,
        perfectWindow: 0.24, // 입질 뒤 이 시간 안에 채면 완벽 챔질
        perfectBonus: 0.2,
        streakBonus: 0.1, // 연속으로 낚을 때마다
        streakMax: 5,
        quota: n => 80 + 55 * (n - 1) + 8 * (n - 1) * (n - 1)
    };
    const data = { FISH, BOSSES, UPGRADES, WEATHERS, RULES };
    if (typeof module !== 'undefined') module.exports = data;
    else root.OtterData = data;
})(this);
