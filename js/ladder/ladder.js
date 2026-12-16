/* 사다리 타기 · 운명의 갈림길 — 참가자 이름, 가리기 모드, 결과 프리셋, 모두 출발, 결과표 */
(() => {
    'use strict';
    const $ = id => document.getElementById(id);
    const FX = window.PartyFX;
    const KEY = 'minigame.ladder.v2';
    const COLORS = ['#ff6b6b', '#4cc9f0', '#ffd166', '#06d6a0', '#b388ff', '#ff9f1c', '#f15bb5', '#90e0ef', '#c0ff70', '#ffadad'];
    const WIN_WORDS = ['당첨', '1등', '1번째', '커피', '선물', 'win'];
    const ballImage = new Image();
    ballImage.src = 'img/c2.jpg';
    const canvas = $('ladder'), g = canvas.getContext('2d');

    const saved = FX.load(KEY, {});
    const state = {
        n: Number.isInteger(saved.n) && saved.n >= 2 && saved.n <= 10 ? saved.n : 5,
        names: Array.isArray(saved.names) ? saved.names.map(String) : [],
        results: Array.isArray(saved.results) ? saved.results.map(String) : [],
        density: [2, 3, 4, 5].includes(saved.density) ? saved.density : 3,
        hidden: Boolean(saved.hidden),
        speed: [1, 1.8, 3].includes(saved.speed) ? saved.speed : 1.8,
    };
    let rungs = [];          // {gap, y}  y: 0..1
    let done = new Map();    // start -> {end, path, crossed}
    let active = null;       // {start, path, crossed, t, end}
    let queue = [];
    let batch = false;

    const save = () => FX.store(KEY, state);
    const nameOf = i => (state.names[i] || '').trim() || `${i + 1}번`;

    // ── 사다리 만들기 ──
    function generate() {
        const n = state.n, rows = 4 + state.density * 3, p = 0.18 + state.density * 0.08;
        const grid = Array.from({ length: rows }, () => new Array(Math.max(0, n - 1)).fill(false));
        for (let r = 0; r < rows; r++) for (let k = 0; k < n - 1; k++)
            if (!(k > 0 && grid[r][k - 1]) && Math.random() < p) grid[r][k] = true;
        for (let k = 0; k < n - 1; k++) {           // 모든 칸 사이에 최소 두 개
            let have = grid.filter(row => row[k]).length, guard = 0;
            while (have < 2 && guard++ < 50) {
                const r = Math.floor(Math.random() * rows);
                if (!grid[r][k] && !grid[r][k - 1] && !grid[r][k + 1]) { grid[r][k] = true; have++; }
            }
        }
        rungs = [];
        grid.forEach((row, r) => row.forEach((on, k) => { if (on) rungs.push({ gap: k, y: (r + 1) / (rows + 1) }); }));
        rungs.sort((a, b) => a.y - b.y);
        done = new Map(); active = null; queue = []; batch = false;
    }
    function trace(start) {
        let col = start;
        const path = [{ c: col, y: 0 }], crossed = [];
        for (const r of rungs) {
            if (r.gap === col || r.gap === col - 1) {
                path.push({ c: col, y: r.y });
                col = r.gap === col ? col + 1 : col - 1;
                path.push({ c: col, y: r.y });
                crossed.push(r);
            }
        }
        path.push({ c: col, y: 1 });
        return { end: col, path, crossed };
    }

    // ── 그리기 ──
    let W = 0, H = 0;
    function resize() {
        const dpr = Math.min(2, window.devicePixelRatio || 1);
        W = canvas.clientWidth; H = canvas.clientHeight;
        canvas.width = Math.round(W * dpr); canvas.height = Math.round(H * dpr);
        g.setTransform(dpr, 0, 0, dpr, 0, 0);
        draw();
    }
    const X = c => (c + 0.5) * W / state.n;
    const Y = y => 14 + y * (H - 28);
    function polyline(points, upto) {
        // upto: 0..1 비율만큼 그린다
        const segs = []; let total = 0;
        for (let i = 1; i < points.length; i++) {
            const a = points[i - 1], b = points[i], len = Math.hypot(X(b.c) - X(a.c), Y(b.y) - Y(a.y));
            segs.push([a, b, len]); total += len;
        }
        let left = total * upto, head = { x: X(points[0].c), y: Y(points[0].y) };
        g.beginPath(); g.moveTo(head.x, head.y);
        for (const [a, b, len] of segs) {
            if (left <= 0) break;
            const t = Math.min(1, left / len);
            head = { x: X(a.c) + (X(b.c) - X(a.c)) * t, y: Y(a.y) + (Y(b.y) - Y(a.y)) * t };
            g.lineTo(head.x, head.y); left -= len;
        }
        g.stroke();
        return { head, total };
    }
    function revealed() {
        const set = new Set();
        for (const d of done.values()) d.crossed.forEach(r => set.add(r));
        if (active) active.crossed.forEach(r => { if (active.passed.has(r)) set.add(r); });
        return set;
    }
    function draw() {
        g.clearRect(0, 0, W, H);
        const shown = state.hidden ? revealed() : null;
        g.lineCap = 'round';
        // 세로줄
        g.strokeStyle = 'rgba(214,205,255,.55)'; g.lineWidth = 4;
        for (let i = 0; i < state.n; i++) { g.beginPath(); g.moveTo(X(i), Y(0)); g.lineTo(X(i), Y(1)); g.stroke(); }
        if (state.hidden) {
            g.fillStyle = 'rgba(214,205,255,.08)';
            g.fillRect(X(0), Y(0.04), X(state.n - 1) - X(0), Y(0.96) - Y(0.04));
            g.fillStyle = 'rgba(255,255,255,.14)'; g.font = '900 34px system-ui'; g.textAlign = 'center';
            for (let k = 0; k < state.n - 1; k++) g.fillText('?', (X(k) + X(k + 1)) / 2, Y(0.5) + 12);
        }
        // 가로줄
        g.strokeStyle = 'rgba(214,205,255,.75)'; g.lineWidth = 4;
        for (const r of rungs) {
            if (shown && !shown.has(r)) continue;
            g.beginPath(); g.moveTo(X(r.gap), Y(r.y)); g.lineTo(X(r.gap + 1), Y(r.y)); g.stroke();
        }
        // 지나간 길
        g.lineWidth = 6;
        for (const [start, d] of done) { g.strokeStyle = COLORS[start % COLORS.length]; polyline(d.path, 1); }
        if (active) {
            g.strokeStyle = COLORS[active.start % COLORS.length];
            const { head } = polyline(active.path, active.t);
            ball(head.x, head.y, active.start);
        }
    }
    function ball(x, y, i) {
        const r = Math.min(22, W / state.n / 3);
        g.save();
        g.beginPath(); g.arc(x, y, r, 0, Math.PI * 2); g.closePath();
        g.fillStyle = COLORS[i % COLORS.length]; g.fill();
        if (ballImage.complete && ballImage.naturalWidth) {
            g.save(); g.beginPath(); g.arc(x, y, r - 3, 0, Math.PI * 2); g.clip();
            g.drawImage(ballImage, x - r + 3, y - r + 3, (r - 3) * 2, (r - 3) * 2); g.restore();
        }
        g.lineWidth = 3; g.strokeStyle = '#fff'; g.stroke();
        g.restore();
    }

    // ── 진행 ──
    function ensureResults() {
        if (state.results.slice(0, state.n).every(r => !(r || '').trim())) applyPreset('win');
    }
    function start(i) {
        if (done.has(i) || (active && active.start === i) || queue.includes(i)) return;
        ensureResults();
        queue.push(i);
        lockSetup(true);
        if (!active) next();
    }
    function next() {
        const i = queue.shift();
        if (i === undefined) { finishBatch(); return; }
        const tr = trace(i);
        active = { start: i, ...tr, t: 0, passed: new Set(), last: performance.now() };
        FX.play('drum');
        $('status').textContent = `${nameOf(i)} 출발!`;
        renderLanes();
        requestAnimationFrame(step);
    }
    function step(now) {
        if (!active) return;
        const dt = Math.min(50, now - active.last); active.last = now;
        let total = 0;
        for (let k = 1; k < active.path.length; k++) total += Math.hypot(X(active.path[k].c) - X(active.path[k - 1].c), Y(active.path[k].y) - Y(active.path[k - 1].y));
        active.t = Math.min(1, active.t + (dt * 0.42 * state.speed * (batch ? 1.6 : 1)) / Math.max(1, total));
        // 지나간 가로줄 체크 (효과음·가리기 공개)
        let along = 0, k = 1, reached = active.t * total;
        for (; k < active.path.length; k++) {
            const a = active.path[k - 1], b = active.path[k], len = Math.hypot(X(b.c) - X(a.c), Y(b.y) - Y(a.y));
            if (along + len > reached) break;
            along += len;
            if (a.c !== b.c) {
                const r = active.crossed.find(rr => rr.y === a.y && (rr.gap === Math.min(a.c, b.c)));
                if (r && !active.passed.has(r)) { active.passed.add(r); FX.play('step'); }
            }
        }
        draw();
        if (active.t < 1) { requestAnimationFrame(step); return; }
        const fin = active; active = null;
        done.set(fin.start, { end: fin.end, path: fin.path, crossed: fin.crossed });
        draw(); renderLanes(); renderSummary();
        const result = (state.results[fin.end] || '').trim() || '—';
        $('status').textContent = `${nameOf(fin.start)} → ${result}`;
        const lucky = WIN_WORDS.some(w => result.includes(w));
        if (!batch) {
            showModal(nameOf(fin.start), result);
            if (lucky) { FX.play('win'); FX.confetti(); } else if (result.includes('꽝') || result.includes('벌칙')) FX.play('lose'); else FX.play('win');
        } else FX.play('click');
        setTimeout(next, batch ? 250 : 0);
    }
    function finishBatch() {
        lockSetup(false);
        if (batch) {
            batch = false;
            $('status').textContent = '모든 결과가 공개되었습니다!';
            FX.play('win'); FX.confetti(90);
        }
    }
    function lockSetup(on) { ['count', 'density', 'shuffle'].forEach(id => { $(id).disabled = on; }); }
    function showModal(who, what) {
        $('modalWho').textContent = who; $('modalWhat').textContent = what;
        $('modal').hidden = false; $('modalOk').focus();
    }
    $('modalOk').onclick = () => { $('modal').hidden = true; };
    $('modal').onclick = e => { if (e.target === $('modal')) $('modal').hidden = true; };

    // ── 입력 칸 ──
    function renderLanes() {
        const n = state.n;
        document.querySelector('.board').style.setProperty('--n', n);
        const names = $('names'), results = $('results');
        if (names.children.length !== n) {
            names.replaceChildren(); results.replaceChildren();
            for (let i = 0; i < n; i++) {
                const lane = document.createElement('div'); lane.className = 'lane';
                const go = document.createElement('button'); go.type = 'button'; go.className = 'go'; go.textContent = i + 1;
                go.style.background = COLORS[i % COLORS.length];
                go.onclick = () => start(i);
                const name = document.createElement('input'); name.type = 'text'; name.maxLength = 10; name.placeholder = `${i + 1}번`;
                name.value = state.names[i] || ''; name.setAttribute('aria-label', `${i + 1}번 참가자 이름`);
                name.oninput = () => { state.names[i] = name.value; save(); renderSummary(); };
                lane.append(go, name); names.append(lane);
                const res = document.createElement('div'); res.className = 'lane';
                const input = document.createElement('input'); input.type = 'text'; input.maxLength = 14; input.placeholder = '결과';
                input.value = state.results[i] || ''; input.setAttribute('aria-label', `${i + 1}번째 결과`);
                input.oninput = () => { state.results[i] = input.value; save(); renderSummary(); };
                res.append(input); results.append(res);
            }
        }
        const ends = new Set([...done.values()].map(d => d.end));
        [...names.children].forEach((lane, i) => {
            const go = lane.querySelector('.go');
            go.disabled = done.has(i) || (active && active.start === i);
            go.setAttribute('aria-label', `${nameOf(i)} 출발${done.has(i) ? ' (완료)' : ''}`);
        });
        [...results.children].forEach((lane, i) => {
            const input = lane.querySelector('input');
            input.value = state.results[i] || '';
            input.classList.toggle('hit', ends.has(i));
        });
        $('revealAll').disabled = done.size === n || Boolean(active);
    }
    function renderSummary() {
        const list = $('summary'); list.replaceChildren();
        for (let i = 0; i < state.n; i++) {
            const li = document.createElement('li');
            const who = document.createElement('span');
            const dot = document.createElement('span'); dot.className = 'dot'; dot.style.background = COLORS[i % COLORS.length];
            who.append(dot, nameOf(i));
            const what = document.createElement('b');
            what.textContent = done.has(i) ? ((state.results[done.get(i).end] || '').trim() || '—') : '? ? ?';
            li.append(who, what); list.append(li);
        }
    }

    // ── 프리셋 ──
    function applyPreset(kind) {
        const n = state.n, pick = Math.floor(Math.random() * n);
        const make = {
            win: i => i === pick ? '🎉 당첨' : '꽝',
            penalty: i => i === pick ? '😈 벌칙' : '통과',
            order: i => `${i + 1}번째`,
            coffee: i => i === pick ? '☕ 커피 쏘기' : '얻어 마시기',
            team: i => (i % 2 ? 'B팀' : 'A팀'),
            clear: () => '',
        }[kind];
        state.results = Array.from({ length: n }, (_, i) => make(i));
        save(); renderLanes(); renderSummary();
    }
    document.querySelectorAll('[data-preset]').forEach(b => { b.onclick = () => { FX.play('click'); applyPreset(b.dataset.preset); }; });

    // ── 설정 ──
    for (let n = 2; n <= 10; n++) { const o = document.createElement('option'); o.value = n; o.textContent = `${n}명`; $('count').append(o); }
    $('count').value = state.n; $('density').value = state.density; $('hidden').checked = state.hidden; $('speed').value = state.speed;
    $('count').onchange = () => { state.n = Number($('count').value); save(); generate(); renderLanes(); renderSummary(); resize(); };
    $('density').onchange = () => { state.density = Number($('density').value); save(); generate(); renderLanes(); renderSummary(); draw(); };
    $('hidden').onchange = () => { state.hidden = $('hidden').checked; save(); draw(); };
    $('speed').onchange = () => { state.speed = Number($('speed').value); save(); };
    $('shuffle').onclick = () => { FX.play('drum'); generate(); renderLanes(); renderSummary(); draw(); $('status').textContent = '새 사다리를 만들었습니다. 번호를 눌러 출발하세요.'; };
    $('replay').onclick = () => { if (active) return; done = new Map(); queue = []; batch = false; renderLanes(); renderSummary(); draw(); $('status').textContent = '같은 사다리로 다시 시작합니다.'; };
    $('revealAll').onclick = () => {
        if (active) return;
        ensureResults();
        batch = true;
        for (let i = 0; i < state.n; i++) if (!done.has(i)) queue.push(i);
        lockSetup(true);
        next();
    };
    FX.bindSoundButton($('sound'));
    document.addEventListener('keydown', e => {
        if (e.target.closest('input, select, textarea')) return;
        if (e.key === 'Escape') $('modal').hidden = true;
        if (/^[1-9]$/.test(e.key) && Number(e.key) <= state.n) start(Number(e.key) - 1);
        if (e.key === '0' && state.n === 10) start(9);
    });
    window.addEventListener('resize', resize);

    generate();
    renderLanes();
    renderSummary();
    resize();
    window.LadderDebug = { trace, rungs: () => rungs, state };
})();
