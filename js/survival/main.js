// 화면 전환, 입력, 게임 루프
import { CHARACTERS, STAGES, STORY, SHOP, WEAPONS, EVOLUTIONS, PASSIVES, ENEMIES, BOSSES, ACHIEVEMENTS, DIFFICULTIES, STAGE_LENGTH, SPEAKERS, BASE_WEAPONS } from './data.js';
import { save, persist, resetSave, shopLevel, checkAchievements, isUnlocked, weaponUnlocked } from './save.js';
import * as Game from './game.js';
import { buildArt, SPR, ICONS, iconCanvas, spriteCanvas } from './art.js';
import { initRender, renderGame, renderTitle, renderDim, view, fmtTime, weaponDamageRows } from './render.js';
import { sfx, playMusic, stopMusic, unlockAudio, loadAudioSettings, setVolume, musicIndex } from './audio.js';

const $ = s => document.querySelector(s);
const $$ = s => [...document.querySelectorAll(s)];
const canvas = $('#game');
let mode = 'title';          // title | play
let modal = null;
const modalQueue = [];
let sel = { hero: save.settings.lastHero || 'ria', stage: save.settings.lastStage || 1, diff: save.settings.difficulty || 'normal', endless: false };
let lastRun = null;
let titleT = 0;

buildArt();
initRender(canvas);
loadAudioSettings({ music: save.settings.music, sfx: save.settings.sfx });
Game.hooks.sfx = sfx;
Game.hooks.emit = onGameEvent;

// HTML 화면 배율: 글꼴 한 칸이 12px의 정수배가 되게
function uiScale() {
    const W = window.innerWidth, H = window.innerHeight;
    const raw = H > W ? Math.min(W / 300, H / 560) : Math.min(W / 640, H / 440);
    // 큰 화면은 정수배, 작은 화면(휴대폰)은 0.25 단위로 조금 키운다
    const k = raw >= 2 ? Math.min(3, Math.floor(raw)) : Math.max(1, Math.floor(raw * 4) / 4);
    document.documentElement.style.setProperty('--k', k);
}
window.addEventListener('resize', uiScale);
uiScale();
for (const c of $$('canvas[data-icon]')) { const src = ICONS[c.dataset.icon]; c.width = src.width; c.height = src.height; c.getContext('2d').drawImage(src, 0, 0); }

// ───────── 화면 전환 ─────────
function show(id) { $$('.screen').forEach(s => s.classList.toggle('show', s.id === id)); focusFirst(id); }
function focusFirst(id) {
    const el = document.getElementById(id);
    if (!el) return;
    setTimeout(() => { const f = el.querySelector('.btn.gold:not(:disabled), .choice, .btn:not(:disabled)'); if (f && matchMedia('(pointer: fine)').matches) f.focus({ preventScroll: true }); }, 30);
}

function go(target, from) {
    unlockAudio();
    sfx('select');
    switch (target) {
        case 'title': openTitle(); break;
        case 'story':
            sel.endless = false;
            if (!save.seenIntro) playDialog(STORY.intro, () => { save.seenIntro = true; persist(); openSelect(); });
            else openSelect();
            break;
        case 'endless': sel.endless = true; openSelect(); break;
        case 'shop': openShop(); break;
        case 'codex': openCodex('weapons'); break;
        case 'achievements': openAchievements(); break;
        case 'settings': openSettings(from); break;
    }
}
$$('[data-go]').forEach(b => b.addEventListener('click', () => go(b.dataset.go, b.dataset.from)));

function openTitle() {
    mode = 'title';
    modal = null;
    modalQueue.length = 0;
    document.body.classList.remove('playing');
    $('#titleGold').textContent = Math.floor(save.gold).toLocaleString();
    const ok = save.cleared >= 1;
    $('#endlessBtn').disabled = !ok;
    $('#endlessBtn').textContent = ok ? '무한 모드' : '무한 모드 (1장 클리어 후)';
    show('title');
    playMusic(musicIndex('title'));
}

// ───────── 출정 준비 ─────────
let heroAnim = null;
function openSelect() {
    mode = 'title';
    $('#selectTitle').textContent = sel.endless ? '무한 모드 · 출정 준비' : '이야기 모드 · 출정 준비';
    if (!isUnlocked(CHARACTERS.find(c => c.id === sel.hero))) sel.hero = 'ria';
    sel.stage = Math.min(sel.stage, save.cleared + 1, 5);
    renderHeroes();
    renderStages();
    renderDiff();
    $('#stageBox').style.display = sel.endless ? 'none' : '';
    show('select');
    playMusic(musicIndex('menu'));
    clearInterval(heroAnim);
    let f = 0;
    heroAnim = setInterval(() => {
        if (!$('#select').classList.contains('show')) return;
        f ^= 1;
        for (const cv of $$('.hero-card canvas')) drawHeroInto(cv, cv.dataset.hero, cv.parentElement.classList.contains('active') ? f : 0);
    }, 320);
}

function drawHeroInto(cv, id, frame) {
    const s = SPR['hero_' + id];
    const g = cv.getContext('2d');
    g.clearRect(0, 0, cv.width, cv.height);
    g.drawImage(s.frames[frame], 0, 0);
}

function renderHeroes() {
    const list = $('#heroList');
    list.innerHTML = '';
    for (const ch of CHARACTERS) {
        const unlocked = isUnlocked(ch);
        const card = document.createElement('button');
        card.className = 'hero-card' + (ch.id === sel.hero ? ' active' : '') + (unlocked ? '' : ' locked');
        const cv = document.createElement('canvas');
        cv.width = SPR['hero_' + ch.id].w; cv.height = SPR['hero_' + ch.id].h;
        cv.dataset.hero = ch.id;
        drawHeroInto(cv, ch.id, 0);
        card.appendChild(cv);
        const name = document.createElement('b');
        name.textContent = unlocked ? ch.name : '???';
        card.appendChild(name);
        const small = document.createElement('small');
        small.textContent = unlocked ? ch.title : ch.unlock.text;
        small.className = unlocked ? '' : 'lock';
        card.appendChild(small);
        if (save.newHeroes[ch.id]) { const n = document.createElement('span'); n.className = 'new'; n.textContent = 'NEW'; card.appendChild(n); }
        card.addEventListener('click', () => {
            if (!unlocked) { sfx('deny'); return; }
            sel.hero = ch.id;
            if (save.newHeroes[ch.id]) { delete save.newHeroes[ch.id]; persist(); }
            sfx('click');
            renderHeroes();
        });
        list.appendChild(card);
    }
    const ch = CHARACTERS.find(c => c.id === sel.hero);
    const w = WEAPONS[ch.weapon];
    const info = $('#heroInfo');
    info.innerHTML = `<div class="name">${ch.name}</div><div class="title">${ch.title}</div><div class="trait">${ch.trait}</div><p class="bio">${ch.bio}</p><div class="start"></div>`;
    const start = info.querySelector('.start');
    start.appendChild(iconCanvas(ch.weapon, 2));
    start.append(`시작 무기: ${w.name}`);
}

function renderStages() {
    const list = $('#stageList');
    list.innerHTML = '';
    for (const st of STAGES) {
        const open = st.id <= save.cleared + 1;
        const b = document.createElement('button');
        b.className = 'btn stage-btn' + (st.id === sel.stage ? ' active' : '');
        b.disabled = !open;
        const best = save.stageBest[st.id];
        b.innerHTML = `<span>${open ? st.name : `${st.id}장 · ???`}</span><small>${st.id <= save.cleared ? '★ 클리어' : best ? `최고 ${fmtTime(best)}` : ''}</small>`;
        b.addEventListener('click', () => { sel.stage = st.id; sfx('click'); renderStages(); });
        list.appendChild(b);
    }
}

function renderDiff() {
    $$('#diffRow .btn').forEach(b => {
        b.classList.toggle('active', b.dataset.diff === sel.diff);
        b.onclick = () => { sel.diff = b.dataset.diff; save.settings.difficulty = sel.diff; persist(); sfx('click'); renderDiff(); };
    });
    const d = DIFFICULTIES[sel.diff];
    $('#diffNote').textContent = `적 체력 ×${d.hp} · 피해 ×${d.dmg} · 금화 ×${d.gold}`;
}

$('#startBtn').addEventListener('click', () => {
    unlockAudio();
    sfx('pick');
    save.settings.lastHero = sel.hero;
    save.settings.lastStage = sel.stage;
    persist();
    const stageId = sel.endless ? 0 : sel.stage;
    const before = !sel.endless && STORY.stages[stageId]?.before;
    if (before) playDialog(before, () => startRun(stageId));
    else startRun(stageId);
});

// ───────── 대화 ─────────
let dialogLines = [], dialogIdx = 0, dialogDone = null, typeT = null;
function playDialog(lines, done) {
    dialogLines = lines; dialogIdx = 0; dialogDone = done;
    show('dialog');
    showLine();
}
function showLine() {
    const line = dialogLines[dialogIdx];
    $('#dialogWho').textContent = line.who;
    const el = $('#dialogLine');
    el.textContent = '';
    clearInterval(typeT);
    let i = 0;
    typeT = setInterval(() => {
        i++;
        el.textContent = line.text.slice(0, i);
        if (i % 2 === 0) sfx('click');
        if (i >= line.text.length) clearInterval(typeT);
    }, 28);
    el.dataset.full = line.text;
    drawPortrait(SPEAKERS[line.who]);
}
function drawPortrait(key) {
    const cv = $('#portrait');
    const g = cv.getContext('2d');
    g.clearRect(0, 0, 40, 40);
    g.imageSmoothingEnabled = false;
    if (!key) {
        // 해설: 등불 그림
        const s = SPR.lantern;
        g.drawImage(s.frames[0], 20 - s.w, 20 - s.h, s.w * 2, s.h * 2);
        return;
    }
    const s = SPR[key];
    const k = Math.max(1, Math.floor(Math.min(38 / s.w, 38 / s.h)));
    g.drawImage(s.frames[0], Math.round(20 - s.w * k / 2), Math.round(40 - s.h * k), s.w * k, s.h * k);
}
function nextLine() {
    const el = $('#dialogLine');
    if (el.textContent.length < (el.dataset.full || '').length) { clearInterval(typeT); el.textContent = el.dataset.full; return; }
    sfx('click');
    dialogIdx++;
    if (dialogIdx >= dialogLines.length) { clearInterval(typeT); dialogDone && dialogDone(); }
    else showLine();
}
$('#dialogNext').addEventListener('click', nextLine);
$('#dialog').addEventListener('click', e => { if (e.target.id === 'dialog') nextLine(); });
$('#dialogSkip').addEventListener('click', () => { clearInterval(typeT); dialogDone && dialogDone(); });

// ───────── 게임 시작·끝 ─────────
let runStage = 1;
function startRun(stageId) {
    runStage = stageId;
    Game.newRun({ characterId: sel.hero, stageId, difficulty: sel.diff });
    mode = 'play';
    modal = null;
    modalQueue.length = 0;
    document.body.classList.add('playing');
    show(null);
    canvas.focus();
    playMusic(Game.G.stage.music);
    save.runs++;
    persist();
    if (Game.G.pendingLevels) onGameEvent('levelup');
}

function onGameEvent(evt, data) {
    const G = Game.G;
    switch (evt) {
        case 'levelup': if (!modalQueue.includes('levelup') && modal !== 'levelup') { modalQueue.push('levelup'); sfx('levelup'); } break;
        case 'chest': modalQueue.push({ chest: data }); break;
        case 'boss':
            Game.banner(data.final ? `최종 보스 · ${data.def.name}` : `보스 출현 · ${data.def.name}`, '#ff4f6e');
            if (data.final || G.endless) playMusic(musicIndex('boss'));
            break;
        case 'bossDown':
            if (!G.cleared) playMusic(G.stage.music);
            break;
        case 'stageClear': Game.banner('안개가 걷힌다!', '#ffe066'); stopMusic(); sfx('victory'); break;
        case 'end': setTimeout(() => endRun(data.victory), data.victory ? 200 : 900); if (!data.victory) { sfx('defeat'); stopMusic(); } break;
    }
}

function endRun(victory) {
    const G = Game.G;
    if (!G) return;
    modal = null;
    modalQueue.length = 0;
    document.body.classList.remove('playing');
    // 보상: 주운 금화 + 처치 보상 + 클리어 보상
    const killBonus = Math.floor(G.kills / 15 * G.diff.gold);
    const clearBonus = victory && !G.endless ? Math.round((80 + G.stage.id * 40) * G.diff.gold) : 0;
    const endlessBonus = G.endless ? Math.floor(G.time / 6 * G.diff.gold) : 0;
    const earned = Math.floor(G.gold) + killBonus + clearBonus + endlessBonus;
    save.gold += earned;
    save.totalGold += earned;
    save.totalKills += G.kills;
    save.bestKills = Math.max(save.bestKills, G.kills);
    save.bestLevel = Math.max(save.bestLevel, G.level);
    const before = { cleared: save.cleared, heroes: CHARACTERS.filter(isUnlocked).map(c => c.id), weapons: Object.keys(WEAPONS).filter(id => weaponUnlocked(id, BASE_WEAPONS)) };
    if (G.endless) save.endlessBest = Math.max(save.endlessBest, Math.floor(G.time));
    else {
        save.stageBest[G.stage.id] = Math.max(save.stageBest[G.stage.id] || 0, Math.floor(G.time));
        if (victory) {
            save.cleared = Math.max(save.cleared, G.stage.id);
            save.clearedWith[G.character.id] = true;
            if (G.difficulty === 'hard') save.hardClear = true;
        }
    }
    const fresh = checkAchievements();
    persist();
    lastRun = { victory, stageId: runStage, earned };
    // 결과 화면
    const st = G.stage;
    $('#resultTitle').textContent = victory ? '생존 성공!' : G.endless ? '안개에 삼켜졌다' : '쓰러졌다…';
    $('#resultTitle').style.color = victory ? '#ffe066' : '#ff6b6b';
    $('#resultSub').textContent = `${st.name} · ${G.character.name} · ${DIFFICULTIES[G.difficulty].name}`;
    const stats = [['생존 시간', fmtTime(G.time)], ['레벨', G.level], ['처치', G.kills.toLocaleString()], ['금화', '+' + earned.toLocaleString()]];
    $('#resultStats').innerHTML = stats.map(([k, v]) => `<div><small>${k}</small><b>${v}</b></div>`).join('');
    const rows = weaponDamageRows(G);
    const top = Math.max(1, ...rows.map(r => r.damage));
    const table = $('#damageTable');
    table.innerHTML = '';
    for (const r of rows) {
        const div = document.createElement('div');
        div.className = 'dmg-row';
        div.appendChild(iconCanvas(r.icon, 2));
        const name = document.createElement('span');
        name.textContent = r.evo ? `${r.name} ★` : `${r.name} Lv${r.level}`;
        div.appendChild(name);
        const v = document.createElement('span');
        v.className = 'v';
        v.textContent = r.damage.toLocaleString();
        div.appendChild(v);
        const bar = document.createElement('i');
        bar.className = 'bar';
        bar.style.width = (r.damage / top * 100) + '%';
        div.appendChild(bar);
        table.appendChild(div);
    }
    const news = [];
    news.push(`금화 ${Math.floor(G.gold).toLocaleString()} · 처치 보상 ${killBonus.toLocaleString()}${clearBonus ? ` · 클리어 보상 ${clearBonus.toLocaleString()}` : ''}${endlessBonus ? ` · 생존 보상 ${endlessBonus.toLocaleString()}` : ''}`);
    for (const a of fresh) news.push(`업적 달성 · ${a.name}${a.reward?.gold ? ` (금화 +${a.reward.gold})` : ''}`);
    for (const c of CHARACTERS) if (isUnlocked(c) && !before.heroes.includes(c.id)) news.push(`새 등불지기 · ${c.name}`);
    for (const id of Object.keys(WEAPONS)) if (weaponUnlocked(id, BASE_WEAPONS) && !before.weapons.includes(id)) news.push(`새 무기 · ${WEAPONS[id].name}`);
    if (victory && !G.endless && G.stage.id === 1 && before.cleared < 1) news.push('무한 모드 해금');
    $('#resultNews').innerHTML = news.map(n => `<div>${n}</div>`).join('');
    for (const a of fresh) toast(a.name, a.desc);
    $('#nextBtn').style.display = victory && !G.endless && G.stage.id < 5 ? '' : 'none';
    $('#retryBtn').textContent = victory ? '다시 하기' : '다시 도전';
    const showResult = () => { show('result'); playMusic(musicIndex('menu')); };
    const after = victory && !G.endless && STORY.stages[G.stage.id]?.after;
    if (after) playDialog(after, showResult);
    else showResult();
}

$('#retryBtn').addEventListener('click', () => { sfx('pick'); startRun(lastRun.stageId); });
$('#nextBtn').addEventListener('click', () => {
    sel.stage = Math.min(5, lastRun.stageId + 1);
    sel.endless = false;
    save.settings.lastStage = sel.stage;
    persist();
    const before = STORY.stages[sel.stage]?.before;
    if (before) playDialog(before, () => startRun(sel.stage)); else startRun(sel.stage);
});
$('#toSelectBtn').addEventListener('click', () => { sfx('select'); openSelect(); });

// ───────── 모달 (레벨업·상자·일시정지) ─────────
function processModals() {
    if (modal || mode !== 'play' || !Game.G || Game.G.over) return;
    const next = modalQueue.shift();
    if (!next) return;
    if (next === 'levelup') openLevelup();
    else if (next.chest) openChest(next.chest);
}

let choices = [], banishMode = false, choiceSel = 0;
function openLevelup() {
    const G = Game.G;
    if (!G.pendingLevels) return;
    modal = 'levelup';
    banishMode = false;
    choices = Game.rollChoices();
    renderOwned($('#levelOwned'));
    renderChoices();
    show('levelup');
}
function renderOwned(el) {
    const G = Game.G;
    el.innerHTML = '';
    const slot = (id, lv, isW) => {
        const d = document.createElement('div');
        d.className = 'slot';
        if (id) { d.appendChild(iconCanvas(id, 1)); const i = document.createElement('i'); i.textContent = lv; d.appendChild(i); }
        void isW;
        return d;
    };
    for (let i = 0; i < Game.MAX_WEAPONS; i++) { const w = G.weapons[i]; el.appendChild(slot(w ? (w.evo || w.id) : null, w ? (w.evo ? '★' : w.level) : '', true)); }
    const gap = document.createElement('div'); gap.className = 'gap'; el.appendChild(gap);
    const ps = Object.entries(G.passives);
    for (let i = 0; i < Game.MAX_PASSIVES; i++) el.appendChild(slot(ps[i]?.[0], ps[i]?.[1] ?? ''));
}
function renderChoices() {
    const G = Game.G;
    const box = $('#choices');
    box.innerHTML = '';
    choiceSel = 0;
    choices.forEach((c, i) => {
        const d = Game.describeChoice(c);
        const b = document.createElement('button');
        b.className = 'choice' + (banishMode ? ' banish-mode' : '');
        b.appendChild(iconCanvas(d.icon, 3));
        const name = document.createElement('div');
        name.className = 'name';
        name.textContent = d.name;
        if (d.pair && (c.kind === 'weapon' || c.kind === 'passive')) {
            const owned = c.kind === 'weapon' ? !!G.passives[d.pair] : G.weapons.some(w => w.id === d.pair && !w.evo);
            if (owned) {
                const pair = document.createElement('span');
                pair.className = 'pair';
                pair.appendChild(iconCanvas(d.pair, 1));
                pair.append('진화 짝');
                name.appendChild(pair);
            }
        }
        b.appendChild(name);
        const tag = document.createElement('div');
        tag.className = 'tag' + (d.isNew ? ' new' : '');
        tag.textContent = (d.tag || '') + ` [${i + 1}]`;
        b.appendChild(tag);
        const desc = document.createElement('div');
        desc.className = 'desc';
        desc.textContent = d.text;
        if (d.hint) { const h = document.createElement('span'); h.className = 'hint'; h.textContent = d.hint; desc.appendChild(h); }
        b.appendChild(desc);
        b.addEventListener('click', () => pickChoice(i));
        b.addEventListener('mouseenter', () => { choiceSel = i; });
        box.appendChild(b);
    });
    $('#rerollN').textContent = `(${G.rerolls})`;
    $('#skipN').textContent = `(${G.skips})`;
    $('#banishN').textContent = `(${G.banishes})`;
    $('#rerollBtn').disabled = G.rerolls <= 0;
    $('#skipBtn').disabled = G.skips <= 0;
    $('#banishBtn').disabled = G.banishes <= 0;
    $('#banishBtn').classList.toggle('active', banishMode);
    if (matchMedia('(pointer: fine)').matches) setTimeout(() => box.firstChild?.focus({ preventScroll: true }), 30);
}
function pickChoice(i) {
    if (modal !== 'levelup') return;
    const G = Game.G;
    const c = choices[i];
    if (!c) return;
    if (banishMode) {
        if (c.kind !== 'weapon' && c.kind !== 'passive') return;
        G.banishes--;
        Game.banish(c);
        choices.splice(i, 1);
        banishMode = false;
        sfx('deny');
        if (!choices.length) choices = Game.rollChoices();
        renderChoices();
        return;
    }
    sfx('pick');
    Game.applyChoice(c);
    G.pendingLevels--;
    closeModal();
}
$('#rerollBtn').addEventListener('click', () => { const G = Game.G; if (G.rerolls <= 0) return; G.rerolls--; sfx('reel'); choices = Game.rollChoices(); renderChoices(); });
$('#skipBtn').addEventListener('click', () => { const G = Game.G; if (G.skips <= 0) return; G.skips--; Game.addGold(15); G.pendingLevels--; sfx('click'); closeModal(); });
$('#banishBtn').addEventListener('click', () => { if (Game.G.banishes <= 0) return; banishMode = !banishMode; sfx('click'); renderChoices(); });

function closeModal() {
    const G = Game.G;
    modal = null;
    show(null);
    canvas.focus();
    if (G && G.pendingLevels > 0 && !modalQueue.includes('levelup')) modalQueue.unshift('levelup');
}

// 보물상자: 상자가 튀어 오르고 열리며, 칸마다 아이콘이 돌다가 멈춘다
let chestAnim = null;
function openChest(res) {
    modal = 'chest';
    show('chest');
    $('#chestItems').innerHTML = '';
    $('#chestOk').style.visibility = 'hidden';
    sfx('chest');
    const cv = $('#chestStage');
    const g = cv.getContext('2d');
    g.imageSmoothingEnabled = false;
    const t0 = performance.now();
    const n = res.results.length;
    const settle = i => 1.3 + i * 0.45;
    const end = settle(n - 1) + 0.4;
    const pool = Object.keys(ICONS).filter(k => k in WEAPONS || k in PASSIVES);
    const coins = [];
    let shown = 0, done = false;
    const finish = () => {
        if (done) return;
        done = true;
        for (const r of res.results) addChestItem(r);
        if (res.gold) addChestItem({ icon: 'coinS', name: `금화 +${res.gold}`, text: '' });
        $('#chestOk').style.visibility = 'visible';
        if (matchMedia('(pointer: fine)').matches) $('#chestOk').focus({ preventScroll: true });
        if (res.evo) sfx('evolve');
    };
    cv.onclick = () => { skipT = 99; };
    let skipT = 0;
    cancelAnimationFrame(chestAnim);
    const frame = () => {
        const t = (performance.now() - t0) / 1000 + skipT;
        g.fillStyle = '#0b0818';
        g.fillRect(0, 0, 200, 120);
        const opened = t > 0.9;
        // 빛줄기
        if (opened) {
            const rays = res.evo ? 16 : 10;
            g.save();
            g.translate(100, 84);
            g.rotate(t * 0.6);
            g.fillStyle = res.evo ? 'rgba(255,224,102,0.18)' : 'rgba(251,245,239,0.1)';
            for (let i = 0; i < rays; i++) { g.rotate(Math.PI * 2 / rays); g.fillRect(-4, 0, 8, 140); }
            g.restore();
        }
        // 상자
        const s = SPR[res.evo || res.results.length >= 3 ? 'chestGold' : 'chest'];
        const bounce = t < 0.9 ? Math.abs(Math.sin(t * 9)) * (1 - t / 0.9) * 14 : 0;
        const shake = t > 0.5 && t < 0.9 ? Math.round(Math.sin(t * 80) * 1.5) : 0;
        const k = 3;
        const cx = 100 - s.w * k / 2 + shake, cy = 112 - s.h * k - bounce;
        if (opened) {
            // 뚜껑이 열린다
            g.drawImage(s.frames[0], 0, 4, s.w, s.h - 4, cx, cy + 4 * k, s.w * k, (s.h - 4) * k);
            g.drawImage(s.frames[0], 0, 0, s.w, 4, cx, cy - 6 * k, s.w * k, 4 * k);
        } else g.drawImage(s.frames[0], cx, cy, s.w * k, s.h * k);
        // 동전이 쏟아진다
        if (opened && coins.length < 40 && t < 2.5) for (let i = 0; i < 2; i++) coins.push({ x: 100, y: 80, vx: (Math.random() - 0.5) * 140, vy: -100 - Math.random() * 80, t: 0 });
        for (const c of coins) {
            c.t += 1 / 60; c.vy += 260 / 60; c.x += c.vx / 60; c.y += c.vy / 60;
            if (c.y < 120) g.drawImage(SPR.coin.frames[0], Math.round(c.x), Math.round(c.y));
        }
        // 아이콘 칸
        if (opened) {
            const total = n;
            const gap = 26;
            const x0 = 100 - (total - 1) * gap / 2;
            for (let i = 0; i < total; i++) {
                const x = Math.round(x0 + i * gap), y = res.evo ? 22 : 26;
                const settled = t > settle(i);
                const id = settled ? res.results[i].icon : pool[Math.floor(t * 20 + i * 3) % pool.length];
                const ic = ICONS[id];
                const sc = res.evo && settled ? 3 : 2;
                g.fillStyle = settled ? (res.evo ? '#4a3418' : '#2e2140') : '#1a1224';
                g.fillRect(x - 7 * sc - 2, y - 7 * sc - 2, 14 * sc + 4, 14 * sc + 4);
                g.drawImage(ic, Math.round(x - ic.width * sc / 2), Math.round(y - ic.height * sc / 2), ic.width * sc, ic.height * sc);
                if (settled && i >= shown) { shown = i + 1; sfx('pick'); }
            }
        }
        if (t >= end) finish();
        if (modal === 'chest') chestAnim = requestAnimationFrame(frame);
    };
    chestAnim = requestAnimationFrame(frame);
}
function addChestItem(r) {
    const d = document.createElement('div');
    d.className = 'chest-item' + (r.evo ? ' evo' : '');
    d.appendChild(iconCanvas(r.icon, 2));
    const t = document.createElement('div');
    t.innerHTML = `<b>${r.evo ? '진화! ' : ''}${r.name}</b>${r.text ? `<small>${r.text}</small>` : ''}`;
    d.appendChild(t);
    $('#chestItems').appendChild(d);
}
$('#chestOk').addEventListener('click', () => { if (modal !== 'chest') return; sfx('select'); cancelAnimationFrame(chestAnim); closeModal(); });

function openPause() {
    if (mode !== 'play' || modal || !Game.G || Game.G.over) return;
    const G = Game.G;
    modal = 'pause';
    const build = $('#pauseBuild');
    build.innerHTML = '';
    for (const w of G.weapons) {
        const def = WEAPONS[w.id];
        const row = document.createElement('div');
        row.className = 'build-row' + (w.evo ? ' evo' : '');
        row.appendChild(iconCanvas(w.evo || w.id, 2));
        const name = document.createElement('span');
        name.textContent = Game.weaponName(w);
        row.appendChild(name);
        if (!w.evo) {
            const pair = PASSIVES[def.evoPassive];
            const r = document.createElement('small');
            r.className = 'ready';
            if (w.level >= 8 && G.passives[def.evoPassive]) r.textContent = '진화 준비! 상자를 여세요';
            else r.textContent = `진화: Lv8 + ${pair.name}`;
            r.style.color = w.level >= 8 && G.passives[def.evoPassive] ? '' : '#8b8199';
            row.appendChild(r);
        }
        const lv = document.createElement('b');
        lv.className = 'lv';
        lv.textContent = w.evo ? '★' : `Lv${w.level}`;
        row.appendChild(lv);
        build.appendChild(row);
    }
    for (const [id, lv] of Object.entries(G.passives)) {
        const row = document.createElement('div');
        row.className = 'build-row';
        row.appendChild(iconCanvas(id, 2));
        const name = document.createElement('span');
        name.textContent = `${PASSIVES[id].name} · ${PASSIVES[id].desc}`;
        row.appendChild(name);
        const b = document.createElement('b');
        b.className = 'lv';
        b.textContent = `Lv${lv}`;
        row.appendChild(b);
        build.appendChild(row);
    }
    const s = G.stats, p = G.player;
    const pct = v => (v >= 0 ? '+' : '') + Math.round(v * 100) + '%';
    const rows = [['체력', `${Math.ceil(p.hp)} / ${p.maxHp}`], ['회복', `${s.regen.toFixed(1)}/초`], ['방어', s.armor], ['이동 속도', pct(s.speed)], ['공격력', pct(s.might)], ['범위', pct(s.area)],
        ['쿨타임', pct(s.cooldown)], ['투사체', '+' + s.amount], ['지속 시간', pct(s.duration)], ['투사체 속도', pct(s.projSpeed)], ['행운', pct(s.luck)], ['경험치', pct(s.growth)], ['자석', pct(s.magnet)], ['금화', Math.floor(G.gold)]];
    $('#pauseStats').innerHTML = rows.map(([k, v]) => `<div>${k} <b>${v}</b></div>`).join('');
    show('pause');
}
function resume() { if (modal !== 'pause') return; sfx('select'); modal = null; show(null); canvas.focus(); }
$('#resumeBtn').addEventListener('click', resume);
$('#pauseBtn').addEventListener('click', () => { unlockAudio(); if (modal === 'pause') resume(); else openPause(); });
$('#quitBtn').addEventListener('click', () => { modal = null; Game.abandon(); });

// ───────── 상점 ─────────
function shopCost(item) { return item.cost + item.step * shopLevel(item.id); }
function openShop() {
    $('#shopGold').textContent = Math.floor(save.gold).toLocaleString();
    const list = $('#shopList');
    list.innerHTML = '';
    for (const item of SHOP) {
        const lv = shopLevel(item.id);
        const div = document.createElement('div');
        div.className = 'shop-item box';
        div.appendChild(iconCanvas(item.icon, 3));
        const name = document.createElement('div');
        name.textContent = item.name;
        div.appendChild(name);
        const pips = document.createElement('div');
        pips.className = 'pips';
        for (let i = 0; i < item.max; i++) { const p = document.createElement('i'); if (i < lv) p.className = 'on'; pips.appendChild(p); }
        const desc = document.createElement('small');
        desc.textContent = item.desc;
        const mid = document.createElement('div');
        mid.style.display = 'flex'; mid.style.gap = '0.5rem'; mid.style.alignItems = 'center';
        mid.append(pips, desc);
        div.appendChild(mid);
        const b = document.createElement('button');
        b.className = 'btn small' + (lv < item.max && save.gold >= shopCost(item) ? ' gold' : '');
        if (lv >= item.max) { b.textContent = '최대'; b.disabled = true; }
        else {
            b.textContent = `구입 ${shopCost(item).toLocaleString()}`;
            b.disabled = save.gold < shopCost(item);
            b.addEventListener('click', () => {
                const cost = shopCost(item);
                if (save.gold < cost) { sfx('deny'); return; }
                save.gold -= cost;
                save.shop[item.id] = lv + 1;
                persist();
                sfx('buy');
                openShop();
            });
        }
        div.appendChild(b);
        list.appendChild(div);
    }
    show('shop');
    playMusic(musicIndex('menu'));
}
$('#refundBtn').addEventListener('click', () => {
    let back = 0;
    for (const item of SHOP) {
        const lv = shopLevel(item.id);
        for (let i = 0; i < lv; i++) back += item.cost + item.step * i;
    }
    if (!back) return;
    save.gold += back;
    save.shop = {};
    persist();
    sfx('coin');
    toast('강화를 초기화했습니다', `금화 ${back.toLocaleString()} 돌려받음`);
    openShop();
});

// ───────── 도감 ─────────
function openCodex(tab) {
    $$('#codexTabs .btn').forEach(b => { b.classList.toggle('active', b.dataset.tab === tab); b.onclick = () => { sfx('click'); openCodex(b.dataset.tab); }; });
    const list = $('#codexList');
    list.innerHTML = '';
    const add = (art, known, title, lines) => {
        const d = document.createElement('div');
        d.className = 'codex-item box' + (known ? '' : ' unknown');
        const a = document.createElement('div');
        a.className = 'art';
        // 그림을 도트 단위 정수 배율로 키워 40도트 칸을 채운다
        const big = Math.max(art.width, art.height) / (art.dataset.scale || 1);
        const k = Math.max(1, Math.floor(36 / big));
        art.style.width = `calc(var(--p) * ${art.width / (art.dataset.scale || 1) * k})`;
        art.style.height = 'auto';
        a.appendChild(art);
        d.appendChild(a);
        const b = document.createElement('b');
        b.textContent = title;
        d.appendChild(b);
        for (const [txt, cls] of lines) { const s = document.createElement('small'); s.textContent = txt; if (cls) s.className = cls; d.appendChild(s); }
        list.appendChild(d);
    };
    if (tab === 'weapons') {
        for (const [id, w] of Object.entries(WEAPONS)) {
            const known = save.seenWeapons[id];
            const unlocked = weaponUnlocked(id, BASE_WEAPONS);
            const lockA = ACHIEVEMENTS.find(a => a.reward?.weapon === id);
            add(iconCanvas(id, 2), known, known ? w.name : '???', known
                ? [[w.desc], [`진화: Lv8 + ${PASSIVES[w.evoPassive].name}`, 'meta']]
                : [[unlocked ? '아직 써 본 적 없는 무기' : `해금: ${lockA?.desc || '???'}`, 'meta']]);
        }
    } else if (tab === 'evos') {
        for (const [id, e] of Object.entries(EVOLUTIONS)) {
            const known = save.evolvedSet[id];
            const base = WEAPONS[e.base];
            add(iconCanvas(id, 2), known, known ? e.name : '???', [[known ? e.desc : '아직 손에 넣지 못한 진화 무기'], [`${base.name} Lv8 + ${PASSIVES[base.evoPassive].name} → 상자`, 'meta']]);
        }
    } else if (tab === 'passives') {
        for (const [id, p] of Object.entries(PASSIVES)) {
            const known = save.seenPassives[id];
            add(iconCanvas(id, 2), known, known ? p.name : '???', [[known ? p.desc : '아직 얻은 적 없는 장신구'], [`최대 Lv${p.max}`, 'meta']]);
        }
    } else if (tab === 'enemies') {
        for (const [id, e] of Object.entries(ENEMIES)) {
            const n = save.kills[id] || 0;
            add(spriteCanvas(e.sprite, 1), n > 0, n ? e.name : '???', [[n ? e.desc : '아직 만나지 못한 적'], [`처치 ${n.toLocaleString()}`, 'meta']]);
        }
        for (const [id, b] of Object.entries(BOSSES)) {
            const n = save.kills[id] || 0;
            const key = b.sprite.replace('_boss', '');
            add(spriteCanvas(key, 1), n > 0, n ? b.name : '??? (보스)', [[n ? '안개의 힘을 받은 우두머리.' : '아직 쓰러뜨리지 못한 보스'], [`처치 ${n.toLocaleString()}`, 'meta']]);
        }
    } else if (tab === 'heroes') {
        for (const c of CHARACTERS) {
            const ok = isUnlocked(c);
            add(spriteCanvas('hero_' + c.id, 1), ok, ok ? `${c.name} · ${c.title}` : '???', ok ? [[c.bio], [c.trait, 'meta']] : [[`해금: ${c.unlock.text}`, 'meta']]);
        }
    }
    show('codex');
    playMusic(musicIndex('menu'));
}

// ───────── 업적 ─────────
function openAchievements() {
    const list = $('#achList');
    list.innerHTML = '';
    let done = 0;
    for (const a of ACHIEVEMENTS) {
        const ok = !!save.achievements[a.id];
        if (ok) done++;
        const d = document.createElement('div');
        d.className = 'ach box' + (ok ? ' done' : '');
        const reward = a.reward?.gold ? `보상: 금화 ${a.reward.gold.toLocaleString()}` : a.reward?.weapon ? `보상: 무기 ${WEAPONS[a.reward.weapon].name}` : a.reward?.text ? `보상: ${a.reward.text}` : '';
        d.innerHTML = `<div class="medal">${ok ? '★' : '☆'}</div><div><div>${a.name}</div><small>${a.desc}</small><small class="reward">${reward}</small></div>`;
        list.appendChild(d);
    }
    $('#achCount').textContent = `${done} / ${ACHIEVEMENTS.length}`;
    const rec = [['누적 처치', save.totalKills.toLocaleString()], ['한 판 최다 처치', save.bestKills.toLocaleString()], ['최고 레벨', save.bestLevel], ['무한 모드 최고', fmtTime(save.endlessBest)],
        ['누적 금화', Math.floor(save.totalGold).toLocaleString()], ['열어 본 상자', save.totalChests || 0], ['진화 횟수', save.evolutions || 0], ['출정 횟수', save.runs]];
    $('#recordList').innerHTML = rec.map(([k, v]) => `<div>${k} <b>${v}</b></div>`).join('');
    show('achievements');
    playMusic(musicIndex('menu'));
}

// ───────── 설정 ─────────
let settingsFrom = null;
function openSettings(from) {
    settingsFrom = from || null;
    $('#volMusic').value = save.settings.music;
    $('#volSfx').value = save.settings.sfx;
    $('#optDamage').checked = save.settings.damageNumbers;
    $('#optShake').checked = save.settings.shake;
    $('#optFlash').checked = save.settings.flashes;
    if (from === 'pause') modal = 'settings';
    show('settings');
}
$('#volMusic').addEventListener('input', e => { save.settings.music = +e.target.value; setVolume('music', save.settings.music); persist(); });
$('#volSfx').addEventListener('input', e => { save.settings.sfx = +e.target.value; setVolume('sfx', save.settings.sfx); sfx('gem'); persist(); });
$('#optDamage').addEventListener('change', e => { save.settings.damageNumbers = e.target.checked; persist(); });
$('#optShake').addEventListener('change', e => { save.settings.shake = e.target.checked; persist(); });
$('#optFlash').addEventListener('change', e => { save.settings.flashes = e.target.checked; persist(); });
$('#settingsBack').addEventListener('click', () => {
    sfx('select');
    if (settingsFrom === 'pause') { modal = null; openPause(); } else openTitle();
});
let resetArmed = 0;
$('#resetSave').addEventListener('click', e => {
    if (performance.now() - resetArmed > 3000) { resetArmed = performance.now(); e.target.textContent = '한 번 더 누르면 모두 지웁니다'; sfx('deny'); return; }
    resetSave();
    location.reload();
});

// ───────── 알림 ─────────
function toast(title, sub) {
    const d = document.createElement('div');
    d.className = 'toast';
    d.innerHTML = `<span>★</span><div>${title}${sub ? `<small>${sub}</small>` : ''}</div>`;
    $('#toasts').appendChild(d);
    sfx('achieve');
    setTimeout(() => d.remove(), 3600);
}

// ───────── 입력 ─────────
const keys = new Set();
const stick = { on: false, id: null, ox: 0, oy: 0, dx: 0, dy: 0 };
const KEYMAP = { ArrowUp: 'u', KeyW: 'u', ArrowDown: 'd', KeyS: 'd', ArrowLeft: 'l', KeyA: 'l', ArrowRight: 'r', KeyD: 'r' };

window.addEventListener('keydown', e => {
    unlockAudio();
    if (KEYMAP[e.code] && mode === 'play' && !modal) { keys.add(KEYMAP[e.code]); e.preventDefault(); return; }
    if (e.code === 'Escape' || e.code === 'KeyP') {
        if (mode === 'play') {
            if (modal === 'pause') resume();
            else if (!modal) openPause();
            else if (modal === 'settings') $('#settingsBack').click();
        } else if ($('#dialog').classList.contains('show')) $('#dialogSkip').click();
        else if (!$('#title').classList.contains('show') && e.code === 'Escape') { const back = document.querySelector('.screen.show .back'); if (back) back.click(); }
        e.preventDefault();
        return;
    }
    if (modal === 'levelup') {
        const n = parseInt(e.key, 10);
        if (n >= 1 && n <= choices.length) { pickChoice(n - 1); e.preventDefault(); return; }
        if (e.code === 'KeyR') { $('#rerollBtn').click(); return; }
    }
    if ($('#dialog').classList.contains('show') && (e.code === 'Enter' || e.code === 'Space')) { nextLine(); e.preventDefault(); return; }
    if (modal === 'chest' && (e.code === 'Enter' || e.code === 'Space') && $('#chestOk').style.visibility === 'hidden') { $('#chestStage').click(); e.preventDefault(); return; }
    // 메뉴: 방향키로 단추 사이를 옮겨 다닌다
    if (['ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight'].includes(e.code) && (mode !== 'play' || modal)) { moveFocus(e.code); e.preventDefault(); }
});
window.addEventListener('keyup', e => { if (KEYMAP[e.code]) keys.delete(KEYMAP[e.code]); });
window.addEventListener('blur', () => { keys.clear(); if (mode === 'play' && !modal) openPause(); });
document.addEventListener('visibilitychange', () => { if (document.hidden && mode === 'play' && !modal) openPause(); });

function moveFocus(code) {
    const scr = document.querySelector('.screen.show');
    if (!scr) return;
    const items = [...scr.querySelectorAll('button:not(:disabled), a.btn, input')].filter(el => el.offsetParent !== null);
    if (!items.length) return;
    const cur = document.activeElement;
    let i = items.indexOf(cur);
    if (i < 0) { items[0].focus(); return; }
    const r0 = cur.getBoundingClientRect();
    const cx = r0.left + r0.width / 2, cy = r0.top + r0.height / 2;
    const dir = { ArrowUp: [0, -1], ArrowDown: [0, 1], ArrowLeft: [-1, 0], ArrowRight: [1, 0] }[code];
    let best = null, bestD = Infinity;
    for (const el of items) {
        if (el === cur) continue;
        const r = el.getBoundingClientRect();
        const dx = r.left + r.width / 2 - cx, dy = r.top + r.height / 2 - cy;
        const along = dx * dir[0] + dy * dir[1];
        if (along <= 4) continue;
        const across = Math.abs(dx * dir[1]) + Math.abs(dy * dir[0]);
        const d = along + across * 2.5;
        if (d < bestD) { bestD = d; best = el; }
    }
    if (best) { best.focus(); sfx('click'); }
}

canvas.addEventListener('pointerdown', e => {
    unlockAudio();
    if (mode !== 'play' || modal || e.pointerType === 'mouse' && e.button !== 0) return;
    stick.on = true; stick.id = e.pointerId;
    stick.ox = e.clientX * view.dpr; stick.oy = e.clientY * view.dpr; stick.dx = 0; stick.dy = 0;
    canvas.setPointerCapture(e.pointerId);
});
canvas.addEventListener('pointermove', e => {
    if (!stick.on || e.pointerId !== stick.id) return;
    const R = 22 * view.s;
    let dx = (e.clientX * view.dpr - stick.ox) / R, dy = (e.clientY * view.dpr - stick.oy) / R;
    const len = Math.hypot(dx, dy);
    if (len > 1) {
        // 손가락을 멀리 끌면 기준점이 따라온다
        stick.ox += (dx / len) * (len - 1) * R; stick.oy += (dy / len) * (len - 1) * R;
        dx /= len; dy /= len;
    }
    stick.dx = dx; stick.dy = dy;
});
const endStick = e => { if (e.pointerId === stick.id) { stick.on = false; stick.dx = stick.dy = 0; } };
canvas.addEventListener('pointerup', endStick);
canvas.addEventListener('pointercancel', endStick);

// 게임패드
let padPrev = {};
function pollPad() {
    const pads = navigator.getGamepads ? navigator.getGamepads() : [];
    const pad = [...pads].find(p => p);
    if (!pad) return { x: 0, y: 0 };
    const btn = i => pad.buttons[i]?.pressed;
    const press = i => btn(i) && !padPrev[i];
    let x = pad.axes[0] || 0, y = pad.axes[1] || 0;
    if (Math.hypot(x, y) < 0.2) { x = 0; y = 0; }
    if (btn(14)) x = -1; if (btn(15)) x = 1; if (btn(12)) y = -1; if (btn(13)) y = 1;
    if (press(9)) { if (mode === 'play') { if (modal === 'pause') resume(); else if (!modal) openPause(); } }
    if (mode !== 'play' || modal) {
        if (press(12)) moveFocus('ArrowUp'); if (press(13)) moveFocus('ArrowDown');
        if (press(14)) moveFocus('ArrowLeft'); if (press(15)) moveFocus('ArrowRight');
        if (press(0)) { const el = document.activeElement; if (el && el !== document.body && el !== canvas) el.click(); else if ($('#dialog').classList.contains('show')) nextLine(); }
        if (press(1)) { const back = document.querySelector('.screen.show .back'); if (back) back.click(); }
    }
    padPrev = {};
    pad.buttons.forEach((b, i) => { padPrev[i] = b.pressed; });
    return { x, y };
}

// ───────── 루프 ─────────
let last = performance.now();
function loop(now) {
    // 첫 프레임은 rAF 시각이 시작 시각보다 앞설 수 있어 음수가 되지 않게 막는다
    const dt = Math.max(0, Math.min(0.05, (now - last) / 1000));
    last = Math.max(last, now);
    requestAnimationFrame(loop);
    // 한 프레임에서 오류가 나도 게임 루프는 멈추지 않는다
    try { frame(dt); } catch (err) { console.error(err); }
}

function frame(dt) {
    const pad = pollPad();
    if (mode === 'play' && Game.G) {
        const G = Game.G;
        let x = 0, y = 0;
        if (keys.has('l')) x -= 1; if (keys.has('r')) x += 1; if (keys.has('u')) y -= 1; if (keys.has('d')) y += 1;
        if (stick.on) { x += stick.dx; y += stick.dy; }
        x += pad.x; y += pad.y;
        G.input.x = x; G.input.y = y;
        processModals();
        if (!modal) Game.update(dt, { w: view.w, h: view.h });
        renderGame(G, modal ? 0 : dt, { stick, hint: G.time < 6 && !modal ? (matchMedia('(pointer: coarse)').matches ? '화면을 끌어서 움직이세요 · 공격은 자동' : 'WASD·방향키로 움직이세요 · 공격은 자동') : '' });
        if (modal) renderDim();
    } else {
        titleT += dt;
        renderTitle(titleT, CHARACTERS.filter(isUnlocked).map(c => c.id));
        if (!$('#title').classList.contains('show')) renderDim();
    }
}

// 글꼴을 받은 뒤 시작한다 (캔버스 글자가 대체 글꼴로 그려지지 않게)
Promise.all([document.fonts.load('12px "Galmuri11"'), document.fonts.load('10px "Galmuri9"')]).catch(() => {}).finally(() => {
    checkAchievements();
    openTitle();
    requestAnimationFrame(loop);
});

// 개발·시험용
window.__lk = { Game, save, startRun: (hero = 'ria', stage = 1, diff = 'normal') => { sel.hero = hero; sel.diff = diff; startRun(stage); }, openPause, openShop, openCodex, openAchievements, openSelect, show };
void STAGE_LENGTH;
