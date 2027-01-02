/* 밤송이 수비대 — 화면과 분리한 규칙과 물리. 고정 시간 간격으로만 움직인다. */
(function (root) {
    'use strict';
    const { RULES, FOES, BOSSES, PERKS } = typeof module !== 'undefined' ? require('./data.js') : root.ChestnutData;
    const { cols: N, rows: ROWS, cw: CW, ch: CH, radius: RAD } = RULES;

    const pick = (s, n) => Math.floor(s.rng() * n);
    const center = o => ({ x: (o.col + (o.w || 1) / 2) * CW, y: (o.row + (o.h || 1) / 2) * CH });
    const box = e => ({ x0: e.col * CW + 2, y0: e.row * CH + 2, x1: (e.col + e.w) * CW - 2, y1: (e.row + e.h) * CH - 2 });

    /* 20턴 뒤로는 체력이 더 가파르게 늘어 언젠가는 끝난다 */
    function baseHp(turn) {
        return Math.max(1, Math.round(turn * (1 + Math.max(0, turn - RULES.lateTurn) * RULES.lateGrowth)));
    }
    const occupied = (s, col, row) => s.enemies.some(e => col >= e.col && col < e.col + e.w && row >= e.row && row < e.row + e.h) ||
        s.items.some(i => i.col === col && i.row === row);

    const bossFor = turn => BOSSES[(Math.max(1, Math.floor(turn / RULES.bossEvery)) - 1) % BOSSES.length];
    const bossInfo = e => BOSSES.find(b => b.kind === e.kind) || BOSSES[0];
    const armored = e => e.type === 'boss' ? !!bossInfo(e).armor : !!FOES[e.type].armor;
    function addFoe(s, type, col, row, hp, kind) {
        const boss = type === 'boss';
        const e = { id: ++s.nextId, type, col, row, w: boss ? 2 : 1, h: boss ? 2 : 1, hp, max: hp, hit: 0 };
        if (boss) e.kind = kind || 'spore';
        s.enemies.push(e);
        return e;
    }
    function chooseType(s) {
        const open = Object.keys(FOES).filter(k => FOES[k].from <= s.turn);
        let roll = s.rng() * open.reduce((sum, k) => sum + FOES[k].weight, 0);
        return open.find(k => (roll -= FOES[k].weight) < 0) || open[0];
    }
    /* 맨 윗줄에 새 적과 아이템을 놓는다 */
    function spawnRow(s) {
        const events = [];
        if (s.turn % RULES.bossEvery === 0) {
            const col = pick(s, N - 1);
            // 대장이 설 자리에 있던 것은 비켜난다 (벌점 없음)
            const inside = o => o.col >= col && o.col < col + 2 && o.row < 2;
            s.enemies = s.enemies.filter(e => !inside(e));
            s.items = s.items.filter(i => !inside(i));
            const b = bossFor(s.turn);
            addFoe(s, 'boss', col, 0, baseHp(s.turn) * b.hp, b.kind);
            events.push({ type: 'boss', kind: b.kind });
        }
        const free = [];
        for (let c = 0; c < N; c++) if (!occupied(s, c, 0)) free.push(c);
        for (let i = free.length - 1; i > 0; i--) { const j = pick(s, i + 1); [free[i], free[j]] = [free[j], free[i]]; }
        if (free.length) s.items.push({ id: ++s.nextId, type: 'nut', col: free.pop(), row: 0, used: false });
        if (free.length && s.perks.lucky && s.rng() < 0.35 * s.perks.lucky) s.items.push({ id: ++s.nextId, type: 'nut', col: free.pop(), row: 0, used: false });
        if (free.length && s.turn > 2 && s.rng() < 0.22) s.items.push({ id: ++s.nextId, type: s.rng() < 0.5 ? 'bomb' : 'bolt', col: free.pop(), row: 0, used: false });
        const want = 2 + pick(s, 2) + (s.turn >= 6 ? 1 : 0);
        for (let i = 0; i < want && free.length; i++) {
            const type = chooseType(s);
            const strong = s.turn >= 10 && s.rng() < 0.12 ? 2 : 1;
            addFoe(s, type, free.pop(), 0, Math.max(1, Math.round(baseHp(s.turn) * FOES[type].hp * strong)));
        }
        return events;
    }
    function create(rng = Math.random) {
        const s = { rng, turn: 1, lives: RULES.lives, balls: RULES.startBalls, score: 0, kills: 0, bossKills: 0, x: RULES.width / 2, nextId: 0, enemies: [], items: [], flight: null, over: false, maxLives: RULES.lives, guards: 0, perks: {}, picks: 0, offer: null };
        spawnRow(s);
        return s;
    }

    /* 각도: 0 = 오른쪽, PI/2 = 위 */
    const clampAngle = a => Math.min(Math.PI - RULES.minRise, Math.max(RULES.minRise, a));
    function angleTo(s, x, y) {
        const a = Math.atan2(RULES.floor - y, x - s.x);
        return clampAngle(a < -Math.PI / 2 ? Math.PI : a);
    }
    function shoot(s, angle) {
        if (s.over || s.flight || s.offer) return false;
        const a = clampAngle(angle);
        s.flight = { vx: Math.cos(a) * RULES.speed, vy: -Math.sin(a) * RULES.speed, left: s.balls, wait: 0, thrown: 0, shots: [], next: null, sx: s.x };
        return true;
    }

    function damage(s, e, amount, events) {
        if (e.hp <= 0) return;
        e.hp -= amount;
        e.hit = 0.1;
        if (e.hp > 0) { events.push({ type: 'hit', id: e.id, ...center(e) }); return; }
        s.enemies.splice(s.enemies.indexOf(e), 1);
        const boss = e.type === 'boss';
        s.kills++;
        const score = boss ? bossInfo(e).score : FOES[e.type].score;
        if (boss) { s.bossKills++; s.picks++; s.lives = Math.min(s.maxLives, s.lives + 1); }
        s.score += score;
        events.push({ type: 'kill', foe: e.type, kind: e.kind, score, ...center(e) });
    }
    function touchItem(s, b, item, events) {
        const p = center(item);
        const near = Math.hypot(b.x - p.x, b.y - p.y) < 9 + RAD;
        if (!near) { b.inside.delete(item.id); return; }
        if (b.inside.has(item.id)) return;
        b.inside.add(item.id);
        if (item.type === 'bolt') {
            item.used = true;
            events.push({ type: 'bolt', y: p.y });
            for (const e of [...s.enemies]) if (item.row >= e.row && item.row < e.row + e.h) damage(s, e, 1, events);
            return;
        }
        s.items.splice(s.items.indexOf(item), 1);
        if (item.type === 'nut') { s.balls++; events.push({ type: 'nut', ...p }); return; }
        events.push({ type: 'bomb', ...p });
        const power = baseHp(s.turn);
        for (const e of [...s.enemies]) {
            if (e.col <= item.col + 1 && e.col + e.w > item.col - 1 && e.row <= item.row + 1 && e.row + e.h > item.row - 1) damage(s, e, power, events);
        }
    }
    function hit(s, b, e, events) {
        damage(s, e, (b.fire ? 2 : 1) + (b.charge || 0), events);
        b.charge = 0;
    }
    function moveBall(s, b, dt, events) {
        b.x += b.vx * dt;
        b.y += b.vy * dt;
        if (b.x < RAD) { b.x = RAD; b.vx = Math.abs(b.vx); b.charge = s.perks.bank || 0; }
        if (b.x > RULES.width - RAD) { b.x = RULES.width - RAD; b.vx = -Math.abs(b.vx); b.charge = s.perks.bank || 0; }
        if (b.y < RAD) { b.y = RAD; b.vy = Math.abs(b.vy); }
        for (const e of s.enemies) {
            const r = box(e);
            const dx = b.x - Math.max(r.x0, Math.min(r.x1, b.x)), dy = b.y - Math.max(r.y0, Math.min(r.y1, b.y));
            if (dx * dx + dy * dy >= RAD * RAD) continue;
            // 덜 파고든 축으로 튕겨 낸다
            if (b.passed === e.id) continue;
            if (b.pierce) {   // 처음 만난 적 하나는 튕기지 않고 때리며 지나간다
                b.pierce = false;
                b.passed = e.id;
                hit(s, b, e, events);
                continue;
            }
            const px = b.vx > 0 ? b.x + RAD - r.x0 : r.x1 - (b.x - RAD);
            const py = b.vy > 0 ? b.y + RAD - r.y0 : r.y1 - (b.y - RAD);
            let below = false;
            if (px < py) { b.x += b.vx > 0 ? -px : px; b.vx = -b.vx; }
            else { below = b.vy < 0; b.y += b.vy > 0 ? -py : py; b.vy = -b.vy; }
            if (below && armored(e)) events.push({ type: 'clank', x: b.x, y: r.y1 });
            else hit(s, b, e, events);
            break;
        }
        for (const item of [...s.items]) touchItem(s, b, item, events);
    }

    /* 고정 간격 한 번. 일어난 일을 events 로 돌려준다. */
    function step(s, dt = RULES.step) {
        const events = [];
        const f = s.flight;
        if (!f || s.over) return events;
        f.wait -= dt;
        if (f.left > 0 && f.wait <= 0) {
            f.left--;
            f.wait += RULES.gap;
            const n = f.thrown++;
            f.shots.push({ x: f.sx, y: RULES.floor - RAD, vx: f.vx, vy: f.vy, inside: new Set(), passed: 0, charge: 0,
                fire: n < 3 * (s.perks.fire || 0), pierce: n < 2 * (s.perks.pierce || 0) });
            events.push({ type: 'throw' });
        }
        for (let i = f.shots.length - 1; i >= 0; i--) {
            const b = f.shots[i];
            moveBall(s, b, dt, events);
            if (b.vy > 0 && b.y >= RULES.floor - RAD) {
                if (f.next === null) f.next = Math.max(10, Math.min(RULES.width - 10, b.x));
                f.shots.splice(i, 1);
            }
        }
        if (!f.left && !f.shots.length) events.push(...endTurn(s));
        return events;
    }
    /* 날아다니는 밤송이를 모두 거둬들이고 턴을 끝낸다 */
    function recall(s) {
        if (!s.flight || s.over) return [];
        return endTurn(s);
    }

    function endTurn(s) {
        const events = [{ type: 'turn' }];
        if (s.flight && s.flight.next !== null) s.x = s.flight.next;
        s.flight = null;
        s.items = s.items.filter(i => !i.used);
        // 말벌과 여왕벌은 내려오기 전에 옆 빈칸으로 비킨다
        for (const e of s.enemies) {
            if (e.type !== 'wasp' && !(e.type === 'boss' && bossInfo(e).moves)) continue;
            const side = s.rng() < 0.5 ? -1 : 1;
            const dir = [side, -side].find(d => {
                const c = d < 0 ? e.col - 1 : e.col + e.w;
                return c >= 0 && c < N && Array.from({ length: e.h }, (_, r) => r).every(r => !occupied(s, c, e.row + r));
            });
            if (dir !== undefined) e.col += dir;
        }
        for (const e of s.enemies) e.row++;
        for (const i of s.items) i.row++;
        // 땅에 닿은 적은 공격하고 사라진다. 대장이 닿으면 끝.
        for (const e of [...s.enemies]) {
            if (e.row + e.h <= ROWS) continue;
            s.enemies.splice(s.enemies.indexOf(e), 1);
            const blocked = e.type !== 'boss' && s.guards > 0;
            if (blocked) s.guards--;
            else s.lives = e.type === 'boss' ? 0 : s.lives - 1;
            events.push({ type: blocked ? 'guard' : 'hurt', ...center({ col: e.col, row: ROWS - 1, w: e.w }) });
        }
        // 떨어뜨린 밤톨은 주워 준다
        for (const i of [...s.items]) {
            if (i.row < ROWS) continue;
            s.items.splice(s.items.indexOf(i), 1);
            if (i.type === 'nut') s.balls++;
        }
        if (s.lives <= 0) {
            s.lives = 0;
            s.over = true;
            events.push({ type: 'over' });
            return events;
        }
        // 대장은 옆 빈칸에 부하를 불러낸다
        for (const e of [...s.enemies]) {
            if (e.type !== 'boss' || s.turn % 2) continue;
            const col = [e.col - 1, e.col + 2].find(c => c >= 0 && c < N && !occupied(s, c, e.row + 1));
            if (col !== undefined) {
                const type = bossInfo(e).summon;
                addFoe(s, type, col, e.row + 1, Math.max(1, Math.round(baseHp(s.turn) * FOES[type].hp)));
            }
        }
        s.turn++;
        s.score += 5;
        events.push(...spawnRow(s));
        if (s.turn >= RULES.perkFirst && (s.turn - RULES.perkFirst) % RULES.perkEvery === 0) s.picks++;
        if (s.picks > 0) offer(s, events);
        return events;
    }
    /* 아직 더 고를 수 있는 재주 중에서 세 개 */
    function offer(s, events) {
        const open = Object.keys(PERKS).filter(k => (s.perks[k] || 0) < PERKS[k].max &&
            !(k === 'heart' && s.lives >= RULES.maxHearts));
        for (let i = open.length - 1; i > 0; i--) { const j = pick(s, i + 1); [open[i], open[j]] = [open[j], open[i]]; }
        s.offer = open.slice(0, 3);
        events.push({ type: 'offer' });
    }
    function choose(s, id) {
        if (s.over || !s.offer || !s.offer.includes(id)) return false;
        s.perks[id] = (s.perks[id] || 0) + 1;
        if (id === 'more') s.balls += 3;
        if (id === 'guard') s.guards++;
        if (id === 'heart') {
            if (s.lives >= s.maxLives) s.maxLives = Math.min(RULES.maxHearts, s.maxLives + 1);
            s.lives = Math.min(s.maxLives, s.lives + 1);
        }
        s.offer = null;
        s.picks--;
        if (s.picks > 0) offer(s, []);
        return true;
    }

    /* 조준선: 첫 벽 반사까지의 점들 (적에 닿으면 멈춤) */
    function aimPath(s, angle, length = 190) {
        const a = clampAngle(angle);
        let x = s.x, y = RULES.floor - RAD, vx = Math.cos(a), vy = -Math.sin(a), bounced = 0;
        const points = [];
        for (let d = 1; d <= length; d++) {
            x += vx; y += vy;
            if (x < RAD || x > RULES.width - RAD) { vx = -vx; x += vx * 2; bounced++; }
            if (y < RAD) { vy = -vy; y += vy * 2; bounced++; }
            if (bounced > 1) break;
            if (d % 9 === 0) points.push([x, y]);
            if (s.enemies.some(e => { const r = box(e); return x > r.x0 - RAD && x < r.x1 + RAD && y > r.y0 - RAD && y < r.y1 + RAD; })) { points.push([x, y]); break; }
        }
        return points;
    }

    const api = { create, shoot, step, recall, angleTo, clampAngle, aimPath, baseHp, box, center, addFoe, spawnRow, occupied, choose, bossFor, bossInfo, armored };
    if (typeof module !== 'undefined') module.exports = api;
    else root.ChestnutRules = api;
})(this);
