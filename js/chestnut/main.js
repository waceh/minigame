/* 밤송이 수비대 — 화면, 입력, 도트 그리기 */
(function () {
    'use strict';
    const { RULES, FOES, ITEMS, PERKS } = window.ChestnutData;
    const Rules = window.ChestnutRules, Save = window.ChestnutSave, Sound = window.ChestnutAudio;
    const W = 180, H = 260, FLOOR = RULES.floor;
    const $ = id => document.getElementById(id);
    const canvas = $('view'), ctx = canvas.getContext('2d'), stage = $('stage'), panel = $('panel');
    const calm = window.matchMedia('(prefers-reduced-motion: reduce)').matches;

    const img = {};
    const ready = Promise.all(['bg', 'hog', 'foes', 'boss', 'burr', 'items', 'perks', 'fx'].map(name => new Promise((ok, fail) => {
        img[name] = new Image();
        img[name].onload = ok;
        img[name].onerror = fail;
        img[name].src = `img/chestnut/${name}.png?v=1.1.0`;
    })));

    let save = Save.load(), run = null, angle = Math.PI / 2, aiming = false, keyAim = false, paused = false;
    let clock = 0, last = 0, spent = 0, flying = 0, shake = 0, throwing = 0, hurting = 0;
    let pops = [], sparks = [], booms = [], zaps = [], puffs = [], banner = null, heard = {}, offerTimer = 0;

    // ── 화면 크기: 정수 배율 ──
    function resize() {
        const wide = Math.min(document.documentElement.clientWidth, 720);
        const tall = window.innerHeight - 150;
        const k = Math.max(1, Math.min(Math.floor(wide / W), Math.max(2, Math.floor(tall / H))));
        stage.style.width = `${W * k}px`;
        stage.style.height = `${H * k}px`;
        document.documentElement.style.setProperty('--stage', `${W * k}px`);
    }

    // ── 패널 ──
    function show(html) {
        panel.innerHTML = html;
        panel.hidden = false;
        panel.scrollTop = 0;
    }
    function hide() { panel.hidden = true; panel.innerHTML = ''; }
    const say = text => { $('msg').textContent = text; };
    const item = name => `<i class="spr item" style="--row:${ITEMS[name]}" aria-hidden="true"></i>`;

    function titlePanel() {
        $('hud').hidden = true;
        $('recall').hidden = true;
        say('');
        show(`<h1>밤송이 수비대</h1>
            <i class="spr hog" aria-hidden="true"></i>
            <p class="hint">고슴도치 도토리마을에<br>숲의 심술쟁이들이 내려와요!</p>
            <ul>
              <li><b>끌어서 조준</b>하고 <b>놓으면</b> 던지기</li>
              <li>맞을 때마다 적의 숫자가 1씩 줄어요</li>
              <li>${item('nut')} 밤송이 +1</li>
              <li>${item('bomb')} 둘레를 펑! ${item('bolt')} 가로줄 번개</li>
              <li>적이 땅에 닿으면 하트 -1</li>
              <li><b>풍뎅이</b>는 밑이 단단해요. 옆·위를 노려요</li>
              <li>5턴마다 <b>재주</b>를 하나 골라요</li>
              <li>8턴마다 <b>대장</b> 등장 (셋)</li>
            </ul>
            <p class="best">${save.bestTurn ? `최고 ${save.bestScore}점 · ${save.bestTurn}턴${save.bossKills ? ` · 대장 ${save.bossKills}번 격퇴` : ''}` : '아직 기록이 없어요'}</p>
            <button type="button" class="pix primary" data-act="start">지키러 가기</button>
            <p class="hint">키보드: ← → 조준 · Space 던지기 · ↓ 거두기</p>`);
    }
    function overPanel(isBest) {
        show(`<h2>마을 문이 뚫렸다…</h2><i class="spr hog hurt" aria-hidden="true"></i>
            <p>${run.turn}턴 · ${run.kills}마리 퇴치 · 밤송이 ${run.balls}개</p>
            <p class="total">점수 <b>${run.score}</b></p>
            <p class="best">${isBest ? '새 최고 기록!' : `최고 ${save.bestScore}점`}</p>
            <button type="button" class="pix primary" data-act="start">다시 하기</button>
            <button type="button" class="pix" data-act="title">처음 화면</button>`);
    }

    const perkIcon = (id, level) => `<i class="spr perk" style="--col:${PERKS[id].icon}" aria-hidden="true"></i>`;
    function offerPanel() {
        $('recall').disabled = true;
        show(`<h2>재주를 골라요</h2>
            ${run.offer.map((id, i) => `<button type="button" class="pix card" data-act="perk" data-perk="${id}" disabled>
                ${perkIcon(id)}<span><b>${i + 1}. ${PERKS[id].name}${run.perks[id] ? ` (${run.perks[id] + 1}단계)` : ''}</b><small>${PERKS[id].desc}</small></span></button>`).join('')}`);
        // 던지던 손가락이 바로 눌러 버리지 않게 잠깐 잠근다
        clearTimeout(offerTimer);
        offerTimer = setTimeout(() => panel.querySelectorAll('.card').forEach(b => { b.disabled = false; }), 450);
    }
    function takePerk(id) {
        if (paused || !run || !Rules.choose(run, id)) return;
        Sound.play('perk');
        say(`${PERKS[id].name}! ${PERKS[id].desc}`);
        hud();
        if (run.offer) offerPanel();
        else { hide(); canvas.focus({ preventScroll: true }); }
    }

    // ── 진행 ──
    function hud() {
        if (!run) return;
        const lives = $('lives');
        lives.innerHTML = Array.from({ length: run.maxLives }, (_, i) => `<i class="icon${i < run.lives ? '' : ' empty'}"></i>`).join('');
        lives.setAttribute('aria-label', `하트 ${run.lives}개`);
        $('balls').textContent = `×${run.balls}`;
        $('turn').textContent = `${run.turn}턴`;
        $('score').textContent = run.score;
        const recall = $('recall');
        recall.hidden = run.over;
        recall.disabled = !run.flight;
        recall.textContent = run.flight ? '밤송이 거두기' : run.offer ? '재주를 골라요' : '끌어서 조준 · 놓으면 던지기';
    }
    function clearFx() { pops = []; sparks = []; booms = []; zaps = []; puffs = []; banner = null; clearTimeout(offerTimer); shake = 0; hurting = 0; throwing = 0; }
    function start() {
        run = Rules.create();
        angle = Math.PI / 2;
        aiming = keyAim = paused = false;
        spent = flying = 0;
        clearFx();
        hide();
        $('hud').hidden = false;
        hud();
        say('화면을 끌어 조준하세요');
        canvas.focus({ preventScroll: true });
    }
    const idle = () => run && !run.over && !run.flight && !run.offer && !paused;

    function fire() {
        aiming = false;
        if (!idle() || !Rules.shoot(run, angle)) return;
        flying = 0;
        spent = 0;
        say('');
        hud();
    }
    function recall() {
        if (!run || !run.flight || paused) return;
        handle(Rules.recall(run));
    }
    function burst(x, y, color, n = 6) {
        if (calm) return;
        for (let i = 0; i < n; i++) {
            const a = i / n * Math.PI * 2 + Math.random();
            sparks.push({ x, y, vx: Math.cos(a) * 45, vy: Math.sin(a) * 45 - 20, t: 0, color });
        }
    }
    const once = name => { if (!(heard[name] > clock)) { heard[name] = clock + 0.06; Sound.play(name); } };
    function handle(events) {
        let dirty = false;
        for (const e of events) {
            if (e.type === 'throw') { throwing = 0.12; once('throw'); continue; }
            if (e.type === 'hit') { once('hit'); if (!calm && puffs.length < 24) puffs.push({ x: e.x, y: e.y, row: 1, t: 0 }); continue; }
            if (e.type === 'clank') { once('clank'); if (!calm && puffs.length < 24) puffs.push({ x: e.x, y: e.y, row: 2, t: 0 }); continue; }
            dirty = true;
            if (e.type === 'kill') {
                once('kill');
                burst(e.x, e.y, '#ffce3c', e.foe === 'boss' ? 24 : 7);
                puffs.push({ x: e.x, y: e.y, row: 0, t: 0 });
                pops.push({ x: e.x, y: e.y, text: e.foe === 'boss' ? '대장 격퇴!' : `+${e.score}`, color: '#fff3a0', t: 0 });
                if (e.foe === 'boss') {
                    shake = 0.4;
                    for (const [dx, dy] of [[-18, -12], [18, -8], [-10, 16], [14, 14]]) puffs.push({ x: e.x + dx, y: e.y + dy, row: 0, t: 0 });
                    say(`${Rules.bossInfo(e).name} 격퇴! 하트 +1, 재주 하나 더`);
                }
            } else if (e.type === 'nut') { once('nut'); burst(e.x, e.y, '#c4f47a'); pops.push({ x: e.x, y: e.y, text: '+1', color: '#c4f47a', t: 0 }); }
            else if (e.type === 'bomb') { once('bomb'); booms.push({ x: e.x, y: e.y, t: 0 }); shake = 0.25; }
            else if (e.type === 'bolt') { once('bolt'); zaps.push({ y: e.y, t: 0 }); }
            else if (e.type === 'hurt') { once('hurt'); hurting = 0.6; shake = 0.3; burst(e.x, e.y, '#ff9a7a', 10); say('앗! 적이 마을에 닿았어요'); }
            else if (e.type === 'guard') { once('clank'); burst(e.x, e.y, '#c4f47a', 10); say('덤불 울타리가 막아 줬어요!'); }
            else if (e.type === 'boss') {
                once('boss');
                const b = Rules.bossInfo(e);
                banner = { text: `${b.name} 등장!`, t: 0 };
                say(b.armor ? `${b.name}은 밑이 단단해요. 옆·위를 노려요!` : `${b.name} 등장! 땅에 닿으면 끝이에요`);
            }
            else if (e.type === 'offer') offerPanel();
            else if (e.type === 'over') finish();
        }
        if (dirty) hud();
    }
    function finish() {
        Sound.play('over');
        const isBest = Save.record(save, run);
        Save.store(save);
        say('');
        overPanel(isBest);
    }
    function setPaused(on) {
        aiming = false;
        if (!run || run.over || on === paused) return;
        paused = on;
        if (on) show('<h2>잠시 멈춤</h2><button type="button" class="pix primary" data-act="resume">이어 하기</button><button type="button" class="pix" data-act="title">그만두기</button>');
        else if (run.offer) offerPanel();
        else { hide(); canvas.focus({ preventScroll: true }); }
    }
    function quit() {
        if (run && !run.over) { Save.record(save, run); Save.store(save); }
        run = null; paused = false;
        clearFx();
        titlePanel();
    }

    // ── 입력 ──
    function point(e) {
        const b = canvas.getBoundingClientRect();
        return [(e.clientX - b.left) * W / b.width, (e.clientY - b.top) * H / b.height];
    }
    /* 발사대보다 아래로 끌면 취소 */
    function aimAt(e) {
        const [x, y] = point(e);
        keyAim = false;
        aiming = y < FLOOR - 6;
        if (aiming) angle = Rules.angleTo(run, x, y);
    }
    let held = null;
    canvas.addEventListener('pointerdown', e => {
        Sound.unlock();
        if (!idle() || !e.isPrimary) return;
        e.preventDefault();
        canvas.focus({ preventScroll: true });
        canvas.setPointerCapture(e.pointerId);
        held = e.pointerId;
        aimAt(e);
    });
    canvas.addEventListener('pointermove', e => { if (held === e.pointerId && idle()) aimAt(e); });
    canvas.addEventListener('pointerup', e => {
        if (held !== e.pointerId) return;
        held = null;
        if (aiming) fire();
    });
    canvas.addEventListener('pointercancel', () => { held = null; aiming = false; });
    window.addEventListener('keydown', e => {
        if (!run || run.over) return;
        if (e.key === 'Escape' || e.key === 'p' || e.key === 'P') { e.preventDefault(); setPaused(!paused); return; }
        if (run.offer) {
            const id = !paused && !e.repeat && run.offer[Number(e.key) - 1];
            if (id && !panel.querySelector('.card:disabled')) takePerk(id);
            return;
        }
        if (paused || (e.target instanceof HTMLButtonElement && (e.key === ' ' || e.key === 'Enter'))) return;
        if (e.key === 'ArrowLeft' || e.key === 'ArrowRight') {
            e.preventDefault();
            keyAim = true;
            angle = Rules.clampAngle(angle + (e.key === 'ArrowLeft' ? 1 : -1) * (e.shiftKey ? 0.01 : 0.04));
        } else if (e.key === ' ' || e.key === 'Enter') {
            e.preventDefault();
            Sound.unlock();
            if (!e.repeat) fire();
        } else if (e.key === 'ArrowDown') { e.preventDefault(); recall(); }
    });
    $('recall').addEventListener('click', () => { recall(); canvas.focus({ preventScroll: true }); });
    $('pause').addEventListener('click', () => setPaused(!paused));
    panel.addEventListener('click', e => {
        const act = e.target.closest('button')?.dataset.act;
        if (!act) return;
        Sound.unlock();
        if (act === 'start') start();
        else if (act === 'resume') setPaused(false);
        else if (act === 'title') quit();
        else if (act === 'perk') takePerk(e.target.closest('button').dataset.perk);
    });
    document.addEventListener('visibilitychange', () => { if (document.hidden) setPaused(true); });
    window.addEventListener('resize', resize);

    // ── 그리기 ──
    const frame = rate => Math.floor(clock * rate) % 2;
    function number(text, x, y, color, size = 9) {
        ctx.font = `${size}px ${size > 9 ? 'Galmuri11' : 'Galmuri9'}, monospace`;
        ctx.textAlign = 'center';
        ctx.textBaseline = 'middle';
        ctx.fillStyle = '#1d1526';
        for (const [dx, dy] of [[-1, 0], [1, 0], [0, -1], [0, 1], [1, 1]]) ctx.fillText(text, x + dx, y + dy);
        ctx.fillStyle = color;
        ctx.fillText(text, x, y);
    }
    function drawFoe(e) {
        const x = e.col * RULES.cw, y = e.row * RULES.ch;
        const f = e.hit > 0 ? 2 : (frame(2) + e.id) % 2;
        if (e.row + e.h >= RULES.rows && frame(4)) { ctx.fillStyle = 'rgba(232,72,62,.45)'; ctx.fillRect(x + 1, y + 1, e.w * RULES.cw - 2, e.h * RULES.ch - 2); }
        if (e.type === 'boss') {
            ctx.drawImage(img.boss, f * 56, Rules.bossInfo(e).row * 52, 56, 52, x + 2, y + 1, 56, 52);
            ctx.fillStyle = '#1d1526';
            ctx.fillRect(x + 5, y + 49, 50, 5);
            ctx.fillStyle = '#e8483e';
            ctx.fillRect(x + 6, y + 50, Math.ceil(48 * e.hp / e.max), 3);
            number(String(e.hp), x + 49, y + 43, '#ffffff', 12);
        } else {
            ctx.drawImage(img.foes, f * 28, FOES[e.type].row * 26, 28, 26, x + 1, y + 1, 28, 26);
            number(String(e.hp), x + 23, y + 23, e.hp > run.balls * 2 ? '#ffb0a0' : '#ffffff');
        }
    }
    function draw() {
        ctx.imageSmoothingEnabled = false;
        ctx.save();
        if (shake > 0 && !calm) ctx.translate(Math.round(Math.sin(clock * 90) * 2), 0);
        ctx.drawImage(img.bg, 0, 0);
        if (run) {
            for (const i of run.items) {
                ctx.globalAlpha = i.used ? 0.6 : 1;
                ctx.drawImage(img.items, frame(3) * 20, ITEMS[i.type] * 20, 20, 20, i.col * RULES.cw + 5, i.row * RULES.ch + 4, 20, 20);
            }
            ctx.globalAlpha = 1;
            for (const e of run.enemies) drawFoe(e);
            // 가진 재주
            Object.keys(run.perks).filter(id => id !== 'more' && id !== 'heart' && (id !== 'guard' || run.guards)).forEach((id, n) => {
                ctx.drawImage(img.perks, PERKS[id].icon * 16, 0, 16, 16, 2 + n * 18, 242, 16, 16);
                number(String(id === 'guard' ? run.guards : run.perks[id]), 16 + n * 18, 255, '#fff3a0');
            });
        }
        for (const z of zaps) {
            ctx.fillStyle = frame(20) ? '#ffffff' : '#ffce3c';
            for (let x = 0; x < W; x += 8) ctx.fillRect(x, Math.round(z.y) + ((x / 8) % 2 ? -2 : 1), 8, 2);
        }
        for (const b of booms) {
            const r = Math.round(8 + b.t * 140);
            ctx.fillStyle = ['#fff6b0', '#ff9a7a', '#e8483e'][Math.min(2, Math.floor(b.t * 10))];
            for (let i = 0; i < 20; i++) ctx.fillRect(Math.round(b.x + Math.cos(i / 20 * 6.283) * r) - 2, Math.round(b.y + Math.sin(i / 20 * 6.283) * r) - 2, 4, 4);
        }
        const hx = Math.round(run ? run.x : W / 2);
        if (idle() && (aiming || keyAim)) {
            ctx.fillStyle = '#fff6b0';
            for (const [x, y] of Rules.aimPath(run, angle)) {
                ctx.fillStyle = '#1d1526';
                ctx.fillRect(Math.round(x) - 2, Math.round(y) - 2, 4, 4);
                ctx.fillStyle = '#fff6b0';
                ctx.fillRect(Math.round(x) - 1, Math.round(y) - 1, 2, 2);
            }
        }
        const pose = hurting > 0 || run?.over ? 3 : throwing > 0 ? 2 : frame(2);
        if (run) ctx.drawImage(img.hog, pose * 36, 0, 36, 34, Math.max(0, Math.min(W - 36, hx - 18)), 226, 36, 34);
        if (run?.flight) {
            for (const b of run.flight.shots) ctx.drawImage(img.burr, (Math.floor(clock * 12) % 2) * 9, (b.pierce ? 2 : b.fire ? 1 : 0) * 9, 9, 9, Math.round(b.x) - 4, Math.round(b.y) - 4, 9, 9);
        } else if (run && !run.over) {
            ctx.drawImage(img.burr, 0, 0, 9, 9, hx - 4, FLOOR - 7, 9, 9);
        }
        for (const s of sparks) { ctx.fillStyle = s.color; ctx.fillRect(Math.round(s.x), Math.round(s.y), 2, 2); }
        for (const p of puffs) ctx.drawImage(img.fx, Math.min(3, Math.floor(p.t * 14)) * 24, p.row * 24, 24, 24, Math.round(p.x) - 12, Math.round(p.y) - 12, 24, 24);
        if (banner) {
            ctx.fillStyle = 'rgba(29,21,38,.8)';
            ctx.fillRect(0, 98, W, 24);
            number(banner.text, W / 2, 111, frame(6) ? '#ffb0a0' : '#fff3a0', 12);
        }
        for (const p of pops) number(p.text, Math.max(28, Math.min(W - 28, p.x)), p.y - p.t * 18, p.color, 12);
        ctx.restore();
    }

    function tick(dt) {
        clock += dt;
        shake -= dt; throwing -= dt; hurting -= dt;
        for (const s of sparks) { s.t += dt; s.x += s.vx * dt; s.y += s.vy * dt; s.vy += 120 * dt; }
        for (const group of [pops, booms, zaps, puffs]) for (const o of group) o.t += dt;
        puffs = puffs.filter(p => p.t < 4 / 14);
        if (banner && (banner.t += dt) > 1.6) banner = null;
        sparks = sparks.filter(s => s.t < 0.45);
        pops = pops.filter(p => p.t < 0.8);
        booms = booms.filter(b => b.t < 0.3);
        zaps = zaps.filter(z => z.t < 0.15);
        if (!run?.flight) return;
        for (const e of run.enemies) e.hit -= dt;
        flying += dt;
        // 오래 걸리는 턴은 점점 빨라진다
        const rate = flying > 10 ? 4 : flying > 5 ? 2 : 1;
        spent += dt * rate;
        const events = [];
        while (spent >= RULES.step && run.flight) { spent -= RULES.step; events.push(...Rules.step(run)); }
        handle(events);
    }
    function loop(now) {
        const dt = Math.min(0.05, last ? (now - last) / 1000 : 0);
        last = now;
        if (!paused) tick(dt);
        draw();
        requestAnimationFrame(loop);
    }

    resize();
    titlePanel();
    ready.then(() => requestAnimationFrame(loop), () => show('<h2>그림을 불러오지 못했어요</h2><p>새로고침해 주세요.</p>'));
})();
