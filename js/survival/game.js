// 게임 진행 로직: 플레이어, 무기, 적, 보스, 드롭, 레벨업
import { WEAPONS, EVOLUTIONS, PASSIVES, ENEMIES, BOSSES, STAGES, ENDLESS, CHARACTERS, DIFFICULTIES, STAGE_LENGTH } from './data.js';
import { save, shopLevel } from './save.js';
import { SHOP } from './data.js';
import { sfx } from './audio.js';

const TAU = Math.PI * 2;
const rand = (a, b) => a + Math.random() * (b - a);
const pick = arr => arr[Math.floor(Math.random() * arr.length)];
const dist2 = (a, b) => (a.x - b.x) ** 2 + (a.y - b.y) ** 2;

export let G = null;
const listeners = {};
export function on(evt, fn) { listeners[evt] = fn; }
function emit(evt, data) { if (listeners[evt]) listeners[evt](data); }

// ───────────────────────── 시작 ─────────────────────────
export function newRun({ characterId, stageId, difficulty }) {
    const character = CHARACTERS.find(c => c.id === characterId) || CHARACTERS[0];
    const stage = stageId === 0 ? ENDLESS : STAGES.find(s => s.id === stageId);
    const diff = DIFFICULTIES[difficulty] || DIFFICULTIES.normal;
    G = {
        character, stage, diff, difficulty, endless: stageId === 0,
        time: 0, kills: 0, gold: 0, level: 1, xp: 0, xpNext: 5,
        player: { x: 0, y: 0, r: 14, hp: 100, maxHp: 100, facing: { x: 1, y: 0 }, moving: false, iframes: 0, walk: 0, hurtFlash: 0 },
        stats: {},
        weapons: [], passives: {},
        enemies: [], shots: [], enemyShots: [], pickups: [], props: [], pools: [], effects: [], particles: [], texts: [],
        boss: null, midBossDone: false, bossSpawned: false, nextEndlessBoss: 180,
        waveIdx: 0, spawnAcc: 0, eventsDone: new Set(),
        rerolls: shopLevel('reroll'), skips: shopLevel('skip'), revives: shopLevel('revival'),
        pendingLevels: 0, over: false, cleared: false, clearTimer: 0,
        damageBy: {}, shake: 0, propTimer: 3, flash: 0,
        input: { x: 0, y: 0 }, bossKills: 0, evolvedThisRun: 0, chestsOpened: 0
    };
    recomputeStats();
    G.player.hp = G.player.maxHp;
    addWeapon(character.weapon);
    // 이야기 2장부터는 앞 장의 경험을 이어받아 레벨업을 미리 받는다
    if (!G.endless && stage.id > 1) {
        const bonus = (stage.id - 1) * 5;
        G.level += bonus;
        G.pendingLevels = bonus;
        G.xpNext = G.level < 20 ? 5 + G.level * 5 : 110 + (G.level - 20) * 10;
    }
    for (let i = 0; i < 4; i++) spawnProp(true);
    return G;
}

// ───────────────────────── 능력치 ─────────────────────────
export function recomputeStats() {
    const s = { might: 0, area: 0, cooldown: 0, amount: 0, speed: 0, maxHp: 0, regen: 0, armor: 0, magnet: 0, luck: 0, growth: 0, greed: 0 };
    for (const [k, v] of Object.entries(G.character.stats)) s[k] += v;
    for (const item of SHOP) {
        const lv = shopLevel(item.id);
        if (lv && s[item.id] !== undefined) s[item.id] += item.per * lv;
    }
    for (const [id, lv] of Object.entries(G.passives)) {
        const p = PASSIVES[id];
        s[p.stat] += p.per * lv;
    }
    G.stats = s;
    const oldMax = G.player.maxHp;
    G.player.maxHp = Math.round(100 * (1 + s.maxHp));
    if (G.player.maxHp > oldMax) G.player.hp += G.player.maxHp - oldMax;
    G.player.hp = Math.min(G.player.hp, G.player.maxHp);
    G.player.speed = 200 * (1 + s.speed);
    G.player.magnet = 120 * (1 + s.magnet);
}

// 무기 레벨까지 누적된 수치 + 플레이어 능력치
export function weaponStats(w) {
    const def = WEAPONS[w.id];
    const out = { damage: 0, cooldown: 0, amount: 0, pierce: 0, speed: 0, area: 0, duration: 0 };
    for (let i = 0; i < w.level; i++) {
        for (const [k, v] of Object.entries(def.levels[i])) if (typeof v === 'number') out[k] += v;
    }
    const s = G.stats;
    out.damage *= 1 + s.might;
    out.cooldown = Math.max(0.08, out.cooldown * (1 + s.cooldown));
    out.amount += s.amount;
    out.area = (out.area || 1) * (1 + s.area);
    return out;
}

export function addWeapon(id) {
    G.weapons.push({ id, level: 1, evo: null, timer: 0.4, t: 0, active: 0, angle: 0, side: 1 });
    save.seenWeapons[id] = true;
}

export function weaponName(w) { return w.evo ? EVOLUTIONS[w.evo].name : WEAPONS[w.id].name; }

// ───────────────────────── 레벨업 선택지 ─────────────────────────
export function upgradeCandidates() {
    const list = [];
    for (const w of G.weapons) {
        if (!w.evo && w.level < 8) list.push({ kind: 'weapon', id: w.id, level: w.level + 1, weight: 1.2 });
    }
    if (G.weapons.length < 6) {
        for (const id of Object.keys(WEAPONS)) {
            if (!G.weapons.some(w => w.id === id)) list.push({ kind: 'weapon', id, level: 1, weight: 0.8 });
        }
    }
    const pCount = Object.keys(G.passives).length;
    for (const [id, p] of Object.entries(PASSIVES)) {
        const lv = G.passives[id] || 0;
        if (lv > 0 && lv < p.max) list.push({ kind: 'passive', id, level: lv + 1, weight: 1 });
        if (lv === 0 && pCount < 6) list.push({ kind: 'passive', id, level: 1, weight: 0.7 });
    }
    return list;
}

export function rollChoices() {
    const pool = upgradeCandidates();
    const count = Math.random() < 0.08 + G.stats.luck * 0.5 ? 4 : 3;
    const picks = [];
    while (picks.length < count && pool.length) {
        const total = pool.reduce((a, c) => a + c.weight, 0);
        let r = Math.random() * total;
        let i = 0;
        while (r > pool[i].weight) { r -= pool[i].weight; i++; }
        picks.push(pool.splice(i, 1)[0]);
    }
    if (!picks.length) {
        picks.push({ kind: 'gold', amount: 25 }, { kind: 'heal', amount: 30 });
    }
    return picks;
}

export function applyChoice(c) {
    if (c.kind === 'weapon') {
        const w = G.weapons.find(x => x.id === c.id);
        if (w) w.level++; else addWeapon(c.id);
    } else if (c.kind === 'passive') {
        G.passives[c.id] = (G.passives[c.id] || 0) + 1;
        recomputeStats();
    } else if (c.kind === 'gold') {
        addGold(c.amount);
    } else if (c.kind === 'heal') {
        heal(c.amount);
    }
}

export function describeChoice(c) {
    if (c.kind === 'weapon') {
        const def = WEAPONS[c.id];
        return {
            icon: def.icon, color: def.color, name: def.name,
            tag: c.level === 1 ? '새 무기' : `Lv.${c.level}`,
            text: c.level === 1 ? def.desc : def.levels[c.level - 1].note,
            evoHint: c.level === 8 ? `진화 조건: ${PASSIVES[def.evoPassive].name} 보유 후 보스 보물상자` : ''
        };
    }
    if (c.kind === 'passive') {
        const p = PASSIVES[c.id];
        return { icon: p.icon, color: '#ffe9a8', name: p.name, tag: c.level === 1 ? '새 장신구' : `Lv.${c.level}`, text: p.desc, evoHint: '' };
    }
    if (c.kind === 'gold') return { icon: '●', color: '#ffd54a', name: '금화 주머니', tag: '', text: `금화 +${c.amount}` };
    return { icon: '♥', color: '#ff6b6b', name: '따뜻한 수프', tag: '', text: `체력 ${c.amount} 회복` };
}

// 보물상자: 진화 가능하면 진화, 아니면 무작위 강화 1~5개
export function openChest(isBoss) {
    G.chestsOpened++;
    const results = [];
    const evoTarget = G.weapons.find(w => !w.evo && w.level >= 8 && G.passives[WEAPONS[w.id].evoPassive]);
    if (evoTarget) {
        evoTarget.evo = WEAPONS[evoTarget.id].evo;
        G.evolvedThisRun++;
        save.evolutions = (save.evolutions || 0) + 1;
        save.evolvedSet[evoTarget.evo] = true;
        results.push({ evo: true, icon: EVOLUTIONS[evoTarget.evo].icon, color: EVOLUTIONS[evoTarget.evo].color, name: EVOLUTIONS[evoTarget.evo].name, text: EVOLUTIONS[evoTarget.evo].desc });
        sfx.evolve();
        return results;
    }
    const luck = G.stats.luck;
    let n = 1;
    const roll = Math.random();
    if (roll < 0.04 + luck * 0.1 || isBoss) n = isBoss ? 3 : 5;
    else if (roll < 0.2 + luck * 0.3) n = 3;
    for (let i = 0; i < n; i++) {
        const pool = upgradeCandidates().filter(c => c.level > 1);
        if (!pool.length) {
            addGold(30);
            results.push({ icon: '●', color: '#ffd54a', name: '금화', text: '금화 +30' });
            continue;
        }
        const c = pick(pool);
        applyChoice(c);
        const d = describeChoice(c);
        results.push({ icon: d.icon, color: d.color, name: d.name, text: `${d.tag} · ${d.text}` });
    }
    sfx.chest();
    return results;
}

// ───────────────────────── 업데이트 ─────────────────────────
export function update(dt, view) {
    if (G.over) return;
    G.time += dt;
    G.view = view;
    if (G.shake > 0) G.shake = Math.max(0, G.shake - dt * 30);
    if (G.flash > 0) G.flash -= dt;
    updatePlayer(dt);
    updateSpawning(dt);
    updateWeapons(dt);
    updateShots(dt);
    updateEnemies(dt);
    updateEnemyShots(dt);
    updatePools(dt);
    updatePickups(dt);
    updateProps(dt);
    updateFx(dt);
    if (G.cleared) {
        G.clearTimer -= dt;
        if (G.clearTimer <= 0 && !G.over) finish(true);
    }
}

function updatePlayer(dt) {
    const p = G.player;
    let { x, y } = G.input;
    const len = Math.hypot(x, y);
    if (len > 1) { x /= len; y /= len; }
    p.moving = len > 0.1;
    if (p.moving) {
        p.facing = { x: x / Math.max(len, 0.0001), y: y / Math.max(len, 0.0001) };
        p.walk += dt * 10;
    }
    p.x += x * p.speed * dt;
    p.y += y * p.speed * dt;
    if (p.iframes > 0) p.iframes -= dt;
    if (p.hurtFlash > 0) p.hurtFlash -= dt;
    if (G.stats.regen > 0) heal(G.stats.regen * dt, true);
}

export function heal(n, silent) {
    const p = G.player;
    const before = p.hp;
    p.hp = Math.min(p.maxHp, p.hp + n);
    if (!silent && p.hp > before) {
        floatText(p.x, p.y - 24, `+${Math.round(p.hp - before)}`, '#7dff9a');
        sfx.heal();
    }
}

function hurtPlayer(dmg) {
    const p = G.player;
    if (p.iframes > 0 || G.cleared) return;
    const final = Math.max(1, dmg * G.diff.dmg - G.stats.armor);
    p.hp -= final;
    p.iframes = 0.45;
    p.hurtFlash = 0.2;
    G.shake = Math.max(G.shake, 6);
    sfx.hurt();
    if (p.hp <= 0) {
        if (G.revives > 0) {
            G.revives--;
            p.hp = p.maxHp * 0.5;
            p.iframes = 3;
            screenBomb(9999, false);
            floatText(p.x, p.y - 40, '불사조의 부활!', '#ffb347', 22);
            sfx.evolve();
        } else {
            p.hp = 0;
            finish(false);
        }
    }
}

// ───────────────────────── 스폰 ─────────────────────────
function enemyHpScale() {
    const t = G.time;
    if (G.endless) {
        const m = t / 60;
        return (1 + m * 0.45 + Math.pow(m / 6, 2.2)) * G.diff.hp;
    }
    const k = Math.min(1.2, t / STAGE_LENGTH);
    return (1 + (G.stage.hpScale - 1) * 0.5 + (G.stage.hpScale * 0.5 + 0.9) * k) * G.diff.hp;
}

function endlessWave() {
    const m = G.time / 60;
    const tiers = [
        ['bat', 'rat', 'slime'], ['scarecrow', 'vine', 'wolf'], ['archer', 'ghost', 'zombie'],
        ['knight', 'wisp', 'frostbat'], ['yeti', 'shade', 'eye'], ['husk', 'shade', 'eye', 'knight']
    ];
    const tier = Math.min(tiers.length - 1, Math.floor(m / 2));
    const types = [...tiers[tier], ...(tier > 0 ? tiers[tier - 1] : [])];
    return [types, Math.min(8, 1.5 + m * 0.55), Math.min(320, 60 + m * 22)];
}

function updateSpawning(dt) {
    if (G.cleared) return;
    let types, rate, max;
    if (G.endless) {
        [types, rate, max] = endlessWave();
        if (G.time >= G.nextEndlessBoss) {
            G.nextEndlessBoss += 180;
            const keys = Object.keys(BOSSES);
            const idx = Math.min(keys.length - 1, Math.floor(G.time / 180) - 1);
            spawnBoss(keys[idx % keys.length], false, 1 + G.time / 600);
        }
    } else {
        const waves = G.stage.waves;
        while (G.waveIdx < waves.length - 1 && G.time >= waves[G.waveIdx + 1][0]) G.waveIdx++;
        [, types, rate, max] = waves[G.waveIdx];
        for (const [t, ev] of G.stage.events) {
            if (G.time >= t && !G.eventsDone.has(t)) { G.eventsDone.add(t); runEvent(ev); }
        }
        if (!G.midBossDone && G.time >= STAGE_LENGTH / 2) {
            G.midBossDone = true;
            spawnBoss(G.stage.midBoss, false);
        }
        if (!G.bossSpawned && G.time >= STAGE_LENGTH) {
            G.bossSpawned = true;
            spawnBoss(G.stage.boss, true);
        }
    }
    if (G.boss) rate *= G.boss.final ? 0.3 : 0.45;
    if (G.bossSpawned && !G.boss) rate = 0;
    G.spawnAcc += rate * G.diff.spawn * dt;
    while (G.spawnAcc >= 1) {
        G.spawnAcc--;
        if (G.enemies.length < max) spawnEnemy(pick(types));
    }
}

function spawnPoint(extra = 60) {
    const v = G.view;
    const a = Math.random() * TAU;
    const d = Math.hypot(v.w, v.h) / 2 + extra;
    return { x: G.player.x + Math.cos(a) * d, y: G.player.y + Math.sin(a) * d };
}

export function spawnEnemy(type, pos, opts = {}) {
    const def = ENEMIES[type];
    if (!def) return null;
    const p = pos || spawnPoint();
    const elite = opts.elite ?? (G.time > 45 && Math.random() < 0.012);
    const hp = def.hp * enemyHpScale() * (elite ? 10 : 1);
    const e = {
        type, def, x: p.x, y: p.y, r: def.r * (elite ? 1.45 : 1), hp, maxHp: hp,
        speed: def.speed * rand(0.9, 1.1) * (elite ? 0.9 : 1), dmg: def.dmg * (1 + G.time / 600) * (elite ? 1.5 : 1),
        xp: def.xp * (elite ? 6 : 1), behavior: def.behavior || 'chase', elite,
        t: Math.random() * 3, state: 0, flash: 0, slow: 0, freeze: 0, kx: 0, ky: 0, hitCd: {}, dir: 1,
        vx: opts.vx || 0, vy: opts.vy || 0, swarm: !!opts.swarm, life: opts.life || 0
    };
    G.enemies.push(e);
    if (!save.seenEnemies[type]) save.seenEnemies[type] = true;
    return e;
}

function runEvent(ev) {
    const [kind, type] = ev.split(':');
    const p = G.player;
    if (kind === 'ring') {
        const n = 26;
        for (let i = 0; i < n; i++) {
            const a = i / n * TAU;
            spawnEnemy(type, { x: p.x + Math.cos(a) * 420, y: p.y + Math.sin(a) * 420 }, { elite: false });
        }
        floatText(p.x, p.y - 60, '포위당했다!', '#ff8a6b', 20);
    } else if (kind === 'swarm') {
        const a = Math.random() * TAU;
        const dx = Math.cos(a), dy = Math.sin(a);
        const sx = p.x - dx * 700, sy = p.y - dy * 700;
        for (let i = 0; i < 34; i++) {
            const off = rand(-260, 260);
            spawnEnemy(type, { x: sx - dy * off + rand(-120, 0) * dx, y: sy + dx * off + rand(-120, 0) * dy },
                { elite: false, swarm: true, vx: dx * 260, vy: dy * 260, life: 7 });
        }
        floatText(p.x, p.y - 60, '무리가 몰려온다!', '#ff8a6b', 20);
    }
}

export function spawnBoss(id, final, hpMult = 1) {
    const def = BOSSES[id];
    const p = spawnPoint(-80);
    const hp = def.hp * G.diff.hp * hpMult * (G.endless ? 1 : 1);
    const b = {
        type: id, def, boss: true, final, x: p.x, y: p.y, r: def.r, hp, maxHp: hp, speed: def.speed,
        dmg: def.dmg, xp: def.xp, behavior: 'boss', elite: false, t: 0, patternIdx: 0, patternT: 2.5,
        action: null, actionT: 0, flash: 0, slow: 0, freeze: 0, kx: 0, ky: 0, hitCd: {}, dir: 1, spiralA: 0
    };
    G.enemies.push(b);
    G.boss = b;
    G.shake = 12;
    sfx.boss();
    emit('boss', b);
    return b;
}

// ───────────────────────── 무기 ─────────────────────────
function nearestEnemies(n, maxDist = 700) {
    const p = G.player;
    const arr = [];
    for (const e of G.enemies) {
        if (e.phased) continue;
        const d = dist2(e, p);
        if (d < maxDist * maxDist) arr.push([d, e]);
    }
    arr.sort((a, b) => a[0] - b[0]);
    return arr.slice(0, n).map(x => x[1]);
}

function onScreenEnemies() {
    const v = G.view, p = G.player;
    return G.enemies.filter(e => !e.phased && Math.abs(e.x - p.x) < v.w / 2 && Math.abs(e.y - p.y) < v.h / 2);
}

function updateWeapons(dt) {
    for (const w of G.weapons) {
        const st = weaponStats(w);
        w.t += dt;
        // 지속형 무기 (궤도/성역/정화의 샘/폭풍의 날개)
        if (w.id === 'orbit') updateOrbit(w, st, dt);
        if (w.id === 'aura') updateAura(w, st, dt);
        if (w.evo === 'purespring') updateSpring(w, st, dt);
        if (w.evo === 'galewing') updateGale(w, st, dt);
        if (w.id === 'aura' || w.id === 'orbit') continue;
        w.timer -= dt;
        if (w.timer > 0) continue;
        fireWeapon(w, st);
        w.timer = w.evo === 'starstorm' ? 0.11 : w.evo === 'judgement' ? st.cooldown * 0.5 : st.cooldown;
    }
}

function fireWeapon(w, st) {
    const p = G.player;
    switch (w.id) {
        case 'bolt': {
            if (w.evo === 'starstorm') {
                const targets = nearestEnemies(12);
                const t = targets.length ? pick(targets) : null;
                const a = t ? Math.atan2(t.y - p.y, t.x - p.x) : Math.random() * TAU;
                shoot(w, p.x, p.y, a, st.speed * 1.2, st.damage, 999, 7, 1.4, 'star');
                sfx.bolt();
                break;
            }
            const targets = nearestEnemies(st.amount);
            // 보스가 화면 안에 있으면 한 발은 보스를 노린다
            if (G.boss && !G.boss.phased && st.amount > 1 && dist2(G.boss, p) < 520 * 520) targets.splice(Math.min(targets.length, st.amount - 1), 1, G.boss);
            for (let i = 0; i < st.amount; i++) {
                const t = targets[i % Math.max(1, targets.length)];
                const a = t ? Math.atan2(t.y - p.y, t.x - p.x) + (i >= targets.length ? rand(-0.3, 0.3) : 0) : rand(0, TAU);
                shoot(w, p.x, p.y, a, st.speed, st.damage, st.pierce, 6, 1.6, 'bolt', i * 0.06);
            }
            sfx.bolt();
            break;
        }
        case 'blade': {
            const base = Math.atan2(p.facing.y, p.facing.x);
            const evo = w.evo === 'dawnblade';
            const range = (evo ? 160 : 118) * st.area;
            const arc = evo ? TAU : 2.1;
            const dirs = evo ? [base] : st.amount >= 2 ? [base, base + Math.PI] : [base];
            if (!evo) for (let i = 2; i < st.amount; i++) dirs.push(base + (i % 2 ? Math.PI / 2 : -Math.PI / 2));
            for (const a of dirs) {
                G.effects.push({ kind: 'slash', x: p.x, y: p.y, a, arc, r: range, t: 0, life: 0.22, color: evo ? '#fff1c4' : '#e6ecff', follow: true });
                for (const e of G.enemies) {
                    if (e.phased) continue;
                    const dx = e.x - p.x, dy = e.y - p.y;
                    const d = Math.hypot(dx, dy);
                    if (d > range + e.r) continue;
                    if (!evo) {
                        let diff = Math.atan2(dy, dx) - a;
                        diff = Math.atan2(Math.sin(diff), Math.cos(diff));
                        if (Math.abs(diff) > arc / 2) continue;
                    }
                    const dealt = damageEnemy(e, st.damage, w, dx / (d || 1), dy / (d || 1), 7);
                    if (evo) heal(dealt * 0.01, true);
                }
            }
            sfx.swing();
            break;
        }
        case 'boomerang': {
            if (w.evo === 'galewing') break;
            const targets = nearestEnemies(st.amount, 600);
            for (let i = 0; i < st.amount; i++) {
                const t = targets[i];
                const a = t ? Math.atan2(t.y - p.y, t.x - p.x) : Math.atan2(p.facing.y, p.facing.x) + i * 0.6;
                const s = shoot(w, p.x, p.y, a, st.speed, st.damage, 999, 13 * st.area, 3, 'boomerang', i * 0.12);
                s.boomerang = true;
                s.hitInterval = 0.35;
            }
            sfx.swing();
            break;
        }
        case 'lightning': {
            const pool = onScreenEnemies();
            const n = st.amount;
            if (G.boss && pool.includes(G.boss)) { pool.splice(pool.indexOf(G.boss), 1); pool.unshift(G.boss); }
            for (let i = 0; i < n && pool.length; i++) {
                const t = pool.splice(i === 0 && pool[0] === G.boss ? 0 : Math.floor(Math.random() * pool.length), 1)[0];
                strike(w, t.x, t.y, st.damage, 50 * st.area);
                if (w.evo === 'judgement') {
                    let from = t;
                    for (let c = 0; c < 3; c++) {
                        const next = G.enemies.find(e => e !== from && e.hp > 0 && dist2(e, from) < 180 * 180);
                        if (!next) break;
                        G.effects.push({ kind: 'chain', x: from.x, y: from.y, x2: next.x, y2: next.y, t: 0, life: 0.2 });
                        damageEnemy(next, st.damage * 0.7, w, 0, 0, 0);
                        from = next;
                    }
                }
            }
            if (n) sfx.thunder();
            break;
        }
        case 'holywater': {
            const targets = nearestEnemies(st.amount, 420);
            for (let i = 0; i < st.amount; i++) {
                const t = targets[i];
                const tx = t ? t.x : p.x + rand(-200, 200);
                const ty = t ? t.y : p.y + rand(-200, 200);
                G.effects.push({ kind: 'flask', x: p.x, y: p.y, sx: p.x, sy: p.y, tx, ty, t: 0, life: 0.45, w, st });
            }
            break;
        }
        case 'frost': {
            const base = Math.atan2(p.facing.y, p.facing.x);
            const evo = w.evo === 'glacier';
            for (let i = 0; i < st.amount; i++) {
                const a = base + (i - (st.amount - 1) / 2) * 0.16;
                const s = shoot(w, p.x, p.y, a, st.speed * (evo ? 0.8 : 1), st.damage * (evo ? 1.5 : 1), evo ? 999 : st.pierce, evo ? 26 : 8, 1.5, evo ? 'glacier' : 'frost', i * 0.04);
                s.slow = evo ? 0 : 1.6;
                s.freeze = evo ? 1.4 : 0;
            }
            sfx.bolt();
            break;
        }
    }
}

function shoot(w, x, y, a, speed, damage, pierce, r, life, kind, delay = 0) {
    const s = { w, x, y, vx: Math.cos(a) * speed, vy: Math.sin(a) * speed, a, damage, pierce, r, life, maxLife: life, kind, delay, hits: new Map(), t: 0 };
    G.shots.push(s);
    return s;
}

function strike(w, x, y, damage, radius) {
    G.effects.push({ kind: 'lightning', x, y, r: radius, t: 0, life: 0.3, seed: Math.random() });
    for (const e of G.enemies) {
        if (e.phased) continue;
        if (dist2(e, { x, y }) < (radius + e.r) ** 2) damageEnemy(e, damage, w, 0, 0, 0);
    }
    burst(x, y, '#e3d0ff', 8, 160);
}

function updateOrbit(w, st, dt) {
    const evo = w.evo === 'sunorbit';
    if (!evo) {
        if (w.active > 0) {
            w.active -= dt;
        } else {
            w.timer -= dt;
            if (w.timer <= 0) { w.active = st.duration; w.timer = st.cooldown; }
        }
    }
    w.on = evo || w.active > 0;
    if (!w.on) return;
    w.angle += st.speed * (evo ? 1.25 : 1) * dt;
    const radius = 90 * st.area * (evo ? 1.25 : 1);
    const orbR = 12 * st.area * (evo ? 1.4 : 1);
    const n = st.amount + (evo ? 1 : 0);
    w.orbs = [];
    const p = G.player;
    for (let i = 0; i < n; i++) {
        const a = w.angle + i / n * TAU;
        const ox = p.x + Math.cos(a) * radius, oy = p.y + Math.sin(a) * radius;
        w.orbs.push({ x: ox, y: oy, r: orbR });
        for (const e of G.enemies) {
            if (e.phased) continue;
            if (dist2(e, { x: ox, y: oy }) > (orbR + e.r) ** 2) continue;
            if ((e.hitCd[w.id] || 0) > G.time) continue;
            e.hitCd[w.id] = G.time + 0.4;
            damageEnemy(e, st.damage, w, Math.cos(a), Math.sin(a), 5);
        }
    }
}

function updateAura(w, st, dt) {
    const evo = w.evo === 'lifesanctum';
    w.radius = 75 * st.area * (evo ? 1.3 : 1);
    w.timer -= dt;
    if (w.timer > 0) return;
    w.timer = st.cooldown;
    const p = G.player;
    for (const e of G.enemies) {
        if (e.phased) continue;
        const dx = e.x - p.x, dy = e.y - p.y;
        const d = Math.hypot(dx, dy);
        if (d > w.radius + e.r) continue;
        e.slow = Math.max(e.slow, 0.3);
        const killed = damageEnemy(e, st.damage * (evo ? 1.4 : 1), w, dx / (d || 1), dy / (d || 1), 3, true);
        if (evo && e.hp <= 0 && killed) heal(1, true);
    }
}

function updateSpring(w, st, dt) {
    if (!w.spring) {
        w.spring = { x: G.player.x, y: G.player.y, r: 0, tick: 0, follow: true, life: Infinity, maxLife: Infinity, w, damage: 0, evo: true };
        G.pools.push(w.spring);
    }
    const sp = w.spring;
    sp.x += (G.player.x - sp.x) * Math.min(1, dt * 3);
    sp.y += (G.player.y - sp.y) * Math.min(1, dt * 3);
    sp.r = (95 + Math.sin(G.time * 2) * 12) * st.area;
    sp.damage = st.damage * 1.4;
}

function updateGale(w, st, dt) {
    w.angle += dt * 2.4;
    const n = st.amount + 2;
    const p = G.player;
    w.orbs = [];
    for (let i = 0; i < n; i++) {
        const a = w.angle * (i % 2 ? -1 : 1) + i / n * TAU;
        const rad = (110 + Math.sin(G.time * 1.6 + i) * 80) * st.area;
        const ox = p.x + Math.cos(a) * rad, oy = p.y + Math.sin(a) * rad;
        const orbR = 16 * st.area;
        w.orbs.push({ x: ox, y: oy, r: orbR, a: G.time * 14 });
        for (const e of G.enemies) {
            if (e.phased) continue;
            if (dist2(e, { x: ox, y: oy }) > (orbR + e.r) ** 2) continue;
            if ((e.hitCd[w.id] || 0) > G.time) continue;
            e.hitCd[w.id] = G.time + 0.3;
            damageEnemy(e, st.damage, w, Math.cos(a), Math.sin(a), 6);
        }
    }
}

function updateShots(dt) {
    const p = G.player;
    for (let i = G.shots.length - 1; i >= 0; i--) {
        const s = G.shots[i];
        if (s.delay > 0) { s.delay -= dt; s.x = p.x; s.y = p.y; continue; }
        s.t += dt;
        s.life -= dt;
        if (s.boomerang) {
            // 감속 후 플레이어에게 되돌아옴
            const back = s.t > 0.55;
            if (back) {
                const dx = p.x - s.x, dy = p.y - s.y;
                const d = Math.hypot(dx, dy) || 1;
                const sp = Math.hypot(s.vx, s.vy) + 900 * dt;
                s.vx += (dx / d * sp - s.vx) * Math.min(1, dt * 6);
                s.vy += (dy / d * sp - s.vy) * Math.min(1, dt * 6);
                if (d < 24 && s.t > 0.8) { G.shots.splice(i, 1); continue; }
            } else {
                s.vx *= 1 - dt * 1.6;
                s.vy *= 1 - dt * 1.6;
            }
        }
        s.x += s.vx * dt;
        s.y += s.vy * dt;
        if (s.life <= 0) { G.shots.splice(i, 1); continue; }
        for (const e of G.enemies) {
            if (e.phased || e.hp <= 0) continue;
            if (dist2(e, s) > (e.r + s.r) ** 2) continue;
            const last = s.hits.get(e);
            if (last !== undefined && (!s.hitInterval || G.time - last < s.hitInterval)) continue;
            s.hits.set(e, G.time);
            const d = Math.hypot(s.vx, s.vy) || 1;
            damageEnemy(e, s.damage, s.w, s.vx / d, s.vy / d, s.kind === 'glacier' ? 2 : 4);
            if (s.slow) e.slow = Math.max(e.slow, s.slow);
            if (s.freeze && !e.boss) e.freeze = Math.max(e.freeze, s.freeze);
            s.pierce--;
            if (s.pierce <= 0) break;
        }
        // 화로(소품)도 투사체로 부술 수 있다
        for (const pr of G.props) {
            if (!pr.dead && dist2(pr, s) < (pr.r + s.r) ** 2) breakProp(pr);
        }
        if (s.pierce <= 0) G.shots.splice(i, 1);
    }
}

function updatePools(dt) {
    for (let i = G.pools.length - 1; i >= 0; i--) {
        const pool = G.pools[i];
        pool.life -= dt;
        pool.tick -= dt;
        if (pool.life <= 0) { G.pools.splice(i, 1); continue; }
        if (pool.tick > 0) continue;
        pool.tick = 0.3;
        for (const e of G.enemies) {
            if (e.phased) continue;
            if (dist2(e, pool) < (pool.r + e.r * 0.5) ** 2) damageEnemy(e, pool.damage, pool.w, 0, 0, 0, true);
        }
        for (const pr of G.props) {
            if (!pr.dead && dist2(pr, pool) < (pool.r + pr.r) ** 2) breakProp(pr);
        }
    }
}

// ───────────────────────── 피해 ─────────────────────────
export function damageEnemy(e, dmg, w, kx, ky, kb, quiet) {
    if (e.hp <= 0 || e.phased) return 0;
    const crit = Math.random() < 0.05 + G.stats.luck * 0.1;
    let amount = dmg * (crit ? 2 : 1) * rand(0.92, 1.08);
    e.hp -= amount;
    e.flash = 0.1;
    if (!e.boss && kb) { e.kx += kx * kb * 40; e.ky += ky * kb * 40; }
    const key = w.evo || w.id;
    G.damageBy[key] = (G.damageBy[key] || 0) + amount;
    if (save.settings.damageNumbers && (!quiet || crit || Math.random() < 0.3)) {
        floatText(e.x + rand(-8, 8), e.y - e.r, Math.round(amount), crit ? '#ffdf4a' : '#ffffff', crit ? 18 : 13);
    }
    if (!quiet) sfx.hit();
    if (e.hp <= 0) killEnemy(e);
    return amount;
}

function killEnemy(e) {
    G.kills++;
    burst(e.x, e.y, e.def.color || '#fff', e.boss ? 60 : e.elite ? 24 : 6, e.boss ? 360 : 150);
    const luck = G.stats.luck;
    if (e.boss) {
        G.bossKills++;
        G.shake = 18;
        G.flash = 0.25;
        sfx.explode();
        for (let i = 0; i < 20; i++) dropGem(e.x + rand(-60, 60), e.y + rand(-60, 60), Math.ceil(e.xp / 10));
        for (let i = 0; i < 12; i++) G.pickups.push(makePickup('gold', e.x + rand(-50, 50), e.y + rand(-50, 50), 5));
        G.pickups.push(makePickup('chest', e.x, e.y, 1, { boss: true }));
        if (G.boss === e) G.boss = null;
        if (e.final && !G.endless) {
            G.cleared = true;
            G.clearTimer = 4.5;
            for (const o of G.enemies) if (o !== e && o.hp > 0) { o.hp = 0; burst(o.x, o.y, '#fff', 4, 100); }
            G.enemyShots.length = 0;
            emit('stageClear');
        }
        emit('bossDown', e);
    } else {
        sfx.kill();
        dropGem(e.x, e.y, e.xp);
        if (Math.random() < 0.05 + luck * 0.05) G.pickups.push(makePickup('gold', e.x + 6, e.y, Math.random() < 0.15 ? 5 : 1));
        if (e.elite) G.pickups.push(makePickup('chest', e.x, e.y, 1, { boss: false }));
        if (Math.random() < 0.0015) G.pickups.push(makePickup('magnet', e.x, e.y, 1));
    }
}

function dropGem(x, y, value) {
    // 젬이 너무 많으면 가장 오래된 것에 합친다
    if (G.pickups.length > 450) {
        const old = G.pickups.find(p => p.kind === 'gem');
        if (old) { old.value += value; return; }
    }
    G.pickups.push(makePickup('gem', x, y, value));
}

function makePickup(kind, x, y, value, extra = {}) {
    return { kind, x, y, value, vx: 0, vy: 0, magnet: false, t: 0, ...extra };
}

export function screenBomb(dmg, fromItem = true) {
    G.flash = 0.35;
    G.shake = 14;
    sfx.explode();
    for (const e of onScreenEnemies()) {
        damageEnemy(e, e.boss ? dmg * 0.05 : dmg, { id: 'bomb' }, 0, 0, 0, true);
    }
    G.enemyShots.length = 0;
    if (fromItem) floatText(G.player.x, G.player.y - 40, '등불 폭발!', '#ffcf6b', 22);
}

// ───────────────────────── 적 ─────────────────────────
function updateEnemies(dt) {
    const p = G.player;
    const v = G.view;
    const far = Math.hypot(v.w, v.h) * 0.85;
    // 간단한 공간 분할로 겹침을 줄인다
    const cell = 48;
    const grid = new Map();
    for (const e of G.enemies) {
        const k = ((e.x / cell) | 0) * 73856093 ^ ((e.y / cell) | 0) * 19349663;
        let arr = grid.get(k);
        if (!arr) grid.set(k, arr = []);
        arr.push(e);
    }
    for (let i = G.enemies.length - 1; i >= 0; i--) {
        const e = G.enemies[i];
        if (!e) continue;
        if (e.hp <= 0) { G.enemies.splice(i, 1); continue; }
        e.t += dt;
        if (e.flash > 0) e.flash -= dt;
        if (e.slow > 0) e.slow -= dt;
        let speedMul = e.slow > 0 ? 0.5 : 1;
        if (e.freeze > 0) { e.freeze -= dt; speedMul = 0; }
        const dx = p.x - e.x, dy = p.y - e.y;
        const d = Math.hypot(dx, dy) || 1;
        let mx = dx / d, my = dy / d, sp = e.speed;
        if (e.swarm) {
            e.life -= dt;
            if (e.life <= 0) { G.enemies.splice(i, 1); continue; }
            mx = e.vx; my = e.vy; sp = 1;
        } else if (e.boss) {
            [mx, my, sp] = bossThink(e, dt, dx / d, dy / d, d);
        } else if (e.behavior === 'dash') {
            if (e.state === 0) {
                if (d < 280 && e.t > 2) { e.state = 1; e.t = 0; e.dashDir = { x: dx / d, y: dy / d }; }
            } else if (e.state === 1) {
                sp = 0;
                if (e.t > 0.55) { e.state = 2; e.t = 0; }
            } else {
                mx = e.dashDir.x; my = e.dashDir.y; sp = e.speed * 4;
                if (e.t > 0.45) { e.state = 0; e.t = 0; }
            }
        } else if (e.behavior === 'ranged') {
            if (d < 230) { mx = -mx; my = -my; sp *= 0.7; }
            else if (d < 320) sp *= 0.2;
            if (e.t > 2.6 && d < 480) {
                e.t = 0;
                enemyShot(e.x, e.y, Math.atan2(dy, dx), e.type === 'wisp' ? 190 : 230, e.dmg * 0.8, e.type === 'wisp' ? 'frost' : e.type === 'eye' ? 'curse' : 'bone');
            }
        } else if (e.behavior === 'phase') {
            const cycle = e.t % 4;
            e.phased = cycle > 2.6;
            if (e.phased) sp *= 1.6;
        }
        // 이동 + 밀려남
        const vx = mx * sp * speedMul + e.kx;
        const vy = my * sp * speedMul + e.ky;
        e.x += vx * dt;
        e.y += vy * dt;
        e.kx *= Math.max(0, 1 - dt * 10);
        e.ky *= Math.max(0, 1 - dt * 10);
        if (Math.abs(vx) > 2) e.dir = vx < 0 ? -1 : 1;
        // 이웃과 겹침 해소 (보스·무리 제외)
        if (!e.boss && !e.swarm) {
            const gx = (e.x / cell) | 0, gy = (e.y / cell) | 0;
            const k = gx * 73856093 ^ gy * 19349663;
            const arr = grid.get(k);
            if (arr && arr.length > 1) {
                for (const o of arr) {
                    if (o === e) continue;
                    const ox = e.x - o.x, oy = e.y - o.y;
                    const od = Math.hypot(ox, oy);
                    const min = (e.r + o.r) * 0.8;
                    if (od > 0 && od < min) {
                        const push = (min - od) * 0.5;
                        e.x += ox / od * push;
                        e.y += oy / od * push;
                    }
                }
            }
        }
        // 너무 멀어진 적은 플레이어 앞쪽으로 재배치
        if (!e.boss && !e.swarm && d > far) {
            const sp2 = spawnPoint();
            e.x = sp2.x; e.y = sp2.y;
        }
        // 접촉 피해
        if (!e.phased && d < e.r + p.r) hurtPlayer(e.dmg);
    }
}

function enemyShot(x, y, a, speed, dmg, kind) {
    G.enemyShots.push({ x, y, vx: Math.cos(a) * speed, vy: Math.sin(a) * speed, dmg, r: kind === 'big' ? 12 : 7, life: 5, kind });
    sfx.shoot();
}

function bossThink(b, dt, nx, ny, d) {
    b.patternT -= dt;
    if (b.action) {
        b.actionT -= dt;
        const act = b.action;
        if (act === 'charge-wind') {
            if (b.actionT <= 0) { b.action = 'charge'; b.actionT = 0.9; b.chargeDir = { x: nx, y: ny }; }
            return [0, 0, 0];
        }
        if (act === 'charge') {
            if (b.actionT <= 0) b.action = null;
            return [b.chargeDir.x, b.chargeDir.y, b.speed * 5];
        }
        if (act === 'spiral') {
            b.spiralT = (b.spiralT || 0) - dt;
            if (b.spiralT <= 0) {
                b.spiralT = 0.09;
                b.spiralA += 0.5;
                for (let k = 0; k < 3; k++) enemyShot(b.x, b.y, b.spiralA + k * TAU / 3, 170, b.dmg * 0.6, 'big');
            }
            if (b.actionT <= 0) b.action = null;
            return [nx, ny, b.speed * 0.3];
        }
        if (act === 'fade') {
            if (b.actionT <= 0) {
                const a = Math.random() * TAU;
                b.x = G.player.x + Math.cos(a) * 260;
                b.y = G.player.y + Math.sin(a) * 260;
                b.phased = false;
                b.action = null;
                for (let k = 0; k < 12; k++) enemyShot(b.x, b.y, k / 12 * TAU, 160, b.dmg * 0.6, 'curse');
            }
            return [0, 0, 0];
        }
    }
    if (b.patternT <= 0) {
        const pat = b.def.patterns[b.patternIdx % b.def.patterns.length];
        b.patternIdx++;
        b.patternT = Math.max(2.2, 4 - G.time / 600);
        const [kind, arg] = pat.split(':');
        if (kind === 'ring') {
            const n = 22;
            for (let k = 0; k < n; k++) enemyShot(b.x, b.y, k / n * TAU, 180, b.dmg * 0.6, 'big');
        } else if (kind === 'fan') {
            const a = Math.atan2(ny, nx);
            for (let k = -3; k <= 3; k++) enemyShot(b.x, b.y, a + k * 0.16, 260, b.dmg * 0.6, 'big');
        } else if (kind === 'spiral') {
            b.action = 'spiral'; b.actionT = 2.2;
        } else if (kind === 'charge') {
            b.action = 'charge-wind'; b.actionT = 0.8;
        } else if (kind === 'summon') {
            for (let k = 0; k < 8; k++) {
                const a = k / 8 * TAU;
                spawnEnemy(arg, { x: b.x + Math.cos(a) * 90, y: b.y + Math.sin(a) * 90 }, { elite: false });
            }
        } else if (kind === 'teleport') {
            b.action = 'fade'; b.actionT = 0.8; b.phased = true;
        }
    }
    return [nx, ny, b.speed];
}

function updateEnemyShots(dt) {
    const p = G.player;
    for (let i = G.enemyShots.length - 1; i >= 0; i--) {
        const s = G.enemyShots[i];
        if (!s) continue;
        s.x += s.vx * dt;
        s.y += s.vy * dt;
        s.life -= dt;
        if (s.life <= 0) { G.enemyShots.splice(i, 1); continue; }
        if (dist2(s, p) < (s.r + p.r * 0.7) ** 2) {
            hurtPlayer(s.dmg);
            G.enemyShots.splice(i, 1);
        }
    }
}

// ───────────────────────── 줍기 ─────────────────────────
function updatePickups(dt) {
    const p = G.player;
    const mag2 = p.magnet * p.magnet;
    for (let i = G.pickups.length - 1; i >= 0; i--) {
        const k = G.pickups[i];
        k.t += dt;
        const d2 = dist2(k, p);
        if (k.kind !== 'chest' && (k.magnet || d2 < mag2)) {
            k.magnet = true;
            const d = Math.sqrt(d2) || 1;
            const sp = 380 + k.t * 30;
            k.x += (p.x - k.x) / d * sp * dt;
            k.y += (p.y - k.y) / d * sp * dt;
        }
        if (d2 < (p.r + 10) ** 2) {
            G.pickups.splice(i, 1);
            collect(k);
        }
    }
}

function collect(k) {
    switch (k.kind) {
        case 'gem': addXp(k.value); sfx.gem(); break;
        case 'gold': addGold(k.value); sfx.gold(); break;
        case 'food': heal(30); break;
        case 'magnet':
            for (const o of G.pickups) if (o.kind === 'gem') o.magnet = true;
            floatText(G.player.x, G.player.y - 40, '자석!', '#8fd8ff', 20);
            sfx.chest();
            break;
        case 'bomb': screenBomb(220); break;
        case 'chest': emit('chest', openChest(k.boss)); break;
    }
}

export function addGold(n) {
    const v = n * (1 + G.stats.greed) * G.diff.gold;
    G.gold += v;
}

function addXp(v) {
    G.xp += v * (1 + G.stats.growth);
    while (G.xp >= G.xpNext) {
        G.xp -= G.xpNext;
        G.level++;
        G.xpNext = G.level < 20 ? 5 + G.level * 5 : G.level < 40 ? 110 + (G.level - 20) * 10 : 310 + (G.level - 40) * 15;
        G.pendingLevels++;
    }
    if (G.pendingLevels) emit('levelup');
}

// ───────────────────────── 소품(화로) ─────────────────────────
function spawnProp(initial) {
    const p = G.player;
    const a = Math.random() * TAU;
    const d = initial ? rand(180, 500) : rand(520, 800);
    G.props.push({ x: p.x + Math.cos(a) * d, y: p.y + Math.sin(a) * d, r: 14, dead: false, t: Math.random() * 6 });
}

function updateProps(dt) {
    G.propTimer -= dt;
    G.props = G.props.filter(pr => !pr.dead && dist2(pr, G.player) < 1400 * 1400);
    if (G.propTimer <= 0) {
        G.propTimer = 9;
        if (G.props.length < 5) spawnProp(false);
    }
    for (const pr of G.props) pr.t += dt;
}

function breakProp(pr) {
    pr.dead = true;
    burst(pr.x, pr.y, '#ffb347', 14, 160);
    const r = Math.random();
    const luck = G.stats.luck;
    let kind = 'gold', value = 3;
    if (r < 0.32) kind = 'food';
    else if (r < 0.44 + luck * 0.05) kind = 'magnet';
    else if (r < 0.54 + luck * 0.05) kind = 'bomb';
    else value = Math.random() < 0.2 ? 10 : 3;
    G.pickups.push(makePickup(kind, pr.x, pr.y, value));
    sfx.splash();
}

// ───────────────────────── 효과 ─────────────────────────
export function floatText(x, y, text, color, size = 13) {
    if (G.texts.length > 160) G.texts.shift();
    G.texts.push({ x, y, text: String(text), color, size, t: 0, life: 0.8 });
}

export function burst(x, y, color, n, speed) {
    for (let i = 0; i < n; i++) {
        if (G.particles.length > 700) G.particles.shift();
        const a = Math.random() * TAU;
        const s = rand(0.3, 1) * speed;
        G.particles.push({ x, y, vx: Math.cos(a) * s, vy: Math.sin(a) * s, life: rand(0.3, 0.7), t: 0, color, size: rand(2, 5) });
    }
}

function updateFx(dt) {
    for (let i = G.particles.length - 1; i >= 0; i--) {
        const q = G.particles[i];
        q.t += dt;
        q.x += q.vx * dt;
        q.y += q.vy * dt;
        q.vx *= 1 - dt * 3;
        q.vy *= 1 - dt * 3;
        if (q.t > q.life) G.particles.splice(i, 1);
    }
    for (let i = G.texts.length - 1; i >= 0; i--) {
        const t = G.texts[i];
        t.t += dt;
        t.y -= 30 * dt;
        if (t.t > t.life) G.texts.splice(i, 1);
    }
    for (let i = G.effects.length - 1; i >= 0; i--) {
        const f = G.effects[i];
        f.t += dt;
        if (f.follow) { f.x = G.player.x; f.y = G.player.y; }
        if (f.kind === 'flask') {
            const k = Math.min(1, f.t / f.life);
            f.x = f.sx + (f.tx - f.sx) * k;
            f.y = f.sy + (f.ty - f.sy) * k - Math.sin(k * Math.PI) * 60;
            if (f.t >= f.life) {
                G.pools.push({ x: f.tx, y: f.ty, r: 55 * f.st.area, damage: f.st.damage, life: f.st.duration, maxLife: f.st.duration, tick: 0, w: f.w });
                sfx.splash();
                G.effects.splice(i, 1);
                continue;
            }
        }
        if (f.t > f.life) G.effects.splice(i, 1);
    }
}

// ───────────────────────── 종료 ─────────────────────────
function finish(victory) {
    if (G.over) return;
    G.over = true;
    G.victory = victory;
    emit('end', { victory });
}

export function abandon() { finish(false); }
