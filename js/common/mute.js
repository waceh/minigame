/* 모든 게임 공용 소리 끄기 버튼.
 * 설정은 localStorage 'minigame.muted'에 저장하고(같은 출처라 iframe 안 Godot 게임도 읽음),
 * 페이지 안 다른 스크립트에는 'minigame-mute' 이벤트로 알린다.
 * 버튼 위치: [data-mute-slot] 요소가 있으면 그 안, 없으면 <header> 끝, 그것도 없으면 화면 고정 위치
 * (<script data-mute-style="..."> 로 고정 위치 CSS를 바꿀 수 있다). */
(function () {
    'use strict';
    const KEY = 'minigame.muted';
    const read = () => { try { return localStorage.getItem(KEY) === '1'; } catch { return false; } };
    const script = document.currentScript;
    let muted = read();
    const button = document.createElement('button');
    button.type = 'button';
    button.className = 'minigame-mute';
    function sync() {
        button.textContent = muted ? '🔇 소리 꺼짐' : '🔊 소리 켜짐';
        button.setAttribute('aria-pressed', String(muted));
        button.setAttribute('aria-label', muted ? '소리 켜기' : '소리 끄기');
    }
    function set(on) {
        muted = on;
        try { localStorage.setItem(KEY, on ? '1' : '0'); } catch {}
        sync();
        window.dispatchEvent(new CustomEvent('minigame-mute', { detail: { muted } }));
    }
    button.addEventListener('click', () => {
        set(!muted);
        // 게임 화면으로 키보드 포커스를 돌려준다
        const frame = document.querySelector('iframe');
        if (frame) frame.focus(); else document.querySelector('canvas')?.focus();
    });
    window.addEventListener('storage', e => { if (e.key === KEY) { muted = read(); sync(); window.dispatchEvent(new CustomEvent('minigame-mute', { detail: { muted } })); } });
    sync();
    function mount() {
        const slot = document.querySelector('[data-mute-slot]');
        const header = document.querySelector('body > header, main > header');
        if (slot) slot.append(button);
        else if (header) {
            // 마지막 버튼(전체 화면 등)과 한 묶음으로 오른쪽에 둔다
            const last = header.lastElementChild, group = document.createElement('span');
            group.className = 'minigame-mute-group';
            if (last && last.tagName === 'BUTTON') { header.insertBefore(group, last); group.append(button, last); }
            else { header.append(group); group.append(button); }
        }
        else {
            button.classList.add('floating');
            if (script && script.dataset.muteStyle) button.setAttribute('style', script.dataset.muteStyle);
            document.body.append(button);
        }
    }
    const css = document.createElement('style');
    css.textContent = '.minigame-mute{font:12px system-ui,sans-serif;cursor:pointer;border-radius:8px;padding:4px 10px;min-height:28px;color:#e8eef8;background:rgba(12,20,34,.72);border:1px solid rgba(255,255,255,.28);white-space:nowrap}' +
        '.minigame-mute:hover{background:rgba(40,55,80,.85)}.minigame-mute-group{display:inline-flex;align-items:center;gap:8px}' +
        '.minigame-mute.floating{position:fixed;z-index:30;left:12px;bottom:12px}';
    document.head.append(css);
    if (document.body) mount(); else document.addEventListener('DOMContentLoaded', mount);
    window.MinigameMute = { isMuted: () => muted, set };
})();
