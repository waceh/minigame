// 등불지기 밸런스 시험: 적을 피해 다니며 보석을 줍는 봇으로 판을 돌린다 (화면 없이 game.js만 사용)
// 실행: node scripts/survival_sim.mjs [판 수=4] [난이도=normal] [장=1,2,3,4,5] [등불지기=ria] [상점 단계=0]
import * as Game from '../js/survival/game.js';
import { WEAPONS, SHOP } from '../js/survival/data.js';
import { save } from '../js/survival/save.js';

const runs = +(process.argv[2] || 4);
const diff = process.argv[3] || 'normal';
const stages = (process.argv[4] || '1,2,3,4,5').split(',').map(Number);
const hero = process.argv[5] || 'ria';
const DT = 1 / 30;
const shopLv = +(process.argv[6] || 0);
for (const item of SHOP) if (!['revival', 'reroll', 'skip', 'banish'].includes(item.id)) save.shop[item.id] = Math.min(item.max, shopLv);

function choose(G) {
    const cs = Game.rollChoices();
    const score = c => {
        if (c.kind === 'weapon') return c.level === 1 ? (G.weapons.length < 4 ? 50 : 5) : 30 + c.level;
        if (c.kind === 'passive') {
            const pair = G.weapons.some(w => WEAPONS[w.id].evoPassive === c.id);
            return (pair ? 40 : 15) + (c.id === 'heart' || c.id === 'armor' ? 6 : 0);
        }
        return 1;
    };
    cs.sort((a, b) => score(b) - score(a));
    Game.applyChoice(cs[0]);
    G.pendingLevels--;
}

function bot(G) {
    const p = G.player;
    let ex = 0, ey = 0;
    for (const e of G.enemies) {
        const dx = p.x - e.x, dy = p.y - e.y;
        const d2 = dx * dx + dy * dy;
        if (d2 > 90 * 90) continue;
        const w = (e.boss ? 6 : 1) / Math.max(40, d2);
        ex += dx * w; ey += dy * w;
    }
    for (const s of G.eshots) {
        const dx = p.x - s.x, dy = p.y - s.y, d2 = dx * dx + dy * dy;
        if (d2 < 40 * 40) { ex += dx * 3 / Math.max(20, d2); ey += dy * 3 / Math.max(20, d2); }
    }
    for (const m of G.marks) {
        const dx = p.x - m.x, dy = p.y - m.y, d2 = dx * dx + dy * dy;
        if (d2 < (m.r + 10) ** 2) { ex += dx * 5 / Math.max(10, d2); ey += dy * 5 / Math.max(10, d2); }
    }
    // 보석이 많이 모인 쪽으로 (가까울수록, 클수록 끌린다)
    let gx = 0, gy = 0;
    for (const k of G.pickups) {
        const dx = k.x - p.x, dy = k.y - p.y, d2 = dx * dx + dy * dy;
        if (d2 > 170 * 170) continue;
        const w = (k.kind === 'chest' ? 30 : k.kind === 'gem' ? Math.min(8, k.value) : 2) / Math.max(100, d2);
        gx += dx * w; gy += dy * w;
    }
    const gl = Math.hypot(gx, gy);
    if (gl > 0) { gx /= gl; gy /= gl; }
    const el = Math.hypot(ex, ey);
    // 위험이 적을수록 보석을 더 적극적으로 줍는다
    const greed = el < 0.004 ? 1.2 : el < 0.012 ? 0.6 : 0.25;
    let mx = gx * greed, my = gy * greed;
    if (el > 0.0005) {
        const k = Math.min(1.5, el * 120);
        // 도망치면서 옆으로 돌아 포위를 피한다
        mx += (ex / el + -ey / el * 0.7) * k; my += (ey / el + ex / el * 0.7) * k;
    }
    // 가끔 크게 돈다 (구석에 갇히지 않게)
    mx += Math.cos(G.time * 0.3) * 0.25; my += Math.sin(G.time * 0.3) * 0.25;
    G.input.x = mx; G.input.y = my;
}

const results = {};
for (const st of stages) {
    let wins = 0;
    const rows = [];
    for (let r = 0; r < runs; r++) {
        const G = Game.newRun({ characterId: hero, stageId: st, difficulty: diff });
        let ended = null;
        Game.hooks.emit = (evt, data) => { if (evt === 'end') ended = data.victory; };
        let guard = 0;
        while (ended === null && guard++ < 30 * 60 * 12) {
            while (G.pendingLevels > 0) choose(G);
            bot(G);
            Game.update(DT, { w: 640, h: 360 });
        }
        if (ended) wins++;
        const left = G.pickups.filter(k => k.kind === 'gem').reduce((a, k) => a + k.value, 0);
        rows.push(`   hurt: ${Object.entries(G.hurtBy).sort((a, b) => b[1] - a[1]).slice(0, 4).map(([k, v]) => k + ' ' + Math.round(v)).join(', ')} | dps ${Math.round(Object.values(G.damageBy).reduce((a, b) => a + b, 0) / G.time)} | gems left ${left}`);
        rows.push(`${ended ? "WIN " : "LOSE"} gold=${Math.round(G.gold)} t=${G.time.toFixed(0)} lv=${G.level} kills=${G.kills} hp=${Math.round(G.player.hp)} w=${G.weapons.map(w => w.id + (w.evo ? '*' : w.level)).join(',')}`);
    }
    results[st] = wins;
    console.log(`stage ${st} (${diff}, ${hero}): ${wins}/${runs}`);
    for (const r of rows) console.log('   ' + r);
}
