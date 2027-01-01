'use strict';
const assert = require('node:assert');
const test = require('node:test');
const Rules = require('./rules.js');
const { RULES } = require('./data.js');
const Save = require('./save.js');

const seeded = seed => () => (seed = (seed * 16807) % 2147483647) / 2147483647;
const empty = () => { const s = Rules.create(seeded(1)); s.enemies = []; s.items = []; return s; };
function play(s, angle) {
    const events = [];
    assert.ok(Rules.shoot(s, angle));
    for (let i = 0; i < 240 * 120 && s.flight; i++) events.push(...Rules.step(s));
    assert.strictEqual(s.flight, null, '밤송이가 모두 돌아와야 한다');
    return events;
}

test('시작: 첫 줄에 적과 밤톨이 있다', () => {
    const s = Rules.create(seeded(3));
    assert.ok(s.enemies.length >= 2 && s.enemies.every(e => e.row === 0 && e.hp >= 1));
    assert.strictEqual(s.items.filter(i => i.type === 'nut').length, 1);
    assert.strictEqual(s.balls, RULES.startBalls);
});
test('각도는 아래로 향하지 않게 잘린다', () => {
    const s = empty();
    assert.strictEqual(Rules.angleTo(s, 180, 270), RULES.minRise);
    assert.strictEqual(Rules.angleTo(s, 0, 270), Math.PI - RULES.minRise);
});
test('맞을 때마다 체력 1이 줄고 쓰러지면 점수', () => {
    const s = empty();
    const e = Rules.addFoe(s, 'mushroom', 2, 2, 100);
    s.x = 75;
    play(s, Math.PI / 2);
    assert.strictEqual(e.hp, 100 - RULES.startBalls);
    e.hp = 1;
    const events = play(s, Rules.angleTo(s, (e.col + .5) * RULES.cw, (e.row + .5) * RULES.ch));
    assert.ok(events.some(v => v.type === 'kill'));
    assert.strictEqual(s.kills, 1);
});
test('턴이 끝나면 한 줄 내려오고 새 줄이 생긴다', () => {
    const s = empty();
    const e = Rules.addFoe(s, 'mushroom', 0, 0, 999);
    play(s, Math.PI / 2);
    assert.strictEqual(e.row, 1);
    assert.strictEqual(s.turn, 2);
    assert.ok(s.enemies.some(x => x.row === 0));
});
test('땅에 닿으면 하트가 줄고, 대장이 닿으면 끝', () => {
    const s = empty();
    Rules.addFoe(s, 'mushroom', 0, RULES.rows - 1, 999);
    s.x = 170;
    play(s, Math.PI / 2);
    assert.strictEqual(s.lives, RULES.lives - 1);
    assert.ok(!s.over);
    s.enemies = [];
    s.items = [];
    Rules.addFoe(s, 'boss', 0, RULES.rows - 2, 999);
    s.x = 170;
    play(s, Math.PI / 2);
    assert.ok(s.over);
    assert.strictEqual(Rules.shoot(s, 1), false);
});
test('밤톨·폭죽·번개 아이템', () => {
    const s = empty();
    s.x = 75;
    s.items.push({ id: 900, type: 'nut', col: 2, row: 5, used: false }, { id: 901, type: 'bomb', col: 2, row: 3, used: false }, { id: 902, type: 'bolt', col: 2, row: 1, used: false });
    const near = Rules.addFoe(s, 'mushroom', 3, 3, 1);
    const line = Rules.addFoe(s, 'mushroom', 5, 1, 50);
    const events = play(s, Math.PI / 2);
    assert.strictEqual(s.balls, RULES.startBalls + 1);
    assert.ok(!s.enemies.includes(near), '폭죽이 옆 적을 터뜨린다');
    assert.ok(line.hp < 50, '번개가 같은 줄을 때린다');
    assert.ok(events.some(v => v.type === 'bomb'));
    assert.ok(!s.items.some(i => i.id >= 900), '쓴 아이템은 사라진다');
});
test('8턴마다 대장', () => {
    const s = empty();
    s.turn = RULES.bossEvery;
    Rules.spawnRow(s);
    const boss = s.enemies.find(e => e.type === 'boss');
    assert.ok(boss && boss.w === 2 && boss.hp === RULES.bossEvery * 6);
});
test('후반에는 체력이 더 빨리 는다', () => {
    assert.strictEqual(Rules.baseHp(10), 10);
    assert.ok(Rules.baseHp(40) >= 80);
});
test('거둬들이면 바로 다음 턴', () => {
    const s = empty();
    Rules.shoot(s, 1);
    Rules.step(s);
    Rules.recall(s);
    assert.strictEqual(s.flight, null);
    assert.strictEqual(s.turn, 2);
});
test('긴 자동 플레이: 겹침 없이 진행하다 끝난다', () => {
    for (let seed = 1; seed <= 15; seed++) {
        const s = Rules.create(seeded(seed)), aim = seeded(seed + 99);
        while (!s.over && s.turn < 200) {
            play(s, RULES.minRise + aim() * (Math.PI - 2 * RULES.minRise));
            const cells = new Set();
            for (const e of s.enemies) for (let r = 0; r < e.h; r++) for (let c = 0; c < e.w; c++) {
                const key = `${e.col + c},${e.row + r}`;
                assert.ok(!cells.has(key), `적 겹침 ${key} 턴 ${s.turn}`);
                cells.add(key);
            }
            assert.ok(s.enemies.every(e => e.col >= 0 && e.col + e.w <= RULES.cols && e.row + e.h <= RULES.rows));
        }
        assert.ok(s.over, '무작위 조준은 언젠가 끝난다');
    }
});
test('저장: 깨진 값은 버리고 최고 기록만 올린다', () => {
    assert.strictEqual(Save.parse('{oops').bestTurn, 0);
    const save = Save.parse(null);
    assert.ok(Save.record(save, { score: 50, turn: 4, bossKills: 1 }));
    assert.ok(!Save.record(save, { score: 10, turn: 2, bossKills: 0 }));
    assert.deepStrictEqual([save.bestScore, save.bestTurn, save.bossKills], [50, 4, 1]);
});
