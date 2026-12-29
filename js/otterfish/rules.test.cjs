const test = require('node:test');
const assert = require('node:assert/strict');
const R = require('./rules.js');
const Save = require('./save.js');
const { FISH, BOSSES, UPGRADES, RULES } = require('./data.js');

const seeded = (s = 1) => () => (s = (s * 16807) % 2147483647) / 2147483647;
const run = () => R.createRun(seeded(42));
const advance = (g, sec, holding = false, until) => {
    for (let t = 0; t < sec; t += 1 / 60) {
        R.step(g, 1 / 60, holding);
        if (until && g.state === until) return true;
    }
    return false;
};
// 버티면 손을 떼고 팽팽하면 쉬는 플레이
function reel(g) {
    for (let i = 0; i < 60 * 90 && g.state === 'reel'; i++) {
        R.step(g, 1 / 60, !g.surge && g.tension < R.maxTension(g) * 0.8);
    }
}
function hookAt(g, power) {
    g.power = power;
    R.press(g);
    assert.ok(advance(g, 20, false, 'bite'), 'bite');
    R.press(g);
    assert.equal(g.state, 'reel');
}

test('던지면 미끼가 줄고 입질까지 이어진다', () => {
    const g = run();
    advance(g, 0.4);
    assert.ok(g.power > 0.4 && g.power < 0.6);
    R.press(g);
    assert.equal(g.bait, RULES.baitPerNight - 1);
    assert.ok(advance(g, 20, false, 'bite'));
});

test('너무 일찍 또는 늦게 누르면 놓친다', () => {
    const g = run();
    R.press(g);
    advance(g, 1, false, 'wait');
    R.press(g);
    assert.equal(g.result.reason, 'early');
    R.press(g); // 결과 화면 잠금 시간에는 넘어가지 않는다
    assert.equal(g.state, 'result');
    advance(g, 1);
    R.press(g);
    R.press(g);
    advance(g, 20, false, 'bite');
    advance(g, 2);
    assert.equal(g.result.reason, 'late');
});

test('요령껏 감으면 낚고 동전이 오른다', () => {
    for (let seed = 1; seed <= 30; seed++) {
        const g = R.createRun(seeded(seed));
        hookAt(g, 0.9);
        reel(g);
        assert.equal(g.result.ok, true, `seed ${seed} ${g.result.reason}`);
        assert.equal(g.coins, g.result.value);
        assert.equal(g.score, g.coins);
    }
});

test('계속 감으면 줄이 끊어지고, 내버려 두면 달아난다', () => {
    let g = run();
    hookAt(g, 0.9);
    advance(g, 60, true, 'result');
    assert.equal(g.result.reason, 'snap');
    g = run();
    hookAt(g, 0.9);
    advance(g, 60, false, 'result');
    assert.equal(g.result.reason, 'escape');
});

test('거리에 따라 물고기가 다르고 대장의 밤에는 멀리서 대장이 온다', () => {
    const g = run();
    for (let i = 0; i < 300; i++) assert.ok(R.pickFish(g, 0.1).weights[0] > 0);
    g.night = 3;
    assert.equal(R.pickFish(g, 0.9), BOSSES[0]);
    assert.notEqual(R.pickFish(g, 0.3).boss, true);
    g.night = 6;
    assert.equal(R.pickFish(g, 0.9), BOSSES[1]);
    g.bossDone = true;
    assert.notEqual(R.pickFish(g, 0.9).boss, true);
});

test('대장도 요령껏 감으면 낚을 수 있다', () => {
    for (const night of [3, 6]) {
        let wins = 0;
        for (let seed = 1; seed <= 20; seed++) {
            const g = R.createRun(seeded(seed));
            g.night = night;
            hookAt(g, 0.9);
            reel(g);
            if (g.result.ok) wins++;
        }
        assert.ok(wins >= 14, `night ${night}: ${wins}/20`);
    }
});

test('밤이 갈수록 어려워진다', () => {
    const g = run();
    const [w, s, q] = [R.biteWindow(g), R.strength(g, FISH[1]), RULES.quota(1)];
    g.night = 5;
    assert.ok(R.biteWindow(g) < w && R.strength(g, FISH[1]) > s && RULES.quota(5) > q);
});

test('목표를 채우면 강화를 고르고, 못 채우면 끝난다', () => {
    let g = run();
    g.bait = 0; g.coins = g.quota; g.state = 'result'; g.t = 1;
    R.press(g);
    assert.equal(g.state, 'upgrade');
    assert.equal(new Set(g.offer).size, 3);
    assert.equal(R.choose(g, 'none'), false);
    assert.equal(R.choose(g, g.offer[0]), true);
    assert.equal(g.night, 2);
    assert.equal(g.coins, 0);
    assert.equal(g.bait, R.baitMax(g));
    g.bait = 0; g.state = 'result'; g.t = 1;
    R.press(g);
    assert.equal(g.state, 'over');
});

test('강화 효과', () => {
    const g = run();
    const before = [R.maxTension(g), R.reelSpeed(g), R.biteWindow(g), R.baitMax(g), R.fishValue(g, FISH[1])];
    for (const u of UPGRADES) g.upgrades[u.id] = 1;
    const after = [R.maxTension(g), R.reelSpeed(g), R.biteWindow(g), R.baitMax(g), R.fishValue(g, FISH[1])];
    after.forEach((v, i) => assert.ok(v > before[i]));
});

test('저장: 깨진 값은 새로 시작하고 최고 기록은 줄지 않는다', () => {
    for (const bad of [null, 'x', '{"bestScore":"9"}', 'null']) assert.equal(Save.parse(bad).bestScore, 0);
    const s = Save.parse('{"bestScore":100,"bestNight":3,"dex":{"eel":2}}');
    assert.equal(Save.record(s, 50, 1), false);
    assert.deepEqual([s.bestScore, s.bestNight, s.dex.eel], [100, 3, 2]);
    assert.equal(Save.record(s, 150, 4), true);
});
