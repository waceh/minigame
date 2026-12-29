/* 수달의 달빛 낚시 — 화면, 입력, 도트 그리기 */
(function () {
    'use strict';
    const { FISH, BOSSES, UPGRADES, RULES } = window.OtterData;
    const Rules = window.OtterRules, Save = window.OtterSave, Sound = window.OtterAudio;
    const W = 180, H = 240, STEP = 1 / 60, WATER = 104;
    const $ = id => document.getElementById(id);
    const canvas = $('view'), ctx = canvas.getContext('2d'), stage = $('stage'), panel = $('panel'), action = $('action');
    const ALL = [...FISH, ...BOSSES];

    const img = {};
    const ready = Promise.all(['bg', 'otter', 'fish', 'bosses', 'weather'].map(name => new Promise((ok, fail) => {
        img[name] = new Image();
        img[name].onload = ok;
        img[name].onerror = fail;
        img[name].src = `img/otterfish/${name}.png?v=1.1.0`;
    })));

    let save = Save.load(), run = null, paused = false, clock = 0, last = 0, acc = 0, tickAt = 0;
    const holds = new Set();
    let drops = [], pops = [], shake = 0, flash = 0;
    const calm = window.matchMedia('(prefers-reduced-motion: reduce)').matches;

    // ── 화면 크기: 정수 배율 ──
    function resize() {
        const wide = Math.min(document.documentElement.clientWidth, 720);
        const tall = window.innerHeight - 190;
        const k = Math.max(1, Math.min(Math.floor(wide / W), Math.max(2, Math.floor(tall / H))));
        stage.style.width = `${W * k}px`;
        stage.style.height = `${H * k}px`;
        document.documentElement.style.setProperty('--stage', `${W * k}px`);
    }

    // ── 패널 ──
    function show(html) {
        panel.innerHTML = html;
        panel.hidden = false;
    }
    function hide() { panel.hidden = true; panel.innerHTML = ''; }
    const sprite = (fish, extra = '') => fish.boss
        ? `<i class="spr boss ${extra}" style="--row:${fish.row}" aria-hidden="true"></i>`
        : `<i class="spr fish ${extra}" style="--row:${fish.row}" aria-hidden="true"></i>`;

    function titlePanel() {
        show(`<h1>수달의 달빛 낚시</h1>
            <p class="hero"><i class="spr otter" aria-hidden="true"></i></p>
            <ol>
              <li>게이지를 보고 눌러 <b>던지기</b> (멀수록 큰 물고기)</li>
              <li>찌가 톡톡거려도 참고, <b class="red">!</b> 가 뜨면 누르기</li>
              <li><b>꾹 눌러 감고</b>, 물고기가 버티면 손 떼기</li>
              <li>미끼를 다 쓰기 전에 <b>밤 목표 동전</b> 채우기</li>
              <li><b>!</b> 직후 바로 채면 <b>완벽 챔질</b>, 연속으로 낚으면 동전 더!</li>
            </ol>
            <p class="best">${save.bestNight ? `최고 ${save.bestScore} 동전 · ${save.bestNight}번째 밤${save.bestStreak > 1 ? ` · ${save.bestStreak}연속` : ''}` : '아직 기록이 없어요'}</p>
            <button type="button" class="pix primary" data-act="start">낚시 시작</button>
            <button type="button" class="pix" data-act="dex">물고기 도감 ${Object.keys(save.dex).length}/${ALL.length}</button>`);
    }
    function dexPanel() {
        show(`<h2>물고기 도감</h2><ul class="dex">${ALL.map(f => save.dex[f.id]
            ? `<li>${sprite(f)}<span>${f.name}</span><em>${save.dex[f.id]}마리</em></li>`
            : `<li class="unknown">${sprite(f)}<span>???</span><em>${f.boss ? '대장의 밤' : '아직'}</em></li>`).join('')}</ul>
            <button type="button" class="pix primary" data-act="title">돌아가기</button>`);
    }
    function resultPanel() {
        const r = run.result;
        const why = { early: '너무 일찍 챘어요. 물고기가 놀라 달아났어요.', late: '입질을 놓쳤어요.', snap: '줄이 뚝! 버틸 때는 손을 떼세요.', escape: '바늘이 빠져 달아났어요.' };
        const left = run.bait > 0 ? `남은 미끼 ${run.bait}개` : run.coins >= run.quota ? '목표 달성!' : '미끼가 모두 떨어졌어요';
        show(`<h2>${r.ok ? (r.fish.boss ? '대장을 낚았다!' : '낚았다!') : '놓쳤다…'}</h2>
            ${r.ok ? `<p class="hero">${sprite(r.fish, 'big')}</p><p><b>${r.fish.name}</b><br>+${r.value} 동전</p>
                ${r.bonus ? `<p class="bonus">${[r.perfect && '완벽 챔질', r.streak > 1 && `${r.streak}연속`].filter(Boolean).join(' · ')} +${r.bonus}</p>` : ''}
                ${r.fish.gift ? `<p class="bonus">상자 속 미끼 +${r.fish.gift}</p>` : ''}` : `<p>${why[r.reason]}</p>`}
            <p class="best">${left}</p>
            <button type="button" class="pix primary" data-act="next">${run.bait > 0 ? '다음 던지기' : '밤 마치기'}</button>`);
    }
    function upgradePanel() {
        const nextNight = run.night + 1;
        show(`<h2>${run.night}번째 밤 성공!</h2><p>장비를 하나 고르세요.</p>
            ${run.offer.map((id, i) => { const u = UPGRADES.find(x => x.id === id); return `<button type="button" class="pix choice" data-up="${id}"><b>${i + 1}. ${u.name}</b><span>${u.desc}${run.upgrades[id] ? ` (보유 ${run.upgrades[id]})` : ''}</span></button>`; }).join('')}
            ${Rules.isBossNight(nextNight) ? `<p class="red">다음은 대장의 밤! 멀리 던지면 <b>${Rules.bossFor(nextNight).name}</b>이(가) 나타나요.</p>` : ''}`);
    }
    function overPanel(isBest) {
        show(`<h2>낚시 끝</h2><p class="hero"><i class="spr otter sad" aria-hidden="true"></i></p>
            <p>${run.night}번째 밤 · 목표 ${run.quota} 중 ${run.coins}</p>
            <p class="total">모은 동전 <b>${run.score}</b></p>
            <p class="best">${isBest ? '새 최고 기록!' : `최고 ${save.bestScore} 동전`}</p>
            <button type="button" class="pix primary" data-act="start">다시 하기</button>
            <button type="button" class="pix" data-act="title">처음 화면</button>`);
    }

    // ── 진행 ──
    function start() {
        run = Rules.createRun();
        run.prevBest = save.bestScore;
        holds.clear();
        pops = [];
        hide();
        action.focus({ preventScroll: true });
        update();
    }
    function setPaused(on) {
        holds.clear();
        if (!run || run.state === 'over' || run.state === 'upgrade' || run.state === 'result' || on === paused) return;
        paused = on;
        if (on) show('<h2>잠시 멈춤</h2><button type="button" class="pix primary" data-act="resume">이어 하기</button>');
        else { hide(); action.focus({ preventScroll: true }); }
    }
    function handleEvents() {
        for (const e of run.events.splice(0)) {
            if (e.startsWith('got:')) {
                const id = e.slice(4);
                save.dex[id] = (save.dex[id] || 0) + 1;
                save.bestStreak = Math.max(save.bestStreak, run.streak);
                Save.record(save, run.score, run.night);
                Save.store(save);
                continue;
            }
            Sound.play(e);
            if (e === 'splash') splash(bobberX(), WATER, 14);
            if (e === 'perfect') { pop('완벽!', 92, 92, '#fff3a0'); flash = 0.18; shake = 0.2; }
            if (e === 'hook') shake = Math.max(shake, 0.12);
            if (e === 'surge') shake = 0.18;
            if (e === 'snap') shake = 0.35;
            if (e === 'catch') { splash(64, WATER, 26); shake = run.result.fish.boss ? 0.5 : 0.15; resultPanel(); }
            if (e === 'snap' || e === 'miss') resultPanel();
            if (e === 'clear') { Save.record(save, run.score, run.night + 1); Save.store(save); upgradePanel(); }
            if (e === 'over') {
                const isBest = run.score > run.prevBest;
                Save.record(save, run.score, run.night);
                Save.store(save);
                overPanel(isBest);
            }
        }
    }
    function press(source) {
        if (!run || paused) return;
        Sound.unlock();
        if (run.state === 'aim' || run.state === 'wait' || run.state === 'bite' || run.state === 'reel') {
            holds.add(source);
            Rules.press(run);
            handleEvents();
            update();
        }
    }
    function release(source) { holds.delete(source); }

    function update() {
        const hud = $('hud');
        hud.hidden = !run;
        action.disabled = !run || paused || !['aim', 'wait', 'bite', 'reel'].includes(run.state);
        if (!run) { $('msg').textContent = 'PC: 스페이스/마우스 · 휴대폰: 터치'; action.textContent = '던지기'; return; }
        $('night').textContent = `${run.night}번째 밤 · ${Rules.weatherOf(run).name}${Rules.isBossNight(run.night) ? ' · 대장' : ''}`;
        $('coins').textContent = `${run.coins}/${run.quota}`;
        $('coins').classList.toggle('done', run.coins >= run.quota);
        $('bait').textContent = `${run.bait}/${Rules.baitMax(run)}`;
        const label = { aim: '던지기', flying: '…', wait: '기다리기', bite: '지금 챔질!', reel: '꾹 눌러 감기' }[run.state] || '…';
        if (action.textContent !== label) action.textContent = label;
        action.classList.toggle('alert', run.state === 'bite');
        let msg = '';
        const sky = Rules.weatherOf(run);
        if (run.state === 'aim') msg = Rules.isBossNight(run.night) && !run.bossDone ? '게이지 끝 쪽으로 멀리 던지면 대장이 와요'
            : sky.id !== 'clear' ? `${sky.name}: ${sky.desc}` : '원하는 거리에서 누르세요';
        else if (run.state === 'wait') msg = run.nibbleAge < 0.5 ? '톡… 아직 아니에요' : '조용히 기다려요';
        else if (run.state === 'bite') msg = '입질이다!';
        else if (run.state === 'reel') msg = run.surge ? '버틴다! 손을 떼요!' : run.warn ? '곧 버틸 것 같아요…' : run.tension > Rules.maxTension(run) * 0.75 ? '줄이 팽팽해요!' : run.tension < 8 ? '줄이 느슨해요, 감아요!' : '지금 감아요';
        if ($('msg').textContent !== msg) $('msg').textContent = msg;
    }

    // ── 그리기 (모든 좌표는 정수 도트) ──
    const rect = (x, y, w, h, color) => { ctx.fillStyle = color; ctx.fillRect(Math.round(x), Math.round(y), w, h); };
    function line(x0, y0, x1, y1, color) {
        x0 = Math.round(x0); y0 = Math.round(y0); x1 = Math.round(x1); y1 = Math.round(y1);
        const dx = Math.abs(x1 - x0), dy = -Math.abs(y1 - y0), sx = x0 < x1 ? 1 : -1, sy = y0 < y1 ? 1 : -1;
        let err = dx + dy;
        ctx.fillStyle = color;
        for (;;) {
            ctx.fillRect(x0, y0, 1, 1);
            if (x0 === x1 && y0 === y1) return;
            const e2 = 2 * err;
            if (e2 >= dy) { err += dy; x0 += sx; }
            if (e2 <= dx) { err += dx; y0 += sy; }
        }
    }
    function drawFish(fish, x, y, frame, flip, alpha) {
        const s = fish.boss ? 48 : 32, sheet = fish.boss ? img.bosses : img.fish;
        ctx.save();
        ctx.globalAlpha = alpha === undefined ? 1 : alpha;
        ctx.translate(Math.round(x), Math.round(y));
        if (flip) ctx.scale(-1, 1);
        ctx.drawImage(sheet, frame * s, fish.row * s, s, s, -s / 2, -s / 2, s, s);
        ctx.restore();
    }
    function splash(x, y, n) {
        for (let i = 0; i < n; i++) drops.push({ x, y, vx: (Math.random() - 0.5) * 60, vy: -30 - Math.random() * 70, life: 0.7 });
    }
    const bobberX = () => 66 + (run.castPower || 0) * 100;
    const hookY = () => 122 + (run.castPower || 0) * 82;
    const OTTER = { idle0: 0, idle1: 1, cast: 2, reel0: 3, reel1: 4, happy0: 5, happy1: 6, sad: 7 };

    function pop(text, x, y, color) { pops.push({ text, x, y, color, life: 0.9 }); }
    // weather.png: 16x16 칸. 0~1 빗방울, 2~3 별똥별, 4~5 안개
    const tile = (i, x, y, w = 16) => ctx.drawImage(img.weather, i * 16, 0, w, 16, Math.round(x), Math.round(y), w, 16);
    function weatherLayer() {
        if (!run) return;
        const sky = run.weather;
        if (sky === 'rain') {
            ctx.fillStyle = 'rgba(20,24,60,.28)';
            ctx.fillRect(0, 0, W, H);
            for (let i = 0; i < 34; i++) {
                const y = (clock * (170 + i % 5 * 12) + i * 47) % 130 - 16;
                tile(i % 2, (i * 29 + 400 - y / 3) % 196 - 8, y);
                if ((Math.floor(clock * 8) + i) % 5 === 0) rect((i * 41) % 176, 105 + i % 5 * 9, 4, 1, '#c8e6ff');
            }
        } else if (sky === 'meteor') {
            for (let i = 0; i < 3; i++) {
                const p = (clock * 0.55 + i * 0.37) % 1;
                if (p < 0.6) tile(2 + Math.floor(clock * 10) % 2, 170 - i * 45 - p * 110, 2 + i * 14 + p * 60);
            }
        } else if (sky === 'fog') {
            // 물속을 덮는 안개 띠
            ctx.fillStyle = 'rgba(190,196,230,.16)';
            ctx.fillRect(0, 84, W, H - 84);
            for (let row = 0; row < 7; row++) {
                const shift = (clock * (4 + row % 3 * 3) * (row % 2 ? 1 : -1) + row * 23) % 32;
                for (let x = -32; x < W + 32; x += 16) tile(4 + ((x / 16 + row) & 1), x + shift, 88 + row * 22);
            }
        }
    }
    function draw() {
        ctx.save();
        if (shake > 0 && !calm) ctx.translate(Math.round(Math.sin(clock * 90) * 2), Math.round(Math.cos(clock * 70)));
        scene();
        ctx.restore();
        if (flash > 0 && !calm) { ctx.fillStyle = `rgba(255,250,210,${flash * 2.5})`; ctx.fillRect(0, 0, W, H); }
        ctx.font = '11px Galmuri11, monospace';
        ctx.textAlign = 'center';
        for (const t of pops) {
            const y = Math.round(t.y - (0.9 - t.life) * 20);
            ctx.fillStyle = '#1d1526';
            for (const [dx, dy] of [[-1, 0], [1, 0], [0, -1], [0, 1], [1, 2]]) ctx.fillText(t.text, t.x + dx, y + dy);
            ctx.fillStyle = t.color;
            ctx.fillText(t.text, t.x, y);
        }
    }
    function scene() {
        const beat = Math.floor(clock * 2) % 2, fast = Math.floor(clock * 8) % 2;
        const state = run ? run.state : 'title';
        ctx.drawImage(img.bg, 0, 0);
        // 반짝이는 물결과 헤엄치는 그림자
        for (let i = 0; i < 14; i++) {
            const x = (i * 37 + Math.floor(clock * 3 * (i % 3 + 1))) % 190 - 8, y = 108 + (i * 53) % 108;
            if ((Math.floor(clock * 2) + i) % 4) rect(x, y, 3 + i % 4, 1, 'rgba(180,215,255,.35)');
        }
        for (let i = 0; i < 4; i++) {
            const dir = i % 2 ? 1 : -1, span = 260, p = (clock * (7 + i * 3) + i * 71) % span;
            drawFish(FISH[[0, 1, 0, 4][i]], dir > 0 ? p - 40 : 220 - p, 140 + i * 24, beat, dir > 0, 0.22);
        }
        // 수달
        let pose = beat ? 'idle1' : 'idle0';
        if (state === 'flying') pose = 'cast';
        else if (state === 'reel') pose = holds.size ? (fast ? 'reel1' : 'reel0') : 'idle0';
        else if (state === 'result' || state === 'upgrade') pose = state === 'upgrade' || run.result.ok ? (Math.floor(clock * 4) % 2 ? 'happy1' : 'happy0') : 'sad';
        else if (state === 'over') pose = 'sad';
        const ox = 16, oy = 76;
        ctx.drawImage(img.otter, OTTER[pose] * 32, 0, 32, 32, ox, oy, 32, 32);

        // 낚싯대
        const bend = state === 'reel' ? Math.min(1, run.tension / Rules.maxTension(run)) : state === 'bite' ? 0.5 : 0;
        const hx = ox + 23, hy = oy + 23;
        let tx = 64, ty = 70;
        if (state === 'flying' && run.t < 0.15) { tx = 24; ty = 62; }
        tx += bend * 2; ty += bend * 20;
        const mx = (hx + tx) / 2 + 1, my = (hy + ty) / 2 - 3 - bend * 7;
        line(hx - 2, hy + 2, mx, my, '#1d1526');
        line(hx - 2, hy + 1, mx, my - 1, '#d8a468');
        line(mx, my, tx, ty, '#a4723e');

        if (state === 'flying') {
            const k = Math.min(1, run.t / 0.55);
            const bx = tx + (bobberX() - tx) * k, by = ty + (WATER - ty) * k - Math.sin(k * Math.PI) * 36;
            line(tx, ty, bx, by, '#e8eef8');
            bobber(bx, by);
        } else if (state === 'wait' || state === 'bite') {
            const bx = bobberX(), dip = state === 'bite' ? 4 : run.nibbleAge < 0.25 ? 2 : beat;
            line(tx, ty, bx, WATER - 3 + dip, '#e8eef8');
            line(bx, WATER + 2 + dip, bx, hookY(), '#8aa8d8');
            const hyy = hookY();
            rect(bx, hyy, 1, 4, '#dce6f2'); rect(bx - 2, hyy + 3, 2, 1, '#dce6f2'); rect(bx - 2, hyy + 1, 1, 2, '#dce6f2');
            rect(bx, hyy + 1, 2, 2, '#ff6a6a');
            // 다가오는 물고기: 어둡게 다가와 바늘 앞에서 선명해진다. 안개 낀 밤에는 입질 때만 보인다
            const half = run.fish.boss ? 24 : 16;
            const k = state === 'bite' ? 1 : Math.min(1, run.t / run.arriveAt);
            const lunge = state === 'bite' ? 4 : run.nibbleAge < 0.25 ? 3 : 0;
            if (state === 'bite' || !Rules.weatherOf(run).hide) drawFish(run.fish, Math.min(W - half - 1, bx + half - 3 - lunge) + (1 - k) * 90, hyy + 2 + Math.sin(clock * 3) * 2 * (1 - lunge / 4), fast, false, 0.25 + 0.45 * k * k);
            bobber(bx, WATER + dip);
            if (dip > 1) { rect(bx - 6, WATER, 3, 1, '#ffffff'); rect(bx + 4, WATER, 3, 1, '#ffffff'); }
            if (state === 'bite') mark(bx, WATER - 24 - fast * 2);
        } else if (state === 'reel') {
            const k = run.dist / run.startDist;
            const fx = Math.min(160, 66 + (bobberX() - 66) * k) + (run.surge ? (fast ? 3 : -3) : 0);
            const fy = 120 + (hookY() - 120) * Math.min(1.1, k) + Math.sin(clock * (run.surge ? 22 : 6)) * (run.surge ? 3 : 1);
            const half = run.fish.boss ? 24 : 16;
            line(tx, ty, fx - 1, fy, run.tension > Rules.maxTension(run) * 0.75 ? '#ff6a6a' : '#e8eef8');
            drawFish(run.fish, Math.min(W - half - 1, fx + half - 3), fy, run.surge ? fast : beat, false);
            if (run.surge && fast) for (let i = 0; i < 4; i++) rect(fx + half * 2 + i * 2, fy - 8 + i * 5, 5, 1, '#c8e6ff');
            if (run.warn || run.surge) mark(fx + half - 3, fy - half - 6);
        } else if (state === 'aim') {
            line(tx, ty, tx + 4, ty + 22 + beat, '#e8eef8');
            bobber(tx + 4, ty + 24 + beat);
            gauge();
        } else {
            line(tx, ty, tx + 3, ty + 20, '#e8eef8');
        }
        for (const d of drops) rect(d.x, d.y, 2, 2, '#c8e6ff');
        weatherLayer();
        if (state === 'reel') meters();
    }
    function bobber(x, y) {
        rect(x - 3, y - 4, 7, 8, '#1d1526');
        rect(x - 2, y - 3, 5, 3, '#e04a4a');
        rect(x - 2, y, 5, 3, '#eceaf4');
        rect(x - 2, y - 3, 2, 1, '#ff8d7a');
        rect(x, y - 7, 1, 3, '#fff0a0');
    }
    function mark(x, y) {
        rect(x - 3, y - 2, 7, 17, '#1d1526');
        rect(x - 1, y, 3, 8, '#fff3a0');
        rect(x - 1, y + 10, 3, 3, '#fff3a0');
        rect(x - 1, y, 1, 8, '#ffffff');
    }
    function frame(x, y, w, h) {
        rect(x - 3, y - 3, w + 6, h + 6, '#1d1526');
        rect(x - 2, y - 2, w + 4, h + 4, '#ecc456');
        rect(x - 1, y - 1, w + 2, h + 2, '#1d1526');
        rect(x, y, w, h, '#2a2352');
    }
    function gauge() {
        const x = 30, y = 50, w = 120;
        frame(x, y, w, 8);
        rect(x, y, Math.round(w * 0.4), 8, '#2f7440');
        rect(x + w * 0.4, y, Math.round(w * 0.35), 8, '#30509c');
        rect(x + w * 0.75, y, Math.round(w * 0.25), 8, Rules.isBossNight(run.night) && !run.bossDone ? '#a52c40' : '#5e3c8e');
        const px = x + Math.round(run.power * (w - 3));
        rect(px - 1, y - 6, 5, 20, '#1d1526');
        rect(px, y - 5, 3, 18, '#fff3a0');
    }
    function meters() {
        const x = 30, y = 34, w = 120, max = Rules.maxTension(run), k = Math.min(1, run.tension / max);
        frame(x, y, w, 8);
        const col = k > 0.75 ? ['#ff8d7a', '#e04a4a'] : k > 0.5 ? ['#fff0a0', '#ecc456'] : ['#9ce07a', '#4fae52'];
        rect(x, y, Math.round(w * k), 8, col[1]);
        rect(x, y, Math.round(w * k), 2, col[0]);
        rect(x + w * 0.75, y, 1, 8, '#ffffff');
        // 남은 거리: 물고기 표시가 왼쪽(수달)에 닿으면 성공
        frame(x, y + 18, w, 3);
        const p = Math.max(0, Math.min(1, run.dist / (run.startDist + 40)));
        rect(x, y + 18, 3, 3, '#ecc456');
        const fx = x + Math.round(p * (w - 8));
        rect(fx, y + 16, 6, 7, '#1d1526');
        rect(fx + 1, y + 17, 4, 5, '#8cbcf6');
    }

    function loop(now) {
        const dt = Math.min(0.1, (now - last) / 1000 || 0);
        last = now;
        if (!paused) {
            acc += dt;
            while (acc >= STEP) {
                acc -= STEP;
                clock += STEP;
                if (run) {
                    Rules.step(run, STEP, holds.size > 0);
                    handleEvents();
                    if (run.state === 'reel' && holds.size && clock >= tickAt) { tickAt = clock + 0.12; Sound.play('tick'); }
                }
                for (const d of drops) { d.x += d.vx * STEP; d.y += d.vy * STEP; d.vy += 220 * STEP; d.life -= STEP; }
                drops = drops.filter(d => d.life > 0);
                for (const t of pops) t.life -= STEP;
                pops = pops.filter(t => t.life > 0);
                shake = Math.max(0, shake - STEP);
                flash = Math.max(0, flash - STEP);
            }
        }
        draw();
        update();
        requestAnimationFrame(loop);
    }

    // ── 입력 ──
    for (const el of [action, canvas]) {
        el.addEventListener('pointerdown', e => {
            if (e.button > 0) return;
            e.preventDefault();
            try { el.setPointerCapture(e.pointerId); } catch { /* 지원하지 않는 포인터 */ }
            press(`p${e.pointerId}`);
        });
        for (const type of ['pointerup', 'pointercancel', 'lostpointercapture']) el.addEventListener(type, e => release(`p${e.pointerId}`));
        el.addEventListener('contextmenu', e => e.preventDefault());
    }
    window.addEventListener('keydown', e => {
        if (run && run.state === 'upgrade' && ['1', '2', '3'].includes(e.key)) { pickUpgrade(run.offer[e.key - 1]); return; }
        if (e.code === 'Escape' && run) { setPaused(!paused); return; }
        if (e.code !== 'Space' && e.code !== 'Enter') return;
        // 링크·패널 버튼, 키보드로 옮겨 온 소리 버튼은 기본 동작. 마우스·터치로 누른 소리 버튼에 남은 포커스는 무시한다
        if (e.target.closest('a, #panel button, .minigame-mute:focus-visible')) return;
        e.preventDefault();
        if (!e.repeat) press(e.code);
    });
    window.addEventListener('keyup', e => release(e.code));
    window.addEventListener('blur', () => setPaused(true));
    document.addEventListener('visibilitychange', () => { if (document.hidden) setPaused(true); });
    window.addEventListener('resize', resize);
    // 소리 버튼에 남은 포커스 때문에 스페이스가 소리를 다시 바꾸지 않게 한다
    window.addEventListener('minigame-mute', () => setTimeout(() => document.activeElement && document.activeElement.blur()));
    function pickUpgrade(id) {
        if (!Rules.choose(run, id)) return;
        hide();
        action.focus({ preventScroll: true });
        update();
    }
    panel.addEventListener('click', e => {
        const b = e.target.closest('button');
        if (!b) return;
        Sound.unlock();
        if (b.dataset.up) return pickUpgrade(b.dataset.up);
        const act = b.dataset.act;
        if (act === 'start') start();
        else if (act === 'dex') dexPanel();
        else if (act === 'title') { run = null; pops = []; titlePanel(); update(); }
        else if (act === 'resume') setPaused(false);
        else if (act === 'next' && run.state === 'result' && run.t >= Rules.RESULT_LOCK) {
            Rules.press(run);
            if (run.state === 'aim') { hide(); action.focus({ preventScroll: true }); }
            handleEvents();
            update();
        }
    });

    resize();
    ready.then(() => { titlePanel(); update(); requestAnimationFrame(loop); })
        .catch(() => show('<p>그림을 불러오지 못했어요. 새로고침해 주세요.</p>'));
})();
