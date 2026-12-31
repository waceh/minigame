/* 조각·괴물·대장·강화 수치. row 는 img/witchlink/tiles.png 의 줄 번호(scripts/witchlink_art.py). */
(function (root) {
    'use strict';
    const TILES = {
        star: { name: '별 지팡이', row: 0, group: 'attack' },
        potion: { name: '물약', row: 1, group: 'potion' },
        shield: { name: '방패', row: 2, group: 'shield' },
        gem: { name: '보석', row: 3, group: 'gem' },
        bomb: { name: '별폭죽', row: 13, group: 'attack' },
        foe: { name: '괴물', group: 'attack' }
    };
    // from: 나오기 시작하는 턴
    const FOES = {
        slime: { name: '젤리', row: 4, hp: 2, atk: 1, from: 0, weight: 6 },
        bat: { name: '박쥐', row: 5, hp: 1, atk: 2, from: 8, weight: 3 },
        shroom: { name: '골난 버섯', row: 6, hp: 5, atk: 1, from: 18, weight: 3 },
        ghost: { name: '유령', row: 7, hp: 3, atk: 2, from: 30, weight: 2, pierce: true },
        // loot: 쫓아내면 바로 얻는 보석
        mimic: { name: '미믹 상자', row: 11, hp: 4, atk: 2, from: 22, weight: 1.5, loot: 4 }
    };
    // every: 몇 턴마다 재주를 부리는지
    const BOSSES = [
        { id: 'toad', name: '두꺼비 대왕', row: 8, sheet: 0, hp: 14, atk: 3, armor: 0, every: 3, skill: '물약을 삼켜 젤리를 뱉어요' },
        { id: 'pumpkin', name: '호박 기사', row: 9, sheet: 1, hp: 18, atk: 4, armor: 2, every: 0, skill: '갑옷: 받는 피해 -2' },
        { id: 'octo', name: '먹물 문어', row: 10, sheet: 2, hp: 30, atk: 4, armor: 0, every: 3, skill: '별 지팡이를 먹물로 숨겨요' },
        { id: 'queen', name: '등불 여왕', row: 12, sheet: 3, hp: 36, atk: 5, armor: 1, every: 3, skill: '갑옷 -1, 방패를 유령으로 바꿔요' }
    ];
    const UPGRADES = [
        { id: 'star', name: '벼린 별', desc: '별 하나의 힘 +1' },
        { id: 'base', name: '주문 공부', desc: '기본 공격력 +1' },
        { id: 'hat', name: '튼튼한 모자', desc: '최대 체력 +10, 체력 15 회복' },
        { id: 'brew', name: '진한 물약', desc: '물약 하나의 회복 +1' },
        { id: 'cloak', name: '두꺼운 망토', desc: '방패 하나의 방어 +1, 방어 한도 +5' },
        { id: 'loupe', name: '보석 돋보기', desc: '보석 하나가 +0.5개 더' }
    ];
    /* row 는 img/witchlink/witch.png 의 줄. unlock 은 저장 기록(key)이 need 이상이면 열린다. */
    const WITCHES = [
        { id: 'ruru', name: '루루', row: 0, trait: '고른 실력', stats: {},
          skill: '빗자루 쓸기', desc: '맨 아랫줄을 쓸어 공격하고 조각을 모두 챙겨요', need: 24, unlock: null },
        { id: 'soda', name: '소다', row: 1, trait: '체력 34 · 방어 4로 시작 · 방어 한도 14', stats: { hp: 34, armor: 4, armorMax: 14 },
          skill: '자장가', desc: '모든 괴물을 재우고 방어 +4', need: 28, unlock: { key: 'bestTurn', need: 25, text: '한 판에서 25턴 버티기' } },
        { id: 'bami', name: '밤이', row: 2, trait: '체력 22 · 기본 공격 2', stats: { hp: 22, baseAtk: 2 },
          skill: '별비', desc: '조각 3개를 별로, 1개를 별폭죽으로 바꿔요', need: 36, unlock: { key: 'bossKills', need: 3, text: '대장 모두 3번 쫓아내기' } }
    ];
    const RULES = {
        size: 6, minChain: 3, bombChain: 6, bigChain: 6, bigBonus: 2,
        hp: 40, baseAtk: 1, starPower: 1, healPer: 2, armorPer: 1, armorMax: 10,
        gemNeed: 10, gemStep: 5,
        weights: { star: 23, foe: 22, potion: 16, shield: 17, gem: 16 },
        foeCap: 9, foeCapStep: 20, foeCapMax: 14,
        hpStep: 12, atkStep: 22,
        firstBoss: 15, bossGap: 20
    };
    const api = { TILES, FOES, BOSSES, UPGRADES, WITCHES, RULES };
    if (typeof module !== 'undefined') module.exports = api;
    else root.WitchData = api;
})(this);
