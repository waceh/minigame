/* 조각·괴물·대장·강화 수치. row 는 img/witchlink/tiles.png 의 줄 번호(scripts/witchlink_art.py). */
(function (root) {
    'use strict';
    const TILES = {
        star: { name: '별 지팡이', row: 0, group: 'attack' },
        potion: { name: '물약', row: 1, group: 'potion' },
        shield: { name: '방패', row: 2, group: 'shield' },
        gem: { name: '보석', row: 3, group: 'gem' },
        foe: { name: '괴물', group: 'attack' }
    };
    // from: 나오기 시작하는 턴
    const FOES = {
        slime: { name: '젤리', row: 4, hp: 2, atk: 1, from: 0, weight: 6 },
        bat: { name: '박쥐', row: 5, hp: 1, atk: 2, from: 8, weight: 3 },
        shroom: { name: '골난 버섯', row: 6, hp: 5, atk: 1, from: 18, weight: 3 },
        ghost: { name: '유령', row: 7, hp: 3, atk: 2, from: 30, weight: 2, pierce: true }
    };
    // every: 몇 턴마다 재주를 부리는지
    const BOSSES = [
        { id: 'toad', name: '두꺼비 대왕', row: 8, sheet: 0, hp: 14, atk: 3, armor: 0, every: 3, skill: '물약을 삼켜 젤리를 뱉어요' },
        { id: 'pumpkin', name: '호박 기사', row: 9, sheet: 1, hp: 18, atk: 4, armor: 2, every: 0, skill: '갑옷: 받는 피해 -2' },
        { id: 'octo', name: '먹물 문어', row: 10, sheet: 2, hp: 30, atk: 4, armor: 0, every: 3, skill: '별 지팡이를 먹물로 숨겨요' }
    ];
    const UPGRADES = [
        { id: 'star', name: '벼린 별', desc: '별 하나의 힘 +1' },
        { id: 'base', name: '주문 공부', desc: '기본 공격력 +1' },
        { id: 'hat', name: '튼튼한 모자', desc: '최대 체력 +10, 체력 15 회복' },
        { id: 'brew', name: '진한 물약', desc: '물약 하나의 회복 +1' },
        { id: 'cloak', name: '두꺼운 망토', desc: '방패 하나의 방어 +1, 방어 한도 +5' },
        { id: 'loupe', name: '보석 돋보기', desc: '보석 하나가 +0.5개 더' }
    ];
    const RULES = {
        size: 6, minChain: 3, bigChain: 6, bigBonus: 2,
        hp: 40, baseAtk: 1, starPower: 1, healPer: 2, armorPer: 1, armorMax: 10,
        gemNeed: 10, gemStep: 5,
        weights: { star: 23, foe: 22, potion: 16, shield: 17, gem: 16 },
        foeCap: 9, foeCapStep: 20, foeCapMax: 14,
        hpStep: 16, atkStep: 30,
        firstBoss: 15, bossGap: 20
    };
    const api = { TILES, FOES, BOSSES, UPGRADES, RULES };
    if (typeof module !== 'undefined') module.exports = api;
    else root.WitchData = api;
})(this);
