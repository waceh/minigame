// 화면 전환, 입력, 게임 루프
import { CHARACTERS, STAGES, STORY, SHOP, WEAPONS, EVOLUTIONS, PASSIVES, ENEMIES, ACHIEVEMENTS, DIFFICULTIES, STAGE_LENGTH } from './data.js';
import { save, persist, resetSave, shopLevel, checkAchievements, isUnlocked } from './save.js';
import * as Game from './game.js';
import { render, renderTitle, fmtTime, weaponDamageRows } from './render.js';
import { drawHero, sprite, portrait } from './sprites.js';
import { sfx, playMusic, stopMusic, unlockAudio, loadAudioSettings, setVolume } from './audio.js';

const $ = sel => document.querySelector(sel);
const $$ = sel => [...document.querySelectorAll(sel)];
const canvas = $('#game');
const ctx = canvas.getContext('2d');
let W = 0, H = 0, DPR = 1, scale = 1;
let mode = 'title';           // title | play
let modal = null;             // 열려 있는 모달 id
const modalQueue = [];
const ui = { banner: null };
let selection = { character: 'ria', stage: 1, difficulty: save.settings.difficulty || 'normal', endless: false };
let lastRun = null;

loadAudioSettings({ music: save.settings.music, sfx: save.settings.sfx });

// ───────── 화면 크기 ─────────
function resize() {
    DPR = Math.min(2, window.devicePixelRatio || 1);
    W = window.innerWidth; H = window.innerHeight;
    canvas.width = Math.round(W * DPR); canvas.height = Math.round(H * DPR);
    // 화면 면적이 달라도 보이는 월드 넓이가 비슷하도록
    scale = Math.max(0.6, Math.min(1.5, Math.sqrt(W * H / (1280 * 720))));
}
window.addEventListener('resize', resize);
resize();

// ───────── 화면 전환 ─────────
function show(id) {
    $$('.screen').forEach(s => s.classList.toggle('show', s.id === id));
}

function go(target, from) {
    unlockAudio();
    sfx.select();
    switch (target) {
        case 'title': openTitle(); break;
        case 'story':
            selection.endless = false;
            if (!save.seenIntro) {
                playDialog(STORY.intro, '프롤로그', () => { save.seenIntro = true; persist(); openSelect(); });
            } else openSelect();
            break;
        case 'endless': selection.endless = true; openSelect(); break;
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
    document.body.classList.remove('playing');
    $('#titleGold').textContent = Math.floor(save.gold);
    const endlessOk = save.cleared >= 1;
    $('#endlessBtn').disabled = !endlessOk;
    $('#endlessBtn').textContent = endlessOk ? '무한 모드' : '무한 모드 (1장 클리어 후)';
    show('title');
    playMusic(5);
}

// ───────── 출정 준비 ─────────
function heroCanvas(ch, size = 96, locked = false) {
    const cv = document.createElement('canvas');
    cv.width = cv.height = size * 2;
    const c = cv.getContext('2d');
    c.translate(size, size * 1.02);
    if (locked) c.filter = 'brightness(0)';
    drawHero(c, ch, size * 0.62, 0, 1, false);
    return cv;
}

function openSelect() {
    $('#selectTitle').textContent = selection.endless ? '무한 모드 · 출정 준비' : '이야기 모드 · 출정 준비';
    $('#stageBox').style.display = selection.endless ? 'none' : '';
    if (!isUnlocked(CHARACTERS.find(c => c.id === selection.character))) selection.character = 'ria';
    const list = $('#charList');
    list.innerHTML = '';
    for (const ch of CHARACTERS) {
        const unlocked = isUnlocked(ch);
        const b = document.createElement('button');
        b.className = 'char-card' + (ch.id === selection.character ? ' active' : '') + (unlocked ? '' : ' locked');
        if (!unlocked) b.dataset.lock = `🔒 ${ch.unlock.text}`;
        b.appendChild(heroCanvas(ch, 96, !unlocked));
        b.insertAdjacentHTML('beforeend', `<b>${ch.name}</b><small>${ch.title}</small>`);
        b.addEventListener('click', () => {
            if (!unlocked) return;
            selection.character = ch.id;
            sfx.select();
            openSelect();
        });
        list.appendChild(b);
    }
    const sl = $('#stageList');
    sl.innerHTML = '';
    const maxStage = Math.min(STAGES.length, save.cleared + 1);
    if (selection.stage > maxStage) selection.stage = maxStage;
    for (const st of STAGES) {
        const b = document.createElement('button');
        b.className = 'stage-btn' + (st.id === selection.stage ? ' active' : '');
        b.disabled = st.id > maxStage;
        const best = save.stageBest[st.id];
        b.innerHTML = `<span>${st.id > maxStage ? '🔒 ' : save.cleared >= st.id ? '✔ ' : ''}${st.name}</span><small>${best ? '최고 ' + best : ''}</small>`;
        b.addEventListener('click', () => { selection.stage = st.id; sfx.select(); openSelect(); });
        sl.appendChild(b);
    }
    $$('#diffRow button').forEach(b => b.classList.toggle('active', b.dataset.diff === selection.difficulty));
    const ch = CHARACTERS.find(c => c.id === selection.character);
    const w = WEAPONS[ch.weapon];
    $('#charInfo').innerHTML = `<b>${ch.name} · ${ch.title}</b><br>${ch.bio}<br><br>시작 무기: <b>${w.icon} ${w.name}</b><br>특성: ${ch.trait}`;
    show('select');
}

$$('#diffRow button').forEach(b => b.addEventListener('click', () => {
    selection.difficulty = b.dataset.diff;
    save.settings.difficulty = selection.difficulty;
    persist();
    sfx.select();
    openSelect();
}));

$('#startBtn').addEventListener('click', () => {
    unlockAudio();
    sfx.select();
    const stageId = selection.endless ? 0 : selection.stage;
    const before = !selection.endless && STORY.stages[stageId] ? STORY.stages[stageId].before : null;
    if (before) playDialog(before, STAGES[stageId - 1].name, () => startRun(stageId));
    else startRun(stageId);
});

// ───────── 대화 ─────────
let dialog = null;
function playDialog(lines, scene, done) {
    dialog = { lines, i: 0, done, shown: 0, timer: null };
    $('#dialogScene').textContent = scene || '';
    show('dialog');
    playMusic(5);
    showLine();
}
function showLine() {
    const line = dialog.lines[dialog.i];
    $('#dialogWho').textContent = line.who;
    const pc = $('#portrait').getContext('2d');
    pc.clearRect(0, 0, 120, 120);
    portrait(pc, line.who, 60, 60, 56);
    const p = $('#dialogLine');
    dialog.shown = 0;
    clearInterval(dialog.timer);
    dialog.timer = setInterval(() => {
        dialog.shown += 2;
        p.textContent = line.text.slice(0, dialog.shown);
        if (dialog.shown >= line.text.length) clearInterval(dialog.timer);
    }, 30);
}
function advanceDialog() {
    if (!dialog) return;
    const line = dialog.lines[dialog.i];
    if (dialog.shown < line.text.length) {
        dialog.shown = line.text.length;
        $('#dialogLine').textContent = line.text;
        clearInterval(dialog.timer);
        return;
    }
    sfx.select();
    dialog.i++;
    if (dialog.i >= dialog.lines.length) endDialog();
    else showLine();
}
function endDialog() {
    if (!dialog) return;
    clearInterval(dialog.timer);
    const done = dialog.done;
    dialog = null;
    done();
}
$('.dialog-box').addEventListener('click', e => { if (e.target.id !== 'dialogSkip') advanceDialog(); });
$('#dialogSkip').addEventListener('click', e => { e.stopPropagation(); endDialog(); });

// ───────── 플레이 ─────────
function startRun(stageId) {
    Game.newRun({ characterId: selection.character, stageId, difficulty: selection.difficulty });
    lastRun = { stageId };
    save.runs++;
    persist();
    mode = 'play';
    modal = null;
    modalQueue.length = 0;
    ui.banner = { text: Game.G.stage.name, t: 3, color: '#ffe9a8' };
    show(null);
    document.body.classList.add('playing');
    playMusic(Game.G.stage.music);
    if (Game.G.pendingLevels > 0) {
        toast(`이전 장의 경험: 레벨업 ${Game.G.pendingLevels}회`);
        queueModal('levelup');
    }
}

Game.on('levelup', () => queueModal('levelup'));
Game.on('chest', items => queueModal('chest', items));
Game.on('boss', b => { ui.banner = { text: `⚠ ${b.def.name} 출현!`, t: 3, color: '#ff8aa0' }; });
Game.on('bossDown', b => { ui.banner = { text: `${b.def.name} 격파!`, t: 2.5, color: '#ffe9a8' }; });
Game.on('stageClear', () => { sfx.victory(); });
Game.on('end', ({ victory }) => onRunEnd(victory));

function queueModal(id, data) {
    if (id === 'levelup' && (modal === 'levelup' || modalQueue.some(m => m.id === 'levelup'))) return;
    modalQueue.push({ id, data });
    if (!modal) nextModal();
}
function nextModal() {
    const m = modalQueue.shift();
    if (!m) { modal = null; show(null); return; }
    modal = m.id;
    if (m.id === 'levelup') openLevelUp();
    else if (m.id === 'chest') openChestModal(m.data);
}
function closeModal() {
    modal = null;
    nextModal();
}

// 레벨업
let currentChoices = [];
function openLevelUp() {
    if (Game.G.pendingLevels <= 0) { closeModal(); return; }
    sfx.levelUp();
    currentChoices = Game.rollChoices();
    renderChoices();
    show('levelup');
    setTimeout(() => $('#choices .choice')?.focus(), 30);
}
function renderChoices() {
    const box = $('#choices');
    box.innerHTML = '';
    currentChoices.forEach((c, i) => {
        const d = Game.describeChoice(c);
        const b = document.createElement('button');
        b.className = 'choice';
        b.innerHTML = `<span class="ico" style="color:${d.color}">${d.icon}</span>${d.tag ? `<span class="tag ${c.level === 1 ? 'new' : ''}">${d.tag}</span>` : ''}<b>${d.name}</b><p>${d.text}</p>${d.evoHint ? `<span class="evo">★ ${d.evoHint}</span>` : ''}<span class="key">${i + 1}</span>`;
        b.addEventListener('click', () => choose(i));
        box.appendChild(b);
    });
    $('#rerollN').textContent = `(${Game.G.rerolls})`;
    $('#skipN').textContent = `(${Game.G.skips})`;
    $('#rerollBtn').disabled = Game.G.rerolls <= 0;
    $('#skipBtn').disabled = Game.G.skips <= 0;
    $('#levelupSub').textContent = Game.G.pendingLevels > 1 ? `강화를 하나 고르세요 · 남은 레벨업 ${Game.G.pendingLevels}` : '강화를 하나 고르세요';
}
function choose(i) {
    const c = currentChoices[i];
    if (!c || modal !== 'levelup') return;
    Game.applyChoice(c);
    sfx.select();
    afterLevelChoice();
}
function afterLevelChoice() {
    Game.G.pendingLevels--;
    if (Game.G.pendingLevels > 0) openLevelUp();
    else closeModal();
}
$('#rerollBtn').addEventListener('click', () => {
    if (Game.G.rerolls <= 0) return;
    Game.G.rerolls--;
    currentChoices = Game.rollChoices();
    renderChoices();
});
$('#skipBtn').addEventListener('click', () => {
    if (Game.G.skips <= 0) return;
    Game.G.skips--;
    Game.addGold(10);
    afterLevelChoice();
});

// 보물상자
function openChestModal(items) {
    const box = $('#chestItems');
    box.innerHTML = '';
    const evo = items.some(i => i.evo);
    $('#chestTitle').textContent = evo ? '✨ 무기 진화! ✨' : '보물상자';
    items.forEach((it, i) => {
        const d = document.createElement('div');
        d.className = 'chest-item' + (it.evo ? ' evo' : '');
        d.style.animationDelay = `${i * 0.15}s`;
        d.innerHTML = `<span class="ico" style="color:${it.color}">${it.icon}</span><div><b>${it.name}</b><p>${it.text}</p></div>`;
        box.appendChild(d);
    });
    show('chest');
    setTimeout(() => $('#chestOk').focus(), 30);
}
$('#chestOk').addEventListener('click', () => { sfx.select(); closeModal(); });

// 일시정지
function openPause() {
    if (mode !== 'play' || modal || Game.G.over) return;
    modal = 'pause';
    const G = Game.G;
    const s = G.stats;
    const pct = v => `${v >= 0 ? '+' : ''}${Math.round(v * 100)}%`;
    const weapons = G.weapons.map(w => `<li><span>${(w.evo ? EVOLUTIONS[w.evo] : WEAPONS[w.id]).icon} ${Game.weaponName(w)}</span><b>${w.evo ? '진화' : 'Lv.' + w.level}</b></li>`).join('');
    const passives = Object.entries(G.passives).map(([id, lv]) => `<li><span>${PASSIVES[id].icon} ${PASSIVES[id].name}</span><b>Lv.${lv}</b></li>`).join('') || '<li>없음</li>';
    $('#pauseStats').innerHTML = `
        <div><h3>무기</h3><ul>${weapons}</ul><h3>장신구</h3><ul>${passives}</ul></div>
        <div><h3>능력치</h3><ul>
            <li><span>체력</span><b>${Math.ceil(G.player.hp)} / ${G.player.maxHp}</b></li>
            <li><span>공격력</span><b>${pct(s.might)}</b></li>
            <li><span>범위</span><b>${pct(s.area)}</b></li>
            <li><span>쿨타임</span><b>${pct(s.cooldown)}</b></li>
            <li><span>투사체</span><b>+${s.amount}</b></li>
            <li><span>이동 속도</span><b>${pct(s.speed)}</b></li>
            <li><span>회복</span><b>${s.regen.toFixed(1)}/초</b></li>
            <li><span>방어</span><b>${s.armor}</b></li>
            <li><span>행운</span><b>${pct(s.luck)}</b></li>
            <li><span>경험치</span><b>${pct(s.growth)}</b></li>
            <li><span>남은 부활</span><b>${G.revives}</b></li>
        </ul></div>`;
    show('pause');
}
function closePause() {
    if (modal !== 'pause') return;
    modal = null;
    show(null);
    nextModalIfQueued();
}
function nextModalIfQueued() { if (modalQueue.length && !modal) nextModal(); }
$('#resumeBtn').addEventListener('click', closePause);
$('#pauseBtn').addEventListener('click', () => (modal === 'pause' ? closePause() : openPause()));
$('#quitBtn').addEventListener('click', () => { modal = null; Game.abandon(); });

// 결과
function onRunEnd(victory) {
    const G = Game.G;
    document.body.classList.remove('playing');
    stopMusic();
    const stageBonus = victory && !G.endless ? 100 * G.stage.id : 0;
    const earned = Math.floor(G.gold + stageBonus);
    save.gold += earned;
    save.totalGold += earned;
    save.totalKills += G.kills;
    save.bestKills = Math.max(save.bestKills, G.kills);
    save.bestLevel = Math.max(save.bestLevel, G.level);
    const score = Math.floor(G.kills * 10 + G.level * 100 + G.time * 5 + (victory ? 5000 * (G.stage.id || 1) : 0));
    let firstClear = false;
    if (G.endless) save.endlessBest = Math.max(save.endlessBest, Math.floor(G.time));
    else {
        save.stageBest[G.stage.id] = Math.max(save.stageBest[G.stage.id] || 0, score);
        if (victory) {
            if (G.stage.id > save.cleared) { save.cleared = G.stage.id; firstClear = true; }
            if (G.difficulty === 'hard') save.hardClear = true;
        }
    }
    persist();
    const fresh = checkAchievements();
    fresh.forEach((a, i) => setTimeout(() => toast(`🏆 업적 달성: ${a.name}`), 600 + i * 900));
    const newChars = firstClear ? CHARACTERS.filter(c => c.unlock && c.unlock.stage === G.stage.id) : [];
    newChars.forEach((c, i) => setTimeout(() => toast(`새 등불지기 합류: ${c.name}`), 400 + i * 900));

    const showResult = () => {
        mode = 'title';
        $('#resultTitle').textContent = victory ? (G.endless ? '생존 종료' : '승리!') : G.endless ? '불꽃이 꺼졌다' : '패배…';
        $('#resultTitle').style.color = victory ? '#ffe9a8' : '#ff8aa0';
        $('#resultSub').textContent = `${G.stage.name} · ${DIFFICULTIES[G.difficulty].name} · ${G.character.name}`;
        $('#resultStats').innerHTML = [
            ['생존 시간', fmtTime(G.time)], ['처치', G.kills], ['레벨', G.level], ['획득 금화', earned], ['점수', score]
        ].map(([k, v]) => `<div><b>${v}</b><small>${k}</small></div>`).join('');
        const rows = weaponDamageRows();
        const max = rows[0] ? rows[0].dmg : 1;
        $('#damageTable').innerHTML = rows.map(r => `<div class="damage-row"><span style="color:${r.color}">${r.icon}</span><span>${r.name}</span><b>${Math.round(r.dmg).toLocaleString()}</b><div class="bar"><i style="width:${r.dmg / max * 100}%"></i></div></div>`).join('') || '<p class="sub">기록 없음</p>';
        $('#nextBtn').style.display = victory && !G.endless && G.stage.id < STAGES.length ? '' : 'none';
        show('result');
        if (victory) sfx.victory(); else sfx.defeat();
    };
    const after = victory && !G.endless && STORY.stages[G.stage.id];
    setTimeout(() => {
        if (after) playDialog(after.after, G.stage.name + ' · 종장', showResult);
        else showResult();
    }, victory ? 300 : 1200);
}
$('#retryBtn').addEventListener('click', () => { sfx.select(); startRun(lastRun.stageId); });
$('#nextBtn').addEventListener('click', () => {
    selection.stage = Math.min(STAGES.length, lastRun.stageId + 1);
    selection.endless = false;
    openSelect();
});

function toast(text) {
    const t = document.createElement('div');
    t.className = 'toast';
    t.textContent = text;
    $('#toasts').appendChild(t);
    setTimeout(() => t.remove(), 3300);
}

// ───────── 상점 ─────────
function shopCost(item) { return item.cost + item.step * shopLevel(item.id); }
function openShop() {
    $('#shopGold').textContent = Math.floor(save.gold);
    const list = $('#shopList');
    list.innerHTML = '';
    for (const item of SHOP) {
        const lv = shopLevel(item.id);
        const maxed = lv >= item.max;
        const cost = shopCost(item);
        const d = document.createElement('div');
        d.className = 'shop-item';
        d.innerHTML = `<span class="ico">${item.icon}</span><div><b>${item.name}</b><p>${item.desc}</p><div class="pips">${Array.from({ length: item.max }, (_, i) => `<i class="${i < lv ? 'on' : ''}"></i>`).join('')}</div></div>`;
        const b = document.createElement('button');
        b.textContent = maxed ? '최대' : `● ${cost}`;
        b.disabled = maxed || save.gold < cost;
        b.addEventListener('click', () => {
            if (save.gold < cost || maxed) return;
            save.gold -= cost;
            save.shop[item.id] = lv + 1;
            persist();
            sfx.gold();
            openShop();
        });
        d.querySelector('div').appendChild(b);
        list.appendChild(d);
    }
    show('shop');
}
$('#refundBtn').addEventListener('click', () => {
    let refund = 0;
    for (const item of SHOP) {
        const lv = shopLevel(item.id);
        for (let i = 0; i < lv; i++) refund += item.cost + item.step * i;
    }
    if (!refund || !confirm(`강화를 모두 초기화하고 금화 ${refund}개를 돌려받을까요?`)) return;
    save.shop = {};
    save.gold += refund;
    persist();
    openShop();
});

// ───────── 도감 ─────────
function openCodex(tab) {
    $$('#codexTabs button').forEach(b => b.classList.toggle('active', b.dataset.tab === tab));
    const list = $('#codexList');
    list.innerHTML = '';
    const add = (known, icon, color, name, text, canvasEl) => {
        const d = document.createElement('div');
        d.className = 'codex-item' + (known ? '' : ' unknown');
        if (canvasEl && known) d.appendChild(canvasEl);
        else d.insertAdjacentHTML('beforeend', `<span class="ico" style="color:${color}">${known ? icon : '?'}</span>`);
        d.insertAdjacentHTML('beforeend', `<div><b>${known ? name : '???'}</b><p>${known ? text : '아직 발견하지 못했습니다.'}</p></div>`);
        list.appendChild(d);
    };
    if (tab === 'weapons') for (const [id, w] of Object.entries(WEAPONS)) add(save.seenWeapons[id], w.icon, w.color, w.name, `${w.desc}<br>진화: ${PASSIVES[w.evoPassive].name} 필요`);
    if (tab === 'evos') for (const [id, e] of Object.entries(EVOLUTIONS)) add(save.evolvedSet[id], e.icon, e.color, e.name, `${e.desc}<br>재료: ${WEAPONS[e.base].name} Lv8 + ${PASSIVES[WEAPONS[e.base].evoPassive].name}`);
    if (tab === 'passives') for (const p of Object.values(PASSIVES)) add(true, p.icon, '#ffe9a8', p.name, `${p.desc} (최대 Lv${p.max})`);
    if (tab === 'enemies') for (const [id, e] of Object.entries(ENEMIES)) {
        const cv = document.createElement('canvas');
        const img = sprite(e.sprite, e.color, 12, 0, false);
        cv.width = cv.height = 48;
        cv.getContext('2d').drawImage(img, 0, 0, 48, 48);
        add(save.seenEnemies[id], '', e.color, e.name, `${e.desc}<br>체력 ${e.hp} · 피해 ${e.dmg}`, cv);
    }
    show('codex');
}
$$('#codexTabs button').forEach(b => b.addEventListener('click', () => { sfx.select(); openCodex(b.dataset.tab); }));

// ───────── 업적 ─────────
function openAchievements() {
    $('#achList').innerHTML = ACHIEVEMENTS.map(a => `<div class="ach-item ${save.achievements[a.id] ? 'done' : ''}"><span class="ico">${save.achievements[a.id] ? '🏆' : '🔒'}</span><div><b>${a.name}</b><p>${a.desc}</p></div></div>`).join('');
    $('#recordList').innerHTML = [
        ['누적 처치', save.totalKills.toLocaleString()], ['최다 처치', save.bestKills], ['최고 레벨', save.bestLevel],
        ['무한 최장 생존', fmtTime(save.endlessBest)], ['누적 금화', Math.floor(save.totalGold)], ['진화 횟수', save.evolutions], ['플레이 횟수', save.runs]
    ].map(([k, v]) => `<div><b>${v}</b>${k}</div>`).join('');
    show('achievements');
}

// ───────── 설정 ─────────
let settingsFrom = null;
function openSettings(from) {
    settingsFrom = from || null;
    if (from === 'pause') modal = 'settings';
    $('#volMusic').value = save.settings.music;
    $('#volSfx').value = save.settings.sfx;
    $('#optDamage').checked = save.settings.damageNumbers;
    $('#optShake').checked = save.settings.shake;
    show('settings');
}
$('#settingsBack').addEventListener('click', () => {
    sfx.select();
    if (settingsFrom === 'pause') { modal = null; openPause(); } else openTitle();
});
$('#volMusic').addEventListener('input', e => { save.settings.music = +e.target.value; setVolume('music', save.settings.music); persist(); });
$('#volSfx').addEventListener('input', e => { save.settings.sfx = +e.target.value; setVolume('sfx', save.settings.sfx); sfx.gem(); persist(); });
$('#optDamage').addEventListener('change', e => { save.settings.damageNumbers = e.target.checked; persist(); });
$('#optShake').addEventListener('change', e => { save.settings.shake = e.target.checked; persist(); });
$('#resetSave').addEventListener('click', () => {
    if (!confirm('금화, 강화, 해금, 업적이 모두 삭제됩니다. 계속할까요?')) return;
    resetSave();
    location.reload();
});

// ───────── 입력 ─────────
const keys = new Set();
window.addEventListener('keydown', e => {
    unlockAudio();
    const k = e.key;
    if (dialog && (k === ' ' || k === 'Enter')) { e.preventDefault(); advanceDialog(); return; }
    if (dialog && k === 'Escape') { endDialog(); return; }
    if (mode === 'play') {
        if (k === 'Escape' || k === 'p' || k === 'P') {
            e.preventDefault();
            if (modal === 'pause') closePause(); else if (!modal) openPause();
            return;
        }
        if (modal === 'levelup' && /^[1-4]$/.test(k)) { choose(+k - 1); return; }
        if (modal === 'levelup' && (k === 'r' || k === 'R')) { $('#rerollBtn').click(); return; }
        if (modal === 'chest' && (k === ' ' || k === 'Enter')) { e.preventDefault(); $('#chestOk').click(); return; }
    }
    keys.add(k.toLowerCase());
    if (k.startsWith('Arrow') || k === ' ') e.preventDefault();
});
window.addEventListener('keyup', e => keys.delete(e.key.toLowerCase()));
window.addEventListener('blur', () => { keys.clear(); if (mode === 'play' && !modal) openPause(); });
document.addEventListener('visibilitychange', () => { if (document.hidden && mode === 'play' && !modal) openPause(); });

// 터치: 화면 어디든 누른 곳이 조이스틱 중심
const stick = { id: null, ox: 0, oy: 0, x: 0, y: 0 };
const stickEl = $('#stick'), knob = $('#stick .knob');
canvas.addEventListener('pointerdown', e => {
    unlockAudio();
    if (mode !== 'play' || modal || stick.id !== null) return;
    stick.id = e.pointerId; stick.ox = e.clientX; stick.oy = e.clientY; stick.x = 0; stick.y = 0;
    canvas.setPointerCapture(e.pointerId);
    stickEl.style.display = 'block';
    stickEl.style.left = e.clientX + 'px'; stickEl.style.top = e.clientY + 'px';
    knob.style.transform = '';
});
canvas.addEventListener('pointermove', e => {
    if (e.pointerId !== stick.id) return;
    let dx = e.clientX - stick.ox, dy = e.clientY - stick.oy;
    const d = Math.hypot(dx, dy), max = 50;
    if (d > max) { dx = dx / d * max; dy = dy / d * max; }
    stick.x = dx / max; stick.y = dy / max;
    knob.style.transform = `translate(${dx}px, ${dy}px)`;
});
const endStick = e => {
    if (e.pointerId !== stick.id) return;
    stick.id = null; stick.x = stick.y = 0;
    stickEl.style.display = 'none';
};
canvas.addEventListener('pointerup', endStick);
canvas.addEventListener('pointercancel', endStick);

function readInput() {
    let x = 0, y = 0;
    if (keys.has('arrowleft') || keys.has('a')) x -= 1;
    if (keys.has('arrowright') || keys.has('d')) x += 1;
    if (keys.has('arrowup') || keys.has('w')) y -= 1;
    if (keys.has('arrowdown') || keys.has('s')) y += 1;
    if (x || y) { const l = Math.hypot(x, y); return { x: x / l, y: y / l }; }
    if (stick.id !== null) {
        const l = Math.hypot(stick.x, stick.y);
        if (l < 0.15) return { x: 0, y: 0 };
        return { x: stick.x, y: stick.y };
    }
    return { x: 0, y: 0 };
}

// ───────── 루프 ─────────
let last = performance.now();
function frame(now) {
    const dt = Math.min(0.05, (now - last) / 1000);
    last = now;
    ctx.setTransform(DPR, 0, 0, DPR, 0, 0);
    if (mode === 'play' && Game.G) {
        if (!modal && !Game.G.over) {
            Game.G.input = readInput();
            Game.update(dt, { w: W / scale, h: H / scale });
            if (ui.banner) ui.banner.t -= dt;
        }
        ctx.save();
        ctx.scale(DPR, DPR);
        ctx.restore();
        renderScaled();
    } else {
        ctx.setTransform(DPR, 0, 0, DPR, 0, 0);
        renderTitle(ctx, W, H, dt);
    }
    requestAnimationFrame(frame);
}
function renderScaled() {
    // render()는 자체 변환을 쓰므로 DPR을 반영한 크기로 넘긴다
    const c = ctx;
    const origSet = c.setTransform.bind(c);
    c.setTransform = (a, b, cc, d, e, f) => origSet(a * DPR, b, cc, d * DPR, e * DPR, f * DPR);
    render(c, W, H, scale, ui);
    c.setTransform = origSet;
}

openTitle();
requestAnimationFrame(frame);

// 개발 확인용 훅
window.__lk = { Game, save, startRun, selection };
