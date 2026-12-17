// 그리기: 작은 도트 화면(저해상도 캔버스)에 그린 뒤 정수 배율로 키운다.
// 글자만 큰 화면에 바로 써서 또렷하게 한다.
import { SPR, ICONS, PAL, drawNumber } from './art.js';
import { WEAPONS, EVOLUTIONS, PASSIVES, STAGE_LENGTH, BOSSES } from './data.js';
import { save } from './save.js';

const TAU = Math.PI * 2;
let main, mg;            // 실제 화면
let low, lg;             // 도트 화면
let fogC, fg;            // 어둠 층
export const view = { w: 480, h: 270, s: 2, W: 0, H: 0, dpr: 1 };
const FONT = '"Galmuri11", "Galmuri9", monospace';
const FONT_S = '"Galmuri9", "Galmuri11", monospace';

export function initRender(canvas) {
    main = canvas;
    mg = main.getContext('2d');
    low = document.createElement('canvas');
    lg = low.getContext('2d');
    fogC = document.createElement('canvas');
    fg = fogC.getContext('2d');
    resize();
    window.addEventListener('resize', resize);
}

export function resize() {
    const dpr = Math.min(3, window.devicePixelRatio || 1);
    const W = Math.round(window.innerWidth * dpr), H = Math.round(window.innerHeight * dpr);
    main.width = W; main.height = H;
    // 짧은 변이 도트 300~400개 정도가 되게 정수 배율을 고른다 (넓게 보이도록)
    const short = Math.min(W, H);
    const s = Math.max(1, Math.round(short / 340));
    view.s = s; view.W = W; view.H = H; view.dpr = dpr;
    view.w = Math.ceil(W / s); view.h = Math.ceil(H / s);
    low.width = view.w; low.height = view.h;
    fogC.width = view.w; fogC.height = view.h;
    lg.imageSmoothingEnabled = false;
    mg.imageSmoothingEnabled = false;
}

// ───────────────────────── 도트 도구 ─────────────────────────
const BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];
const patCache = new Map();
// 4x4 점묘 무늬: 밀도 0~1
function dither(color, density) {
    const k = color + '|' + Math.round(density * 16);
    let p = patCache.get(k);
    if (p) return p;
    const c = document.createElement('canvas');
    c.width = c.height = 4;
    const g = c.getContext('2d');
    g.fillStyle = color;
    for (let i = 0; i < 16; i++) if (BAYER[i] < density * 16) g.fillRect(i % 4, i >> 2, 1, 1);
    p = lg.createPattern(c, 'repeat');
    patCache.set(k, p);
    return p;
}

function disc(g, cx, cy, r, style) {
    cx = Math.round(cx); cy = Math.round(cy);
    g.fillStyle = style;
    const rr = r * r;
    for (let y = -Math.floor(r); y <= Math.floor(r); y++) {
        const w = Math.floor(Math.sqrt(Math.max(0, rr - y * y)));
        g.fillRect(cx - w, cy + y, w * 2 + 1, 1);
    }
}
// 타원 (그림자, 웅덩이)
function oval(g, cx, cy, rx, ry, style) {
    cx = Math.round(cx); cy = Math.round(cy);
    g.fillStyle = style;
    const H = Math.max(1, Math.round(ry));
    for (let y = -H; y <= H; y++) {
        const w = Math.round(rx * Math.sqrt(Math.max(0, 1 - (y * y) / (ry * ry))));
        if (w > 0) g.fillRect(cx - w, cy + y, w * 2, 1);
    }
}
function ring(g, cx, cy, r, color, thick = 1) {
    cx = Math.round(cx); cy = Math.round(cy);
    g.fillStyle = color;
    const n = Math.max(12, Math.floor(r * 6.3));
    let lx = null, ly = null;
    for (let i = 0; i < n; i++) {
        const a = i / n * TAU;
        const x = Math.round(cx + Math.cos(a) * r), y = Math.round(cy + Math.sin(a) * r);
        if (x === lx && y === ly) continue;
        g.fillRect(x, y, thick, thick);
        lx = x; ly = y;
    }
}
function line(g, x0, y0, x1, y1, color, w = 1) {
    g.fillStyle = color;
    const dx = x1 - x0, dy = y1 - y0;
    const n = Math.max(1, Math.ceil(Math.max(Math.abs(dx), Math.abs(dy))));
    for (let i = 0; i <= n; i++) g.fillRect(Math.round(x0 + dx * i / n - w / 2), Math.round(y0 + dy * i / n - w / 2), w, w);
}

// 그림자 모양은 크기별로 한 번 만든다
const shadowCache = new Map();
function shadow(g, x, y, w) {
    w = Math.max(4, Math.round(w));
    let c = shadowCache.get(w);
    if (!c) {
        c = document.createElement('canvas');
        const h = Math.max(2, Math.round(w / 3));
        c.width = w; c.height = h;
        const sg = c.getContext('2d');
        oval(sg, w / 2, h / 2 - 0.5, w / 2, h / 2, 'rgba(10,6,20,0.38)');
        shadowCache.set(w, c);
    }
    g.drawImage(c, Math.round(x - c.width / 2), Math.round(y - c.height / 2));
}

// 빛: 가운데가 투명하고 바깥으로 갈수록 점묘로 어두워지는 원 (어둠 층을 지운다)
const lightCache = new Map();
function lightSprite(r) {
    r = Math.max(4, Math.round(r / 2) * 2);
    let c = lightCache.get(r);
    if (c) return c;
    c = document.createElement('canvas');
    c.width = c.height = r * 2;
    const g = c.getContext('2d');
    const steps = [[1.0, 1], [0.86, 0.75], [0.72, 0.5], [0.58, 0.28]];
    for (let y = 0; y < r * 2; y++) for (let x = 0; x < r * 2; x++) {
        const d = Math.hypot(x + 0.5 - r, y + 0.5 - r) / r;
        if (d > 1) continue;
        let a = d < 0.55 ? 1 : 1 - (d - 0.55) / 0.45;
        // 점묘 단계
        const th = BAYER[(y & 3) * 4 + (x & 3)] / 16;
        if (a < 1 && a < th) continue;
        g.fillStyle = `rgba(0,0,0,${d < 0.55 ? 1 : 0.85})`;
        g.fillRect(x, y, 1, 1);
    }
    void steps;
    lightCache.set(r, c);
    return c;
}

// ───────────────────────── 땅과 장식 ─────────────────────────
const THEMES = {
    field: { ground: ['#3c6a3a', '#45773f', '#335d34', '#2a4f2e'], detail: ['#5c8f47', '#6aa04e', '#8a7a52'], fog: '#151026', mist: '#b8b0d8',
        tall: ['tree', 'fence', 'rock', 'rock'], flat: ['grass', 'grass', 'flower', 'flower2', 'grass'] },
    forest: { ground: ['#2d4c34', '#355a3b', '#25402d', '#1d3326'], detail: ['#4c7347', '#6d5a3a', '#3d5f3c'], fog: '#0e1418', mist: '#9cc4a8',
        tall: ['tree', 'tree', 'deadtree', 'stump', 'mush'], flat: ['grass', 'mush', 'grass'] },
    grave: { ground: ['#3b3e44', '#43474d', '#33363c', '#2a2c32'], detail: ['#555a5f', '#4a5446', '#5e5560'], fog: '#0f0f1c', mist: '#a6b4d8',
        tall: ['grave', 'grave', 'cross', 'deadtree', 'candle'], flat: ['bones', 'grass', 'bones'] },
    snow: { ground: ['#dde7f0', '#e8eff6', '#cfdbe8', '#bccbdc'], detail: ['#ffffff', '#b2c4d8', '#a5b8cf'], fog: '#1b2440', mist: '#ffffff',
        tall: ['snowtree', 'snowtree', 'ice', 'rock'], flat: ['snow', 'snow'] },
    void: { ground: ['#2a1f3d', '#312446', '#231a33', '#1b1428'], detail: ['#4a3468', '#5d3f86', '#3a2a55'], fog: '#08050f', mist: '#c08af0',
        tall: ['crystal', 'crystal', 'deadtree'], flat: ['rune', 'bones'] }
};
const tileCache = new Map();
function hash(x, y, s = 0) {
    let h = (x * 374761393 + y * 668265263 + s * 2246822519) | 0;
    h = (h ^ (h >>> 13)) * 1274126177;
    return ((h ^ (h >>> 16)) >>> 0) / 4294967296;
}
// 이음매 없는 땅 무늬 (주기적인 값 잡음 + 점묘)
function groundTile(theme) {
    if (tileCache.has(theme)) return tileCache.get(theme);
    const T = THEMES[theme];
    const N = 128, P = 4;
    const c = document.createElement('canvas');
    c.width = c.height = N;
    const g = c.getContext('2d');
    const val = (ix, iy, s) => hash(((ix % P) + P) % P, ((iy % P) + P) % P, s);
    const noise = (x, y, s) => {
        const fx = x / N * P, fy = y / N * P;
        const ix = Math.floor(fx), iy = Math.floor(fy);
        const tx = fx - ix, ty = fy - iy;
        const sx = tx * tx * (3 - 2 * tx), sy = ty * ty * (3 - 2 * ty);
        const a = val(ix, iy, s), b = val(ix + 1, iy, s), cc = val(ix, iy + 1, s), d = val(ix + 1, iy + 1, s);
        return a + (b - a) * sx + (cc - a) * sy + (a - b - cc + d) * sx * sy;
    };
    for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
        const n = noise(x, y, 1) * 0.75 + noise(x * 2 % N, y * 2 % N, 2) * 0.25;
        const th = BAYER[(y & 3) * 4 + (x & 3)] / 16 * 0.06 - 0.03;
        const v = n + th;
        const idx = v < 0.3 ? 3 : v < 0.42 ? 2 : v < 0.68 ? 0 : 1;
        g.fillStyle = T.ground[idx];
        g.fillRect(x, y, 1, 1);
    }
    // 잔디 잎, 자갈 같은 작은 점
    for (let i = 0; i < 26; i++) {
        const x = Math.floor(hash(i, 3, 9) * N), y = Math.floor(hash(i, 7, 9) * N);
        const col = T.detail[i % T.detail.length];
        g.fillStyle = col;
        if (theme === 'field' || theme === 'forest') { g.fillRect(x, y, 1, 2); g.fillRect(x + 2, y + 1, 1, 1); }
        else if (theme === 'void') { g.fillRect(x, y, 2, 1); g.fillRect(x + 1, y + 1, 2, 1); }
        else g.fillRect(x, y, 2, 1);
    }
    tileCache.set(theme, c);
    return c;
}

const CHUNK = 72;
function chunkDecos(cx, cy, theme, seed) {
    const T = THEMES[theme];
    const out = [];
    const n = Math.floor(hash(cx, cy, seed) * 3);
    for (let i = 0; i < n; i++) {
        const name = T.flat[Math.floor(hash(cx, cy, seed + i * 7 + 1) * T.flat.length)];
        out.push({ x: cx * CHUNK + hash(cx, cy, seed + i * 7 + 2) * CHUNK, y: cy * CHUNK + hash(cx, cy, seed + i * 7 + 3) * CHUNK, name, tall: false });
    }
    if (hash(cx, cy, seed + 99) < 0.42 && (Math.abs(cx) > 1 || Math.abs(cy) > 1)) {
        const name = T.tall[Math.floor(hash(cx, cy, seed + 98) * T.tall.length)];
        out.push({ x: cx * CHUNK + 12 + hash(cx, cy, seed + 97) * (CHUNK - 24), y: cy * CHUNK + 12 + hash(cx, cy, seed + 96) * (CHUNK - 24), name, tall: true });
    }
    return out;
}

// 떠다니는 안개 무늬 (큰 덩어리, 이음매 없음)
const mistCache = new Map();
function mistTile(color) {
    if (mistCache.has(color)) return mistCache.get(color);
    const N = 192, P = 4;
    const c = document.createElement('canvas');
    c.width = c.height = N;
    const g = c.getContext('2d');
    g.fillStyle = color;
    const val = (ix, iy) => hash(((ix % P) + P) % P, ((iy % P) + P) % P, 31);
    for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
        const fx = x / N * P, fy = y / N * P, ix = Math.floor(fx), iy = Math.floor(fy);
        const tx = fx - ix, ty = fy - iy, sx = tx * tx * (3 - 2 * tx), sy = ty * ty * (3 - 2 * ty);
        const a = val(ix, iy), b = val(ix + 1, iy), cc = val(ix, iy + 1), d = val(ix + 1, iy + 1);
        const v = a + (b - a) * sx + (cc - a) * sy + (a - b - cc + d) * sx * sy;
        const th = BAYER[(y & 3) * 4 + (x & 3)] / 16;
        if ((v - 0.45) * 2.2 > th) g.fillRect(x, y, 1, 1);
    }
    mistCache.set(color, c);
    return c;
}

// ───────────────────────── 게임 화면 ─────────────────────────
let clock = 0;
export function renderGame(G, dt, opts = {}) {
    clock += dt;
    const { w, h } = view;
    const p = G.player;
    const theme = G.stage.theme;
    const T = THEMES[theme];
    // 흔들림
    let sx = 0, sy = 0;
    if (G.shake > 0 && save.settings.shake) { sx = Math.round((Math.random() - 0.5) * G.shake); sy = Math.round((Math.random() - 0.5) * G.shake); }
    const camX = Math.round(p.x - w / 2) + sx, camY = Math.round(p.y - 6 - h / 2) + sy;
    const X = x => Math.round(x - camX), Y = y => Math.round(y - camY);

    // 땅
    const tile = groundTile(theme);
    const ox = ((camX % 128) + 128) % 128, oy = ((camY % 128) + 128) % 128;
    for (let ty = -oy; ty < h; ty += 128) for (let tx = -ox; tx < w; tx += 128) lg.drawImage(tile, tx, ty);

    // 장식 (낮은 것은 바닥에, 높은 것은 그림자 순서에 섞는다)
    const seed = (G.stage.id || 0) * 13 + 5;
    const tall = [];
    const c0x = Math.floor((camX - 24) / CHUNK), c1x = Math.floor((camX + w + 24) / CHUNK);
    const c0y = Math.floor((camY - 32) / CHUNK), c1y = Math.floor((camY + h + 40) / CHUNK);
    for (let cy = c0y; cy <= c1y; cy++) for (let cx = c0x; cx <= c1x; cx++) {
        for (const d of chunkDecos(cx, cy, theme, seed)) {
            const s = SPR['deco_' + d.name];
            if (!s) continue;
            if (d.tall) tall.push({ y: d.y, draw: () => { shadow(lg, X(d.x), Y(d.y), s.w * 0.8); lg.drawImage(s.frames[0], X(d.x) - (s.w >> 1), Y(d.y) - s.h + 1); } });
            else lg.drawImage(s.frames[0], X(d.x) - (s.w >> 1), Y(d.y) - s.h + 1);
        }
    }

    // 웅덩이와 성역 (바닥 효과)
    for (const pool of G.pools) drawPool(pool, X, Y);
    for (const wpn of G.weapons) if (wpn.id === 'aura') drawAura(wpn, p, X, Y, G);
    for (const m of G.marks) drawMark(m, X, Y);

    // 줍는 것 (바닥)
    for (const k of G.pickups) {
        if (k.kind === 'chest') continue;
        const x = X(k.x), y = Y(k.y);
        if (x < -10 || y < -10 || x > w + 10 || y > h + 10) continue;
        const name = k.kind === 'gem' ? (k.value < 3 ? 'gem1' : k.value < 12 ? 'gem2' : 'gem3') : k.kind;
        const s = SPR[name];
        if (!s) continue;
        const bob = k.magnet ? 0 : Math.round(Math.sin(clock * 3 + k.x * 0.1) * 1);
        const pop = k.pop > 0 ? Math.round(Math.sin((1 - k.pop / 0.35) * Math.PI) * 6) : 0;
        if (!k.magnet) shadow(lg, x, y + 1, s.w * 0.7);
        lg.drawImage(s.frames[0], x - (s.w >> 1), y - s.h - bob - pop);
        if (k.kind === 'gem' && ((clock * 2 + k.x * 0.37) % 3) < 0.08) { lg.fillStyle = '#fff'; lg.fillRect(x - 1, y - s.h - bob - 1, 1, 1); }
    }

    // 깊이 순서로 그리는 것들
    const list = tall;
    for (const pr of G.props) list.push({ y: pr.y, draw: () => drawPost(pr, X, Y) });
    for (const k of G.pickups) if (k.kind === 'chest') list.push({ y: k.y, draw: () => drawChest(k, X, Y) });
    for (const e of G.enemies) {
        if (e.hp <= 0) continue;
        const x = X(e.x), y = Y(e.y);
        if (x < -60 || y < -20 || x > w + 60 || y > h + 90) continue;
        list.push({ y: e.y, draw: () => drawEnemy(e, x, y, G) });
    }
    list.sort((a, b) => a.y - b.y);
    for (const it of list) it.draw();

    // 쓰러지는 적: 하얗게 번쩍이며 납작해진다
    for (const c of G.corpses) drawCorpse(c, X, Y);
    // 플레이어는 늘 적보다 위에 그려 무리 속에서도 보이게 한다
    drawPlayer(G, X(p.x), Y(p.y));

    // 무기 효과와 투사체
    for (const wpn of G.weapons) {
        if (wpn.orbs?.length) for (const o of wpn.orbs) drawOrb(wpn, o, X, Y, G);
        if (wpn.flies?.length) for (const f of wpn.flies) drawFly(wpn, f, X, Y);
    }
    for (const f of G.fx) drawFx(f, X, Y, G);
    for (const s of G.shots) drawShot(s, X, Y);
    for (const s of G.eshots) drawEnemyShot(s, X, Y);
    for (const q of G.parts) {
        const a = 1 - q.t / q.life;
        if (a < 0.3 && ((q.x | 0) + (q.y | 0)) & 1) continue;
        lg.fillStyle = q.color;
        lg.fillRect(X(q.x), Y(q.y), q.size, q.size);
    }

    // 떠다니는 안개와 어둠
    drawFog(G, T, X, Y, camX, camY);

    // 시간 정지: 푸른빛
    if (G.freezeT > 0) { lg.fillStyle = dither('#9fe3ff', 0.18); lg.fillRect(0, 0, w, h); }
    // 피해 숫자 (어둠 위에)
    for (const t of G.texts) {
        if (t.t > t.life * 0.7 && Math.floor(t.t * 30) % 2) continue;
        drawNumber(lg, t.text, X(t.x), Y(t.y), t.color);
    }
    drawArrows(G, X, Y);
    // 플레이어 체력 막대
    if (!G.over) {
        const bx = X(p.x) - 8, by = Y(p.y) + 3;
        lg.fillStyle = PAL.k; lg.fillRect(bx - 1, by - 1, 18, 4);
        lg.fillStyle = '#5a1020'; lg.fillRect(bx, by, 16, 2);
        lg.fillStyle = p.hurt > 0 ? '#fff' : '#ff4f6e'; lg.fillRect(bx, by, Math.max(0, Math.round(16 * p.hp / p.maxHp)), 2);
    }
    // 번쩍임
    if (G.flash > 0 && save.settings.flashes) {
        lg.fillStyle = dither(G.flashColor || '#fff', Math.min(1, G.flash * 2.4));
        lg.fillRect(0, 0, w, h);
    }
    if (p.hurt > 0) { lg.fillStyle = dither('#e8473f', 0.12); lg.fillRect(0, 0, w, 3); lg.fillRect(0, h - 3, w, 3); lg.fillRect(0, 0, 3, h); lg.fillRect(w - 3, 0, 3, h); }

    drawHudLow(G, opts);
    present();
    drawHudText(G, opts);
}

function present() {
    mg.imageSmoothingEnabled = false;
    mg.drawImage(low, 0, 0, view.w * view.s, view.h * view.s);
}

// ───────────────────────── 개별 그리기 ─────────────────────────
function drawPlayer(G, x, y) {
    const p = G.player;
    const spr = SPR['hero_' + G.character.id];
    const fr = p.moving ? (Math.floor(p.walk) % 2) : 0;
    const bob = p.moving && fr === 1 ? 1 : 0;
    // 발밑 등불 빛 고리: 어디 있는지 한눈에 보이게
    const pulse = Math.sin(clock * 3) * 0.5 + 0.5;
    oval(lg, x, y, 11, 4, dither('#ffe066', 0.25 + pulse * 0.15));
    shadow(lg, x, y, 12);
    if (p.iframes > 0 && !p.hurt && Math.floor(p.iframes * 20) % 2) return;
    const img = p.hurt > 0.12 ? spr.white[fr] : (p.face < 0 ? spr.left[fr] : spr.frames[fr]);
    lg.drawImage(img, x - (spr.w >> 1), y - spr.h + 1 - bob);
}

function drawEnemy(e, x, y, G) {
    let key = e.boss ? e.def.sprite : e.def.sprite + (e.elite ? '_eliteBig' : '');
    const spr = SPR[key] || SPR[e.def.sprite];
    const fr = Math.floor(e.anim * (e.def.fly ? 6 : 4)) % spr.frames.length;
    const z = Math.round(e.z || 0) + (e.def.fly ? 4 + Math.round(Math.sin(e.anim * 5) * 1.5) : 0);
    shadow(lg, x, y, spr.w * (e.z > 8 ? 0.4 : 0.65));
    const frozen = G.freezeT > 0 || e.freeze > 0;
    const img = e.flash > 0 ? spr.white[fr] : (e.dir < 0 ? spr.left[fr] : spr.frames[fr]);
    const dx = x - (spr.w >> 1), dy = y - spr.h + 1 - z;
    if (e.phased) lg.globalAlpha = 0.35;
    // 보스는 그림이 왼쪽을 볼 때 반전 (원래 오른쪽)
    lg.drawImage(img, dx, dy);
    if (frozen && e.flash <= 0) {
        lg.globalAlpha = 0.45;
        lg.drawImage(spr.ice[fr], dx, dy);
    }
    lg.globalAlpha = 1;
    if (e.state === 1 && e.behavior === 'dash') { lg.fillStyle = '#ff4f6e'; lg.fillRect(x - 1, dy - 5, 2, 3); lg.fillRect(x - 1, dy - 1, 2, 1); }
    if (e.boss && e.action === 'charge-wind' && Math.floor(clock * 16) % 2) { lg.globalAlpha = 0.6; lg.drawImage(spr.white[fr], dx, dy); lg.globalAlpha = 1; }
    if (e.elite) {
        // 정예: 머리 위에 작은 왕관
        const c = SPR.crown;
        lg.drawImage(c.frames[0], x - (c.w >> 1), dy - c.h - 1 + Math.round(Math.sin(clock * 4)));
    }
}

function drawCorpse(c, X, Y) {
    const e = c.e;
    const spr = SPR[e.boss ? e.def.sprite : e.def.sprite + (e.elite ? '_eliteBig' : '')] || SPR[e.def.sprite];
    const life = e.boss ? 1.2 : 0.3;
    const k = c.t / life;
    const x = X(e.x), y = Y(e.y);
    const hgt = Math.max(1, Math.round(spr.h * (1 - k)));
    const wid = Math.round(spr.w * (1 + k * 0.6));
    const img = (e.dir < 0 ? spr.left : spr.frames)[0];
    if (k < 0.35) lg.drawImage(spr.white[0], x - (wid >> 1), y - hgt + 1, wid, hgt);
    else { lg.globalAlpha = 1 - k; lg.drawImage(img, x - (wid >> 1), y - hgt + 1, wid, hgt); lg.globalAlpha = 1; }
    if (e.boss) {
        for (let i = 0; i < 6; i++) {
            const a = i / 6 * TAU + c.t * 3, r = c.t * 60;
            lg.fillStyle = i % 2 ? '#fff' : e.def.color;
            lg.fillRect(Math.round(x + Math.cos(a) * r), Math.round(y - 16 + Math.sin(a) * r), 2, 2);
        }
    }
}

function drawPost(pr, X, Y) {
    const s = SPR.post;
    const x = X(pr.x), y = Y(pr.y);
    shadow(lg, x, y, 8);
    lg.drawImage(s.frames[Math.floor(pr.t * 5) % 2], x - (s.w >> 1), y - s.h + 1);
}

function drawChest(k, X, Y) {
    const s = k.boss ? SPR.chestGold : SPR.chest;
    const x = X(k.x), y = Y(k.y);
    const bob = Math.round(Math.abs(Math.sin(clock * 3)) * -2);
    // 빛기둥
    lg.fillStyle = dither(k.boss ? '#ffe066' : '#fbf5ef', 0.35 + Math.sin(clock * 4) * 0.1);
    lg.fillRect(x - 3, y - 60, 6, 56);
    lg.fillStyle = dither(k.boss ? '#ffe066' : '#fbf5ef', 0.6);
    lg.fillRect(x - 1, y - 60, 2, 56);
    shadow(lg, x, y + 1, s.w * 0.8);
    lg.drawImage(s.frames[0], x - (s.w >> 1), y - s.h + 1 + bob);
    if (Math.floor(clock * 3) % 4 === 0) { lg.fillStyle = '#fff'; lg.fillRect(x + 4, y - s.h - 2 + bob, 1, 3); lg.fillRect(x + 3, y - s.h - 1 + bob, 3, 1); }
}

function drawPool(pool, X, Y) {
    const x = X(pool.x), y = Y(pool.y);
    const life = pool.maxLife === Infinity ? 1 : Math.min(1, pool.life / 0.4);
    const r = pool.r * (pool.evo ? 1 : Math.min(1, (pool.t || 0) * 6));
    const evo = pool.evo;
    oval(lg, x, y, r, r * 0.62, dither(evo ? '#b8f4ff' : '#3a6cc0', 0.5 * life));
    oval(lg, x, y, r * 0.8, r * 0.5, dither(evo ? '#ffffff' : '#6ab4f0', 0.4 * life));
    // 거품
    for (let i = 0; i < 5; i++) {
        const a = i * 1.7 + (pool.t || 0) * 0.6, rr = r * 0.6 * ((i * 37 % 10) / 10);
        const bx = Math.round(x + Math.cos(a) * rr), by = Math.round(y + Math.sin(a) * rr * 0.6 - ((pool.t || 0) * 12 + i * 3) % 6);
        lg.fillStyle = '#e6fbff'; lg.fillRect(bx, by, 1, 1);
    }
    ring(lg, x, y, r, evo ? '#ffffff' : '#b8f4ff');
}

function drawAura(wpn, p, X, Y, G) {
    const r = wpn.radius || 26;
    const x = X(p.x), y = Y(p.y) - 4;
    const evo = wpn.evo === 'lifesanctum';
    const col = evo ? '#a6e06a' : '#b8f4ff';
    disc(lg, x, y, r, dither(col, 0.12));
    const pr = r + Math.sin(clock * 6) * 1;
    ring(lg, x, y, pr, col);
    if (wpn.pulse > 0) { wpn.pulse -= 1 / 60; ring(lg, x, y, r * (1 - wpn.pulse * 3), '#ffffff'); }
    for (let i = 0; i < 6; i++) {
        const a = clock * 1.2 + i / 6 * TAU;
        lg.fillStyle = '#ffffff';
        lg.fillRect(Math.round(x + Math.cos(a) * r), Math.round(y + Math.sin(a) * r), 2, 2);
    }
    void G;
}

function drawMark(m, X, Y) {
    if (m.t < 0) return;
    const x = X(m.x), y = Y(m.y);
    const k = m.t / m.life;
    oval(lg, x, y, m.r * k, m.r * k * 0.6, dither('#e8473f', 0.45));
    if (Math.floor(m.t * 12) % 2 || k > 0.7) ring(lg, x, y, m.r, '#ff4f6e');
}

function drawOrb(wpn, o, X, Y, G) {
    const x = X(o.x), y = Y(o.y);
    if (wpn.id === 'boomerang') {
        drawRot(SPR.gale, x, y, o.rot);
        return;
    }
    const s = o.evo ? SPR.sun_big : SPR.lantern;
    if (!o.evo && wpn.fade < 1 && Math.floor(clock * 20) % 2) return;
    lg.drawImage(s.frames[0], x - (s.w >> 1), y - (s.h >> 1));
    void G;
}

function drawFly(wpn, f, X, Y) {
    const s = wpn.evo === 'swarm' ? SPR.firefly_big : SPR.firefly;
    const x = X(f.x), y = Y(f.y);
    lg.drawImage(s.frames[0], x - (s.w >> 1), y - (s.h >> 1));
}

function drawRot(s, x, y, a, scale = 1) {
    lg.save();
    lg.translate(x, y);
    lg.rotate(Math.round(a / (Math.PI / 8)) * (Math.PI / 8));
    const w = s.w * scale, h = s.h * scale;
    lg.drawImage(s.frames[0], -Math.round(w / 2), -Math.round(h / 2), w, h);
    lg.restore();
}

function drawShot(s, X, Y) {
    if (s.delay > 0) return;
    const x = X(s.x), y = Y(s.y);
    switch (s.kind) {
        case 'bolt': lg.drawImage(SPR.bolt.frames[0], x - 3, y - 3); break;
        case 'star': {
            const st = SPR.star;
            lg.drawImage(st.frames[0], x - 4, y - 4);
            break;
        }
        case 'boom': drawRot(SPR.boom, x, y, s.rot, Math.max(1, Math.round(s.scale))); break;
        case 'spear': drawRot(SPR.spear, x, y, Math.atan2(s.vy, s.vx)); break;
        case 'glacier': drawRot(SPR.glacier, x, y, Math.atan2(s.vy, s.vx)); break;
        case 'hammer': drawRot(SPR.hammer, x, y, s.rot, Math.max(1, Math.round(s.scale))); break;
        case 'hammer_big': drawRot(SPR.hammer_big, x, y, s.rot); break;
    }
}

function drawEnemyShot(s, X, Y) {
    if (s.t < 0) return;
    const x = X(s.x), y = Y(s.y);
    if (s.kind === 'bone') { drawRot(SPR.bone, x, y, Math.atan2(s.vy, s.vx)); return; }
    const spr = s.kind === 'frost' ? SPR.frostorb : s.kind === 'curse' ? SPR.curse : SPR.bigorb;
    const blink = Math.floor((s.t + s.x * 0.01) * 10) % 2;
    lg.drawImage(blink && s.kind === 'bigorb' ? spr.white[0] : spr.frames[0], x - (spr.w >> 1), y - (spr.h >> 1));
}

function drawFx(f, X, Y, G) {
    if (f.t < 0) return;
    const k = f.t / f.life;
    if (f.kind === 'slash') {
        const cx = X(f.x), cy = Y(f.y) - 6 + (f.dy || 0);
        const core = f.evo ? '#fff6c8' : '#ffffff';
        const edge = f.evo ? '#ffe066' : '#b8f4ff';
        // 초승달 모양: 가운데가 두껍고 끝으로 갈수록 가늘다
        const sweep = Math.min(1, k * 2.2);
        const n = Math.round(f.reach * 1.6);
        for (let i = 0; i <= n * sweep; i++) {
            const u = i / n;
            const a = (-0.9 + u * 1.8);
            const px = cx + f.side * Math.cos(a) * f.reach;
            const py = cy + Math.sin(a) * f.tall;
            const th = Math.round(Math.sin(u * Math.PI) * (f.evo ? 5 : 3) * (1 - k * 0.7));
            if (th <= 0) continue;
            lg.fillStyle = edge;
            lg.fillRect(Math.round(px - f.side * th), Math.round(py), th + 1, 1);
            lg.fillStyle = core;
            lg.fillRect(Math.round(px - f.side * (th >> 1)), Math.round(py), Math.max(1, th >> 1), 1);
        }
        return;
    }
    if (f.kind === 'lightning') {
        const x = X(f.x), y = Y(f.y) - 4;
        if (k < 0.6) {
            let px = x, py = y - view.h;
            const segs = 10;
            for (let i = 1; i <= segs; i++) {
                const nx = i === segs ? x : x + (hash(i, Math.floor(f.seed * 1000), 3) - 0.5) * 16;
                const ny = y - view.h + view.h * i / segs;
                line(lg, px, py, nx, ny, '#c08af0', 3);
                line(lg, px, py, nx, ny, '#ffffff', 1);
                px = nx; py = ny;
            }
        }
        // 내려친 자리: 짧은 섬광과 퍼지는 고리 (여러 번 겹쳐도 화면을 덮지 않게 옅게)
        if (k < 0.3) disc(lg, x, y, f.r * 0.5, dither('#e8d0ff', 0.28 * (1 - k / 0.3)));
        ring(lg, x, y, f.r * (0.4 + k * 0.6), k < 0.5 ? '#ffffff' : '#c08af0');
        return;
    }
    if (f.kind === 'chain') {
        const x0 = X(f.x), y0 = Y(f.y), x1 = X(f.x2), y1 = Y(f.y2);
        let px = x0, py = y0;
        for (let i = 1; i <= 5; i++) {
            const nx = x0 + (x1 - x0) * i / 5 + (i < 5 ? (hash(i, Math.floor(f.seed * 999), 5) - 0.5) * 8 : 0);
            const ny = y0 + (y1 - y0) * i / 5 + (i < 5 ? (hash(i, Math.floor(f.seed * 999), 6) - 0.5) * 8 : 0);
            line(lg, px, py, nx, ny, '#ffe066', 2);
            line(lg, px, py, nx, ny, '#ffffff', 1);
            px = nx; py = ny;
        }
        return;
    }
    if (f.kind === 'ring') {
        ring(lg, X(f.x), Y(f.y), f.r * (0.3 + k * 0.7), f.color || '#fff', k < 0.5 ? 2 : 1);
        return;
    }
    if (f.kind === 'flask') {
        drawRot(SPR.flask, X(f.x), Y(f.y), f.t * 14);
        return;
    }
    void G;
}

function drawFog(G, T, X, Y, camX, camY) {
    const { w, h } = view;
    // 1) 떠다니는 안개 무늬
    const mist = mistTile(T.mist);
    const drift = clock * 6;
    lg.globalAlpha = 0.16;
    for (let layer = 0; layer < 2; layer++) {
        const mx = ((Math.round(camX * (0.9 + layer * 0.2) - drift * (layer ? -1 : 1)) % 192) + 192) % 192;
        const my = ((Math.round(camY * (0.9 + layer * 0.2) + layer * 70) % 192) + 192) % 192;
        for (let ty = -my; ty < h; ty += 192) for (let tx = -mx; tx < w; tx += 192) lg.drawImage(mist, tx, ty);
    }
    lg.globalAlpha = 1;
    // 2) 어둠: 등불 빛이 닿는 곳만 밝다
    const dark = G.stage.fog || 0.5;
    fg.globalCompositeOperation = 'source-over';
    fg.clearRect(0, 0, w, h);
    fg.fillStyle = T.fog;
    fg.fillRect(0, 0, w, h);
    fg.globalCompositeOperation = 'destination-out';
    const p = G.player;
    const flick = Math.sin(clock * 9) * 1.5 + Math.sin(clock * 23) * 0.8;
    const lights = [[p.x, p.y - 8, Math.min(w, h) * 0.62 + flick]];
    for (const pr of G.props) lights.push([pr.x, pr.y - 12, 34]);
    for (const k of G.pickups) if (k.kind === 'chest') lights.push([k.x, k.y - 6, 30]);
    for (const s of G.shots) if (s.kind === 'bolt' || s.kind === 'star') lights.push([s.x, s.y, 14]);
    for (const wpn of G.weapons) {
        if (wpn.orbs) for (const o of wpn.orbs) lights.push([o.x, o.y, o.evo ? 32 : 20]);
        if (wpn.flies) for (const f of wpn.flies) lights.push([f.x, f.y, 12]);
    }
    for (const pool of G.pools) lights.push([pool.x, pool.y, pool.r * 1.4]);
    for (const f of G.fx) if (f.kind === 'lightning' && f.t >= 0) lights.push([f.x, f.y, 60 * (1 - f.t / f.life)]);
    if (G.boss) lights.push([G.boss.x, G.boss.y - 20, 40]);
    for (const [lx, ly, r] of lights) {
        if (r < 4) continue;
        const sp = lightSprite(r);
        fg.drawImage(sp, Math.round(lx - camX - sp.width / 2), Math.round(ly - camY - sp.height / 2));
    }
    lg.globalAlpha = dark;
    lg.drawImage(fogC, 0, 0);
    lg.globalAlpha = 1;
    void X; void Y;
}

// 화면 밖 상자와 보스를 가리키는 화살표
function drawArrows(G, X, Y) {
    const { w, h } = view;
    const targets = [];
    for (const k of G.pickups) if (k.kind === 'chest') targets.push([k, '#ffe066']);
    if (G.boss) targets.push([G.boss, '#ff4f6e']);
    for (const [t, col] of targets) {
        const x = X(t.x), y = Y(t.y) - 8;
        if (x > 4 && x < w - 4 && y > 20 && y < h - 4) continue;
        const cx = w / 2, cy = h / 2;
        const a = Math.atan2(y - cy, x - cx);
        const ex = Math.max(10, Math.min(w - 10, cx + Math.cos(a) * w));
        const ey = Math.max(30, Math.min(h - 10, cy + Math.sin(a) * h));
        const bob = Math.sin(clock * 6) * 2;
        const px = Math.round(ex - Math.cos(a) * bob), py = Math.round(ey - Math.sin(a) * bob);
        for (let i = 0; i < 5; i++) {
            const r = 5 - i;
            lg.fillStyle = i === 0 ? PAL.k : col;
            const bx = px - Math.cos(a) * i * 1.2, by = py - Math.sin(a) * i * 1.2;
            lg.fillRect(Math.round(bx - r / 2), Math.round(by - r / 2), r, r);
        }
    }
}

// ───────────────────────── HUD ─────────────────────────
function panel(g, x, y, w, h, fill = '#1a1224', edge = '#574d66') {
    g.fillStyle = PAL.k; g.fillRect(x - 1, y, w + 2, h); g.fillRect(x, y - 1, w, h + 2);
    g.fillStyle = edge; g.fillRect(x, y, w, h);
    g.fillStyle = fill; g.fillRect(x + 1, y + 1, w - 2, h - 2);
}

export const hud = { slots: [] };
function drawHudLow(G, opts) {
    const { w, h } = view;
    // 경험치 막대
    const k = Math.min(1, G.xp / G.xpNext);
    lg.fillStyle = PAL.k; lg.fillRect(0, 0, w, 8);
    lg.fillStyle = '#263572'; lg.fillRect(1, 1, w - 2, 6);
    const xw = Math.round((w - 2) * k);
    lg.fillStyle = '#4cc0d8'; lg.fillRect(1, 1, xw, 6);
    lg.fillStyle = '#b8f4ff'; lg.fillRect(1, 1, xw, 1);
    if (G.pendingLevels && Math.floor(clock * 8) % 2) { lg.fillStyle = '#ffe066'; lg.fillRect(1, 1, w - 2, 6); }
    // 무기 칸과 장신구 칸
    hud.slots = [];
    let x = 3;
    const y1 = 10;
    for (let i = 0; i < 6; i++) {
        const wpn = G.weapons[i];
        panel(lg, x, y1, 15, 15, wpn?.evo ? '#433013' : '#1a1224', wpn?.evo ? '#e0a83a' : '#574d66');
        if (wpn) {
            const ic = ICONS[wpn.evo || wpn.id];
            lg.drawImage(ic, x + 1, y1 + 1, 13, 13);
            hud.slots.push({ x, y: y1, w: 15, h: 15, kind: 'weapon', w2: wpn });
            if (!wpn.evo) for (let l = 0; l < 8; l++) { lg.fillStyle = l < wpn.level ? '#ffe066' : '#433a52'; lg.fillRect(x + 1 + l * 2 - (l > 3 ? 0 : 0), y1 + 16, 1, 1); }
        }
        x += 16;
    }
    x = 3;
    const y2 = 29;
    const ps = Object.entries(G.passives);
    for (let i = 0; i < 6; i++) {
        panel(lg, x, y2, 11, 11, '#1a1224', '#433a52');
        if (ps[i]) {
            lg.drawImage(ICONS[ps[i][0]], x, y2, 11, 11);
            for (let l = 0; l < ps[i][1]; l++) { lg.fillStyle = '#ffe066'; lg.fillRect(x + 1 + l * 2, y2 + 12, 1, 1); }
        }
        x += 12;
    }
    // 오른쪽 위: 처치 수, 금화
    lg.drawImage(ICONS.skull, w - 58, 10);
    lg.drawImage(ICONS.coinS, w - 58, 20);
    // 보스 체력
    if (G.boss) {
        const b = G.boss;
        const bw = Math.min(180, w - 120);
        const bx = Math.round(w / 2 - bw / 2), by = 36;
        panel(lg, bx, by, bw, 7, '#2a0d18', '#ff4f6e');
        const hk = Math.max(0, b.hp / b.maxHp);
        lg.fillStyle = '#e8473f'; lg.fillRect(bx + 1, by + 1, Math.round((bw - 2) * hk), 5);
        lg.fillStyle = '#ff9ecb'; lg.fillRect(bx + 1, by + 1, Math.round((bw - 2) * hk), 1);
    }
    // 스틱 (터치)
    if (opts.stick?.on) {
        const s = opts.stick;
        const cx = Math.round(s.ox / view.s), cy = Math.round(s.oy / view.s);
        ring(lg, cx, cy, 22, 'rgba(251,245,239,0.5)', 2);
        disc(lg, cx + Math.round(s.dx * 22), cy + Math.round(s.dy * 22), 8, 'rgba(251,245,239,0.55)');
    }
}

function txt(str, x, y, { size = 12, color = '#fbf5ef', align = 'left', font = FONT, shadowCol = PAL.k, base = 'top' } = {}) {
    const s = view.s;
    mg.font = `${size * s}px ${font}`;
    mg.textAlign = align;
    mg.textBaseline = base;
    const X = Math.round(x * s), Y = Math.round(y * s);
    mg.fillStyle = shadowCol;
    for (const [dx, dy] of [[-1, 0], [1, 0], [0, -1], [0, 1], [1, 1]]) mg.fillText(str, X + dx * s, Y + dy * s);
    mg.fillStyle = color;
    mg.fillText(str, X, Y);
}

export function fmtTime(t) {
    t = Math.max(0, Math.floor(t));
    return `${String(Math.floor(t / 60)).padStart(2, '0')}:${String(t % 60).padStart(2, '0')}`;
}

function drawHudText(G, opts) {
    const { w, h } = view;
    // 시간
    const left = G.endless ? G.time : G.time;
    const timeCol = !G.endless && G.time >= STAGE_LENGTH - 10 && !G.bossSpawned ? '#ff6b6b' : '#fbf5ef';
    txt(fmtTime(left), w / 2, 9, { size: 12, align: 'center', color: timeCol });
    txt(`LV ${G.level}`, w / 2, 22, { size: 10, align: 'center', font: FONT_S, color: '#ffe066' });
    txt(String(G.kills), w - 47, 9, { size: 10, font: FONT_S });
    txt(String(Math.floor(G.gold)), w - 47, 19, { size: 10, font: FONT_S, color: '#ffe066' });
    if (G.boss) txt(G.boss.def.name, w / 2, 44, { size: 10, align: 'center', font: FONT_S, color: '#ff9ecb' });
    if (G.banner) {
        const b = G.banner;
        if (b.t < 2.2 || Math.floor(b.t * 10) % 2) {
            const yy = h * 0.3 - Math.min(1, b.t * 6) * 6;
            txt(b.text, w / 2, yy, { size: 12, align: 'center', color: b.color });
        }
    }
    if (opts.hint) txt(opts.hint, w / 2, h - 16, { size: 10, align: 'center', font: FONT_S, color: '#cfc6d6' });
}

// ───────────────────────── 표지 배경 ─────────────────────────
export function renderTitle(t, heroes = []) {
    clock = t;
    const { w, h } = view;
    // 밤하늘: 띠 모양 단계 + 점묘 경계
    const sky = ['#0b0818', '#120d26', '#1b1433', '#271c45', '#35275a', '#46336b'];
    const band = Math.ceil(h * 0.62 / sky.length);
    for (let i = 0; i < sky.length; i++) {
        lg.fillStyle = sky[i];
        lg.fillRect(0, i * band, w, band);
        if (i < sky.length - 1) { lg.fillStyle = dither(sky[i + 1], 0.5); lg.fillRect(0, (i + 1) * band - 3, w, 3); }
    }
    // 별
    for (let i = 0; i < 90; i++) {
        const x = Math.floor(hash(i, 1, 77) * w), y = Math.floor(hash(i, 2, 77) * h * 0.55);
        const tw = Math.sin(t * (1 + hash(i, 3, 77) * 3) + i) > 0.6;
        lg.fillStyle = tw ? '#fbf5ef' : '#8b8199';
        lg.fillRect(x, y, 1, 1);
        if (tw && i % 9 === 0) { lg.fillRect(x - 1, y, 3, 1); lg.fillRect(x, y - 1, 1, 3); }
    }
    // 달
    const mx = Math.round(w * 0.78), my = Math.round(h * 0.2);
    disc(lg, mx, my, 16, dither('#f4e9c8', 0.25));
    disc(lg, mx, my, 13, '#f4e9c8');
    disc(lg, mx + 5, my - 3, 12, '#120d26');
    // 먼 산
    for (let x = 0; x < w; x++) {
        const y1 = Math.round(h * 0.55 + Math.sin(x * 0.02) * 10 + Math.sin(x * 0.053 + 1) * 6);
        lg.fillStyle = '#231a3a'; lg.fillRect(x, y1, 1, h - y1);
        const y2 = Math.round(h * 0.66 + Math.sin(x * 0.03 + 2) * 7 + Math.sin(x * 0.09) * 3);
        lg.fillStyle = '#1a1430'; lg.fillRect(x, y2, 1, h - y2);
    }
    // 등대와 회전하는 빛
    const lx = Math.round(w * 0.16), ly = Math.round(h * 0.66);
    const beamA = Math.sin(t * 0.7) * 0.9;
    lg.save();
    lg.globalAlpha = 0.22;
    lg.fillStyle = '#ffe9a8';
    lg.beginPath();
    lg.moveTo(lx, ly - 46);
    lg.lineTo(lx + Math.cos(beamA) * w * 1.2, ly - 46 + Math.sin(beamA) * 60 - 30);
    lg.lineTo(lx + Math.cos(beamA) * w * 1.2, ly - 46 + Math.sin(beamA) * 60 + 30);
    lg.closePath();
    lg.fill();
    lg.restore();
    lg.fillStyle = '#2b2142'; lg.fillRect(lx - 6, ly - 40, 12, 40);
    lg.fillStyle = '#3d2f5c'; lg.fillRect(lx - 5, ly - 40, 4, 40);
    lg.fillStyle = '#8a3040'; for (let y = ly - 36; y < ly; y += 10) lg.fillRect(lx - 6, y, 12, 4);
    lg.fillStyle = '#1a1224'; lg.fillRect(lx - 8, ly - 44, 16, 4); lg.fillRect(lx - 4, ly - 54, 8, 2);
    lg.fillStyle = Math.floor(t * 3) % 2 ? '#ffe066' : '#fff6c8'; lg.fillRect(lx - 3, ly - 52, 6, 8);
    disc(lg, lx, ly - 48, 9, dither('#ffe066', 0.35));
    // 가까운 언덕
    for (let x = 0; x < w; x++) {
        const y3 = Math.round(h * 0.8 + Math.sin(x * 0.012 + 0.5) * 8);
        lg.fillStyle = '#120e22'; lg.fillRect(x, y3, 1, h - y3);
        lg.fillStyle = '#2a2147'; lg.fillRect(x, y3, 1, 1);
    }
    // 등불지기들이 언덕을 걷는다
    const n = heroes.length;
    heroes.forEach((id, i) => {
        const spr = SPR['hero_' + id];
        if (!spr) return;
        const x = Math.round(((i / n) * (w + 80) + t * 10) % (w + 80) - 40);
        const y3 = Math.round(h * 0.8 + Math.sin(x * 0.012 + 0.5) * 8);
        const fr = (Math.floor(Math.abs(t) * 4) + i) % 2;
        lg.drawImage(spr.frames[fr], x - (spr.w >> 1), y3 - spr.h + 2 - (fr ? 1 : 0));
        disc(lg, x + 6, y3 - 8, 10, dither('#ffe066', 0.12));
    });
    // 반딧불
    for (let i = 0; i < 26; i++) {
        const x = Math.round((hash(i, 4, 5) * w + Math.sin(t * 0.5 + i) * 20 + t * 4) % w);
        const y = Math.round(h * 0.45 + hash(i, 5, 5) * h * 0.5 + Math.sin(t * 0.9 + i * 2) * 8);
        if (Math.sin(t * 2 + i * 3) > -0.2) { lg.fillStyle = '#ffe066'; lg.fillRect(x, y, 1, 1); lg.fillStyle = dither('#ffe066', 0.5); lg.fillRect(x - 1, y - 1, 3, 3); }
    }
    // 낮게 깔린 안개
    const mist = mistTile('#cbbfe8');
    lg.globalAlpha = 0.2;
    const mxo = Math.round(t * 8) % 192;
    for (let x = -mxo; x < w; x += 192) for (let y = Math.round(h * 0.55); y < h; y += 192) lg.drawImage(mist, x, y);
    lg.globalAlpha = 1;
    present();
}

// 메뉴 뒤에 깔리는 흐린 화면 (게임 정지 중)
export function renderDim() {
    mg.fillStyle = 'rgba(11,8,24,0.55)';
    mg.fillRect(0, 0, view.W, view.H);
}

export function weaponDamageRows(G) {
    return G.weapons.map(w => {
        const key = w.evo || w.id;
        return { icon: key, name: w.evo ? EVOLUTIONS[w.evo].name : WEAPONS[w.id].name, level: w.level, evo: !!w.evo, damage: Math.round(G.damageBy[key] || 0) };
    }).sort((a, b) => b.damage - a.damage);
}

void PASSIVES; void BOSSES;
