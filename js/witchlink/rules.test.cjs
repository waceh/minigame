const test = require('node:test');
const assert = require('node:assert');
const R = require('./rules.js');
const D = require('./data.js');
const Save = require('./save.js');

const seeded = seed => () => (seed = (seed * 48271) % 2147483647) / 2147483647;
/* 문자 지도로 판을 만든다: S별 P물약 D방패 G보석 F젤리(깨어 있음) */
function board(rows, seed = 5) {
    const s = R.create(seeded(seed));
    const type = { S: 'star', P: 'potion', D: 'shield', G: 'gem' };
    rows.forEach((row, r) => [...row].forEach((ch, c) => {
        s.board[r][c] = ch === 'F' ? { id: 1000 + r * 6 + c, type: 'foe', foe: 'slime', hp: 2, maxHp: 2, atk: 1, fresh: false } : { id: 1000 + r * 6 + c, type: type[ch] };
    }));
    return s;
}
const plain = ['PDGPDG', 'DGPDGP', 'GPDGPD', 'PDGPDG', 'DGPDGP', 'GPDGPD'];
const withRows = map => plain.map((row, i) => map[i] || row);

test('시작 판은 빈칸이 없고 움직일 수 있다', () => {
    for (let seed = 1; seed < 40; seed++) {
        const s = R.create(seeded(seed * 991));
        assert.equal(s.board.flat().filter(Boolean).length, 36);
        assert.ok(R.hasMove(s));
        assert.ok(s.board[0].every(t => t.type !== 'foe'));
    }
});

test('별과 괴물은 함께, 대각선으로도 이어진다', () => {
    const s = board(withRows({ 0: 'SFPPDG', 1: 'PGFDGP' }));
    assert.ok(R.validChain(s, [[0, 0], [0, 1], [1, 2]]));
    assert.ok(!R.validChain(s, [[0, 0], [0, 1]]), '3칸 미만');
    assert.ok(!R.validChain(s, [[0, 0], [0, 1], [0, 2]]), '다른 무리');
    assert.ok(!R.validChain(s, [[0, 0], [0, 1], [0, 0]]), '같은 칸 반복');
});

test('공격력은 기본 + 별이며 약한 괴물은 사라진다', () => {
    const s = board(withRows({ 0: 'SFFPDG' }));
    const out = R.play(s, [[0, 0], [0, 1], [0, 2]]);
    assert.equal(out.info.value, 2);
    assert.equal(s.kills, 2);
    assert.equal(out.damage, 0);
    assert.equal(s.turn, 1);
    assert.equal(s.board.flat().filter(Boolean).length, 36);
});

test('살아남은 깨어 있는 괴물은 반격하고 방패가 먼저 막는다', () => {
    const s = board(withRows({ 5: 'PPPGFF' }));
    s.armor = 1;
    s.hp = 30;
    const out = R.play(s, [[5, 0], [5, 1], [5, 2]]);
    assert.equal(out.blocked, 1);
    assert.equal(out.damage, 1);
    assert.equal(s.hp, 35, '30 + 회복 6 - 반격 1');
});

test('자는 괴물은 한 턴 쉬고, 유령은 방패를 지나간다', () => {
    const s = board(withRows({ 5: 'PPPGFG' }));
    s.board[5][4].fresh = true;
    assert.equal(R.play(s, [[5, 0], [5, 1], [5, 2]]).damage, 0);
    assert.equal(s.board[5][4].fresh, false);
    const g = board(withRows({ 5: 'PPPGFG' }));
    g.board[5][4].foe = 'ghost';
    g.armor = 5;
    const out = R.play(g, [[5, 0], [5, 1], [5, 2]]);
    assert.equal(out.damage, 1);
    assert.equal(g.armor, 5);
});

test('회복·방어는 한도를 넘지 않고 6칸부터 보너스', () => {
    const s = board(withRows({ 0: 'PPPPPP' }));
    s.hp = 5;
    const out = R.play(s, [0, 1, 2, 3, 4, 5].map(c => [0, c]));
    assert.equal(out.info.value, 18);
    assert.equal(s.hp, 23);
    const d = board(withRows({ 0: 'DDDDDD' }));
    d.armor = 8;
    R.play(d, [0, 1, 2, 3, 4, 5].map(c => [0, c]));
    assert.equal(d.armor, D.RULES.armorMax);
});

test('보석을 모으면 강화 3개 중 하나를 고른다', () => {
    const s = board(withRows({ 0: 'GGGPDG' }));
    s.gems = 8;
    const out = R.play(s, [[0, 0], [0, 1], [0, 2]]);
    assert.ok(out.levelUp);
    assert.equal(s.gems, 1);
    assert.equal(new Set(s.offer).size, 3);
    assert.equal(R.play(s, [[0, 0], [0, 1], [0, 2]]), null, '고르기 전에는 진행 불가');
    assert.ok(!R.choose(s, 'nothing'));
    assert.ok(R.choose(s, s.offer[0]));
    assert.equal(s.offer, null);
    assert.equal(s.level, 2);
});

test('대장은 정해진 턴에 나오고 갑옷이 피해를 줄인다', () => {
    const s = board(plain);
    s.turn = D.RULES.firstBoss;
    s.bossCount = 1;
    assert.ok(R.spawnBoss(s));
    const at = R.findBoss(s);
    assert.equal(at.tile.foe, 'pumpkin');
    s.board = board(withRows({ 0: 'SSPPDG' })).board;
    s.board[0][2] = at.tile;
    at.tile.fresh = true;
    const hp = at.tile.hp;
    R.play(s, [[0, 0], [0, 1], [0, 2]]);
    assert.equal(at.tile.hp, hp - 1, '공격 3 - 갑옷 2');
    assert.ok(!R.spawnBoss(s), '대장은 한 번에 하나');
});

test('체력이 0이 되면 끝', () => {
    const s = board(withRows({ 5: 'GGGPFF' }));
    s.hp = 2;
    R.play(s, [[5, 0], [5, 1], [5, 2]]);
    assert.ok(s.over);
    assert.equal(s.hp, 0);
    assert.equal(R.play(s, [[0, 0], [0, 1], [0, 2]]), null);
});

test('괴물은 턴이 갈수록 강해지고 수에는 한도가 있다', () => {
    assert.ok(R.foeCap(100) > R.foeCap(0));
    assert.equal(R.foeCap(10000), D.RULES.foeCapMax);
});

test('긴 판을 돌려도 규칙이 깨지지 않는다', () => {
    for (let seed = 1; seed <= 15; seed++) {
        const s = R.create(seeded(seed * 313));
        while (!s.over && s.turn < 200) {
            s.hp = s.maxHp;
            let found = null;
            for (let r = 0; r < 6 && !found; r++) for (let c = 0; c < 6 && !found; c++) {
                const walk = ch => {
                    if (ch.length >= 3) return ch;
                    const [y, x] = ch[ch.length - 1];
                    for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) {
                        if (!R.canExtend(s, ch, [y + dy, x + dx])) continue;
                        const res = walk([...ch, [y + dy, x + dx]]);
                        if (res) return res;
                    }
                    return null;
                };
                found = walk([[r, c]]);
            }
            assert.ok(found, '둘 곳이 없음');
            assert.ok(R.play(s, found));
            assert.equal(s.board.flat().filter(Boolean).length, 36);
            if (s.offer) R.choose(s, s.offer[0]);
        }
        assert.ok(s.bossCount > 0);
    }
});

test('저장은 깨져도 새로 시작하고 최고 기록을 지킨다', () => {
    assert.equal(Save.parse('{oops').bestScore, 0);
    const save = Save.parse('{"bestScore":100,"bestTurn":30}');
    assert.equal(Save.record(save, { score: 50, turn: 40 }), false);
    assert.equal(save.bestScore, 100);
    assert.equal(save.bestTurn, 40);
});
