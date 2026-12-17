// 게임 진행 로직: 플레이어, 무기, 적, 보스, 드롭, 레벨업. 화면(DOM)을 건드리지 않는다.
import { WEAPONS, EVOLUTIONS, PASSIVES, ENEMIES, BOSSES, STAGES, ENDLESS, CHARACTERS, DIFFICULTIES, STAGE_LENGTH, SHOP, BASE_WEAPONS } from './data.js';
import { save, shopLevel, weaponUnlocked } from './save.js';

const TAU = Math.PI * 2;
const rand = (a, b) => a + Math.random() * (b - a);
const pick = arr => arr[Math.floor(Math.random() * arr.length)];
const dist2 = (a, b) => (a.x - b.x) ** 2 + (a.y - b.y) ** 2;

export let G = null;
// 소리와 사건은 밖(main.js)에서 연결한다
export const hooks = { sfx: () => {}, emit: () => {} };
const sfx = name => hooks.sfx(name);
const emit = (evt, data) => hooks.emit(evt, data);

export const MAX_WEAPONS = 6;
export const MAX_PASSIVES = 6;

// ───────────────────────── 시작 ─────────────────────────
export function newRun({ characterId, stageId, difficulty }) {
    const character = CHARACTERS.find(c => c.id === characterId) || CHARACTERS[0];
    const stage = stageId === 0 ? ENDLESS : STAGES.find(s => s.id === stageId) || STAGES[0];
    const diff = DIFFICULTIES[difficulty] || DIFFICULTIES.normal;
    G = {
        character, stage, diff, difficulty, endless: stageId === 0,
        time: 0, kills: 0, gold: 0, level: 1, xp: 0, xpNext: 5,
        player: { x: 0, y: 0, r: 5, hp: 100, maxHp: 100, facing: { x: 1, y: 0 }, face: 1, moving: false, iframes: 0, walk: 0, hurt: 0, speed: 64, magnet: 36 },
        stats: {}, weapons: [], passives: {}, banished: new Set(),
        enemies: [], shots: [], eshots: [], pickups: [], props: [], pools: [], fx: [], parts: [], texts: [], corpses: [], marks: [],
        boss: null, midBossDone: false, bossSpawned: false, nextEndlessBoss: 180, nextElite: 60,
        waveIdx: 0, spawnAcc: 0, eventsDone: new Set(),
        rerolls: shopLevel('reroll'), skips: shopLevel('skip'), banishes: shopLevel('banish'), revives: shopLevel('revival'),
        pendingLevels: 0, over: false, cleared: false, clearTimer: 0,
        damageBy: {}, shake: 0, flash: 0, flashColor: '#fff', freezeT: 0, hitStop: 0,
        input: { x: 0, y: 0 }, bossKills: 0, evolvedThisRun: 0, chestsOpened: 0, propTimer: 2, view: { w: 480, h: 270 },
        grid: new Map(), banner: null, hurtBy: {}
    };
    recomputeStats();
    G.player.hp = G.player.maxHp;
    addWeapon(character.weapon);
    // 이야기 2장부터는 앞 장의 경험을 이어받아 레벨업을 미리 받는다
    if (!G.endless && stage.id > 1) {
        const bonus = (stage.id - 1) * 5;
        for (let i = 0; i < bonus; i++) { G.level++; G.pendingLevels++; }
        G.xpNext = xpFor(G.level);
    }
    for (let i = 0; i < 3; i++) spawnProp(true);
    return G;
}

// 다음 레벨까지 필요한 경험치. 한 장(5분)이면 25레벨 안팎이 되게 맞췄다
export function xpFor(level) {
    if (level < 20) return 5 + level * 3;
    if (level < 40) return 70 + (level - 20) * 6;
    return 190 + (level - 40) * 10;
}

// ───────────────────────── 능력치 ─────────────────────────
export function recomputeStats() {
    const s = { might: 0, area: 0, cooldown: 0, amount: 0, speed: 0, maxHp: 0, regen: 0, armor: 0, magnet: 0, luck: 0, growth: 0, greed: 0, duration: 0, projSpeed: 0 };
    for (const [k, v] of Object.entries(G.character.stats)) s[k] += v;
    for (const item of SHOP) {
        const lv = shopLevel(item.id);
        if (lv && s[item.id] !== undefined) s[item.id] += item.per * lv;
    }
    for (const [id, lv] of Object.entries(G.passives)) s[PASSIVES[id].stat] += PASSIVES[id].per * lv;
    G.stats = s;
    const p = G.player;
    const oldMax = p.maxHp;
    p.maxHp = Math.round(120 * (1 + s.maxHp));
    if (p.maxHp > oldMax) p.hp += p.maxHp - oldMax;
    p.hp = Math.min(p.hp, p.maxHp);
    p.speed = 64 * (1 + s.speed);
    p.magnet = 36 * (1 + s.magnet);
}

// 무기 레벨까지 쌓인 수치 + 플레이어 능력치
export function weaponStats(w) {
    const def = WEAPONS[w.id];
    const out = { damage: 0, cooldown: 0, amount: 0, pierce: 0, speed: 0, area: 0, duration: 0 };
    for (let i = 0; i < w.level; i++) {
        for (const [k, v] of Object.entries(def.levels[i])) if (typeof v === 'number') out[k] += v;
    }
    const s = G.stats;
    out.damage *= 1 + s.might;
    out.cooldown = Math.max(0.1, out.cooldown * (1 + s.cooldown));
    out.amount += s.amount;
    out.area = (out.area || 1) * (1 + s.area);
    out.duration *= 1 + s.duration;
    out.speed *= 1 + s.projSpeed;
    return out;
}

export function addWeapon(id) {
    G.weapons.push({ id, level: 1, evo: null, timer: 0.3, t: 0, active: 0, angle: 0, orbs: [], flies: [] });
    save.seenWeapons[id] = true;
}

export function weaponName(w) { return w.evo ? EVOLUTIONS[w.evo].name : WEAPONS[w.id].name; }

// ───────────────────────── 레벨업 선택지 ─────────────────────────
function upgradeCandidates() {
    const list = [];
    for (const w of G.weapons) if (!w.evo && w.level < 8) list.push({ kind: 'weapon', id: w.id, level: w.level + 1, weight: 1.2 });
    if (G.weapons.length < MAX_WEAPONS) {
        for (const id of Object.keys(WEAPONS)) {
            if (G.weapons.some(w => w.id === id) || G.banished.has(id)) continue;
            if (!weaponUnlocked(id, BASE_WEAPONS) && id !== G.character.weapon) continue;
            list.push({ kind: 'weapon', id, level: 1, weight: 0.8 });
        }
    }
    const pCount = Object.keys(G.passives).length;
    for (const [id, p] of Object.entries(PASSIVES)) {
        const lv = G.passives[id] || 0;
        if (lv > 0 && lv < p.max) list.push({ kind: 'passive', id, level: lv + 1, weight: 1 });
        if (lv === 0 && pCount < MAX_PASSIVES && !G.banished.has(id)) list.push({ kind: 'passive', id, level: 1, weight: 0.7 });
    }
    return list;
}

export function rollChoices() {
    const pool = upgradeCandidates();
    // 진화에 필요한 장신구는 조금 더 자주 나온다
    for (const c of pool) {
        if (c.kind === 'passive' && G.weapons.some(w => !w.evo && WEAPONS[w.id].evoPassive === c.id)) c.weight *= 1.4;
    }
    const count = Math.random() < 0.1 + G.stats.luck * 0.5 ? 4 : 3;
    const picks = [];
    while (picks.length < count && pool.length) {
        const total = pool.reduce((a, c) => a + c.weight, 0);
        let r = Math.random() * total;
        let i = 0;
        while (i < pool.length - 1 && r > pool[i].weight) { r -= pool[i].weight; i++; }
        picks.push(pool.splice(i, 1)[0]);
    }
    if (!picks.length) picks.push({ kind: 'gold', amount: 25 }, { kind: 'heal', amount: 30 });
    return picks;
}

export function applyChoice(c) {
    if (c.kind === 'weapon') {
        const w = G.weapons.find(x => x.id === c.id);
        if (w) w.level = Math.min(8, w.level + 1); else if (G.weapons.length < MAX_WEAPONS) addWeapon(c.id);
    } else if (c.kind === 'passive') {
        G.passives[c.id] = Math.min(PASSIVES[c.id].max, (G.passives[c.id] || 0) + 1);
        save.seenPassives[c.id] = true;
        recomputeStats();
    } else if (c.kind === 'gold') addGold(c.amount);
    else if (c.kind === 'heal') heal(c.amount);
}

export function banish(c) {
    if (c.kind === 'weapon' || c.kind === 'passive') G.banished.add(c.id);
}

export function describeChoice(c) {
    if (c.kind === 'weapon') {
        const def = WEAPONS[c.id];
        const evoReady = c.level === 8;
        return {
            icon: c.id, name: def.name, tag: c.level === 1 ? 'NEW' : `Lv ${c.level}`, isNew: c.level === 1,
            text: c.level === 1 ? def.desc : def.levels[c.level - 1].note,
            hint: evoReady ? `최대 레벨! ${PASSIVES[def.evoPassive].name}이(가) 있으면 상자에서 진화` : '',
            pair: def.evoPassive
        };
    }
    if (c.kind === 'passive') {
        const p = PASSIVES[c.id];
        const pairW = Object.entries(WEAPONS).find(([, d]) => d.evoPassive === c.id);
        return { icon: c.id, name: p.name, tag: c.level === 1 ? 'NEW' : `Lv ${c.level}`, isNew: c.level === 1, text: p.desc, hint: '', pair: pairW ? pairW[0] : null };
    }
    if (c.kind === 'gold') return { icon: 'coinS', name: '금화 주머니', tag: '', text: `금화 +${c.amount}`, hint: '' };
    return { icon: 'heartS', name: '따뜻한 수프', tag: '', text: `체력 ${c.amount} 회복`, hint: '' };
}

// 보물상자: 진화할 수 있으면 진화, 아니면 무작위 강화 1·3·5개
export function openChest(isBoss) {
    G.chestsOpened++;
    save.totalChests = (save.totalChests || 0) + 1;
    const results = [];
    const evoTarget = G.weapons.find(w => !w.evo && w.level >= 8 && G.passives[WEAPONS[w.id].evoPassive]);
    if (evoTarget) {
        evoTarget.evo = WEAPONS[evoTarget.id].evo;
        G.evolvedThisRun++;
        save.evolutions = (save.evolutions || 0) + 1;
        save.evolvedSet[evoTarget.evo] = true;
        const e = EVOLUTIONS[evoTarget.evo];
        results.push({ evo: true, icon: evoTarget.evo, name: e.name, text: e.desc });
        return { results, gold: 0, evo: true };
    }
    const luck = G.stats.luck;
    let n = 1;
    const roll = Math.random();
    if (isBoss) n = roll < 0.25 + luck * 0.3 ? 5 : 3;
    else if (roll < 0.04 + luck * 0.1) n = 5;
    else if (roll < 0.2 + luck * 0.3) n = 3;
    for (let i = 0; i < n; i++) {
        const pool = upgradeCandidates().filter(c => c.level > 1);
        if (!pool.length) { results.push({ icon: 'coinS', name: '금화', text: '금화 +30', gold: 30 }); addGold(30); continue; }
        const c = pick(pool);
        applyChoice(c);
        const d = describeChoice(c);
        results.push({ icon: d.icon, name: d.name, text: `${d.tag} · ${d.text}` });
    }
    const gold = Math.round((isBoss ? 60 : 20) * n * (0.6 + Math.random() * 0.8));
    addGold(gold);
    return { results, gold, evo: false };
}

// ───────────────────────── 매 프레임 ─────────────────────────
export function update(dt, view) {
    if (G.over) return;
    if (view) G.view = view;
    if (G.hitStop > 0) { G.hitStop -= dt; return; }
    G.time += dt;
    if (G.shake > 0) G.shake = Math.max(0, G.shake - dt * 20);
    if (G.flash > 0) G.flash -= dt;
    if (G.freezeT > 0) G.freezeT -= dt;
    updatePlayer(dt);
    updateSpawning(dt);
    buildGrid();
    updateWeapons(dt);
    updateShots(dt);
    updateEnemies(dt);
    updateEnemyShots(dt);
    updateMarks(dt);
    updatePools(dt);
    updatePickups(dt);
    updateProps(dt);
    updateFx(dt);
    if (G.cleared) {
        G.clearTimer -= dt;
        if (G.clearTimer <= 0) finish(true);
    }
}

function updatePlayer(dt) {
    const p = G.player;
    let { x, y } = G.input;
    const len = Math.hypot(x, y);
    if (len > 1) { x /= len; y /= len; }
    p.moving = len > 0.15;
    if (p.moving) {
        const l = Math.max(len, 0.0001);
        p.facing = { x: x / l, y: y / l };
        if (Math.abs(x) > 0.2) p.face = x < 0 ? -1 : 1;
        p.walk += dt * 8;
    }
    // 서리 구슬에 맞으면 잠깐 느려진다
    const chill = p.chill > 0 ? 0.75 : 1;
    if (p.chill > 0) p.chill -= dt;
    p.x += x * p.speed * chill * dt;
    p.y += y * p.speed * chill * dt;
    if (p.iframes > 0) p.iframes -= dt;
    if (p.hurt > 0) p.hurt -= dt;
    if (G.stats.regen > 0) heal(G.stats.regen * dt, true);
}

export function heal(n, silent) {
    const p = G.player;
    const before = p.hp;
    p.hp = Math.min(p.maxHp, p.hp + n);
    if (!silent && p.hp > before) {
        floatNum(p.x, p.y - 22, '+' + Math.round(p.hp - before), 'g');
        sfx('heal');
    }
}

function hurtPlayer(dmg, src = '?') {
    const p = G.player;
    if (p.iframes > 0 || G.cleared) return;
    const final = Math.max(1, dmg * G.diff.dmg - G.stats.armor);
    p.hp -= final;
    G.hurtBy[src] = (G.hurtBy[src] || 0) + final;
    p.iframes = 0.5;
    p.hurt = 0.25;
    G.shake = Math.max(G.shake, 3);
    sfx('hurt');
    if (p.hp <= 0) {
        if (G.revives > 0) {
            G.revives--;
            p.hp = p.maxHp * 0.5;
            p.iframes = 3;
            screenBomb(9999, false);
            banner('불사조의 깃털이 타올랐다!', '#ffb347');
            sfx('revive');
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

const ENDLESS_TIERS = [
    ['bat', 'rat', 'slime'], ['scarecrow', 'vine', 'wolf', 'mushroom'], ['archer', 'ghost', 'zombie', 'candle'],
    ['knight', 'wisp', 'frostbat'], ['yeti', 'shade', 'eye'], ['husk', 'shade', 'eye', 'knight']
];
function endlessWave() {
    const m = G.time / 60;
    const tier = Math.min(ENDLESS_TIERS.length - 1, Math.floor(m / 2));
    const types = [...ENDLESS_TIERS[tier], ...(tier > 0 ? ENDLESS_TIERS[tier - 1] : [])];
    return [types, Math.min(12, 1.8 + m * 0.65), Math.min(400, 50 + m * 25)];
}

function updateSpawning(dt) {
    if (G.cleared) return;
    let types, rate, max;
    if (G.endless) {
        [types, rate, max] = endlessWave();
        if (G.time >= G.nextEndlessBoss) {
            G.nextEndlessBoss += 180;
            const keys = Object.keys(BOSSES);
            const idx = Math.floor(G.time / 180) - 1;
            spawnBoss(keys[idx % keys.length], false, 1 + G.time / 500);
        }
    } else {
        const waves = G.stage.waves;
        while (G.waveIdx < waves.length - 1 && G.time >= waves[G.waveIdx + 1][0]) G.waveIdx++;
        [, types, rate, max] = waves[G.waveIdx];
        for (const [t, ev] of G.stage.events) {
            if (G.time >= t && !G.eventsDone.has(t)) { G.eventsDone.add(t); runEvent(ev); }
        }
        if (!G.midBossDone && G.time >= STAGE_LENGTH / 2) { G.midBossDone = true; spawnBoss(G.stage.midBoss, false); }
        if (!G.bossSpawned && G.time >= STAGE_LENGTH) { G.bossSpawned = true; spawnBoss(G.stage.boss, true); }
    }
    // 정해진 때마다 황금 정예가 나타나 상자를 떨군다
    if (G.time >= G.nextElite) {
        G.nextElite += G.endless ? 50 : 60;
        const strongest = types.reduce((a, b) => ENEMIES[a].hp >= ENEMIES[b].hp ? a : b);
        spawnEnemy(strongest, null, { elite: true });
    }
    if (G.boss) rate *= G.boss.final ? 0.3 : 0.5;
    if (G.bossSpawned && !G.boss) rate = 0;
    // 화면이 너무 비면 빨리 채운다 (최소 밀도)
    const living = G.enemies.length;
    if (!G.boss && living < max * 0.35) rate *= 2.5;
    G.spawnAcc += rate * G.diff.spawn * dt;
    while (G.spawnAcc >= 1) {
        G.spawnAcc--;
        if (G.enemies.length < max) spawnEnemy(pick(types));
    }
}

function spawnPoint(extra = 16) {
    const v = G.view, p = G.player;
    // 화면 테두리 바로 바깥, 이동 방향 쪽을 조금 더 자주
    const hw = v.w / 2 + extra, hh = v.h / 2 + extra;
    let a = Math.random() * TAU;
    if (p.moving && Math.random() < 0.35) a = Math.atan2(p.facing.y, p.facing.x) + rand(-0.9, 0.9);
    const cx = Math.cos(a), cy = Math.sin(a);
    const k = Math.min(hw / Math.abs(cx || 1e-6), hh / Math.abs(cy || 1e-6));
    return { x: p.x + cx * k, y: p.y + cy * k };
}

export function spawnEnemy(type, pos, opts = {}) {
    const def = ENEMIES[type];
    if (!def) return null;
    const p = pos || spawnPoint();
    const elite = !!opts.elite;
    const hp = def.hp * enemyHpScale() * (elite ? 14 : 1);
    const e = {
        type, def, x: p.x, y: p.y, r: def.r * (elite ? 2 : 1), hp, maxHp: hp,
        speed: def.speed * rand(0.9, 1.1) * (elite ? 0.95 : 1), dmg: def.dmg * (1 + G.time / 900) * (elite ? 1.5 : 1),
        xp: def.xp * (elite ? 8 : 1), behavior: def.behavior || 'chase', elite,
        t: Math.random() * 3, state: 0, flash: 0, slow: 0, freeze: 0, kx: 0, ky: 0, hitCd: {}, dir: 1,
        vx: opts.vx || 0, vy: opts.vy || 0, swarm: !!opts.swarm, life: opts.life || 0, z: 0,
        anim: Math.random() * 2
    };
    G.enemies.push(e);
    return e;
}

function runEvent(ev) {
    const [kind, type] = ev.split(':');
    const p = G.player;
    if (kind === 'ring') {
        const n = 28;
        const R = Math.max(G.view.w, G.view.h) * 0.55;
        for (let i = 0; i < n; i++) {
            const a = i / n * TAU;
            spawnEnemy(type, { x: p.x + Math.cos(a) * R, y: p.y + Math.sin(a) * R });
        }
        banner('포위당했다!', '#ff8a6b');
    } else if (kind === 'swarm') {
        const a = Math.random() * TAU;
        const dx = Math.cos(a), dy = Math.sin(a);
        const sx = p.x - dx * G.view.w * 0.8, sy = p.y - dy * G.view.w * 0.8;
        for (let i = 0; i < 40; i++) {
            const off = rand(-90, 90);
            spawnEnemy(type, { x: sx - dy * off + rand(-40, 0) * dx, y: sy + dx * off + rand(-40, 0) * dy },
                { swarm: true, vx: dx * 95, vy: dy * 95, life: 9 });
        }
        banner('무리가 몰려온다!', '#ff8a6b');
    }
    sfx('alarm');
}

export function spawnBoss(id, final, hpMult = 1) {
    const def = BOSSES[id];
    const p = spawnPoint(-10);
    const hp = def.hp * G.diff.hp * hpMult;
    const b = {
        type: id, def, boss: true, final, x: p.x, y: p.y, r: 14, hp, maxHp: hp, speed: def.speed,
        dmg: def.dmg, xp: def.xp, behavior: 'boss', elite: false, t: 0, patternIdx: 0, patternT: 2.5,
        action: null, actionT: 0, flash: 0, slow: 0, freeze: 0, kx: 0, ky: 0, hitCd: {}, dir: 1, spiralA: 0, z: 0, anim: 0
    };
    G.enemies.push(b);
    G.boss = b;
    G.shake = 6;
    sfx('boss');
    emit('boss', b);
    return b;
}

// ───────────────────────── 공간 나눔 (충돌 검사용) ─────────────────────────
const CELL = 24;
const key = (gx, gy) => ((gx + 32768) << 16) | ((gy + 32768) & 0xffff);
function buildGrid() {
    const grid = G.grid;
    grid.clear();
    for (const e of G.enemies) {
        if (e.hp <= 0) continue;
        const k = key(Math.floor(e.x / CELL), Math.floor(e.y / CELL));
        let arr = grid.get(k);
        if (!arr) grid.set(k, arr = []);
        arr.push(e);
    }
}
// (x,y) 반경 r 안에 닿는 적마다 fn 호출. fn이 true를 돌려주면 멈춘다
function forNear(x, y, r, fn) {
    const big = r + 30;
    const x0 = Math.floor((x - big) / CELL), x1 = Math.floor((x + big) / CELL);
    const y0 = Math.floor((y - big) / CELL), y1 = Math.floor((y + big) / CELL);
    for (let gx = x0; gx <= x1; gx++) for (let gy = y0; gy <= y1; gy++) {
        const arr = G.grid.get(key(gx, gy));
        if (!arr) continue;
        for (const e of arr) {
            if (e.hp <= 0 || e.phased) continue;
            const rr = r + e.r;
            if ((e.x - x) ** 2 + (e.y - y) ** 2 > rr * rr) continue;
            if (fn(e)) return;
        }
    }
}

// ───────────────────────── 무기 ─────────────────────────
function nearestEnemies(n, maxDist = 160) {
    const p = G.player;
    const arr = [];
    for (const e of G.enemies) {
        if (e.phased || e.hp <= 0) continue;
        const d = dist2(e, p);
        if (d < maxDist * maxDist) arr.push([d, e]);
    }
    arr.sort((a, b) => a[0] - b[0]);
    return arr.slice(0, n).map(x => x[1]);
}

function onScreenEnemies() {
    const v = G.view, p = G.player;
    return G.enemies.filter(e => !e.phased && e.hp > 0 && Math.abs(e.x - p.x) < v.w / 2 && Math.abs(e.y - p.y) < v.h / 2);
}

function updateWeapons(dt) {
    for (const w of G.weapons) {
        const st = weaponStats(w);
        w.t += dt;
        if (w.id === 'orbit') { updateOrbit(w, st, dt); continue; }
        if (w.id === 'aura') { updateAura(w, st, dt); continue; }
        if (w.id === 'spirit') { updateSpirit(w, st, dt); continue; }
        if (w.evo === 'purespring') { updateSpring(w, st, dt); continue; }
        if (w.evo === 'galewing') { updateGale(w, st, dt); continue; }
        w.timer -= dt;
        if (w.timer > 0) continue;
        fireWeapon(w, st);
        w.timer = w.evo === 'starstorm' ? 0.1 : w.evo === 'judgement' ? st.cooldown * 0.55 : st.cooldown;
    }
}

function fireWeapon(w, st) {
    const p = G.player;
    switch (w.id) {
        case 'bolt': {
            if (w.evo === 'starstorm') {
                const targets = nearestEnemies(10);
                const t = targets.length ? pick(targets) : null;
                const a = t ? Math.atan2(t.y - p.y, t.x - p.x) : Math.random() * TAU;
                shoot(w, p.x, p.y - 6, a, st.speed * 1.3, st.damage, 999, 4, 1.8, 'star');
                sfx('bolt');
                break;
            }
            const targets = nearestEnemies(st.amount);
            if (G.boss && !G.boss.phased && st.amount > 1 && dist2(G.boss, p) < 180 * 180 && !targets.includes(G.boss)) targets.splice(Math.min(targets.length, st.amount - 1), 1, G.boss);
            for (let i = 0; i < st.amount; i++) {
                const t = targets[i % Math.max(1, targets.length)];
                const a = t ? Math.atan2(t.y - p.y, t.x - p.x) + (i >= targets.length ? rand(-0.3, 0.3) : 0) : rand(0, TAU);
                shoot(w, p.x, p.y - 6, a, st.speed, st.damage, st.pierce, 3, 1.8, 'bolt', i * 0.07);
            }
            sfx('bolt');
            break;
        }
        case 'blade': {
            const evo = w.evo === 'dawnblade';
            const side = p.face;
            const reach = (evo ? 62 : 44) * st.area;
            const tall = (evo ? 40 : 16) * st.area;
            const dirs = evo ? [1, -1] : st.amount >= 2 ? [side, -side] : [side];
            dirs.forEach((d, i) => {
                const delay = i * 0.1;
                G.fx.push({ kind: 'slash', side: d, reach, tall, t: -delay, life: 0.2, evo, follow: true, x: p.x, y: p.y, w, dmg: st.damage, hit: false });
            });
            // 3개 이상이면 위·아래로도
            if (!evo) for (let i = 2; i < st.amount; i++) G.fx.push({ kind: 'slash', side: i % 2 ? side : -side, reach: reach * 0.9, tall, t: -0.2 - i * 0.08, life: 0.2, follow: true, x: p.x, y: p.y, w, dmg: st.damage, hit: false, dy: i % 2 ? -14 : 14 });
            sfx('swing');
            break;
        }
        case 'boomerang': {
            const targets = nearestEnemies(st.amount, 200);
            for (let i = 0; i < st.amount; i++) {
                const t = targets[i];
                const a = t ? Math.atan2(t.y - p.y, t.x - p.x) : Math.atan2(p.facing.y, p.facing.x) + i * 0.6;
                const s = shoot(w, p.x, p.y - 4, a, st.speed, st.damage, 999, 5 * st.area, 3, 'boom', i * 0.12);
                s.boomerang = true;
                s.hitInterval = 0.35;
                s.scale = st.area;
            }
            sfx('swing');
            break;
        }
        case 'lightning': {
            const pool = onScreenEnemies();
            const n = st.amount;
            if (G.boss && pool.includes(G.boss)) { pool.splice(pool.indexOf(G.boss), 1); pool.unshift(G.boss); }
            for (let i = 0; i < n && pool.length; i++) {
                const idx = i === 0 && pool[0] === G.boss ? 0 : Math.floor(Math.random() * pool.length);
                const t = pool.splice(idx, 1)[0];
                strike(w, t.x, t.y, st.damage, 14 * st.area);
                if (w.evo === 'judgement') {
                    let from = t;
                    const hitSet = new Set([t]);
                    for (let c = 0; c < 4; c++) {
                        let next = null;
                        forNear(from.x, from.y, 60, e => { if (!hitSet.has(e)) { next = e; return true; } return false; });
                        if (!next) break;
                        hitSet.add(next);
                        G.fx.push({ kind: 'chain', x: from.x, y: from.y - 4, x2: next.x, y2: next.y - 4, t: 0, life: 0.18, seed: Math.random() });
                        damageEnemy(next, st.damage * 0.7, w, 0, 0, 0);
                        from = next;
                    }
                }
            }
            if (n && pool.length >= 0) sfx('thunder');
            break;
        }
        case 'holywater': {
            const targets = nearestEnemies(st.amount, 140);
            for (let i = 0; i < st.amount; i++) {
                const t = targets[i];
                const tx = t ? t.x : p.x + rand(-70, 70);
                const ty = t ? t.y : p.y + rand(-60, 60);
                G.fx.push({ kind: 'flask', x: p.x, y: p.y, sx: p.x, sy: p.y - 8, tx, ty, t: -i * 0.1, life: 0.5, w, st });
            }
            sfx('throw');
            break;
        }
        case 'frost': {
            const base = Math.atan2(p.facing.y, p.facing.x);
            const evo = w.evo === 'glacier';
            for (let i = 0; i < st.amount; i++) {
                const a = base + (i - (st.amount - 1) / 2) * 0.14;
                const s = shoot(w, p.x, p.y - 6, a, st.speed * (evo ? 0.8 : 1), st.damage * (evo ? 1.6 : 1), evo ? 999 : st.pierce, evo ? 8 : 3, 1.6, evo ? 'glacier' : 'spear', i * 0.05);
                s.slow = evo ? 0 : 1.6;
                s.freeze = evo ? 1.5 : 0;
            }
            sfx('ice');
            break;
        }
        case 'hammer': {
            const evo = w.evo === 'titanhammer';
            for (let i = 0; i < st.amount; i++) {
                const side = i % 2 ? -1 : 1;
                const vx = side * (14 + i * 9) * (p.face) + rand(-6, 6);
                const s = shoot(w, p.x, p.y - 8, 0, 0, st.damage * (evo ? 1.4 : 1), evo ? 999 : st.pierce, (evo ? 9 : 5) * st.area, 3, evo ? 'hammer_big' : 'hammer', i * 0.12);
                s.vx = vx;
                s.vy = -st.speed * rand(0.95, 1.08);
                s.gravity = 190;
                s.spin = side * 12;
                s.scale = st.area;
                s.hitInterval = evo ? 0.4 : 0;
                if (evo) s.quake = 0;
            }
            sfx('throw');
            break;
        }
    }
}

function shoot(w, x, y, a, speed, damage, pierce, r, life, kind, delay = 0) {
    const s = { w, x, y, vx: Math.cos(a) * speed, vy: Math.sin(a) * speed, a, damage, pierce, r, life, maxLife: life, kind, delay, hits: new Map(), t: 0, rot: 0, scale: 1 };
    G.shots.push(s);
    return s;
}

function strike(w, x, y, damage, radius) {
    G.fx.push({ kind: 'lightning', x, y, r: radius, t: 0, life: 0.28, seed: Math.random() });
    forNear(x, y, radius, e => { damageEnemy(e, damage, w, 0, 0, 0); return false; });
    hitProps(x, y, radius);
    sparks(x, y, '#e8d0ff', 6, 60);
}

function updateOrbit(w, st, dt) {
    const evo = w.evo === 'sunorbit';
    if (!evo) {
        if (w.active > 0) w.active -= dt;
        else {
            w.timer -= dt;
            if (w.timer <= 0) { w.active = st.duration; w.timer = st.cooldown; sfx('orbit'); }
        }
    }
    w.on = evo || w.active > 0;
    w.fade = evo ? 1 : Math.min(1, w.active * 4);
    if (!w.on) { w.orbs = []; return; }
    w.angle += st.speed * (evo ? 1.2 : 1) * dt;
    const radius = 32 * st.area * (evo ? 1.25 : 1);
    const orbR = 5 * st.area * (evo ? 1.5 : 1);
    const n = st.amount + (evo ? 1 : 0);
    const p = G.player;
    w.orbs = [];
    for (let i = 0; i < n; i++) {
        const a = w.angle + i / n * TAU;
        const ox = p.x + Math.cos(a) * radius, oy = p.y - 6 + Math.sin(a) * radius;
        w.orbs.push({ x: ox, y: oy, r: orbR, evo });
        forNear(ox, oy, orbR, e => {
            if ((e.hitCd.orbit || 0) > G.time) return false;
            e.hitCd.orbit = G.time + 0.45;
            damageEnemy(e, st.damage, w, Math.cos(a + 1.5), Math.sin(a + 1.5), 5);
            return false;
        });
        hitProps(ox, oy, orbR);
    }
}

function updateAura(w, st, dt) {
    const evo = w.evo === 'lifesanctum';
    w.radius = 26 * st.area * (evo ? 1.35 : 1);
    w.timer -= dt;
    if (w.timer > 0) return;
    w.timer = st.cooldown;
    w.pulse = 0.15;
    const p = G.player;
    forNear(p.x, p.y - 4, w.radius, e => {
        const dx = e.x - p.x, dy = e.y - p.y;
        const d = Math.hypot(dx, dy) || 1;
        e.slow = Math.max(e.slow, 0.3);
        damageEnemy(e, st.damage * (evo ? 1.5 : 1), w, dx / d, dy / d, 4, true);
        if (evo && e.hp <= 0) heal(0.6, true);
        return false;
    });
    hitProps(p.x, p.y, w.radius);
}

function updateSpring(w, st, dt) {
    if (!w.spring) {
        w.spring = { x: G.player.x, y: G.player.y, r: 0, tick: 0, life: Infinity, maxLife: Infinity, w, damage: 0, evo: true, t: 0 };
        G.pools.push(w.spring);
    }
    const sp = w.spring;
    sp.x += (G.player.x - sp.x) * Math.min(1, dt * 3);
    sp.y += (G.player.y - sp.y) * Math.min(1, dt * 3);
    sp.r = (34 + Math.sin(G.time * 2) * 4) * st.area;
    sp.damage = st.damage * 1.5;
}

function updateGale(w, st, dt) {
    w.angle += dt * 2.4;
    const n = st.amount + 2;
    const p = G.player;
    w.orbs = [];
    for (let i = 0; i < n; i++) {
        const a = w.angle * (i % 2 ? -1 : 1) + i / n * TAU;
        const rad = (40 + Math.sin(G.time * 1.6 + i) * 28) * st.area;
        const ox = p.x + Math.cos(a) * rad, oy = p.y - 4 + Math.sin(a) * rad;
        const orbR = 6 * st.area;
        w.orbs.push({ x: ox, y: oy, r: orbR, rot: G.time * 14 });
        forNear(ox, oy, orbR, e => {
            if ((e.hitCd.gale || 0) > G.time) return false;
            e.hitCd.gale = G.time + 0.3;
            damageEnemy(e, st.damage, w, Math.cos(a), Math.sin(a), 6);
            return false;
        });
        hitProps(ox, oy, orbR);
    }
}

// 반딧불: 정해진 시간 동안 플레이어 곁을 맴돌다 적에게 쏜살같이 날아든다
function updateSpirit(w, st, dt) {
    const evo = w.evo === 'swarm';
    const p = G.player;
    if (!evo) {
        if (w.active > 0) w.active -= dt;
        else {
            w.timer -= dt;
            if (w.timer <= 0) { w.active = st.duration; w.timer = st.cooldown + st.duration; sfx('spirit'); }
        }
    }
    const want = (evo || w.active > 0) ? st.amount + (evo ? 3 : 0) : 0;
    while (w.flies.length < want) w.flies.push({ x: p.x + rand(-10, 10), y: p.y - 10 + rand(-10, 10), vx: 0, vy: 0, target: null, cd: rand(0, 0.4), ph: Math.random() * TAU });
    if (w.flies.length > want) w.flies.length = want;
    const speed = st.speed * (evo ? 1.3 : 1);
    for (const f of w.flies) {
        f.cd -= dt;
        f.ph += dt * 6;
        if (f.target && (f.target.hp <= 0 || f.target.phased || dist2(f.target, p) > 160 * 160)) f.target = null;
        if (!f.target && f.cd <= 0) {
            const near = nearestEnemies(6, 130);
            f.target = near.length ? pick(near) : null;
        }
        let tx, ty, acc;
        if (f.target) { tx = f.target.x; ty = f.target.y - 4; acc = 9; }
        else { tx = p.x + Math.cos(f.ph * 0.5) * 16; ty = p.y - 12 + Math.sin(f.ph * 0.7) * 8; acc = 5; }
        const dx = tx - f.x, dy = ty - f.y;
        const d = Math.hypot(dx, dy) || 1;
        f.vx += (dx / d * speed - f.vx) * Math.min(1, dt * acc);
        f.vy += (dy / d * speed - f.vy) * Math.min(1, dt * acc);
        f.x += f.vx * dt;
        f.y += f.vy * dt;
        if (f.target && d < f.target.r + 3) {
            damageEnemy(f.target, st.damage * (evo ? 1.3 : 1), w, f.vx / speed, f.vy / speed, 3);
            f.vx *= -0.6; f.vy *= -0.6;
            f.target = null;
            f.cd = 0.25;
        }
        if (G.parts.length < 900 && Math.random() < dt * 20) G.parts.push({ x: f.x, y: f.y, vx: 0, vy: 6, life: 0.4, t: 0, color: evo ? '#ff9ecb' : '#ffe066', size: 1 });
    }
}

function updateShots(dt) {
    const p = G.player;
    for (let i = G.shots.length - 1; i >= 0; i--) {
        const s = G.shots[i];
        if (s.delay > 0) { s.delay -= dt; s.x = p.x; s.y = p.y - 6; continue; }
        s.t += dt;
        s.life -= dt;
        if (s.boomerang) {
            const back = s.t > 0.55;
            if (back) {
                const dx = p.x - s.x, dy = p.y - 4 - s.y;
                const d = Math.hypot(dx, dy) || 1;
                const sp = Math.hypot(s.vx, s.vy) + 300 * dt;
                s.vx += (dx / d * sp - s.vx) * Math.min(1, dt * 6);
                s.vy += (dy / d * sp - s.vy) * Math.min(1, dt * 6);
                if (d < 8 && s.t > 0.8) { G.shots.splice(i, 1); continue; }
            } else {
                s.vx *= 1 - dt * 1.6;
                s.vy *= 1 - dt * 1.6;
            }
            s.rot += dt * 18;
        }
        if (s.gravity) { s.vy += s.gravity * dt; s.rot += s.spin * dt; }
        s.x += s.vx * dt;
        s.y += s.vy * dt;
        if (s.kind === 'bolt' || s.kind === 'star') {
            if (G.parts.length < 900 && Math.random() < 0.7) G.parts.push({ x: s.x, y: s.y, vx: rand(-6, 6), vy: rand(-6, 6), life: 0.22, t: 0, color: s.kind === 'star' ? '#fff2a8' : '#f59a3a', size: 1 });
        }
        if (s.quake !== undefined) {
            s.quake -= dt;
            if (s.quake <= 0) {
                s.quake = 0.3;
                G.fx.push({ kind: 'ring', x: s.x, y: s.y, r: 16 * s.scale, t: 0, life: 0.25, color: '#ffe066' });
                forNear(s.x, s.y, 16 * s.scale, e => { damageEnemy(e, s.damage * 0.4, s.w, 0, 0, 3, true); return false; });
            }
        }
        if (s.life <= 0) { G.shots.splice(i, 1); continue; }
        let done = false;
        forNear(s.x, s.y, s.r, e => {
            const last = s.hits.get(e);
            if (last !== undefined && (!s.hitInterval || G.time - last < s.hitInterval)) return false;
            s.hits.set(e, G.time);
            const d = Math.hypot(s.vx, s.vy) || 1;
            damageEnemy(e, s.damage, s.w, s.vx / d, s.vy / d, s.kind === 'glacier' ? 2 : 4);
            if (s.slow) e.slow = Math.max(e.slow, s.slow);
            if (s.freeze && !e.boss) e.freeze = Math.max(e.freeze, s.freeze);
            s.pierce--;
            if (s.pierce <= 0) { done = true; return true; }
            return false;
        });
        hitProps(s.x, s.y, s.r);
        if (done) {
            if (s.kind === 'bolt') sparks(s.x, s.y, '#ffb347', 4, 40);
            G.shots.splice(i, 1);
        }
    }
}

function updatePools(dt) {
    for (let i = G.pools.length - 1; i >= 0; i--) {
        const pool = G.pools[i];
        pool.life -= dt;
        pool.tick -= dt;
        pool.t = (pool.t || 0) + dt;
        if (pool.life <= 0) { G.pools.splice(i, 1); continue; }
        if (pool.tick > 0) continue;
        pool.tick = 0.3;
        forNear(pool.x, pool.y, pool.r * 0.9, e => { damageEnemy(e, pool.damage, pool.w, 0, 0, 0, true); return false; });
        hitProps(pool.x, pool.y, pool.r);
    }
}

// ───────────────────────── 피해 ─────────────────────────
export function damageEnemy(e, dmg, w, kx, ky, kb, quiet) {
    if (e.hp <= 0 || e.phased) return 0;
    const crit = Math.random() < 0.05 + G.stats.luck * 0.1;
    const amount = dmg * (crit ? 2 : 1) * rand(0.92, 1.08);
    e.hp -= amount;
    e.flash = 0.08;
    if (!e.boss && kb) { e.kx += kx * kb * 14 / (e.elite ? 3 : 1); e.ky += ky * kb * 14 / (e.elite ? 3 : 1); }
    const k = w.evo || w.id;
    G.damageBy[k] = (G.damageBy[k] || 0) + amount;
    if (save.settings.damageNumbers && (!quiet || crit || Math.random() < 0.25)) {
        floatNum(e.x + rand(-4, 4), e.y - (e.boss ? 30 : e.elite ? 20 : 12), Math.round(amount), crit ? 'y' : 'w');
    }
    if (!quiet) sfx('hit');
    if (e.hp <= 0) killEnemy(e);
    return amount;
}

function killEnemy(e) {
    G.kills++;
    save.kills[e.boss ? e.type : e.type] = (save.kills[e.type] || 0) + 1;
    G.corpses.push({ e, t: 0 });
    const luck = G.stats.luck;
    if (e.boss) {
        G.bossKills++;
        G.shake = 10;
        G.flash = 0.3; G.flashColor = '#ffffff';
        G.hitStop = 0.12;
        sfx('bossdown');
        sparks(e.x, e.y - 12, e.def.color, 50, 140);
        for (let i = 0; i < 16; i++) dropGem(e.x + rand(-24, 24), e.y + rand(-20, 20), Math.ceil(e.xp / 8));
        for (let i = 0; i < 10; i++) G.pickups.push(makePickup('coin', e.x + rand(-20, 20), e.y + rand(-16, 16), 5));
        G.pickups.push(makePickup('chest', e.x, e.y, 1, { boss: true }));
        if (G.boss === e) G.boss = null;
        if (e.final && !G.endless) {
            G.cleared = true;
            G.clearTimer = 4;
            for (const o of G.enemies) if (o !== e && o.hp > 0) { o.hp = 0; G.corpses.push({ e: o, t: 0 }); }
            G.eshots.length = 0;
            G.marks.length = 0;
            emit('stageClear');
        }
        emit('bossDown', e);
    } else {
        sfx('kill');
        sparks(e.x, e.y - 4, e.def.color, e.elite ? 24 : 4, e.elite ? 90 : 45);
        dropGem(e.x, e.y, e.xp);
        if (Math.random() < 0.05 + luck * 0.05) G.pickups.push(makePickup(Math.random() < 0.12 ? 'bag' : 'coin', e.x + 3, e.y, 2));
        if (e.elite) {
            G.pickups.push(makePickup('chest', e.x, e.y, 1, { boss: false }));
            G.shake = Math.max(G.shake, 4);
        }
        if (Math.random() < 0.0012) G.pickups.push(makePickup('magnet', e.x, e.y, 1));
    }
}

function dropGem(x, y, value) {
    // 너무 많으면 멀리 있는 보석에 합친다 (큰 보석이 된다)
    if (G.pickups.length > 420) {
        const old = G.pickups.find(p => p.kind === 'gem' && !p.magnet);
        if (old) { old.value += value; return; }
    }
    G.pickups.push(makePickup('gem', x, y, value));
}

function makePickup(kind, x, y, value, extra = {}) {
    // 떨어질 때 살짝 튀어 오른다
    return { kind, x, y, value, vx: 0, vy: 0, magnet: false, t: 0, pop: kind === 'gem' ? 0 : 0.35, ...extra };
}

export function screenBomb(dmg, fromItem = true) {
    G.flash = 0.35; G.flashColor = '#ffd27a';
    G.shake = 8;
    sfx('explode');
    for (const e of onScreenEnemies()) damageEnemy(e, e.boss ? dmg * 0.05 : dmg, { id: 'bomb' }, 0, 0, 0, true);
    G.eshots.length = 0;
    G.fx.push({ kind: 'ring', x: G.player.x, y: G.player.y, r: Math.max(G.view.w, G.view.h) * 0.7, t: 0, life: 0.5, color: '#ffd27a' });
    if (fromItem) banner('등불 기름이 폭발했다!', '#ffcf6b');
}

// ───────────────────────── 적 ─────────────────────────
function updateEnemies(dt) {
    const p = G.player;
    const v = G.view;
    const far = Math.hypot(v.w, v.h) * 0.75;
    const frozen = G.freezeT > 0;
    for (let i = G.enemies.length - 1; i >= 0; i--) {
        const e = G.enemies[i];
        if (e.hp <= 0) { G.enemies.splice(i, 1); continue; }
        if (e.flash > 0) e.flash -= dt;
        if (frozen && !e.boss) { e.kx = 0; e.ky = 0; continue; }
        e.t += dt;
        if (e.slow > 0) e.slow -= dt;
        let speedMul = e.slow > 0 ? 0.5 : 1;
        if (e.freeze > 0) { e.freeze -= dt; speedMul = 0; }
        if (frozen) speedMul *= 0.35;
        e.anim += dt * (speedMul > 0 ? 1 : 0);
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
                if (d < 110 && e.t > 2) { e.state = 1; e.t = 0; e.dashDir = { x: dx / d, y: dy / d }; }
            } else if (e.state === 1) {
                sp = 0;
                if (e.t > 0.5) { e.state = 2; e.t = 0; }
            } else {
                mx = e.dashDir.x; my = e.dashDir.y; sp = e.speed * 4;
                if (e.t > 0.45) { e.state = 0; e.t = 0; }
            }
        } else if (e.behavior === 'ranged') {
            if (d < 70) { mx = -mx; my = -my; sp *= 0.7; }
            else if (d < 110) sp *= 0.2;
            if (e.t > 2.6 && d < 170 && speedMul > 0) {
                e.t = 0;
                const kind = e.def.shot || 'bone';
                enemyShot(e.x, e.y - 6, Math.atan2(dy, dx), kind === 'frost' ? 70 : 85, e.dmg * 0.8, kind);
            }
        } else if (e.behavior === 'phase') {
            e.phased = (e.t % 4) > 2.7;
            if (e.phased) sp *= 1.6;
        } else if (e.behavior === 'hop') {
            const ph = (e.t * 1.6) % 1;
            sp *= ph < 0.5 ? 2.2 : 0.1;
            e.z = ph < 0.5 ? Math.sin(ph * 2 * Math.PI) * 5 : 0;
        }
        const vx = mx * sp * speedMul + e.kx;
        const vy = my * sp * speedMul + e.ky;
        e.x += vx * dt;
        e.y += vy * dt;
        e.kx *= Math.max(0, 1 - dt * 10);
        e.ky *= Math.max(0, 1 - dt * 10);
        if (Math.abs(vx) > 1) e.dir = vx < 0 ? -1 : 1;
        // 이웃과 겹치지 않게 밀어낸다 (보스·무리 제외)
        if (!e.boss && !e.swarm) {
            const arr = G.grid.get(key(Math.floor(e.x / CELL), Math.floor(e.y / CELL)));
            if (arr && arr.length > 1) {
                let n = 0;
                for (const o of arr) {
                    if (o === e || o.boss) continue;
                    const ox = e.x - o.x, oy = e.y - o.y;
                    const od = Math.hypot(ox, oy);
                    const min = (e.r + o.r) * 0.85;
                    if (od > 0 && od < min) {
                        const push = (min - od) * 0.5;
                        e.x += ox / od * push;
                        e.y += oy / od * push;
                        if (++n > 4) break;
                    }
                }
            }
        }
        // 멀어진 적은 화면 근처로 다시 데려온다
        if (!e.boss && !e.swarm && d > far) {
            const sp2 = spawnPoint();
            e.x = sp2.x; e.y = sp2.y;
        }
        if (!e.phased && e.z < 3 && d < e.r + p.r) hurtPlayer(e.dmg, e.boss ? 'boss' : e.type);
    }
}

function enemyShot(x, y, a, speed, dmg, kind) {
    G.eshots.push({ x, y, vx: Math.cos(a) * speed, vy: Math.sin(a) * speed, dmg, r: kind === 'bigorb' ? 4 : 2.5, life: 6, kind, t: 0 });
    sfx('eshot');
}

function bossThink(b, dt, nx, ny, d) {
    b.patternT -= dt;
    if (b.action) {
        b.actionT -= dt;
        const act = b.action;
        if (act === 'charge-wind') {
            if (b.actionT <= 0) { b.action = 'charge'; b.actionT = 0.9; b.chargeDir = { x: nx, y: ny }; sfx('dash'); }
            return [0, 0, 0];
        }
        if (act === 'charge') {
            if (b.actionT <= 0) b.action = null;
            if (Math.random() < 0.5) sparks(b.x, b.y, '#cfc6d6', 1, 20);
            return [b.chargeDir.x, b.chargeDir.y, b.speed * 5];
        }
        if (act === 'spiral') {
            b.spiralT = (b.spiralT || 0) - dt;
            if (b.spiralT <= 0) {
                b.spiralT = 0.1;
                b.spiralA += 0.45;
                for (let k = 0; k < 3; k++) enemyShot(b.x, b.y - 16, b.spiralA + k * TAU / 3, 60, b.dmg * 0.6, 'bigorb');
            }
            if (b.actionT <= 0) b.action = null;
            return [nx, ny, b.speed * 0.3];
        }
        if (act === 'fade') {
            if (b.actionT <= 0) {
                const a = Math.random() * TAU;
                b.x = G.player.x + Math.cos(a) * 90;
                b.y = G.player.y + Math.sin(a) * 70;
                b.phased = false;
                b.action = null;
                for (let k = 0; k < 12; k++) enemyShot(b.x, b.y - 16, k / 12 * TAU, 55, b.dmg * 0.6, 'curse');
                sfx('warp');
            }
            return [0, 0, 0];
        }
        if (act === 'hop') {
            const k = 1 - b.actionT / 1.1;
            b.z = Math.sin(Math.min(1, k) * Math.PI) * 40;
            b.x += (b.hopTo.x - b.x) * Math.min(1, dt * 3);
            b.y += (b.hopTo.y - b.y) * Math.min(1, dt * 3);
            if (b.actionT <= 0) {
                b.z = 0;
                b.action = null;
                G.shake = 7;
                sfx('slam');
                G.fx.push({ kind: 'ring', x: b.x, y: b.y, r: 42, t: 0, life: 0.35, color: '#ffffff' });
                if (dist2(b, G.player) < 42 * 42) hurtPlayer(b.dmg, 'slam');
                for (let k = 0; k < 16; k++) enemyShot(b.x, b.y - 6, k / 16 * TAU, 70, b.dmg * 0.5, 'bigorb');
            }
            return [0, 0, 0];
        }
    }
    if (b.patternT <= 0) {
        const pat = b.def.patterns[b.patternIdx % b.def.patterns.length];
        b.patternIdx++;
        b.patternT = Math.max(2.2, 3.8 - G.time / 600);
        const [kind, arg] = pat.split(':');
        if (kind === 'ring') {
            const n = 20;
            for (let k = 0; k < n; k++) enemyShot(b.x, b.y - 16, k / n * TAU, 60, b.dmg * 0.6, 'bigorb');
        } else if (kind === 'fan') {
            const a = Math.atan2(ny, nx);
            for (let k = -3; k <= 3; k++) enemyShot(b.x, b.y - 16, a + k * 0.16, 90, b.dmg * 0.6, 'bigorb');
        } else if (kind === 'spiral') { b.action = 'spiral'; b.actionT = 2.2; }
        else if (kind === 'charge') { b.action = 'charge-wind'; b.actionT = 0.8; }
        else if (kind === 'summon') {
            for (let k = 0; k < 8; k++) {
                const a = k / 8 * TAU;
                spawnEnemy(arg, { x: b.x + Math.cos(a) * 30, y: b.y + Math.sin(a) * 30 });
            }
            sfx('summon');
        } else if (kind === 'teleport') { b.action = 'fade'; b.actionT = 0.8; b.phased = true; sfx('warp'); }
        else if (kind === 'rain') {
            const p = G.player;
            for (let k = 0; k < 7; k++) {
                const a = Math.random() * TAU, r = k === 0 ? 0 : rand(14, 70);
                G.marks.push({ x: p.x + Math.cos(a) * r + G.input.x * 20, y: p.y + Math.sin(a) * r + G.input.y * 20, r: 14, t: -k * 0.12, life: 1.1, dmg: b.dmg * 0.8, color: b.def.color });
            }
            sfx('warn');
        } else if (kind === 'hopslam') {
            b.action = 'hop'; b.actionT = 1.1; b.hopTo = { x: G.player.x, y: G.player.y };
        } else if (kind === 'nova') {
            for (let ring = 0; ring < 3; ring++) {
                const n = 18;
                for (let k = 0; k < n; k++) {
                    const s = { x: b.x, y: b.y - 16, vx: 0, vy: 0, dmg: b.dmg * 0.5, r: 2.5, life: 6, kind: 'curse', t: -ring * 0.35, a: k / n * TAU + ring * 0.17, speed: 75 };
                    s.vx = Math.cos(s.a) * s.speed; s.vy = Math.sin(s.a) * s.speed;
                    G.eshots.push(s);
                }
            }
            sfx('eshot');
        }
    }
    return [nx, ny, b.speed];
}

function updateEnemyShots(dt) {
    const p = G.player;
    for (let i = G.eshots.length - 1; i >= 0; i--) {
        const s = G.eshots[i];
        s.t += dt;
        if (s.t < 0) continue;
        if (G.freezeT > 0) continue;
        s.x += s.vx * dt;
        s.y += s.vy * dt;
        s.life -= dt;
        if (s.life <= 0) { G.eshots.splice(i, 1); continue; }
        if ((s.x - p.x) ** 2 + (s.y - (p.y - 6)) ** 2 < (s.r + p.r) ** 2) {
            hurtPlayer(s.dmg, 'shot:' + s.kind);
            if (s.kind === 'frost') p.chill = 0.8;
            G.eshots.splice(i, 1);
        }
    }
}

// 보스의 낙하 공격 표시: 시간이 다 되면 터진다
function updateMarks(dt) {
    const p = G.player;
    for (let i = G.marks.length - 1; i >= 0; i--) {
        const m = G.marks[i];
        m.t += dt;
        if (m.t >= m.life) {
            G.fx.push({ kind: 'ring', x: m.x, y: m.y, r: m.r, t: 0, life: 0.25, color: m.color });
            sparks(m.x, m.y, m.color, 6, 50);
            if (dist2(m, p) < (m.r + p.r) ** 2) hurtPlayer(m.dmg, 'mark');
            G.marks.splice(i, 1);
            sfx('boom');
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
        if (k.pop > 0) k.pop -= dt;
        const d2 = dist2(k, p);
        if (k.kind !== 'chest' && (k.magnet || d2 < mag2)) {
            if (!k.magnet) {
                // 끌려오기 전에 살짝 뒤로 튄다
                const d = Math.sqrt(d2) || 1;
                k.vx = (k.x - p.x) / d * 50;
                k.vy = (k.y - p.y) / d * 50;
                k.magnet = true;
                k.mt = 0;
            }
            k.mt += dt;
            const dx = p.x - k.x, dy = p.y - 4 - k.y;
            const d = Math.hypot(dx, dy) || 1;
            const sp = 60 + k.mt * 260;
            k.vx += (dx / d * sp - k.vx) * Math.min(1, dt * 8);
            k.vy += (dy / d * sp - k.vy) * Math.min(1, dt * 8);
            k.x += k.vx * dt;
            k.y += k.vy * dt;
        }
        if (d2 < (p.r + 5) ** 2 || (k.magnet && k.mt > 2)) {
            G.pickups.splice(i, 1);
            collect(k);
        }
    }
}

function collect(k) {
    switch (k.kind) {
        case 'gem': addXp(k.value); sfx('gem'); break;
        case 'coin': addGold(k.value); sfx('coin'); break;
        case 'bag': addGold(10); sfx('coin'); floatNum(G.player.x, G.player.y - 22, '+10', 'y'); break;
        case 'soup': heal(40); break;
        case 'magnet':
            for (const o of G.pickups) {
                if ((o.kind === 'gem' || o.kind === 'coin') && !o.magnet) { o.magnet = true; o.mt = 0; o.vx = 0; o.vy = 0; }
            }
            banner('자석이 보석을 끌어당긴다!', '#8fd8ff');
            sfx('magnet');
            break;
        case 'bomb': screenBomb(200); break;
        case 'hourglass':
            G.freezeT = 6;
            G.flash = 0.25; G.flashColor = '#b8f4ff';
            banner('시간이 멈췄다!', '#b8f4ff');
            sfx('freeze');
            break;
        case 'chest': emit('chest', openChest(k.boss)); break;
    }
}

export function addGold(n) {
    G.gold += n * (1 + G.stats.greed) * G.diff.gold;
}

function addXp(v) {
    G.xp += v * (1 + G.stats.growth);
    while (G.xp >= G.xpNext) {
        G.xp -= G.xpNext;
        G.level++;
        G.xpNext = xpFor(G.level);
        G.pendingLevels++;
    }
    if (G.pendingLevels) emit('levelup');
}

// ───────────────────────── 등불 기둥 (부수면 물건이 나온다) ─────────────────────────
function spawnProp(initial) {
    const p = G.player;
    const a = Math.random() * TAU;
    const d = initial ? rand(70, 170) : rand(G.view.w * 0.6, G.view.w * 0.9);
    G.props.push({ x: p.x + Math.cos(a) * d, y: p.y + Math.sin(a) * d, r: 5, dead: false, t: Math.random() * 6 });
}

function updateProps(dt) {
    G.propTimer -= dt;
    G.props = G.props.filter(pr => !pr.dead && dist2(pr, G.player) < 500 * 500);
    if (G.propTimer <= 0) {
        G.propTimer = 8;
        if (G.props.length < 4) spawnProp(false);
    }
    for (const pr of G.props) pr.t += dt;
}

function hitProps(x, y, r) {
    for (const pr of G.props) {
        if (!pr.dead && (pr.x - x) ** 2 + (pr.y - 8 - y) ** 2 < (pr.r + r + 4) ** 2) breakProp(pr);
    }
}

function breakProp(pr) {
    pr.dead = true;
    sparks(pr.x, pr.y - 10, '#ffb347', 12, 70);
    const r = Math.random();
    const luck = G.stats.luck;
    let kind = 'coin';
    if (r < 0.3) kind = 'soup';
    else if (r < 0.4 + luck * 0.04) kind = 'magnet';
    else if (r < 0.5 + luck * 0.04) kind = 'bomb';
    else if (r < 0.57 + luck * 0.04) kind = 'hourglass';
    else if (r < 0.75) kind = 'bag';
    G.pickups.push(makePickup(kind, pr.x, pr.y - 2, kind === 'coin' ? 3 : 1));
    sfx('break');
}

// ───────────────────────── 효과 ─────────────────────────
export function floatNum(x, y, text, color = 'w') {
    if (G.texts.length > 120) G.texts.shift();
    G.texts.push({ x, y, text: String(text), color, t: 0, life: 0.6 });
}

export function banner(text, color) {
    G.banner = { text, color, t: 0 };
}

export function sparks(x, y, color, n, speed) {
    for (let i = 0; i < n; i++) {
        if (G.parts.length > 900) G.parts.shift();
        const a = Math.random() * TAU;
        const s = rand(0.3, 1) * speed;
        G.parts.push({ x, y, vx: Math.cos(a) * s, vy: Math.sin(a) * s - speed * 0.3, life: rand(0.25, 0.6), t: 0, color, size: Math.random() < 0.3 ? 2 : 1, grav: 120 });
    }
}

function updateFx(dt) {
    for (let i = G.parts.length - 1; i >= 0; i--) {
        const q = G.parts[i];
        q.t += dt;
        q.x += q.vx * dt;
        q.y += q.vy * dt;
        if (q.grav) q.vy += q.grav * dt;
        q.vx *= 1 - dt * 3;
        q.vy *= 1 - dt * 2;
        if (q.t > q.life) G.parts.splice(i, 1);
    }
    for (let i = G.texts.length - 1; i >= 0; i--) {
        const t = G.texts[i];
        t.t += dt;
        t.y -= (t.t < 0.15 ? 40 : 6) * dt;
        if (t.t > t.life) G.texts.splice(i, 1);
    }
    for (let i = G.corpses.length - 1; i >= 0; i--) {
        G.corpses[i].t += dt;
        if (G.corpses[i].t > (G.corpses[i].e.boss ? 1.2 : 0.3)) G.corpses.splice(i, 1);
    }
    if (G.banner) { G.banner.t += dt; if (G.banner.t > 2.6) G.banner = null; }
    const p = G.player;
    for (let i = G.fx.length - 1; i >= 0; i--) {
        const f = G.fx[i];
        f.t += dt;
        if (f.t < 0) continue;
        if (f.follow) { f.x = p.x; f.y = p.y; }
        if (f.kind === 'slash' && !f.hit) {
            // 휘두르는 순간 한 번 판정
            f.hit = true;
            const cx = f.x, cy = f.y - 6 + (f.dy || 0);
            const evo = f.evo;
            forNear(cx + f.side * f.reach * 0.5, cy, Math.max(f.reach * 0.6, f.tall), e => {
                const ex = e.x - cx, ey = e.y - 4 - cy;
                if (Math.sign(ex) !== f.side && Math.abs(ex) > e.r) return false;
                if (Math.abs(ex) > f.reach + e.r || Math.abs(ey) > f.tall + e.r) return false;
                const dealt = damageEnemy(e, f.dmg, f.w, f.side, 0, 7);
                if (evo) heal(dealt * 0.008, true);
                return false;
            });
            hitProps(cx + f.side * f.reach * 0.5, cy, f.reach * 0.5);
        }
        if (f.kind === 'flask') {
            const k = Math.min(1, f.t / f.life);
            f.x = f.sx + (f.tx - f.sx) * k;
            f.y = f.sy + (f.ty - f.sy) * k - Math.sin(k * Math.PI) * 26;
            if (f.t >= f.life) {
                G.pools.push({ x: f.tx, y: f.ty, r: 18 * f.st.area, damage: f.st.damage, life: f.st.duration, maxLife: f.st.duration, tick: 0, w: f.w, t: 0 });
                sparks(f.tx, f.ty, '#b8f4ff', 8, 50);
                sfx('splash');
                G.fx.splice(i, 1);
                continue;
            }
        }
        if (f.t > f.life) G.fx.splice(i, 1);
    }
}

// ───────────────────────── 끝 ─────────────────────────
function finish(victory) {
    if (G.over) return;
    G.over = true;
    G.victory = victory;
    emit('end', { victory });
}

export function abandon() { finish(false); }
