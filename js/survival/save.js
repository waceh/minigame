// 브라우저 저장: 금화, 상점 강화, 해금, 업적, 기록, 설정
import { ACHIEVEMENTS } from './data.js';

const KEY = 'lanternkeeper.save.v1';

const DEFAULT = {
    gold: 0,
    shop: {},
    cleared: 0,          // 클리어한 가장 높은 장
    hardClear: false,
    seenIntro: false,
    totalKills: 0,
    bestKills: 0,
    bestLevel: 0,
    endlessBest: 0,
    totalGold: 0,
    evolutions: 0,
    evolvedSet: {},
    seenEnemies: {},
    seenWeapons: {},
    achievements: {},
    stageBest: {},       // 장별 최고 점수
    runs: 0,
    settings: { music: 0.5, sfx: 0.7, damageNumbers: true, shake: true, difficulty: 'normal' }
};

export let save = load();

function load() {
    try {
        const raw = JSON.parse(localStorage.getItem(KEY) || 'null');
        if (!raw) return structuredClone(DEFAULT);
        const merged = { ...structuredClone(DEFAULT), ...raw };
        merged.settings = { ...DEFAULT.settings, ...(raw.settings || {}) };
        return merged;
    } catch {
        return structuredClone(DEFAULT);
    }
}

export function persist() {
    try { localStorage.setItem(KEY, JSON.stringify(save)); } catch { /* 저장 공간 부족 시 무시 */ }
}

export function resetSave() {
    save = structuredClone(DEFAULT);
    persist();
    return save;
}

export function shopLevel(id) { return save.shop[id] || 0; }

// 새로 달성한 업적 목록을 반환
export function checkAchievements() {
    const fresh = [];
    for (const a of ACHIEVEMENTS) {
        if (!save.achievements[a.id] && a.check(save)) {
            save.achievements[a.id] = Date.now();
            fresh.push(a);
        }
    }
    if (fresh.length) persist();
    return fresh;
}

export function isUnlocked(character) {
    if (!character.unlock) return true;
    if (character.unlock.type === 'clear') return save.cleared >= character.unlock.stage;
    return false;
}
