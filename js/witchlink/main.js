/* 한붓 마녀 — 화면, 입력, 도트 그리기 */
(function () {
    'use strict';
    const { TILES, FOES, BOSSES, UPGRADES, WITCHES, RULES } = window.WitchData;
    const Rules = window.WitchRules, Save = window.WitchSave, Sound = window.WitchAudio;
    const W = 180, H = 252, CELL = 30, TOP = 72, N = RULES.size;
    const T_POP = 0.18, T_FALL = 0.26, T_HIT = 0.34;
    const $ = id => document.getElementById(id);
    const canvas = $('view'), ctx = canvas.getContext('2d'), stage = $('stage'), panel = $('panel');
    const calm = window.matchMedia('(prefers-reduced-motion: reduce)').matches;

    const img = {};
    const ready = Promise.all(['bg', 'tiles', 'bosses', 'witch'].map(name => new Promise((ok, fail) => {
        img[name] = new Image();
        img[name].onload = ok;
        img[name].onerror = fail;
        img[name].src = `img/witchlink/${name}.png?v=1.1.0`;
    })));

    let save = Save.load(), run = null, chain = [], anim = null, paused = false, dragging = false;
    let cursor = [N - 1, 0], keys = false, clock = 0, last = 0, pops = [], sparks = [], booms = [], mood = null, shake = 0;
    const chosen = () => WITCHES.find(w => w.id === save.witch && Save.unlocked(save, w)) || WITCHES[0];

    // ── 화면 크기: 정수 배율 ──
    function resize() {
        const wide = Math.min(document.documentElement.clientWidth, 720);
        const tall = window.innerHeight - 180;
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
    const icon = (row, extra = '') => `<i class="spr tile ${extra}" style="--row:${row}" aria-hidden="true"></i>`;

    function titlePanel() {
        $('hud').hidden = true;
        $('skill').hidden = true;
        say('');
        const me = chosen();
        const cards = WITCHES.map(w => {
            const open = Save.unlocked(save, w);
            return `<button type="button" class="pix card" data-witch="${w.id}" aria-pressed="${w === me}" ${open ? '' : 'disabled'}><i class="spr witch small${open ? '' : ' locked'}" style="--w:${w.row}" aria-hidden="true"></i><b>${open ? w.name : '???'}</b></button>`;
        }).join('');
        const locks = WITCHES.filter(w => !Save.unlocked(save, w)).map(w => `🔒 ${w.name}: ${w.unlock.text} (${Math.min(save[w.unlock.key], w.unlock.need)}/${w.unlock.need})`).join('<br>');
        show(`<h1>한붓 마녀</h1>
            <div class="cards" role="group" aria-label="마녀 고르기">${cards}</div>
            <p class="trait"><b>${me.name}</b> · ${me.trait}<br>기술 <b>${me.skill}</b>: ${me.desc}</p>
            ${locks ? `<p class="hint">${locks}</p>` : ''}
            <ol>
              <li>같은 조각 <b>3개 이상 이어 긋기</b> (대각선 가능)</li>
              <li>${icon(0, 'mini')}${icon(4, 'mini')} <b>별과 괴물</b>은 함께 이어 공격</li>
              <li>${icon(1, 'mini')} 회복 ${icon(2, 'mini')} 방어 ${icon(3, 'mini')} 모으면 강화</li>
              <li>깨어난 괴물은 매 턴 공격! <b>z</b> 는 자는 중</li>
              <li><b>6칸 이상</b> 이으면 큰 보너스와 ${icon(13, 'mini')} <b>별폭죽</b> 생성</li>
              <li>조각을 없애 기술을 채우세요 (<b>Q</b>)</li>
            </ol>
            <p class="best">${save.bestTurn ? `최고 ${save.bestScore}점 · ${save.bestTurn}턴${save.bestChain > 2 ? ` · 최장 ${save.bestChain}칸` : ''}` : '아직 기록이 없어요'}</p>
            <button type="button" class="pix primary" data-act="start">청소 시작</button>
            <p class="hint">키보드: 방향키 이동 · Space 잇기 · Enter 발동 · Esc 취소</p>`);
    }
    function upgradePanel() {
        show(`<h2>마법 레벨 ${run.level}!</h2><p>강화를 하나 고르세요.</p>
            ${run.offer.map((id, i) => { const u = UPGRADES.find(x => x.id === id); return `<button type="button" class="pix choice" data-up="${id}"><b>${i + 1}. ${u.name}</b><span>${u.desc}${run.upgrades[id] ? ` (보유 ${run.upgrades[id]})` : ''}</span></button>`; }).join('')}`);
    }
    function overPanel(isBest) {
        const fresh = WITCHES.filter(w => locked.includes(w.id) && Save.unlocked(save, w));
        show(`<h2>마녀가 쓰러졌다…</h2><p class="hero"><i class="spr witch hurt" style="--w:${chosen().row}" aria-hidden="true"></i></p>
            ${fresh.map(w => `<p class="unlock">새 마녀 <b>${w.name}</b> 합류!</p>`).join('')}
            <p>${run.turn}턴 · 괴물 ${run.kills}마리 · 대장 ${run.bossKills}마리</p>
            <p class="total">점수 <b>${run.score}</b></p>
            <p class="best">${isBest ? '새 최고 기록!' : `최고 ${save.bestScore}점`}</p>
            <button type="button" class="pix primary" data-act="start">다시 하기</button>
            <button type="button" class="pix" data-act="title">처음 화면</button>`);
    }

    // ── 진행 ──
    function hud() {
        if (!run) return;
        $('hp').textContent = `${run.hp}/${run.maxHp}`;
        $('hpbar').style.width = `${Math.round(run.hp / run.maxHp * 100)}%`;
        $('armor').textContent = run.armor;
        $('gems').textContent = `${run.gems}/${run.gemNeed}`;
        $('turn').textContent = `${run.turn}턴`;
        const me = WITCHES.find(w => w.id === run.witch), ready = Rules.canCast(run);
        $('skill').classList.toggle('ready', ready);
        $('skill').setAttribute('aria-disabled', String(!ready));
        $('charge').style.width = `${Math.round(run.charge / run.chargeNeed * 100)}%`;
        $('skillname').textContent = `${me.skill} ${ready ? '쓰기!' : `${run.charge}/${run.chargeNeed}`}`;
    }
    let locked = [];
    function start() {
        run = Rules.create(undefined, chosen().id);
        locked = WITCHES.filter(w => !Save.unlocked(save, w)).map(w => w.id);
        $('skill').hidden = false;
        booms = [];
        chain = []; anim = null; pops = []; sparks = []; mood = null; paused = false; keys = false;
        cursor = [N - 1, 0];
        hide();
        $('hud').hidden = false;
        hud();
        say('같은 조각 3개 이상을 이어 보세요');
        canvas.focus({ preventScroll: true });
    }
    const busy = () => !run || run.over || run.offer || paused || anim;

    function describe() {
        const p = Rules.preview(run, chain);
        if (!p) return;
        const short = p.n < RULES.minChain ? ` (${RULES.minChain}칸부터)` : '';
        const head = `${p.n}칸${p.big ? ' 큰 연결!' : ''} · `;
        const body = p.group === 'attack' ? `공격력 ${p.value}, ${p.kills}마리 퇴치${p.area.length ? ' · 폭발!' : ''}` : p.group === 'potion' ? `체력 +${p.value}`
            : p.group === 'shield' ? `방어 +${p.value}` : `보석 +${p.value}`;
        say(head + body + short + (p.n >= RULES.bombChain ? ' · 별폭죽' : ''));
    }
    function add(cell) {
        if (chain.length > 1) {
            const back = chain[chain.length - 2];
            if (back[0] === cell[0] && back[1] === cell[1]) { chain.pop(); Sound.play('link', chain.length); describe(); return true; }
        }
        if (!Rules.canExtend(run, chain, cell)) return false;
        chain.push(cell);
        Sound.play('link', chain.length);
        describe();
        return true;
    }
    function cancel() { chain = []; dragging = false; if (run && !run.over) say('취소했어요'); }
    function fire() {
        if (busy()) return;
        if (chain.length < RULES.minChain) { cancel(); say(`${RULES.minChain}칸 이상 이어야 해요`); return; }
        const len = chain.length;
        const hpBefore = run.hp;
        const out = Rules.play(run, chain);
        chain = [];
        if (!out) return;
        save.bestChain = Math.max(save.bestChain, len);
        const g = out.info.group;
        Sound.play(g);
        animate(out, g === 'attack' ? { pose: 'cast', until: clock + 0.45 } : { pose: 'happy', until: clock + 0.6 }, hpBefore);
        if (g === 'potion') pops.push({ x: 28, y: 30, text: `+${out.info.value}`, color: '#9ce07a', t: 0 });
        if (g === 'shield') pops.push({ x: 28, y: 30, text: `+${out.info.value}`, color: '#8cbcf6', t: 0 });
        const notes = [];
        if (out.damage) notes.push(`괴물의 반격 -${out.damage}`);
        if (out.blocked) notes.push(`방패가 ${out.blocked} 막음`);
        if (out.skill) notes.push({ toad: '두꺼비가 물약을 삼켰어요!', octo: '문어가 별을 숨겼어요!', queen: '여왕이 유령을 불렀어요!' }[out.skill.id]);
        if (out.loot) notes.push(`미믹의 보석 +${out.loot}`);
        if (out.bossDead) notes.push('대장을 쫓아냈어요!');
        if (out.boss === 'spawn') { const b = Rules.findBoss(run).tile; const info = BOSSES[b.boss.index]; notes.push(`${info.name} 등장! ${info.skill}`); Sound.play('boss'); }
        if (notes.length) say(notes.join(' · '));
        else describeDone(out);
        hud();
    }
    /* 사라진 조각·폭발·떨어지는 조각의 연출을 시작한다 */
    function animate(out, pose, hpBefore) {
        save.bossKills += out.bossDead ? 1 : 0;
        mood = pose;
        for (const h of out.hits) pops.push({ x: h.c * CELL + 15, y: TOP + h.r * CELL + 8, text: `-${h.dmg}`, color: '#fff3a0', t: 0 });
        for (const { r, c, tile } of out.removed) burst(c * CELL + 15, TOP + r * CELL + 15, tile.type === 'potion' ? '#ff8d7a' : tile.type === 'gem' ? '#9ce07a' : tile.type === 'shield' ? '#8cbcf6' : '#fff0a0');
        for (const [r, c] of out.blasts) booms.push({ x: c * CELL + 15, y: TOP + r * CELL + 15, t: 0 });
        if (out.blasts.length) { Sound.play('bomb'); shake = 0.25; }
        anim = {
            t: 0, out, hurt: false, hpBefore,
            moves: new Map(out.moves.map(m => [m.id, m])),
            attackers: new Set(out.attackers.map(a => a.id))
        };
    }
    function useSkill() {
        if (busy()) return;
        if (!Rules.canCast(run)) { say('조각을 더 없애면 기술이 차요'); return; }
        chain = []; dragging = false;
        const me = WITCHES.find(w => w.id === run.witch);
        const out = Rules.cast(run);
        Sound.play('cast');
        animate(out, { pose: 'cast', until: clock + 0.6 }, run.hp);
        if (me.id === 'ruru') for (let c = 0; c < N; c++) booms.push({ x: c * CELL + 15, y: TOP + (N - 1) * CELL + 15, t: -c * 0.03 });
        if (me.id === 'soda') for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) if (run.board[r][c].type === 'foe') pops.push({ x: c * CELL + 15, y: TOP + r * CELL + 12, text: 'z', color: '#c8e6ff', t: 0 });
        for (const [r, c] of out.changed || []) booms.push({ x: c * CELL + 15, y: TOP + r * CELL + 15, t: 0 });
        say(`${me.skill}!${out.bossDead ? ' 대장을 쫓아냈어요!' : ''}`);
        hud();
        canvas.focus({ preventScroll: true });
    }
    function describeDone(out) {
        const p = out.info;
        say(p.group === 'attack' ? (out.hits.some(h => h.dead) ? '퇴치!' : out.hits.length ? '조금 더 세게!' : '별을 흩뿌렸어요') : p.group === 'potion' ? '체력 회복' : p.group === 'shield' ? '방패를 챙겼어요' : `보석 +${p.value}`);
    }
    function finish() {
        anim = null;
        if (run.over) {
            const isBest = Save.record(save, run);
            Save.store(save);
            Sound.play('over');
            say('');
            overPanel(isBest);
            return;
        }
        Save.store(save);
        if (run.offer) { Sound.play('level'); upgradePanel(); }
    }
    function setPaused(on) {
        chain = []; dragging = false;
        if (!run || run.over || run.offer || on === paused) return;
        paused = on;
        if (on) show('<h2>잠시 멈춤</h2><button type="button" class="pix primary" data-act="resume">이어 하기</button><button type="button" class="pix" data-act="title">처음 화면</button>');
        else { hide(); canvas.focus({ preventScroll: true }); }
    }
    function quit() {
        if (run) { Save.record(save, run); Save.store(save); }
        run = null; paused = false; anim = null; chain = []; pops = []; sparks = []; booms = [];
        titlePanel();
    }

    // ── 입력 ──
    function locate(e) {
        const b = canvas.getBoundingClientRect();
        const x = (e.clientX - b.left) * W / b.width, y = (e.clientY - b.top) * H / b.height - TOP;
        if (x < 0 || y < 0 || x >= W || y >= N * CELL) return null;
        const c = Math.floor(x / CELL), r = Math.floor(y / CELL);
        return { cell: [r, c], near: Math.hypot(x - c * CELL - 15, y - r * CELL - 15) < 13 };
    }
    canvas.addEventListener('pointerdown', e => {
        Sound.unlock();
        if (busy() || !e.isPrimary) return;
        const at = locate(e);
        if (!at) return;
        e.preventDefault();
        canvas.setPointerCapture(e.pointerId);
        dragging = true; keys = false; chain = [];
        add(at.cell);
    });
    canvas.addEventListener('pointermove', e => {
        if (!dragging || busy() || !e.isPrimary) return;
        const at = locate(e);
        // 대각선으로 그을 때 옆 칸을 스치지 않도록 칸 가운데에서만 잇는다
        if (at && at.near) add(at.cell);
    });
    canvas.addEventListener('pointerup', e => {
        if (!dragging || !e.isPrimary) return;
        dragging = false;
        if (chain.length === 1) { chain = []; say(''); return; }
        fire();
    });
    canvas.addEventListener('pointercancel', () => cancel());
    window.addEventListener('keydown', e => {
        if (e.repeat && (e.code === 'Space' || e.code === 'Enter')) return;
        Sound.unlock();
        if (run && run.offer && !anim && /^(Digit|Numpad)[123]$/.test(e.code)) { pickUpgrade(run.offer[Number(e.code.slice(-1)) - 1]); return; }
        if (e.code === 'Escape') {
            if (paused) setPaused(false);
            else if (chain.length) cancel();
            else setPaused(true);
            return;
        }
        if (e.target.closest && e.target.closest('button, a')) return;
        if (busy()) return;
        if (e.code === 'KeyQ') { useSkill(); return; }
        const step = { ArrowUp: [-1, 0], ArrowDown: [1, 0], ArrowLeft: [0, -1], ArrowRight: [0, 1] }[e.code];
        if (step) {
            e.preventDefault();
            keys = true;
            cursor = [(cursor[0] + step[0] + N) % N, (cursor[1] + step[1] + N) % N];
        } else if (e.code === 'Space') {
            e.preventDefault();
            keys = true;
            const i = chain.findIndex(p => p[0] === cursor[0] && p[1] === cursor[1]);
            if (i >= 0) { chain.length = i; describe(); if (!i) say('취소했어요'); }
            else if (!add(cursor.slice())) say('바로 옆의 같은 무리만 이을 수 있어요');
        } else if (e.code === 'Enter') { e.preventDefault(); fire(); }
        else if (e.code === 'Backspace') { e.preventDefault(); chain.pop(); describe(); }
    });
    function pickUpgrade(id) {
        if (!Rules.choose(run, id)) return;
        hide(); hud();
        say(`${UPGRADES.find(u => u.id === id).name} 획득`);
        canvas.focus({ preventScroll: true });
    }
    panel.addEventListener('click', e => {
        const b = e.target.closest('button');
        if (!b) return;
        Sound.unlock();
        if (b.dataset.witch) {
            save.witch = b.dataset.witch;
            Save.store(save);
            titlePanel();
            panel.querySelector(`[data-witch="${save.witch}"]`).focus({ preventScroll: true });
        }
        else if (b.dataset.up) pickUpgrade(b.dataset.up);
        else if (b.dataset.act === 'start') start();
        else if (b.dataset.act === 'resume') setPaused(false);
        else if (b.dataset.act === 'title') quit();
    });
    $('skill').addEventListener('click', () => { Sound.unlock(); useSkill(); });
    $('pause').addEventListener('click', () => setPaused(!paused));
    document.addEventListener('visibilitychange', () => { if (document.hidden) setPaused(true); });
    window.addEventListener('blur', () => cancel());

    // ── 그리기 ──
    // 3x5 도트 숫자 (글꼴을 확대하면 흐려지므로 직접 찍는다)
    const GLYPH = { 0: '111101101101111', 1: '010110010010111', 2: '111001111100111', 3: '111001111001111', 4: '101101111001001', 5: '111100111001111', 6: '111100111101111', 7: '111001010010010', 8: '111101111101111', 9: '111101111001111', '-': '000000111000000', '+': '000010111010000', z: '111001010100111' };
    function digits(text, x, y, color) {
        const s = String(text);
        const paint = (dx, dy, col) => {
            ctx.fillStyle = col;
            [...s].forEach((ch, i) => {
                const g = GLYPH[ch];
                if (g) for (let k = 0; k < 15; k++) if (g[k] === '1') ctx.fillRect(x + i * 4 + k % 3 + dx, y + Math.floor(k / 3) + dy, 1, 1);
            });
        };
        for (const [dx, dy] of [[-1, 0], [1, 0], [0, -1], [0, 1], [1, 1], [-1, -1], [1, -1], [-1, 1]]) paint(dx, dy, '#1d1526');
        paint(0, 0, color);
    }
    function burst(x, y, color) {
        if (calm) return;
        for (let i = 0; i < 6; i++) {
            const a = Math.random() * Math.PI * 2, v = 25 + Math.random() * 45;
            sparks.push({ x, y, vx: Math.cos(a) * v, vy: Math.sin(a) * v - 20, t: 0, color });
        }
    }
    function line(a, b, color, size) {
        const x0 = a[1] * CELL + 15, y0 = TOP + a[0] * CELL + 15, x1 = b[1] * CELL + 15, y1 = TOP + b[0] * CELL + 15;
        const steps = Math.max(Math.abs(x1 - x0), Math.abs(y1 - y0));
        ctx.fillStyle = color;
        for (let i = 0; i <= steps; i++) ctx.fillRect(Math.round(x0 + (x1 - x0) * i / steps) - (size >> 1), Math.round(y0 + (y1 - y0) * i / steps) - (size >> 1), size, size);
    }
    function corners(r, c, color) {
        const x = c * CELL, y = TOP + r * CELL;
        ctx.fillStyle = color;
        for (const [px, py, sx, sy] of [[x, y, 1, 1], [x + 29, y, -1, 1], [x, y + 29, 1, -1], [x + 29, y + 29, -1, -1]]) {
            ctx.fillRect(Math.min(px, px + sx * 7), Math.min(py, py + sy), 8, 2);
            ctx.fillRect(Math.min(px, px + sx), Math.min(py, py + sy * 7), 2, 8);
        }
    }
    function cross(r, c) {
        ctx.fillStyle = '#ff4a5a';
        for (let k = 0; k < 7; k++) { ctx.fillRect(c * CELL + 20 + k, TOP + r * CELL + 3 + k, 2, 1); ctx.fillRect(c * CELL + 26 - k, TOP + r * CELL + 3 + k, 2, 1); }
    }
    /* 도트 폭발: 8방향으로 퍼지는 마름모 */
    function drawBoom(b) {
        if (b.t < 0) return;
        const k = b.t / 0.35, far = Math.round(4 + k * 20), size = Math.max(1, Math.round(6 * (1 - k)));
        for (let i = 0; i < 8; i++) {
            const a = i * Math.PI / 4, x = Math.round(b.x + Math.cos(a) * far), y = Math.round(b.y + Math.sin(a) * far);
            ctx.fillStyle = '#1d1526'; ctx.fillRect(x - (size >> 1) - 1, y - (size >> 1) - 1, size + 2, size + 2);
            ctx.fillStyle = i % 2 ? '#ff9a3c' : '#fff3a0'; ctx.fillRect(x - (size >> 1), y - (size >> 1), size, size);
        }
    }
    const tileRow = t => t.type !== 'foe' ? TILES[t.type].row : t.boss ? BOSSES[t.boss.index].row : FOES[t.foe].row;
    function drawTile(t, x, y, frame) {
        ctx.drawImage(img.tiles, frame * 28, tileRow(t) * 28, 28, 28, x + 1, y + 1, 28, 28);
        if (t.type !== 'foe') return;
        digits(t.hp, x + 29 - String(t.hp).length * 4, y + 23, '#ffffff');
        if (t.fresh) digits('z', x + 2, y + 2 + frame, '#c8e6ff');
        else digits(t.atk, x + 2, y + 23, '#ff8d7a');
    }
    function drawBoard() {
        const frame = Math.floor(clock * 2.5) % 2;
        // 연출 중 사라지는 조각
        if (anim && anim.t < T_POP) {
            for (const { r, c, tile } of anim.out.removed) {
                if (Math.floor(anim.t * 30) % 2) continue;
                const lift = Math.round(anim.t * 30);
                ctx.drawImage(img.tiles, 0, tileRow(tile) * 28, 28, 28, c * CELL + 1, TOP + r * CELL + 1 - lift, 28, 28);
            }
        }
        const gone = anim && anim.t < T_POP;
        ctx.save();
        ctx.beginPath();
        ctx.rect(0, TOP, W, H - TOP);
        ctx.clip();
        for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) {
            const t = run.board[r][c];
            let row = r, lunge = 0;
            const move = anim && anim.moves.get(t.id);
            if (gone) {
                // 터지는 동안에는 남은 조각을 원래 자리에, 새 조각은 숨긴다
                if (move && move.from < 0) continue;
                if (move) row = move.from;
            } else if (anim) {
                const k = Math.min(1, (anim.t - T_POP) / T_FALL);
                if (move) row = move.from + (move.to - move.from) * k * k;
                const h = anim.t - T_POP - T_FALL;
                if (h > 0 && anim.attackers.has(t.id)) lunge = Math.round(Math.sin(Math.min(1, h / T_HIT) * Math.PI) * 6);
            }
            drawTile(t, c * CELL, Math.round(TOP + row * CELL) - lunge, (frame + r + c) % 2);
        }
        ctx.restore();
        for (let i = 1; i < chain.length; i++) line(chain[i - 1], chain[i], '#1d1526', 6);
        for (let i = 1; i < chain.length; i++) line(chain[i - 1], chain[i], chain.length >= RULES.bigChain ? '#ff8d7a' : '#fff3a0', 2);
        if (chain.length) {
            const power = Rules.preview(run, chain);
            for (const [r, c] of power.area || []) {
                corners(r, c, '#ff9a3c');
                const t = run.board[r][c];
                if (t.type === 'foe' && power.value - (t.boss ? BOSSES[t.boss.index].armor : 0) >= t.hp) cross(r, c);
            }
            for (const [r, c] of chain) {
                corners(r, c, chain.length >= RULES.minChain ? '#fff3a0' : '#c8e6ff');
                const t = run.board[r][c];
                // 이번 공격으로 쓰러질 괴물에는 X 표시
                if (t.type === 'foe' && power.value - (t.boss ? BOSSES[t.boss.index].armor : 0) >= t.hp) {
                    cross(r, c);
                }
            }
        }
        if (keys && !anim && !run.over && !run.offer) corners(cursor[0], cursor[1], Math.floor(clock * 4) % 2 ? '#ffffff' : '#6fd8c8');
    }
    function drawScene() {
        const POSES = { idle0: 0, idle1: 1, cast: 2, hurt: 3, happy0: 4, happy1: 5 };
        const beat = Math.floor(clock * 2) % 2;
        let pose = `idle${beat}`;
        if (mood && clock < mood.until) pose = mood.pose === 'happy' ? `happy${Math.floor(clock * 8) % 2}` : mood.pose;
        if (run && run.over) pose = 'hurt';
        const me = run ? WITCHES.find(w => w.id === run.witch) : chosen();
        ctx.drawImage(img.witch, POSES[pose] * 32, me.row * 32, 32, 32, 12, 30, 32, 32);
        if (!run) return;
        const at = Rules.findBoss(run);
        if (at) {
            const b = BOSSES[at.tile.boss.index];
            ctx.drawImage(img.bosses, beat * 48, b.sheet * 48, 48, 48, 120, 16, 48, 48);
            ctx.fillStyle = '#1d1526'; ctx.fillRect(119, 8, 50, 7);
            ctx.fillStyle = '#661b32'; ctx.fillRect(120, 9, 48, 5);
            ctx.fillStyle = '#ee4a58'; ctx.fillRect(120, 9, Math.max(1, Math.round(48 * at.tile.hp / at.tile.maxHp)), 5);
            digits(at.tile.hp, 108 - String(at.tile.hp).length * 2, 9, '#ffffff');
        } else {
            // 다음 대장까지 남은 턴: 오른쪽에 모래시계 점
            const left = Math.max(0, run.nextBoss - run.turn);
            digits(left, 160, 48, left <= 3 ? '#ff8d7a' : '#c8e6ff');
            ctx.drawImage(img.tiles, 0, BOSSES[run.bossCount % BOSSES.length].row * 28, 28, 28, 128, 34, 28, 28);
        }
    }
    function draw() {
        ctx.imageSmoothingEnabled = false;
        ctx.save();
        if (shake > 0 && !calm) ctx.translate(Math.round(Math.sin(clock * 90) * 2), 0);
        ctx.drawImage(img.bg, 0, 0);
        drawScene();
        if (run) drawBoard();
        else {
            // 시작 화면 뒤의 장식
            for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) ctx.drawImage(img.tiles, 0, ((r * 3 + c * 5) % 8) * 28, 28, 28, c * CELL + 1, TOP + r * CELL + 1, 28, 28);
        }
        for (const s of sparks) { ctx.fillStyle = s.color; ctx.fillRect(Math.round(s.x), Math.round(s.y), 2, 2); }
        if (!calm) booms.forEach(drawBoom);
        for (const p of pops) digits(p.text, Math.round(p.x - p.text.length * 2), Math.round(p.y - p.t * 16), p.color);
        ctx.restore();
    }
    function loop(now) {
        const dt = Math.min(0.05, (now - last) / 1000 || 0);
        last = now;
        if (!paused) {
            clock += dt;
            shake = Math.max(0, shake - dt);
            for (const p of pops) p.t += dt;
            pops = pops.filter(p => p.t < 0.8);
            for (const b of booms) b.t += dt;
            booms = booms.filter(b => b.t < 0.35);
            for (const s of sparks) { s.t += dt; s.x += s.vx * dt; s.y += s.vy * dt; s.vy += 120 * dt; }
            sparks = sparks.filter(s => s.t < 0.45);
            if (anim) {
                anim.t += dt;
                const attacking = anim.attackers.size > 0;
                if (attacking && !anim.hurt && anim.t >= T_POP + T_FALL + T_HIT / 2) {
                    anim.hurt = true;
                    if (anim.out.damage) {
                        Sound.play('hurt'); shake = 0.25;
                        mood = { pose: 'hurt', until: clock + 0.5 };
                        pops.push({ x: 28, y: 30, text: `-${anim.out.damage}`, color: '#ff8d7a', t: 0 });
                    }
                }
                if (anim.t >= T_POP + T_FALL + (attacking ? T_HIT : 0)) finish();
            }
        }
        draw();
        requestAnimationFrame(loop);
    }
    window.addEventListener('resize', resize);
    resize();
    titlePanel();
    ready.then(() => requestAnimationFrame(loop), () => say('그림을 불러오지 못했어요. 새로고침해 주세요.'));
})();
