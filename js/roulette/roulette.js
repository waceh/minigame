/* 룰렛 뽑기 · 행운의 원판 — 프리셋, 당첨 제외(순서 정하기), 기록, 저장 목록, 효과음·꽃가루 */
(() => {
    'use strict';
    const $ = id => document.getElementById(id);
    const FX = window.PartyFX;
    const KEY = 'minigame.roulette.v2';
    const PALETTE = ['#ef476f', '#ffd166', '#06d6a0', '#118ab2', '#b388ff', '#f78c6b', '#4cc9f0', '#83e377', '#f15bb5', '#ffb4a2'];
    const PRESETS = {
        lunch: '김치찌개, 짜장면, 돈가스, 초밥, 쌀국수, 햄버거, 비빔밥, 떡볶이',
        penalty: '노래 한 소절, 애교 3초, 커피 쏘기, 성대모사, 통과!, 칭찬 3개 하기',
        numbers: '1, 2, 3, 4, 5, 6, 7, 8, 9, 10',
        yesno: '예*3, 아니오*3',
        fruits: '사과, 배, 귤, 수박, 포도, 딸기',
    };
    const canvas = $('wheel'), g = canvas.getContext('2d');
    const saved = FX.load(KEY, {});
    const state = {
        text: typeof saved.text === 'string' ? saved.text : '사과, 배, 귤, 수박',
        duration: Number.isFinite(saved.duration) ? saved.duration : 6,
        exclude: Boolean(saved.exclude),
        removed: Array.isArray(saved.removed) ? saved.removed.map(String) : [],
        history: Array.isArray(saved.history) ? saved.history.filter(h => h && typeof h.name === 'string').slice(0, 30) : [],
        lists: saved.lists && typeof saved.lists === 'object' ? saved.lists : {},
    };
    const save = () => FX.store(KEY, state);

    function parse(text) {
        const out = [];
        for (const raw of (text || '').replace(/\r\n/g, '\n').split(/[\n,]/).map(s => s.trim()).filter(Boolean)) {
            const m = raw.match(/^(.*)\*\s*(\d+)$/);
            if (m) { const name = m[1].trim() || '?'; for (let i = 0; i < Math.min(50, Math.max(1, Number(m[2]))); i++) out.push(name); }
            else out.push(raw);
        }
        return out.slice(0, 120);
    }
    function pool() {
        const all = parse(state.text), removed = state.removed.slice(), out = [];
        for (const name of all) {
            const k = removed.indexOf(name);
            if (k >= 0) removed.splice(k, 1); else out.push(name);
        }
        return out;
    }

    // ── 그리기 ──
    let size = 0, rotation = 0, spinning = false, segmentsCache = [];
    function resize() {
        const dpr = Math.min(2, window.devicePixelRatio || 1);
        size = canvas.clientWidth;
        canvas.width = canvas.height = Math.round(size * dpr);
        g.setTransform(dpr, 0, 0, dpr, 0, 0);
        draw();
    }
    function colorFor(name, i) {
        // 같은 이름은 같은 색 (이름*개수 칸이 한눈에 보이도록)
        let h = 0; for (const ch of name) h = (h * 31 + ch.charCodeAt(0)) >>> 0;
        const names = [...new Set(segmentsCache)];
        return PALETTE[(names.length <= PALETTE.length ? names.indexOf(name) : h) % PALETTE.length] || PALETTE[i % PALETTE.length];
    }
    function draw() {
        const items = segmentsCache = pool();
        if (size < 60) return;
        const c = size / 2, R = c - 10;
        g.clearRect(0, 0, size, size);
        // 바깥 테두리
        g.beginPath(); g.arc(c, c, R + 6, 0, Math.PI * 2); g.fillStyle = '#2a2160'; g.fill();
        g.lineWidth = 3; g.strokeStyle = '#ffd166'; g.stroke();
        if (!items.length) {
            g.fillStyle = '#a59cd6'; g.font = '600 16px system-ui'; g.textAlign = 'center';
            g.fillText('항목을 입력하세요', c, c + R * 0.55);
            return;
        }
        const seg = Math.PI * 2 / items.length;
        g.save(); g.translate(c, c); g.rotate(rotation);
        items.forEach((name, i) => {
            g.beginPath(); g.moveTo(0, 0); g.arc(0, 0, R, i * seg, (i + 1) * seg); g.closePath();
            g.fillStyle = colorFor(name, i); g.fill();
            g.strokeStyle = 'rgba(20,14,50,.35)'; g.lineWidth = 2; g.stroke();
            g.save(); g.rotate(i * seg + seg / 2);
            g.textAlign = 'right'; g.textBaseline = 'middle';
            const fs = Math.max(10, Math.min(22, R * 0.11, R * seg * 0.42));
            g.font = `800 ${fs}px system-ui`;
            g.fillStyle = '#1a1438';
            const label = name.length > 9 ? name.slice(0, 8) + '…' : name;
            g.fillText(label, R - 14, 0);
            g.restore();
        });
        g.restore();
        // 테두리 전구
        const bulbs = Math.max(16, Math.min(36, items.length * 2));
        for (let i = 0; i < bulbs; i++) {
            const a = i / bulbs * Math.PI * 2;
            const on = spinning ? ((i + Math.floor(performance.now() / 120)) % 2 === 0) : i % 2 === 0;
            g.beginPath(); g.arc(c + Math.cos(a) * (R + 1), c + Math.sin(a) * (R + 1), 3.2, 0, Math.PI * 2);
            g.fillStyle = on ? '#fff7d1' : '#7a6a30'; g.fill();
        }
    }
    const POINTER = -Math.PI / 2;
    const indexAt = (rot, n) => { const a = ((POINTER - rot) % (Math.PI * 2) + Math.PI * 2) % (Math.PI * 2); return Math.floor(a / (Math.PI * 2 / n)) % n; };

    // ── 돌리기 ──
    let anim = null, pendingRemove = null;
    function spin() {
        if (spinning) return;
        if (pendingRemove !== null) { state.removed.push(pendingRemove); pendingRemove = null; save(); refresh(); }
        const items = pool();
        if (!items.length) { if (!parse(state.text).length) { state.text = PRESETS.fruits; $('items').value = state.text; } else state.removed = []; save(); refresh(); return spin(); }
        if (items.length === 1) { finish(items[0]); return; }
        const n = items.length, seg = Math.PI * 2 / n, winner = Math.floor(Math.random() * n);
        const dur = Math.max(1, Math.min(30, Number($('duration').value) || 6)) * 1000;
        const target = POINTER - (winner + 0.15 + Math.random() * 0.7) * seg;
        const turns = Math.max(4, Math.round(dur / 1000 * 1.6));
        const base = rotation + turns * Math.PI * 2;
        const delta = base + (((target - base) % (Math.PI * 2)) + Math.PI * 2) % (Math.PI * 2) - rotation;
        anim = { from: rotation, delta, start: performance.now(), dur, winner, n, seg, lastIndex: indexAt(rotation, n), items };
        spinning = true; setBusy(true);
        FX.play('drum');
        requestAnimationFrame(tick);
    }
    const ease = t => 1 - Math.pow(1 - t, 4);
    function tick(now) {
        if (!anim) return;
        const t = Math.min(1, (now - anim.start) / anim.dur);
        rotation = anim.from + anim.delta * ease(t);
        const idx = indexAt(rotation, anim.n);
        if (idx !== anim.lastIndex) { anim.lastIndex = idx; FX.play('tick'); const p = document.querySelector('.pointer'); p.classList.remove('flick'); void p.offsetWidth; p.classList.add('flick'); }
        const left = Math.ceil((anim.dur - (now - anim.start)) / 1000);
        $('countdown').textContent = t < 1 ? `${left}초` : '';
        draw();
        if (t < 1) { requestAnimationFrame(tick); return; }
        const name = anim.items[anim.winner];
        anim = null;
        finish(name);
    }
    function stopNow() {
        if (!anim) return;
        // 지금 속도에서 2초 동안 감속하며 같은 당첨 칸에 멈춘다
        const now = performance.now(), t = Math.min(1, (now - anim.start) / anim.dur);
        const v = anim.delta * 4 * Math.pow(1 - t, 3) / anim.dur;   // rad/ms
        const T = 2000, natural = v * T / 4;
        const target = POINTER - (anim.winner + 0.15 + Math.random() * 0.7) * anim.seg;
        const base = rotation + natural;
        const delta = natural + (((target - base) % (Math.PI * 2)) + Math.PI * 2) % (Math.PI * 2);
        Object.assign(anim, { from: rotation, delta, start: now, dur: T });
        $('stop').hidden = true;
    }
    function finish(name) {
        spinning = false; setBusy(false);
        $('countdown').textContent = '';
        if (state.exclude) pendingRemove = name;   // 다음 회전 때 원판에서 뺀다 (지금은 당첨 칸을 그대로 보여 준다)
        const round = state.exclude ? state.removed.length + 1 : null;
        state.history.unshift({ name, at: Date.now(), round });
        state.history = state.history.slice(0, 30);
        save(); refresh();
        $('modalLabel').textContent = round ? `${round}번째로 뽑힘` : 'THE WINNER IS';
        $('modalWinner').textContent = name;
        $('modal').hidden = false; $('modalOk').focus();
        FX.play('win'); FX.confetti();
    }
    function setBusy(on) {
        ['spin', 'hub', 'items', 'duration', 'exclude', 'restore', 'saveList', 'savedLists'].forEach(id => { $(id).disabled = on; });
        document.querySelectorAll('[data-preset]').forEach(b => { b.disabled = on; });
        $('stop').hidden = !on;
    }

    // ── 화면 갱신 ──
    function refresh() {
        const items = pool(), all = parse(state.text);
        $('poolInfo').textContent = `원판 ${items.length}칸` + (state.removed.length ? ` · 뽑혀서 뺀 항목 ${state.removed.length}개` : '') + (pendingRemove !== null ? ` · 다음 회전에서 '${pendingRemove}' 제외` : '') + (all.length >= 120 ? ' · 최대 120칸' : '');
        $('restore').hidden = !state.removed.length && pendingRemove === null;
        const list = $('history'); list.replaceChildren();
        for (const h of state.history) {
            const li = document.createElement('li');
            const b = document.createElement('b'); b.textContent = h.name;
            const tm = document.createElement('time'); tm.textContent = (h.round ? `${h.round}번째 · ` : '') + new Date(h.at).toLocaleTimeString('ko-KR', { hour: '2-digit', minute: '2-digit' });
            li.append(b, tm); list.append(li);
        }
        const sel = $('savedLists'), keep = sel.value;
        sel.replaceChildren(new Option('저장한 목록 불러오기…', ''));
        Object.keys(state.lists).forEach(k => sel.append(new Option(k, k)));
        sel.value = keep && state.lists[keep] ? keep : '';
        draw();
    }

    // ── 이벤트 ──
    $('items').value = state.text; $('duration').value = state.duration; $('exclude').checked = state.exclude;
    $('items').addEventListener('input', () => { state.text = $('items').value; state.removed = []; pendingRemove = null; save(); refresh(); });
    $('duration').addEventListener('change', () => { state.duration = Math.max(1, Math.min(30, Number($('duration').value) || 6)); $('duration').value = state.duration; save(); });
    $('exclude').addEventListener('change', () => { state.exclude = $('exclude').checked; if (!state.exclude) { state.removed = []; pendingRemove = null; } pendingRemove = null; save(); refresh(); });
    $('restore').onclick = () => { state.removed = []; pendingRemove = null; save(); refresh(); };
    document.querySelectorAll('[data-preset]').forEach(b => { b.onclick = () => { FX.play('click'); state.text = PRESETS[b.dataset.preset]; state.removed = []; $('items').value = state.text; save(); refresh(); }; });
    $('saveList').onclick = () => {
        const name = (prompt('목록 이름을 입력하세요', `목록 ${Object.keys(state.lists).length + 1}`) || '').trim().slice(0, 20);
        if (!name) return;
        state.lists[name] = state.text; save(); refresh(); $('savedLists').value = name;
    };
    $('savedLists').onchange = () => { const k = $('savedLists').value; if (!k) return; state.text = state.lists[k]; state.removed = []; $('items').value = state.text; save(); refresh(); };
    $('clearHistory').onclick = () => { state.history = []; save(); refresh(); };
    $('spin').onclick = spin; $('hub').onclick = spin; $('stop').onclick = stopNow;
    $('modalOk').onclick = () => { $('modal').hidden = true; };
    $('modalAgain').onclick = () => { $('modal').hidden = true; spin(); };
    $('modal').onclick = e => { if (e.target === $('modal')) $('modal').hidden = true; };
    document.addEventListener('keydown', e => {
        if (e.target.closest('input, textarea, select')) return;
        if (e.key === 'Escape') $('modal').hidden = true;
        if ((e.key === ' ' || e.key === 'Enter') && $('modal').hidden && !e.target.closest('button')) { e.preventDefault(); spinning ? stopNow() : spin(); }
    });
    FX.bindSoundButton($('sound'));
    window.addEventListener('resize', resize);
    refresh();
    resize();
    window.RouletteDebug = { parse, pool, indexAt, state, pointing: () => pool()[indexAt(rotation, pool().length)] };
})();
