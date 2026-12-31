/* 판·연결·전투 규칙. 화면과 무관하며 난수는 주입한다. */
(function (root) {
    'use strict';
    const Data = typeof module !== 'undefined' ? require('./data.js') : root.WitchData;
    const { TILES, FOES, BOSSES, UPGRADES, WITCHES, RULES } = Data;
    const N = RULES.size;

    const inside = (r, c) => r >= 0 && r < N && c >= 0 && c < N;
    const adjacent = (a, b) => Math.max(Math.abs(a[0] - b[0]), Math.abs(a[1] - b[1])) === 1;
    const groupOf = t => TILES[t.type].group;

    function pick(rng, entries) {
        let total = entries.reduce((s, e) => s + e[1], 0), x = rng() * total;
        for (const [key, w] of entries) { x -= w; if (x < 0) return key; }
        return entries[entries.length - 1][0];
    }
    const foeCap = turn => Math.min(RULES.foeCapMax, RULES.foeCap + Math.floor(turn / RULES.foeCapStep));
    const countFoes = state => state.board.flat().filter(t => t && t.type === 'foe').length;

    function makeFoe(state, kind) {
        const f = FOES[kind];
        const hp = f.hp + Math.floor(state.turn / RULES.hpStep);
        return { id: state.nextId++, type: 'foe', foe: kind, hp, maxHp: hp, atk: f.atk + Math.floor(state.turn / RULES.atkStep), fresh: true };
    }
    function makeTile(state, foes) {
        const weights = Object.entries(RULES.weights).filter(([k]) => k !== 'foe' || foes < foeCap(state.turn));
        const type = pick(state.rng, weights);
        if (type !== 'foe') return { id: state.nextId++, type };
        const kinds = Object.entries(FOES).filter(([, f]) => state.turn >= f.from).map(([k, f]) => [k, f.weight]);
        return makeFoe(state, pick(state.rng, kinds));
    }

    function create(rng, witchId) {
        const witch = WITCHES.find(w => w.id === witchId) || WITCHES[0];
        const state = {
            rng: rng || Math.random, board: [], nextId: 1, turn: 0,
            hp: RULES.hp, maxHp: RULES.hp, armor: 0, armorMax: RULES.armorMax,
            baseAtk: RULES.baseAtk, starPower: RULES.starPower, healPer: RULES.healPer, armorPer: RULES.armorPer, gemPer: 1,
            witch: witch.id, charge: 0, chargeNeed: witch.need,
            gems: 0, gemNeed: RULES.gemNeed, level: 1, offer: null, upgrades: {},
            kills: 0, bossKills: 0, score: 0, bossCount: 0, nextBoss: RULES.firstBoss, over: false
        };
        Object.assign(state, witch.stats);
        state.maxHp = state.hp;
        for (let r = 0; r < N; r++) state.board.push(new Array(N).fill(null));
        let foes = 0;
        for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) {
            let t = makeTile(state, foes);
            // 시작 판: 괴물은 적게, 모두 자는 상태
            if (t.type === 'foe' && (foes >= 5 || r < 1)) t = { id: t.id, type: 'star' };
            if (t.type === 'foe') foes++;
            state.board[r][c] = t;
        }
        ensureMove(state);
        return state;
    }

    /* chain 에 cell 을 이어 붙일 수 있는가 */
    function canExtend(state, chain, cell) {
        const [r, c] = cell;
        if (!inside(r, c)) return false;
        if (!chain.length) return true;
        if (chain.some(p => p[0] === r && p[1] === c)) return false;
        const last = chain[chain.length - 1];
        return adjacent(last, cell) && groupOf(state.board[r][c]) === groupOf(state.board[last[0]][last[1]]);
    }
    function validChain(state, chain) {
        if (chain.length < RULES.minChain) return false;
        for (let i = 0; i < chain.length; i++) if (!canExtend(state, chain.slice(0, i), chain[i])) return false;
        return true;
    }
    function attackPower(state, chain) {
        const stars = chain.filter(([r, c]) => ['star', 'bomb'].includes(state.board[r][c].type)).length;
        return state.baseAtk + stars * state.starPower + (chain.length >= RULES.bigChain ? RULES.bigBonus : 0);
    }
    const damageTo = (tile, power) => Math.max(0, power - (tile.boss ? BOSSES[tile.boss.index].armor : 0));

    /* 연결에 든 별폭죽이 터지며 닿는 칸 (연결 밖의 칸만). 폭죽끼리는 이어서 터진다. */
    function blast(state, chain) {
        const seen = new Set(chain.map(([r, c]) => r * N + c)), out = [];
        const queue = chain.filter(([r, c]) => state.board[r][c].type === 'bomb');
        for (let i = 0; i < queue.length; i++) {
            const [y, x] = queue[i];
            for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) {
                const r = y + dy, c = x + dx;
                if (!inside(r, c) || seen.has(r * N + c)) continue;
                seen.add(r * N + c);
                out.push([r, c]);
                if (state.board[r][c].type === 'bomb') queue.push([r, c]);
            }
        }
        return out;
    }

    /* 연결을 미리 계산 (화면의 안내 문구용) */
    function preview(state, chain) {
        if (!chain.length) return null;
        const group = groupOf(state.board[chain[0][0]][chain[0][1]]);
        const n = chain.length, big = n >= RULES.bigChain;
        if (group === 'attack') {
            const power = attackPower(state, chain);
            const area = blast(state, chain);
            const kills = chain.concat(area).filter(([r, c]) => { const t = state.board[r][c]; return t.type === 'foe' && damageTo(t, power) >= t.hp; }).length;
            return { group, n, big, value: power, kills, area };
        }
        if (group === 'potion') return { group, n, big, value: n * state.healPer + (big ? n : 0) };
        if (group === 'shield') return { group, n, big, value: n * state.armorPer + (big ? 2 : 0) };
        return { group, n, big, value: Math.floor(n * state.gemPer) + (big ? 3 : 0) };
    }

    const newOut = info => ({ info, removed: [], hits: [], attackers: [], damage: 0, blocked: 0, boss: null, bossDead: false, skill: null, levelUp: false, loot: 0, blasts: [], moves: [] });
    function gainGems(state, n) { state.gems += n; state.score += n * 2; }

    /* 한 칸을 때리거나 줍는다. 사라졌으면 true */
    function strike(state, r, c, power, out) {
        const t = state.board[r][c];
        if (!t) return false;
        if (t.type === 'foe') {
            const dmg = damageTo(t, power);
            t.hp -= dmg;
            t.fresh = false;
            out.hits.push({ r, c, dmg, dead: t.hp <= 0 });
            if (t.hp > 0) return false;
            if (t.boss) { state.bossKills++; state.score += 150; out.boss = 'dead'; out.bossDead = true; }
            else {
                state.kills++; state.score += 10;
                const loot = FOES[t.foe].loot || 0;
                out.loot += loot;
                gainGems(state, loot);
            }
        }
        out.removed.push({ r, c, tile: t });
        state.board[r][c] = null;
        return true;
    }
    /* 연결 밖에서 휩쓸린 조각(폭죽·빗자루)의 효과 */
    function collect(state, from, out) {
        const count = type => out.removed.slice(from).filter(x => x.tile.type === type).length;
        state.hp = Math.min(state.maxHp, state.hp + count('potion') * state.healPer);
        state.armor = Math.min(state.armorMax, state.armor + count('shield') * state.armorPer);
        gainGems(state, Math.floor(count('gem') * state.gemPer));
    }
    function levelUp(state, out) {
        if (state.gems < state.gemNeed) return;
        state.gems -= state.gemNeed;
        state.gemNeed += RULES.gemStep;
        state.level++;
        state.offer = offer(state);
        out.levelUp = true;
    }

    /* 연결을 실행한다. 반환: 화면 연출에 쓸 사건 묶음, 불가능하면 null */
    function play(state, chain) {
        if (state.over || state.offer || !validChain(state, chain)) return null;
        const info = preview(state, chain);
        const out = newOut(info);
        const area = blast(state, chain);
        out.blasts = chain.concat(area).filter(([r, c]) => state.board[r][c].type === 'bomb');
        state.turn++;
        for (const [r, c] of chain) strike(state, r, c, info.value, out);
        const linked = out.removed.length;
        for (const [r, c] of area) strike(state, r, c, info.value, out);
        collect(state, linked, out);
        if (info.group === 'potion') state.hp = Math.min(state.maxHp, state.hp + info.value);
        if (info.group === 'shield') state.armor = Math.min(state.armorMax, state.armor + info.value);
        if (info.group === 'gem') gainGems(state, info.value);
        state.score += 1;
        state.charge = Math.min(state.chargeNeed, state.charge + out.removed.length);
        // 긴 연결은 끝낸 자리(비어 있지 않으면 그 앞 칸)에 별폭죽을 남긴다
        if (chain.length >= RULES.bombChain) {
            const spot = [...chain].reverse().find(([r, c]) => !state.board[r][c]);
            if (spot) { state.board[spot[0]][spot[1]] = { id: state.nextId++, type: 'bomb' }; out.bomb = spot; }
        }

        // 깨어 있는 괴물의 반격 (방패가 먼저 막는다. 유령은 방패를 지나간다)
        for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) {
            const t = state.board[r][c];
            if (!t || t.type !== 'foe') continue;
            if (t.fresh) { t.fresh = false; continue; }
            out.attackers.push({ r, c, id: t.id });
            const pierce = !t.boss && FOES[t.foe].pierce;
            const block = pierce ? 0 : Math.min(state.armor, t.atk);
            state.armor -= block;
            out.blocked += block;
            out.damage += t.atk - block;
        }
        state.hp -= out.damage;
        if (state.hp <= 0) { state.hp = 0; state.over = true; }

        out.moves = refill(state);
        if (!state.over) {
            out.skill = bossSkill(state);
            if (spawnBoss(state)) out.boss = 'spawn';
            ensureMove(state);
            levelUp(state, out);
        }
        return out;
    }

    const canCast = state => !state.over && !state.offer && state.charge >= state.chargeNeed;
    /* 마녀의 고유 기술. 턴이 지나지 않고 괴물도 반격하지 않는다. */
    function cast(state) {
        if (!canCast(state)) return null;
        state.charge = 0;
        const out = newOut({ group: 'cast', n: 0, value: 0 });
        if (state.witch === 'ruru') {
            for (let c = 0; c < N; c++) strike(state, N - 1, c, state.baseAtk + 3, out);
            collect(state, 0, out);
        } else if (state.witch === 'soda') {
            for (const t of state.board.flat()) if (t.type === 'foe') t.fresh = true;
            state.armor = Math.min(state.armorMax, state.armor + 4);
        } else {
            const cells = [];
            for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) if (!['foe', 'star', 'bomb'].includes(state.board[r][c].type)) cells.push([r, c]);
            out.changed = [];
            for (let i = 0; i < 4 && cells.length; i++) {
                const [r, c] = cells.splice(Math.floor(state.rng() * cells.length), 1)[0];
                state.board[r][c] = { id: state.nextId++, type: i ? 'star' : 'bomb' };
                out.changed.push([r, c]);
            }
        }
        out.moves = refill(state);
        ensureMove(state);
        levelUp(state, out);
        return out;
    }

    /* 빈칸을 위에서 내려 채운다. 반환: {id, from, to, c} */
    function refill(state) {
        const moves = [];
        let foes = countFoes(state);
        for (let c = 0; c < N; c++) {
            let to = N - 1;
            for (let r = N - 1; r >= 0; r--) {
                const t = state.board[r][c];
                if (!t) continue;
                if (r !== to) { state.board[to][c] = t; state.board[r][c] = null; moves.push({ id: t.id, c, from: r, to }); }
                to--;
            }
            for (let r = to; r >= 0; r--) {
                const t = makeTile(state, foes);
                if (t.type === 'foe') foes++;
                state.board[r][c] = t;
                moves.push({ id: t.id, c, from: r - to - 1, to: r });
            }
        }
        return moves;
    }

    const findBoss = state => {
        for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) if (state.board[r][c] && state.board[r][c].boss) return { r, c, tile: state.board[r][c] };
        return null;
    };
    function spawnBoss(state) {
        if (state.turn < state.nextBoss || findBoss(state)) return false;
        const index = state.bossCount % BOSSES.length, b = BOSSES[index];
        const round = Math.floor(state.bossCount / BOSSES.length);
        state.bossCount++;
        state.nextBoss = state.turn + RULES.bossGap;
        const c = Math.floor(state.rng() * N);
        const hp = b.hp + round * 24;
        state.board[0][c] = { id: state.nextId++, type: 'foe', foe: b.id, hp, maxHp: hp, atk: b.atk + round * 2, fresh: true, boss: { index, age: 0 } };
        return true;
    }
    function bossSkill(state) {
        const at = findBoss(state);
        if (!at) return null;
        const b = BOSSES[at.tile.boss.index];
        at.tile.boss.age++;
        if (!b.every || at.tile.boss.age % b.every) return null;
        const want = { toad: 'potion', octo: 'star', queen: 'shield' }[b.id];
        const cells = [];
        for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) if (state.board[r][c].type === want) cells.push([r, c]);
        const summon = { toad: 'slime', queen: 'ghost' }[b.id];
        const count = Math.min(cells.length, summon ? 1 : 2), changed = [];
        for (let i = 0; i < count; i++) {
            const [r, c] = cells.splice(Math.floor(state.rng() * cells.length), 1)[0];
            state.board[r][c] = summon ? makeFoe(state, summon) : { id: state.nextId++, type: 'gem' };
            changed.push([r, c]);
        }
        return changed.length ? { id: b.id, cells: changed } : null;
    }

    /* 같은 무리가 3칸 이상 이어진 곳이 있는가 (있으면 한붓 3칸이 반드시 가능) */
    function hasMove(state) {
        const seen = new Set();
        for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) {
            if (seen.has(r * N + c)) continue;
            const group = groupOf(state.board[r][c]), stack = [[r, c]];
            seen.add(r * N + c);
            let size = 0;
            while (stack.length) {
                const [y, x] = stack.pop();
                size++;
                for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) {
                    const ny = y + dy, nx = x + dx;
                    if (inside(ny, nx) && !seen.has(ny * N + nx) && groupOf(state.board[ny][nx]) === group) { seen.add(ny * N + nx); stack.push([ny, nx]); }
                }
            }
            if (size >= RULES.minChain) return true;
        }
        return false;
    }
    function ensureMove(state) {
        for (let i = 0; i < 50 && !hasMove(state); i++) {
            const flat = state.board.flat();
            for (let k = flat.length - 1; k > 0; k--) {
                const j = Math.floor(state.rng() * (k + 1));
                [flat[k], flat[j]] = [flat[j], flat[k]];
            }
            for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) state.board[r][c] = flat[r * N + c];
        }
        // 그래도 없으면 첫 줄 세 칸을 별로 바꾼다
        if (!hasMove(state)) for (let c = 0; c < 3; c++) if (!state.board[0][c].boss) state.board[0][c] = { id: state.nextId++, type: 'star' };
    }

    function offer(state) {
        const pool = UPGRADES.map(u => u.id);
        const out = [];
        while (out.length < 3) out.push(pool.splice(Math.floor(state.rng() * pool.length), 1)[0]);
        return out;
    }
    function choose(state, id) {
        if (!state.offer || !state.offer.includes(id)) return false;
        state.upgrades[id] = (state.upgrades[id] || 0) + 1;
        if (id === 'star') state.starPower++;
        if (id === 'base') state.baseAtk++;
        if (id === 'hat') { state.maxHp += 10; state.hp = Math.min(state.maxHp, state.hp + 15); }
        if (id === 'brew') state.healPer++;
        if (id === 'cloak') { state.armorPer++; state.armorMax += 5; }
        if (id === 'loupe') state.gemPer += 0.5;
        state.offer = null;
        return true;
    }

    const api = { create, blast, cast, canCast, canExtend, validChain, preview, play, choose, hasMove, findBoss, spawnBoss, foeCap, groupOf };
    if (typeof module !== 'undefined') module.exports = api;
    else root.WitchRules = api;
})(this);
