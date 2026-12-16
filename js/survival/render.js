// 캔버스 렌더링: 배경, 소품, 적, 무기 효과, HUD
import { G, weaponStats, weaponName } from './game.js';
import { WEAPONS, EVOLUTIONS, PASSIVES, STAGE_LENGTH } from './data.js';
import { sprite, drawHero } from './sprites.js';
import { save } from './save.js';

const TAU = Math.PI * 2;

function hash(x, y) {
    let h = x * 374761393 + y * 668265263;
    h = (h ^ (h >> 13)) * 1274126177;
    return ((h ^ (h >> 16)) >>> 0) / 4294967295;
}

// ───────── 배경 장식 ─────────
function drawDeco(c, kind, x, y, s, t) {
    switch (kind) {
        case 'grass':
            c.strokeStyle = 'rgba(120,170,90,0.5)'; c.lineWidth = 2;
            for (let i = -1; i <= 1; i++) { c.beginPath(); c.moveTo(x + i * 4, y); c.quadraticCurveTo(x + i * 6, y - 6 * s, x + i * 7 + Math.sin(t + x) * 2, y - 11 * s); c.stroke(); }
            break;
        case 'flower':
            c.fillStyle = ['#ffd36b', '#ff8fb0', '#b0a0ff'][Math.floor(s * 10) % 3];
            for (let i = 0; i < 5; i++) { c.beginPath(); c.arc(x + Math.cos(i * 1.26) * 4, y + Math.sin(i * 1.26) * 4, 3, 0, TAU); c.fill(); }
            c.fillStyle = '#fff6d0'; c.beginPath(); c.arc(x, y, 2.5, 0, TAU); c.fill();
            break;
        case 'rock':
            c.fillStyle = 'rgba(0,0,0,0.25)'; c.beginPath(); c.ellipse(x + 3, y + 6 * s, 16 * s, 6 * s, 0, 0, TAU); c.fill();
            c.fillStyle = '#5b5e6a'; c.beginPath(); c.ellipse(x, y, 15 * s, 10 * s, 0, 0, TAU); c.fill();
            c.fillStyle = '#767a88'; c.beginPath(); c.ellipse(x - 4 * s, y - 3 * s, 8 * s, 5 * s, 0, 0, TAU); c.fill();
            break;
        case 'fence':
            c.fillStyle = '#6b4a2b';
            for (let i = 0; i < 3; i++) c.fillRect(x - 20 + i * 18, y - 20, 5, 22);
            c.fillRect(x - 22, y - 15, 46, 4); c.fillRect(x - 22, y - 7, 46, 4);
            break;
        case 'tree':
            c.fillStyle = 'rgba(0,0,0,0.3)'; c.beginPath(); c.ellipse(x, y + 4, 30 * s, 10 * s, 0, 0, TAU); c.fill();
            c.fillStyle = '#3a2a1e'; c.fillRect(x - 5 * s, y - 30 * s, 10 * s, 34 * s);
            c.fillStyle = '#1e3a24'; c.beginPath(); c.arc(x, y - 42 * s, 28 * s, 0, TAU); c.fill();
            c.fillStyle = '#28502f'; c.beginPath(); c.arc(x - 8 * s, y - 48 * s, 18 * s, 0, TAU); c.fill();
            break;
        case 'mushroom':
            c.fillStyle = '#e8dcc8'; c.fillRect(x - 3, y - 8, 6, 9);
            c.fillStyle = '#c94a6a'; c.beginPath(); c.arc(x, y - 8, 9, Math.PI, 0); c.fill();
            c.fillStyle = '#fff'; c.beginPath(); c.arc(x - 3, y - 12, 1.8, 0, TAU); c.arc(x + 4, y - 10, 1.5, 0, TAU); c.fill();
            break;
        case 'stump':
            c.fillStyle = '#4a3324'; c.beginPath(); c.ellipse(x, y, 14 * s, 9 * s, 0, 0, TAU); c.fill();
            c.fillStyle = '#8a6a4a'; c.beginPath(); c.ellipse(x, y - 4, 13 * s, 7 * s, 0, 0, TAU); c.fill();
            c.strokeStyle = '#5a4030'; c.beginPath(); c.ellipse(x, y - 4, 7 * s, 3.5 * s, 0, 0, TAU); c.stroke();
            break;
        case 'grave':
            c.fillStyle = 'rgba(0,0,0,0.3)'; c.fillRect(x - 12, y, 26, 6);
            c.fillStyle = '#6a6a78'; c.beginPath(); c.roundRect(x - 11, y - 26, 22, 28, [10, 10, 2, 2]); c.fill();
            c.fillStyle = '#4a4a56'; c.fillRect(x - 6, y - 16, 12, 2); c.fillRect(x - 1, y - 21, 2, 12);
            break;
        case 'cross':
            c.fillStyle = '#3a3a46'; c.fillRect(x - 2, y - 26, 5, 28); c.fillRect(x - 9, y - 18, 19, 5);
            break;
        case 'candle': {
            c.fillStyle = '#e8e0c8'; c.fillRect(x - 3, y - 10, 6, 12);
            const fl = 0.7 + Math.sin(t * 8 + x) * 0.3;
            const g = c.createRadialGradient(x, y - 14, 0, x, y - 14, 22);
            g.addColorStop(0, `rgba(255,200,100,${0.5 * fl})`); g.addColorStop(1, 'rgba(255,200,100,0)');
            c.fillStyle = g; c.beginPath(); c.arc(x, y - 14, 22, 0, TAU); c.fill();
            c.fillStyle = '#ffcf6b'; c.beginPath(); c.ellipse(x, y - 14, 2.5, 4 * fl, 0, 0, TAU); c.fill();
            break;
        }
        case 'ice':
            c.fillStyle = 'rgba(160,210,240,0.7)';
            c.beginPath(); c.moveTo(x - 12, y); c.lineTo(x - 6, y - 26 * s); c.lineTo(x, y - 8); c.lineTo(x + 6, y - 34 * s); c.lineTo(x + 12, y); c.fill();
            c.fillStyle = 'rgba(255,255,255,0.6)'; c.beginPath(); c.moveTo(x + 4, y - 4); c.lineTo(x + 6, y - 28 * s); c.lineTo(x + 8, y - 4); c.fill();
            break;
        case 'snowtree':
            c.fillStyle = '#4a3a2e'; c.fillRect(x - 4, y - 10, 8, 12);
            for (let i = 0; i < 3; i++) {
                c.fillStyle = '#2f5a4a'; c.beginPath(); c.moveTo(x - (24 - i * 6) * s, y - 8 - i * 14 * s); c.lineTo(x, y - (30 + i * 14) * s); c.lineTo(x + (24 - i * 6) * s, y - 8 - i * 14 * s); c.fill();
                c.fillStyle = '#f4f8ff'; c.beginPath(); c.moveTo(x - (12 - i * 3) * s, y - (19 + i * 14) * s); c.lineTo(x, y - (30 + i * 14) * s); c.lineTo(x + (12 - i * 3) * s, y - (19 + i * 14) * s); c.fill();
            }
            break;
        case 'snow':
            c.fillStyle = 'rgba(255,255,255,0.7)'; c.beginPath(); c.ellipse(x, y, 18 * s, 6 * s, 0, 0, TAU); c.fill();
            break;
        case 'crystal': {
            const g = 0.5 + Math.sin(t * 2 + x) * 0.3;
            c.fillStyle = `rgba(157,107,255,${0.25 * g})`; c.beginPath(); c.arc(x, y - 12, 26, 0, TAU); c.fill();
            c.fillStyle = '#6d3fa0'; c.beginPath(); c.moveTo(x - 8, y); c.lineTo(x - 4, y - 28 * s); c.lineTo(x + 4, y - 32 * s); c.lineTo(x + 9, y); c.fill();
            c.fillStyle = '#b48aff'; c.beginPath(); c.moveTo(x - 2, y - 2); c.lineTo(x, y - 30 * s); c.lineTo(x + 4, y - 2); c.fill();
            break;
        }
        case 'rune': {
            c.strokeStyle = `rgba(201,155,255,${0.3 + Math.sin(t * 1.5 + y) * 0.2})`; c.lineWidth = 2;
            c.beginPath(); c.arc(x, y, 18, 0, TAU); c.stroke();
            c.beginPath(); c.moveTo(x, y - 14); c.lineTo(x + 10, y + 8); c.lineTo(x - 10, y + 8); c.closePath(); c.stroke();
            break;
        }
        case 'bones':
            c.strokeStyle = '#d8d0b8'; c.lineWidth = 3; c.lineCap = 'round';
            c.beginPath(); c.moveTo(x - 10, y - 3); c.lineTo(x + 10, y + 3); c.moveTo(x - 8, y + 5); c.lineTo(x + 6, y - 6); c.stroke();
            break;
    }
}

function drawGround(c, view, stage) {
    const p = G.player;
    const left = p.x - view.w / 2, top = p.y - view.h / 2;
    c.fillStyle = stage.ground[0];
    c.fillRect(left, top, view.w, view.h);
    const tile = 64;
    const x0 = Math.floor(left / tile), y0 = Math.floor(top / tile);
    const x1 = Math.ceil((left + view.w) / tile), y1 = Math.ceil((top + view.h) / tile);
    c.fillStyle = stage.ground[1];
    for (let ty = y0; ty <= y1; ty++) {
        for (let tx = x0; tx <= x1; tx++) {
            const h = hash(tx, ty);
            if (h < 0.45) {
                c.beginPath();
                c.ellipse(tx * tile + h * 64, ty * tile + hash(ty, tx) * 64, 26 + h * 50, 14 + h * 26, h * 3, 0, TAU);
                c.fill();
            }
            if (h > 0.8) {
                c.fillStyle = 'rgba(255,255,255,0.035)';
                c.beginPath(); c.arc(tx * tile + 20, ty * tile + 40, 3 + h * 3, 0, TAU); c.fill();
                c.fillStyle = stage.ground[1];
            }
        }
    }
    // 큰 격자 단위로 장식 배치 (결정론적)
    const big = 160;
    const bx0 = Math.floor((left - 80) / big), by0 = Math.floor((top - 80) / big);
    const bx1 = Math.ceil((left + view.w + 80) / big), by1 = Math.ceil((top + view.h + 80) / big);
    const decos = [];
    for (let by = by0; by <= by1; by++) {
        for (let bx = bx0; bx <= bx1; bx++) {
            const h = hash(bx * 7 + 3, by * 13 + 1);
            if (h > 0.62) continue;
            const kind = stage.deco[Math.floor(hash(bx, by * 3) * stage.deco.length)];
            decos.push([kind, bx * big + hash(bx + 9, by) * big, by * big + hash(bx, by + 9) * big, 0.8 + h * 0.6]);
        }
    }
    decos.sort((a, b) => a[2] - b[2]);
    for (const d of decos) drawDeco(c, d[0], d[1], d[2], d[3], G.time);
}

// ───────── 개체 ─────────
function drawProps(c) {
    for (const pr of G.props) {
        const fl = 0.8 + Math.sin(pr.t * 7) * 0.2;
        const g = c.createRadialGradient(pr.x, pr.y - 16, 0, pr.x, pr.y - 16, 40);
        g.addColorStop(0, `rgba(255,190,90,${0.45 * fl})`); g.addColorStop(1, 'rgba(255,150,50,0)');
        c.fillStyle = g; c.beginPath(); c.arc(pr.x, pr.y - 16, 40, 0, TAU); c.fill();
        c.fillStyle = '#3a2a20'; c.fillRect(pr.x - 3, pr.y - 6, 6, 14);
        c.fillStyle = '#6a4a30'; c.beginPath(); c.moveTo(pr.x - 12, pr.y - 6); c.lineTo(pr.x + 12, pr.y - 6); c.lineTo(pr.x + 8, pr.y - 16); c.lineTo(pr.x - 8, pr.y - 16); c.fill();
        c.fillStyle = '#ffb347'; c.beginPath(); c.ellipse(pr.x, pr.y - 22, 6, 10 * fl, 0, 0, TAU); c.fill();
        c.fillStyle = '#fff2c0'; c.beginPath(); c.ellipse(pr.x, pr.y - 19, 3, 5 * fl, 0, 0, TAU); c.fill();
    }
}

function drawPickups(c) {
    for (const k of G.pickups) {
        const bob = Math.sin(k.t * 5 + k.x) * 2;
        if (k.kind === 'gem') {
            const col = k.value >= 25 ? '#ff5a6b' : k.value >= 8 ? '#5aff8f' : '#5ac8ff';
            const s = k.value >= 25 ? 8 : k.value >= 8 ? 6.5 : 5;
            c.fillStyle = col;
            c.beginPath(); c.moveTo(k.x, k.y - s * 1.3 + bob); c.lineTo(k.x + s, k.y + bob); c.lineTo(k.x, k.y + s * 1.3 + bob); c.lineTo(k.x - s, k.y + bob); c.closePath(); c.fill();
            c.fillStyle = 'rgba(255,255,255,0.6)';
            c.beginPath(); c.moveTo(k.x, k.y - s * 1.3 + bob); c.lineTo(k.x + s * 0.4, k.y + bob); c.lineTo(k.x, k.y + bob); c.closePath(); c.fill();
        } else if (k.kind === 'gold') {
            c.fillStyle = '#b8860b'; c.beginPath(); c.ellipse(k.x, k.y + bob + 1.5, 6, 6, 0, 0, TAU); c.fill();
            c.fillStyle = '#ffd54a'; c.beginPath(); c.ellipse(k.x, k.y + bob, 6 * Math.abs(Math.cos(k.t * 3)) + 1, 6, 0, 0, TAU); c.fill();
        } else if (k.kind === 'food') {
            c.fillStyle = '#7a4a2a'; c.beginPath(); c.ellipse(k.x, k.y + bob + 4, 12, 6, 0, 0, TAU); c.fill();
            c.fillStyle = '#e8a050'; c.beginPath(); c.ellipse(k.x, k.y + bob, 11, 7, 0, 0, TAU); c.fill();
            c.fillStyle = 'rgba(255,255,255,0.6)'; c.font = '12px sans-serif'; c.fillText('~', k.x - 3, k.y + bob - 8);
        } else if (k.kind === 'magnet') {
            c.lineWidth = 5; c.strokeStyle = '#e04848';
            c.beginPath(); c.arc(k.x, k.y + bob, 8, Math.PI, 0); c.stroke();
            c.fillStyle = '#ddd'; c.fillRect(k.x - 10.5, k.y + bob - 1, 5, 6); c.fillRect(k.x + 5.5, k.y + bob - 1, 5, 6);
        } else if (k.kind === 'bomb') {
            c.fillStyle = '#ffb347';
            c.save(); c.shadowColor = '#ffb347'; c.shadowBlur = 14;
            c.beginPath(); c.arc(k.x, k.y + bob, 8, 0, TAU); c.fill(); c.restore();
            c.fillStyle = '#fff6d0'; c.beginPath(); c.arc(k.x, k.y + bob, 3.5, 0, TAU); c.fill();
        } else if (k.kind === 'chest') {
            const glow = 0.5 + Math.sin(k.t * 4) * 0.3;
            c.fillStyle = `rgba(255,220,120,${glow * 0.5})`; c.beginPath(); c.arc(k.x, k.y, 34, 0, TAU); c.fill();
            c.fillStyle = k.boss ? '#7a3fa0' : '#8a5a2a';
            c.beginPath(); c.roundRect(k.x - 16, k.y - 10 + bob, 32, 20, 3); c.fill();
            c.fillStyle = k.boss ? '#a86bd8' : '#b07a3a';
            c.beginPath(); c.roundRect(k.x - 16, k.y - 18 + bob, 32, 10, [6, 6, 0, 0]); c.fill();
            c.fillStyle = '#ffd54a'; c.fillRect(k.x - 3, k.y - 12 + bob, 6, 8);
        }
    }
}

function drawEnemies(c) {
    const frameT = G.time;
    const list = G.enemies.slice().sort((a, b) => a.y - b.y);
    for (const e of list) {
        const frame = Math.floor(frameT * 6 + e.x * 0.01) % 2;
        const color = e.def.color;
        const img = sprite(e.def.sprite, color, e.r, frame, e.flash > 0);
        c.save();
        c.translate(e.x, e.y);
        if (e.phased) c.globalAlpha = 0.35;
        if (e.freeze > 0) c.filter = 'saturate(0.3) brightness(1.4)';
        // 그림자
        c.fillStyle = 'rgba(0,0,0,0.28)';
        c.beginPath(); c.ellipse(0, e.r * 0.95, e.r * 0.8, e.r * 0.25, 0, 0, TAU); c.fill();
        if (e.elite) {
            c.strokeStyle = `rgba(255,215,90,${0.6 + Math.sin(G.time * 6) * 0.3})`; c.lineWidth = 3;
            c.beginPath(); c.arc(0, 0, e.r * 1.25, 0, TAU); c.stroke();
        }
        if (e.boss) {
            c.fillStyle = 'rgba(255,60,90,0.18)';
            c.beginPath(); c.arc(0, 0, e.r * 1.4 + Math.sin(G.time * 4) * 4, 0, TAU); c.fill();
        }
        if (e.dir < 0) c.scale(-1, 1);
        const bob = Math.sin(G.time * 8 + e.x) * (e.boss ? 3 : 1.5);
        if (e.state === 1 || e.action === 'charge-wind') c.translate(Math.sin(G.time * 60) * 2, 0);
        c.drawImage(img, -img.width / 2, -img.height / 2 + bob);
        c.restore();
        if (e.elite && e.hp < e.maxHp) {
            c.fillStyle = '#300'; c.fillRect(e.x - e.r, e.y - e.r * 1.5, e.r * 2, 4);
            c.fillStyle = '#ffcf4a'; c.fillRect(e.x - e.r, e.y - e.r * 1.5, e.r * 2 * e.hp / e.maxHp, 4);
        }
    }
}

function drawShots(c) {
    for (const s of G.shots) {
        if (s.delay > 0) continue;
        const a = Math.atan2(s.vy, s.vx);
        c.save();
        c.translate(s.x, s.y);
        switch (s.kind) {
            case 'bolt':
            case 'star': {
                c.rotate(a);
                const col = s.kind === 'star' ? '#fff2a8' : '#ffd36b';
                c.fillStyle = s.kind === 'star' ? 'rgba(255,240,160,0.35)' : 'rgba(255,190,80,0.35)';
                c.beginPath(); c.ellipse(-8, 0, 16, s.r, 0, 0, TAU); c.fill();
                c.fillStyle = col;
                c.beginPath(); c.ellipse(0, 0, s.r * 1.4, s.r * 0.8, 0, 0, TAU); c.fill();
                c.fillStyle = '#fff'; c.beginPath(); c.arc(2, 0, s.r * 0.45, 0, TAU); c.fill();
                break;
            }
            case 'boomerang': {
                c.rotate(G.time * 18);
                c.fillStyle = '#8ef0b0';
                c.strokeStyle = '#2f8f5a'; c.lineWidth = 2;
                c.beginPath();
                c.moveTo(0, -s.r); c.quadraticCurveTo(s.r * 0.3, 0, s.r, s.r * 0.6); c.quadraticCurveTo(0, s.r * 0.2, -s.r, s.r * 0.6); c.quadraticCurveTo(-s.r * 0.3, 0, 0, -s.r);
                c.fill(); c.stroke();
                break;
            }
            case 'frost':
            case 'glacier': {
                c.rotate(a);
                const L = s.kind === 'glacier' ? s.r * 2.4 : 22;
                const W = s.kind === 'glacier' ? s.r : 4;
                c.fillStyle = 'rgba(191,233,255,0.3)';
                c.beginPath(); c.ellipse(-L * 0.5, 0, L, W * 1.6, 0, 0, TAU); c.fill();
                c.fillStyle = '#e6f8ff';
                c.beginPath(); c.moveTo(L, 0); c.lineTo(-L * 0.6, W); c.lineTo(-L * 0.4, 0); c.lineTo(-L * 0.6, -W); c.closePath(); c.fill();
                c.strokeStyle = '#7ac8f0'; c.lineWidth = 1.5; c.stroke();
                break;
            }
        }
        c.restore();
    }
}

function drawWeaponFx(c) {
    const p = G.player;
    for (const w of G.weapons) {
        if (w.id === 'aura' && w.radius) {
            const evo = w.evo === 'lifesanctum';
            const g = c.createRadialGradient(p.x, p.y, w.radius * 0.3, p.x, p.y, w.radius);
            g.addColorStop(0, evo ? 'rgba(184,255,232,0.05)' : 'rgba(159,230,255,0.04)');
            g.addColorStop(1, evo ? 'rgba(184,255,232,0.3)' : 'rgba(159,230,255,0.22)');
            c.fillStyle = g;
            c.beginPath(); c.arc(p.x, p.y, w.radius, 0, TAU); c.fill();
            c.strokeStyle = evo ? 'rgba(184,255,232,0.6)' : 'rgba(159,230,255,0.45)'; c.lineWidth = 2;
            c.setLineDash([8, 8]); c.lineDashOffset = -G.time * 30;
            c.beginPath(); c.arc(p.x, p.y, w.radius, 0, TAU); c.stroke();
            c.setLineDash([]);
        }
        if ((w.id === 'orbit' && w.on) || w.evo === 'galewing') {
            for (const o of w.orbs || []) {
                if (w.evo === 'galewing') {
                    c.save(); c.translate(o.x, o.y); c.rotate(o.a);
                    c.fillStyle = '#c1ffd7';
                    c.beginPath(); c.moveTo(0, -o.r); c.quadraticCurveTo(o.r * 0.3, 0, o.r, o.r * 0.6); c.quadraticCurveTo(0, o.r * 0.2, -o.r, o.r * 0.6); c.quadraticCurveTo(-o.r * 0.3, 0, 0, -o.r); c.fill();
                    c.restore();
                    continue;
                }
                const evo = w.evo === 'sunorbit';
                const g = c.createRadialGradient(o.x, o.y, 0, o.x, o.y, o.r * 2.2);
                g.addColorStop(0, evo ? 'rgba(255,230,120,0.7)' : 'rgba(255,190,90,0.6)'); g.addColorStop(1, 'rgba(255,150,50,0)');
                c.fillStyle = g; c.beginPath(); c.arc(o.x, o.y, o.r * 2.2, 0, TAU); c.fill();
                c.fillStyle = evo ? '#fff2a8' : '#ffb347'; c.beginPath(); c.arc(o.x, o.y, o.r, 0, TAU); c.fill();
                c.fillStyle = '#fff'; c.beginPath(); c.arc(o.x, o.y, o.r * 0.45, 0, TAU); c.fill();
            }
        }
    }
    for (const pool of G.pools) {
        const fade = pool.life === Infinity ? 1 : Math.min(1, pool.life / 0.4);
        const g = c.createRadialGradient(pool.x, pool.y, 0, pool.x, pool.y, pool.r);
        g.addColorStop(0, `rgba(170,230,255,${0.45 * fade})`); g.addColorStop(0.7, `rgba(90,170,255,${0.3 * fade})`); g.addColorStop(1, 'rgba(90,170,255,0)');
        c.fillStyle = g;
        c.beginPath(); c.ellipse(pool.x, pool.y, pool.r, pool.r * 0.75, 0, 0, TAU); c.fill();
        c.fillStyle = `rgba(255,255,255,${0.5 * fade})`;
        for (let i = 0; i < 5; i++) {
            const a = G.time * 2 + i * 1.3;
            const rr = pool.r * (0.3 + (i % 3) * 0.2);
            c.beginPath(); c.arc(pool.x + Math.cos(a) * rr, pool.y + Math.sin(a) * rr * 0.75 - ((G.time * 40 + i * 13) % 20), 2, 0, TAU); c.fill();
        }
    }
    for (const f of G.effects) {
        const k = f.t / f.life;
        if (f.kind === 'slash') {
            c.save();
            c.globalAlpha = 1 - k;
            c.fillStyle = f.color;
            c.beginPath();
            if (f.arc >= TAU) {
                c.arc(f.x, f.y, f.r, 0, TAU); c.arc(f.x, f.y, f.r * (0.55 + k * 0.3), 0, TAU, true);
            } else {
                const start = f.a - f.arc / 2, sweep = f.arc * Math.min(1, k * 2.2);
                c.arc(f.x, f.y, f.r, start, start + sweep);
                c.arc(f.x, f.y, f.r * 0.45, start + sweep, start, true);
            }
            c.fill();
            c.restore();
        } else if (f.kind === 'lightning') {
            c.save();
            c.globalAlpha = 1 - k;
            c.strokeStyle = '#e3d0ff'; c.lineWidth = 4; c.shadowColor = '#b48aff'; c.shadowBlur = 16;
            c.beginPath();
            let x = f.x + (f.seed - 0.5) * 60, y = f.y - 500;
            c.moveTo(x, y);
            for (let i = 1; i <= 8; i++) { x = f.x + (i < 8 ? (Math.sin(f.seed * 99 + i * 7) * 22) : 0); y = f.y - 500 + i * 62.5; c.lineTo(x, y); }
            c.stroke();
            c.fillStyle = 'rgba(227,208,255,0.35)';
            c.beginPath(); c.arc(f.x, f.y, f.r * (0.5 + k), 0, TAU); c.fill();
            c.restore();
        } else if (f.kind === 'chain') {
            c.save();
            c.globalAlpha = 1 - k;
            c.strokeStyle = '#e3d0ff'; c.lineWidth = 3;
            c.beginPath(); c.moveTo(f.x, f.y);
            const mx = (f.x + f.x2) / 2 + Math.sin(f.t * 80) * 12, my = (f.y + f.y2) / 2 + Math.cos(f.t * 80) * 12;
            c.lineTo(mx, my); c.lineTo(f.x2, f.y2); c.stroke();
            c.restore();
        } else if (f.kind === 'flask') {
            c.save(); c.translate(f.x, f.y); c.rotate(f.t * 14);
            c.fillStyle = '#6fc7ff'; c.beginPath(); c.arc(0, 2, 6, 0, TAU); c.fill();
            c.fillStyle = '#dff4ff'; c.fillRect(-2, -7, 4, 6);
            c.restore();
        }
    }
}

function drawEnemyShots(c) {
    for (const s of G.enemyShots) {
        const col = s.kind === 'frost' ? '#9fe3ff' : s.kind === 'curse' ? '#d66bff' : s.kind === 'big' ? '#ff4d6d' : '#f4eadf';
        c.fillStyle = col;
        c.save();
        c.shadowColor = col; c.shadowBlur = 10;
        c.beginPath(); c.arc(s.x, s.y, s.r, 0, TAU); c.fill();
        c.restore();
        c.fillStyle = 'rgba(255,255,255,0.8)';
        c.beginPath(); c.arc(s.x, s.y, s.r * 0.4, 0, TAU); c.fill();
    }
}

function drawPlayer(c) {
    const p = G.player;
    if (p.iframes > 0 && Math.floor(p.iframes * 20) % 2 === 0 && p.hurtFlash <= 0) return;
    c.save();
    c.translate(p.x, p.y);
    if (p.hurtFlash > 0) c.filter = 'brightness(2) saturate(0.4) sepia(1) hue-rotate(-50deg)';
    drawHero(c, G.character, 18, p.walk, p.facing.x < -0.1 ? -1 : 1, p.moving);
    c.restore();
    // 체력바
    const w = 40;
    c.fillStyle = 'rgba(0,0,0,0.6)'; c.fillRect(p.x - w / 2, p.y + 26, w, 5);
    c.fillStyle = p.hp / p.maxHp < 0.3 ? '#ff4d4d' : '#ff6b6b';
    c.fillRect(p.x - w / 2, p.y + 26, w * Math.max(0, p.hp / p.maxHp), 5);
}

function drawParticles(c) {
    for (const q of G.particles) {
        c.globalAlpha = Math.max(0, 1 - q.t / q.life);
        c.fillStyle = q.color;
        c.fillRect(q.x - q.size / 2, q.y - q.size / 2, q.size, q.size);
    }
    c.globalAlpha = 1;
    c.textAlign = 'center';
    for (const t of G.texts) {
        c.globalAlpha = Math.max(0, 1 - (t.t / t.life) ** 2);
        c.font = `bold ${t.size}px "Pretendard", system-ui, sans-serif`;
        c.lineWidth = 3; c.strokeStyle = 'rgba(0,0,0,0.75)';
        c.strokeText(t.text, t.x, t.y);
        c.fillStyle = t.color;
        c.fillText(t.text, t.x, t.y);
    }
    c.globalAlpha = 1;
}

// ───────── HUD ─────────
function fmtTime(s) {
    s = Math.max(0, Math.floor(s));
    return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`;
}

function drawHud(c, W, H, ui) {
    // 경험치 바
    c.fillStyle = 'rgba(10,8,20,0.75)'; c.fillRect(0, 0, W, 16);
    const xg = c.createLinearGradient(0, 0, W, 0);
    xg.addColorStop(0, '#4a8cff'); xg.addColorStop(1, '#8a6bff');
    c.fillStyle = xg; c.fillRect(0, 0, W * Math.min(1, G.xp / G.xpNext), 16);
    c.font = 'bold 12px system-ui, sans-serif'; c.textAlign = 'right'; c.fillStyle = '#fff';
    c.fillText(`Lv ${G.level}`, W - 8, 12);
    // 시간
    c.textAlign = 'center';
    c.font = 'bold 26px system-ui, sans-serif';
    c.lineWidth = 4; c.strokeStyle = 'rgba(0,0,0,0.6)';
    const timeText = G.endless ? fmtTime(G.time) : G.time < STAGE_LENGTH ? fmtTime(STAGE_LENGTH - G.time) : '보스 출현';
    c.strokeText(timeText, W / 2, 46); c.fillStyle = '#fff'; c.fillText(timeText, W / 2, 46);
    c.font = '12px system-ui, sans-serif'; c.fillStyle = '#cbd';
    c.fillText(G.stage.short + (G.endless ? '' : ` · ${G.time < STAGE_LENGTH / 2 ? '중간 보스까지' : G.time < STAGE_LENGTH ? '최종 보스까지' : ''}`), W / 2, 62);
    // 처치/금화
    c.textAlign = 'right'; c.font = 'bold 15px system-ui, sans-serif';
    c.fillStyle = '#fff'; c.fillText(`☠ ${G.kills}`, W - 12, 40);
    c.fillStyle = '#ffd54a'; c.fillText(`● ${Math.floor(G.gold)}`, W - 12, 60);
    // 무기/장신구 슬롯
    let x = 10;
    const y = 24, s = 26;
    for (const w of G.weapons) {
        const def = w.evo ? EVOLUTIONS[w.evo] : WEAPONS[w.id];
        slot(c, x, y, s, def.icon, def.color, w.evo ? '★' : w.level, !!w.evo);
        x += s + 4;
    }
    x = 10;
    for (const [id, lv] of Object.entries(G.passives)) {
        slot(c, x, y + s + 4, s, PASSIVES[id].icon, '#ffe9a8', lv, false);
        x += s + 4;
    }
    // 보스 체력
    if (G.boss) {
        const b = G.boss;
        const bw = Math.min(520, W * 0.6), bx = (W - bw) / 2, by = H - 44;
        c.fillStyle = 'rgba(0,0,0,0.7)'; c.fillRect(bx - 4, by - 18, bw + 8, 30);
        c.fillStyle = '#3a0a14'; c.fillRect(bx, by, bw, 8);
        c.fillStyle = '#ff3b5c'; c.fillRect(bx, by, bw * Math.max(0, b.hp / b.maxHp), 8);
        c.font = 'bold 13px system-ui, sans-serif'; c.textAlign = 'center'; c.fillStyle = '#ffd0d8';
        c.fillText(b.def.name, W / 2, by - 5);
    }
    // 목표 안내
    if (G.cleared) {
        c.fillStyle = 'rgba(0,0,0,0.4)'; c.fillRect(0, H / 2 - 50, W, 100);
        c.font = 'bold 44px system-ui, sans-serif'; c.textAlign = 'center';
        c.fillStyle = '#ffe9a8'; c.fillText('안개가 걷혔다!', W / 2, H / 2 + 14);
    }
    if (ui.banner && ui.banner.t > 0) {
        const a = Math.min(1, ui.banner.t);
        c.globalAlpha = a;
        c.fillStyle = 'rgba(40,0,10,0.65)'; c.fillRect(0, H * 0.28 - 34, W, 60);
        c.font = 'bold 30px system-ui, sans-serif'; c.textAlign = 'center';
        c.fillStyle = ui.banner.color || '#ff8aa0'; c.fillText(ui.banner.text, W / 2, H * 0.28 + 6);
        c.globalAlpha = 1;
    }
}

function slot(c, x, y, s, icon, color, lv, evo) {
    c.fillStyle = evo ? 'rgba(90,60,10,0.85)' : 'rgba(10,8,20,0.7)';
    c.strokeStyle = evo ? '#ffd54a' : 'rgba(255,255,255,0.25)'; c.lineWidth = evo ? 2 : 1;
    c.beginPath(); c.roundRect(x, y, s, s, 5); c.fill(); c.stroke();
    c.fillStyle = color; c.font = '16px system-ui, sans-serif'; c.textAlign = 'center';
    c.fillText(icon, x + s / 2, y + s / 2 + 6);
    c.font = 'bold 9px system-ui, sans-serif'; c.fillStyle = '#fff'; c.textAlign = 'right';
    c.fillText(lv, x + s - 2, y + s - 2);
}

// 오프스크린 화살표: 상자·보스 위치 안내
function drawIndicators(c, W, H, scale) {
    const p = G.player;
    const targets = G.pickups.filter(k => k.kind === 'chest');
    if (G.boss) targets.push(G.boss);
    for (const t of targets) {
        const sx = (t.x - p.x) * scale, sy = (t.y - p.y) * scale;
        if (Math.abs(sx) < W / 2 - 20 && Math.abs(sy) < H / 2 - 20) continue;
        const a = Math.atan2(sy, sx);
        const k = Math.min((W / 2 - 30) / Math.abs(Math.cos(a) || 0.001), (H / 2 - 30) / Math.abs(Math.sin(a) || 0.001));
        const x = W / 2 + Math.cos(a) * k, y = H / 2 + Math.sin(a) * k;
        c.save(); c.translate(x, y); c.rotate(a);
        c.fillStyle = t.boss ? '#ff3b5c' : '#ffd54a';
        c.beginPath(); c.moveTo(12, 0); c.lineTo(-8, -9); c.lineTo(-8, 9); c.closePath(); c.fill();
        c.restore();
    }
}

export function render(c, W, H, scale, ui) {
    const p = G.player;
    const view = { w: W / scale, h: H / scale };
    c.setTransform(1, 0, 0, 1, 0, 0);
    c.clearRect(0, 0, W, H);
    const shake = save.settings.shake ? G.shake : 0;
    const sx = (Math.random() - 0.5) * shake, sy = (Math.random() - 0.5) * shake;
    c.setTransform(scale, 0, 0, scale, W / 2 - p.x * scale + sx, H / 2 - p.y * scale + sy);
    drawGround(c, view, G.stage);
    drawProps(c);
    drawPickups(c);
    drawWeaponFx(c);
    drawEnemies(c);
    drawPlayer(c);
    drawShots(c);
    drawEnemyShots(c);
    drawParticles(c);
    c.setTransform(1, 0, 0, 1, 0, 0);
    // 안개 비네팅
    const vg = c.createRadialGradient(W / 2, H / 2, Math.min(W, H) * 0.3, W / 2, H / 2, Math.max(W, H) * 0.75);
    vg.addColorStop(0, 'rgba(0,0,0,0)');
    vg.addColorStop(1, G.stage.dark === false ? 'rgba(40,60,90,0.45)' : 'rgba(8,4,16,0.7)');
    c.fillStyle = vg; c.fillRect(0, 0, W, H);
    c.fillStyle = G.stage.tint; c.fillRect(0, 0, W, H);
    if (p.hp / p.maxHp < 0.3) {
        c.fillStyle = `rgba(255,0,40,${0.12 + Math.sin(G.time * 6) * 0.06})`;
        c.fillRect(0, 0, W, H);
    }
    if (G.flash > 0) { c.fillStyle = `rgba(255,245,220,${Math.min(0.7, G.flash * 2)})`; c.fillRect(0, 0, W, H); }
    drawIndicators(c, W, H, scale);
    drawHud(c, W, H, ui);
}

// ───────── 타이틀 키 아트 ─────────
const titleState = { t: 0, fog: [], embers: [] };
export function renderTitle(c, W, H, dt) {
    const s = titleState;
    s.t += dt;
    if (!s.fog.length) {
        for (let i = 0; i < 26; i++) s.fog.push({ x: Math.random(), y: 0.45 + Math.random() * 0.6, r: 0.12 + Math.random() * 0.2, v: 0.004 + Math.random() * 0.01 });
        for (let i = 0; i < 70; i++) s.embers.push({ x: Math.random(), y: Math.random(), v: 0.02 + Math.random() * 0.05, s: 1 + Math.random() * 2.5 });
    }
    // 하늘
    const sky = c.createLinearGradient(0, 0, 0, H);
    sky.addColorStop(0, '#0b0818'); sky.addColorStop(0.55, '#2a1d44'); sky.addColorStop(1, '#4a2f3a');
    c.fillStyle = sky; c.fillRect(0, 0, W, H);
    // 별
    for (let i = 0; i < 90; i++) {
        const x = hash(i, 1) * W, y = hash(i, 2) * H * 0.55;
        c.fillStyle = `rgba(255,255,255,${0.3 + 0.5 * Math.abs(Math.sin(s.t + i))})`;
        c.fillRect(x, y, 1.5, 1.5);
    }
    // 달
    c.fillStyle = 'rgba(255,240,210,0.1)'; c.beginPath(); c.arc(W * 0.78, H * 0.2, 110, 0, TAU); c.fill();
    c.fillStyle = '#f4e6c8'; c.beginPath(); c.arc(W * 0.78, H * 0.2, 48, 0, TAU); c.fill();
    c.fillStyle = '#2a1d44'; c.beginPath(); c.arc(W * 0.78 + 18, H * 0.2 - 8, 44, 0, TAU); c.fill();
    // 먼 산과 등대
    c.fillStyle = '#1a1230';
    c.beginPath(); c.moveTo(0, H * 0.62);
    for (let i = 0; i <= 10; i++) c.lineTo(W * i / 10, H * (0.5 + hash(i, 5) * 0.12));
    c.lineTo(W, H); c.lineTo(0, H); c.fill();
    const lx = W * 0.2, ly = H * 0.45;
    c.fillStyle = '#120c22';
    c.beginPath(); c.moveTo(lx - 22, H * 0.66); c.lineTo(lx - 12, ly); c.lineTo(lx + 12, ly); c.lineTo(lx + 22, H * 0.66); c.fill();
    c.fillRect(lx - 16, ly - 30, 32, 30);
    const beam = s.t * 0.6;
    c.save();
    c.globalCompositeOperation = 'lighter';
    for (const dir of [beam, beam + Math.PI]) {
        const g = c.createLinearGradient(lx, ly - 15, lx + Math.cos(dir) * W, ly - 15);
        g.addColorStop(0, 'rgba(255,210,120,0.35)'); g.addColorStop(1, 'rgba(255,210,120,0)');
        c.fillStyle = g;
        c.beginPath(); c.moveTo(lx, ly - 15);
        c.lineTo(lx + Math.cos(dir) * W, ly - 15 + Math.sin(dir) * 90 - 60);
        c.lineTo(lx + Math.cos(dir) * W, ly - 15 + Math.sin(dir) * 90 + 60);
        c.fill();
    }
    const lg = c.createRadialGradient(lx, ly - 15, 0, lx, ly - 15, 60);
    lg.addColorStop(0, 'rgba(255,230,150,0.9)'); lg.addColorStop(1, 'rgba(255,180,80,0)');
    c.fillStyle = lg; c.beginPath(); c.arc(lx, ly - 15, 60, 0, TAU); c.fill();
    c.restore();
    // 언덕 위의 영웅 실루엣과 적의 눈
    c.fillStyle = '#0a0614';
    c.beginPath(); c.moveTo(0, H * 0.82);
    c.quadraticCurveTo(W * 0.55, H * 0.68, W, H * 0.8); c.lineTo(W, H); c.lineTo(0, H); c.fill();
    c.save();
    c.translate(W * 0.8, H * 0.76);
    drawHero(c, { color: '#ffb347', hair: '#1a1020', cloth: '#1a1428' }, 34, s.t * 2, -1, false);
    c.restore();
    for (let i = 0; i < 14; i++) {
        const ex = W * (hash(i, 8) < 0.5 ? 0.02 + hash(i, 8) * 0.5 : 0.88 + hash(i, 8) * 0.1), ey = H * (0.8 + hash(i, 9) * 0.16);
        const blink = Math.sin(s.t * 1.3 + i * 2) > -0.9 ? 1 : 0;
        c.fillStyle = `rgba(255,${60 + i * 8},${80 + i * 4},${0.8 * blink})`;
        c.beginPath(); c.arc(ex, ey, 2.4, 0, TAU); c.arc(ex + 9, ey, 2.4, 0, TAU); c.fill();
    }
    // 안개
    for (const f of s.fog) {
        f.x += f.v * dt;
        if (f.x > 1.3) f.x = -0.3;
        const g = c.createRadialGradient(f.x * W, f.y * H, 0, f.x * W, f.y * H, f.r * W);
        g.addColorStop(0, 'rgba(150,140,180,0.18)'); g.addColorStop(1, 'rgba(150,140,180,0)');
        c.fillStyle = g; c.beginPath(); c.arc(f.x * W, f.y * H, f.r * W, 0, TAU); c.fill();
    }
    // 불씨
    for (const e of s.embers) {
        e.y -= e.v * dt;
        if (e.y < -0.05) { e.y = 1.05; e.x = Math.random(); }
        c.fillStyle = `rgba(255,${150 + e.s * 30},80,${0.6})`;
        c.beginPath(); c.arc(e.x * W + Math.sin(s.t + e.y * 10) * 12, e.y * H, e.s, 0, TAU); c.fill();
    }
}

export { fmtTime };
export function weaponDamageRows() {
    return Object.entries(G.damageBy).sort((a, b) => b[1] - a[1]).map(([id, dmg]) => {
        const def = EVOLUTIONS[id] || WEAPONS[id];
        return { name: def ? def.name : id === 'bomb' ? '등불 폭발' : id, icon: def ? def.icon : '✹', color: def ? def.color : '#ffcf6b', dmg };
    });
}
export { weaponStats, weaponName };
