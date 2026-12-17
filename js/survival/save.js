// 브라우저 저장: 금화, 상점 강화, 해금, 업적, 기록, 설정
import { ACHIEVEMENTS, CHARACTERS } from './data.js';

const KEY = 'lanternkeeper.save.v2';
const OLD_KEY = 'lanternkeeper.save.v1';

const DEFAULT = {
    gold: 0,
    shop: {},
    cleared: 0,
    hardClear: false,
    clearedWith: {},
    seenIntro: false,
    totalKills: 0,
    bestKills: 0,
    bestLevel: 0,
    endlessBest: 0,
    totalGold: 0,
    totalChests: 0,
    evolutions: 0,
    evolvedSet: {},
    kills: {},            // 적 종류별 누적 처치 (도감)
    seenWeapons: {},
    seenPassives: {},
    achievements: {},
    stageBest: {},
    runs: 0,
    newHeroes: {},        // 새로 해금돼 아직 확인하지 않은 등불지기
    knownHeroes: { ria: true, baron: true },
    settings: { music: 0.5, sfx: 0.7, damageNumbers: true, shake: true, flashes: true, difficulty: 'normal', lastHero: 'ria', lastStage: 1 }
};

export let save = load();

function load() {
    try {
        const raw = JSON.parse(localStorage.getItem(KEY) || 'null');
        if (raw) {
            const merged = { ...structuredClone(DEFAULT), ...raw };
            merged.settings = { ...DEFAULT.settings, ...(raw.settings || {}) };
            return merged;
        }
        // 예전 판의 금화·진행을 이어받는다
        const old = JSON.parse(localStorage.getItem(OLD_KEY) || 'null');
        const s = structuredClone(DEFAULT);
        if (old) {
            for (const k of ['gold', 'cleared', 'hardClear', 'seenIntro', 'totalKills', 'bestKills', 'bestLevel', 'endlessBest', 'totalGold', 'evolutions', 'runs']) {
                if (old[k] !== undefined) s[k] = old[k];
            }
            s.shop = old.shop || {};
            s.settings = { ...s.settings, music: old.settings?.music ?? 0.5, sfx: old.settings?.sfx ?? 0.7 };
        }
        return s;
    } catch {
        return structuredClone(DEFAULT);
    }
}

export function persist() {
    try { localStorage.setItem(KEY, JSON.stringify(save)); } catch { /* 저장 공간이 없으면 넘어간다 */ }
}

export function resetSave() {
    save = structuredClone(DEFAULT);
    persist();
    return save;
}

export function shopLevel(id) { return save.shop[id] || 0; }

// 새로 달성한 업적 목록. 금화 보상은 바로 준다
export function checkAchievements() {
    const fresh = [];
    for (const a of ACHIEVEMENTS) {
        if (!save.achievements[a.id] && a.check(save)) {
            save.achievements[a.id] = Date.now();
            if (a.reward?.gold) save.gold += a.reward.gold;
            fresh.push(a);
        }
    }
    // 새로 해금된 등불지기는 고르는 화면에서 NEW 표시
    let changed = fresh.length > 0;
    for (const c of CHARACTERS) {
        if (isUnlocked(c) && !save.knownHeroes[c.id]) {
            save.knownHeroes[c.id] = true;
            if (c.unlock) save.newHeroes[c.id] = true;
            changed = true;
        }
    }
    if (changed) persist();
    return fresh;
}

export function isUnlocked(character) {
    const u = character.unlock;
    if (!u) return true;
    if (u.kind === 'clear') return save.cleared >= u.n;
    if (u.kind === 'kills') return save.totalKills >= u.n;
    return false;
}

export function weaponUnlocked(id, base) {
    if (base.includes(id)) return true;
    return ACHIEVEMENTS.some(a => a.reward?.weapon === id && save.achievements[a.id]);
}
