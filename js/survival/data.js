// 등불지기: 잿빛 안개 — 게임 데이터. 거리·속도 단위는 화면 도트(px)
export const STAGE_LENGTH = 300; // 이야기 모드 한 장: 2분 30초 중간 보스, 5분 최종 보스

export const CHARACTERS = [
    { id: 'ria', name: '리아', title: '견습 등불지기', weapon: 'bolt', stats: { cooldown: -0.08 },
        trait: '등불탄 · 쿨타임 8% 감소', bio: '마지막 등대 마을의 견습생. 스승이 남긴 등불을 들고 안개 속으로 걸어 들어간다.', unlock: null },
    { id: 'baron', name: '바론', title: '퇴역 성기사', weapon: 'blade', stats: { maxHp: 0.3, armor: 1, speed: -0.08 },
        trait: '대검 · 체력 30%↑ 방어 +1 · 이속 8%↓', bio: '안개 전쟁에서 살아남은 단 한 명의 기사. 녹슨 대검으로 다시 한 번 맹세를 지킨다.', unlock: null },
    { id: 'mir', name: '미르', title: '바람 사냥꾼', weapon: 'boomerang', stats: { speed: 0.15, magnet: 0.3 },
        trait: '바람 부메랑 · 이속 15%↑ · 자석 30%↑', bio: '시든 숲에서 자란 사냥꾼. 바람의 흐름을 읽어 안개의 빈틈을 찾아낸다.', unlock: { kind: 'clear', n: 1, text: '1장 클리어' } },
    { id: 'sera', name: '세라', title: '정화의 사제', weapon: 'holywater', stats: { regen: 0.3, area: 0.1 },
        trait: '성수 · 초당 회복 0.3 · 범위 10%↑', bio: '가라앉은 수도원의 마지막 사제. 성수 한 방울이면 망자도 잠든다고 믿는다.', unlock: { kind: 'clear', n: 2, text: '2장 클리어' } },
    { id: 'dodo', name: '도도', title: '꼬마 대장장이', weapon: 'hammer', stats: { might: 0.15, amount: 0, speed: -0.05, armor: 1 },
        trait: '망치 던지기 · 공격력 15%↑ 방어 +1', bio: '잿불 마을 대장간의 막내. 할아버지의 망치가 생각보다 멀리 날아간다.', unlock: { kind: 'kills', n: 2000, text: '누적 처치 2,000' } },
    { id: 'ella', name: '엘라', title: '서리 마녀', weapon: 'frost', stats: { area: 0.1, duration: 0.15, maxHp: -0.1 },
        trait: '서리창 · 범위 10%↑ 지속 15%↑ · 체력 10%↓', bio: '북쪽 협곡에서 내려온 마녀. 차가운 손끝과 달리 마음은 누구보다 따뜻하다.', unlock: { kind: 'clear', n: 3, text: '3장 클리어' } },
    { id: 'nox', name: '녹스', title: '그림자 계약자', weapon: 'lightning', stats: { might: 0.25, luck: 0.2, maxHp: -0.3 },
        trait: '낙뢰 · 공격력 25%↑ 행운 20%↑ · 체력 30%↓', bio: '안개와 계약해 힘을 얻은 자. 왜 등불의 편에 섰는지는 아무도 모른다.', unlock: { kind: 'clear', n: 4, text: '4장 클리어' } },
    { id: 'haro', name: '하로', title: '늙은 등대지기', weapon: 'orbit', stats: { growth: 0.15, regen: 0.2, amount: 1, speed: -0.1 },
        trait: '수호 등불 · 투사체 +1 · 경험치 15%↑ · 이속 10%↓', bio: '첫 등불을 백 년 동안 지켜 온 노인. 마지막 불씨를 지키러 직접 나섰다.', unlock: { kind: 'clear', n: 5, text: '5장 클리어 (엔딩)' } }
];

// 무기: levels[0]은 기본값, 이후는 레벨업 때 더해지는 값
export const WEAPONS = {
    bolt: { name: '등불탄', evo: 'starstorm', evoPassive: 'clock', desc: '가장 가까운 적에게 불씨를 쏩니다.',
        levels: [
            { damage: 10, cooldown: 0.85, amount: 1, pierce: 1, speed: 190 },
            { amount: 1, note: '불씨 +1' }, { damage: 5, note: '피해 +5' }, { amount: 1, note: '불씨 +1' }, { pierce: 1, note: '관통 +1' },
            { amount: 1, note: '불씨 +1' }, { damage: 5, note: '피해 +5' }, { pierce: 1, cooldown: -0.2, note: '관통 +1 · 쿨 -0.2초' }
        ] },
    blade: { name: '대검', evo: 'dawnblade', evoPassive: 'heart', desc: '바라보는 방향으로 넓게 베어냅니다.',
        levels: [
            { damage: 16, cooldown: 1.25, amount: 1, area: 1 },
            { amount: 1, note: '반대쪽도 벤다' }, { damage: 6, note: '피해 +6' }, { area: 0.15, note: '범위 +15%' }, { damage: 6, note: '피해 +6' },
            { cooldown: -0.15, note: '쿨 -0.15초' }, { area: 0.15, note: '범위 +15%' }, { damage: 10, note: '피해 +10' }
        ] },
    boomerang: { name: '바람 부메랑', evo: 'galewing', evoPassive: 'clover', desc: '적을 꿰뚫으며 날아갔다 돌아옵니다.',
        levels: [
            { damage: 12, cooldown: 1.5, amount: 1, speed: 160, area: 1 },
            { damage: 4, note: '피해 +4' }, { amount: 1, note: '부메랑 +1' }, { area: 0.2, note: '크기 +20%' }, { damage: 6, note: '피해 +6' },
            { amount: 1, note: '부메랑 +1' }, { speed: 30, note: '속도 증가' }, { damage: 8, amount: 1, note: '피해 +8 · 부메랑 +1' }
        ] },
    orbit: { name: '수호 등불', evo: 'sunorbit', evoPassive: 'hourglass', desc: '주위를 도는 등불이 적을 태웁니다.',
        levels: [
            { damage: 9, cooldown: 4.0, amount: 2, duration: 2.6, area: 1, speed: 3.2 },
            { amount: 1, note: '등불 +1' }, { damage: 4, note: '피해 +4' }, { duration: 0.5, area: 0.15, note: '지속·범위 증가' }, { amount: 1, note: '등불 +1' },
            { damage: 5, note: '피해 +5' }, { duration: 0.6, speed: 0.6, note: '지속·회전 증가' }, { amount: 1, damage: 5, note: '등불 +1 · 피해 +5' }
        ] },
    aura: { name: '성역의 빛', evo: 'lifesanctum', evoPassive: 'moss', desc: '가까이 온 적에게 계속 피해를 주고 밀어냅니다.',
        levels: [
            { damage: 4, cooldown: 0.6, area: 1 },
            { area: 0.2, note: '범위 +20%' }, { damage: 2, note: '피해 +2' }, { cooldown: -0.1, note: '틱 간격 감소' }, { area: 0.2, note: '범위 +20%' },
            { damage: 2, note: '피해 +2' }, { area: 0.2, note: '범위 +20%' }, { damage: 3, cooldown: -0.1, note: '피해 +3 · 틱 감소' }
        ] },
    lightning: { name: '낙뢰', evo: 'judgement', evoPassive: 'lens', desc: '화면 안의 무작위 적에게 번개를 내립니다.',
        levels: [
            { damage: 16, cooldown: 2.2, amount: 2, area: 1 },
            { amount: 1, note: '번개 +1' }, { damage: 8, note: '피해 +8' }, { area: 0.3, note: '폭발 범위 증가' }, { amount: 1, note: '번개 +1' },
            { damage: 8, note: '피해 +8' }, { amount: 1, note: '번개 +1' }, { cooldown: -0.4, damage: 10, note: '쿨 -0.4초 · 피해 +10' }
        ] },
    holywater: { name: '성수', evo: 'purespring', evoPassive: 'magnet', desc: '성수를 던져 타오르는 웅덩이를 만듭니다.',
        levels: [
            { damage: 6, cooldown: 3.2, amount: 1, duration: 2.6, area: 1 },
            { amount: 1, note: '병 +1' }, { area: 0.2, note: '범위 +20%' }, { damage: 3, duration: 0.5, note: '피해 +3 · 지속 증가' }, { amount: 1, note: '병 +1' },
            { area: 0.2, note: '범위 +20%' }, { damage: 3, duration: 0.5, note: '피해 +3 · 지속 증가' }, { amount: 1, damage: 3, note: '병 +1 · 피해 +3' }
        ] },
    frost: { name: '서리창', evo: 'glacier', evoPassive: 'wings', desc: '이동 방향으로 꿰뚫는 창을 던지고 적을 느리게 합니다.',
        levels: [
            { damage: 12, cooldown: 1.15, amount: 1, pierce: 3, speed: 230 },
            { damage: 5, note: '피해 +5' }, { amount: 1, note: '창 +1' }, { pierce: 2, note: '관통 +2' }, { damage: 6, note: '피해 +6' },
            { amount: 1, note: '창 +1' }, { cooldown: -0.2, note: '쿨 -0.2초' }, { amount: 1, damage: 8, note: '창 +1 · 피해 +8' }
        ] },
    hammer: { name: '망치 던지기', evo: 'titanhammer', evoPassive: 'ring', desc: '높이 던진 망치가 포물선을 그리며 떨어집니다.',
        levels: [
            { damage: 22, cooldown: 1.7, amount: 1, pierce: 3, speed: 170, area: 1 },
            { amount: 1, note: '망치 +1' }, { damage: 10, note: '피해 +10' }, { pierce: 2, note: '관통 +2' }, { amount: 1, note: '망치 +1' },
            { area: 0.25, note: '크기 +25%' }, { damage: 10, note: '피해 +10' }, { amount: 1, cooldown: -0.2, note: '망치 +1 · 쿨 -0.2초' }
        ] },
    spirit: { name: '반딧불 정령', evo: 'swarm', evoPassive: 'tome', desc: '반딧불이 날아다니며 적을 쫓아 쏩니다.',
        levels: [
            { damage: 7, cooldown: 2.6, amount: 2, duration: 3.6, speed: 130 },
            { amount: 1, note: '반딧불 +1' }, { damage: 3, note: '피해 +3' }, { duration: 0.8, note: '지속 증가' }, { amount: 1, note: '반딧불 +1' },
            { damage: 4, note: '피해 +4' }, { speed: 40, note: '속도 증가' }, { amount: 2, note: '반딧불 +2' }
        ] }
};

export const EVOLUTIONS = {
    starstorm: { name: '별빛 폭풍', base: 'bolt', desc: '쉬지 않고 쏟아지는 별빛 탄환. 모든 적을 꿰뚫습니다.' },
    dawnblade: { name: '여명의 대검', base: 'blade', desc: '사방을 베는 거대한 빛의 검. 피해의 일부를 체력으로 흡수합니다.' },
    galewing: { name: '폭풍의 날개', base: 'boomerang', desc: '부메랑이 몸 주위를 휘감으며 멈추지 않고 날아다닙니다.' },
    sunorbit: { name: '태양 궤도', base: 'orbit', desc: '꺼지지 않는 작은 태양들이 영원히 돕니다.' },
    lifesanctum: { name: '생명의 성역', base: 'aura', desc: '성역 안에서 적을 쓰러뜨리면 체력을 회복합니다.' },
    judgement: { name: '천벌', base: 'lightning', desc: '하늘이 갈라지며 연쇄 번개가 쏟아집니다.' },
    purespring: { name: '정화의 샘', base: 'holywater', desc: '발밑에서 솟는 샘이 따라다니며 커집니다.' },
    glacier: { name: '빙하 창', base: 'frost', desc: '닿은 적을 얼려 멈추는 거대한 빙하를 날립니다.' },
    titanhammer: { name: '거인의 망치', base: 'hammer', desc: '떨어지는 자리에 충격파를 일으키는 거대한 망치.' },
    swarm: { name: '반딧불 군단', base: 'spirit', desc: '꺼지지 않는 반딧불 무리가 쉬지 않고 적을 사냥합니다.' }
};

export const PASSIVES = {
    heart: { name: '강인한 심장', max: 5, desc: '최대 체력 +20%', stat: 'maxHp', per: 0.2 },
    moss: { name: '재생의 이끼', max: 5, desc: '초당 체력 회복 +0.3', stat: 'regen', per: 0.3 },
    boots: { name: '바람 장화', max: 5, desc: '이동 속도 +10%', stat: 'speed', per: 0.1 },
    clock: { name: '태엽 시계', max: 5, desc: '쿨타임 -8%', stat: 'cooldown', per: -0.08 },
    lens: { name: '확대경', max: 5, desc: '공격 범위 +10%', stat: 'area', per: 0.1 },
    mirror: { name: '쌍둥이 거울', max: 2, desc: '투사체 수 +1', stat: 'amount', per: 1 },
    magnet: { name: '자석석', max: 5, desc: '획득 범위 +25%', stat: 'magnet', per: 0.25 },
    clover: { name: '네잎클로버', max: 5, desc: '행운 +10% (치명타·선택지·상자)', stat: 'luck', per: 0.1 },
    armor: { name: '강철 갑옷', max: 5, desc: '받는 피해 -1', stat: 'armor', per: 1 },
    ring: { name: '힘의 반지', max: 5, desc: '공격력 +10%', stat: 'might', per: 0.1 },
    tome: { name: '성장의 서', max: 5, desc: '경험치 획득 +8%', stat: 'growth', per: 0.08 },
    hourglass: { name: '은 모래시계', max: 5, desc: '효과 지속 시간 +10%', stat: 'duration', per: 0.1 },
    wings: { name: '바람 깃털', max: 5, desc: '투사체 속도 +10%', stat: 'projSpeed', per: 0.1 }
};

// 적. sprite는 art.js 이름, r은 충돌 반지름(px)
export const ENEMIES = {
    bat: { name: '안개 박쥐', sprite: 'bat', hp: 5, speed: 38, dmg: 5, xp: 1, r: 5, color: '#7a48b8', fly: true, desc: '안개에서 태어난 작은 박쥐. 무리를 지어 다닌다.' },
    rat: { name: '들쥐 망령', sprite: 'rat', hp: 7, speed: 46, dmg: 5, xp: 1, r: 5, color: '#8b8199', desc: '버려진 곡식창고를 떠돌던 쥐들의 혼.' },
    slime: { name: '진흙 슬라임', sprite: 'slime', hp: 14, speed: 22, dmg: 7, xp: 2, r: 7, color: '#55a850', desc: '느리지만 끈질기다. 물렁한 몸이 공격을 흡수한다.' },
    scarecrow: { name: '허수아비병', sprite: 'scarecrow', hp: 38, speed: 20, dmg: 10, xp: 4, r: 7, color: '#e0a83a', desc: '안개가 깃든 허수아비. 쓰러져도 다시 일어나려 한다.' },
    vine: { name: '덩굴 괴물', sprite: 'vine', hp: 22, speed: 24, dmg: 9, xp: 3, r: 7, color: '#2d6a43', desc: '시든 숲의 덩굴이 뭉쳐 걷기 시작했다.' },
    mushroom: { name: '독버섯', sprite: 'mushroom', hp: 18, speed: 30, dmg: 8, xp: 2, r: 6, color: '#e8473f', behavior: 'hop', desc: '폴짝폴짝 뛰어다니며 포자를 흩뿌린다.' },
    wolf: { name: '잿빛 늑대', sprite: 'wolf', hp: 26, speed: 34, dmg: 10, xp: 3, r: 7, color: '#8b8199', behavior: 'dash', desc: '먹잇감을 노려보다 순식간에 돌진한다.' },
    archer: { name: '해골 궁수', sprite: 'archer', hp: 22, speed: 22, dmg: 8, xp: 4, r: 6, color: '#efe2bf', behavior: 'ranged', shot: 'bone', desc: '멀리서 뼈화살을 쏜다. 가까이 붙으면 약하다.' },
    ghost: { name: '떠도는 유령', sprite: 'ghost', hp: 24, speed: 30, dmg: 9, xp: 3, r: 6, color: '#cfc6d6', behavior: 'phase', fly: true, desc: '반투명할 때는 어떤 공격도 통하지 않는다.' },
    candle: { name: '촛불 망령', sprite: 'candle', hp: 16, speed: 26, dmg: 8, xp: 2, r: 4, color: '#ffe066', behavior: 'ranged', shot: 'curse', desc: '꺼지지 않는 촛불에 깃든 혼. 저주의 불씨를 튕긴다.' },
    zombie: { name: '묘지 망자', sprite: 'zombie', hp: 55, speed: 18, dmg: 12, xp: 4, r: 7, color: '#55a850', desc: '느리지만 엄청나게 질기다.' },
    knight: { name: '해골 기사', sprite: 'knight', hp: 100, speed: 21, dmg: 14, xp: 8, r: 8, color: '#cfc6d6', desc: '녹슨 갑옷을 입은 망자의 기사.' },
    wisp: { name: '얼음 정령', sprite: 'wisp', hp: 30, speed: 34, dmg: 9, xp: 4, r: 5, color: '#b8f4ff', behavior: 'ranged', shot: 'frost', fly: true, desc: '서리 구슬을 날려 발을 묶는다.' },
    frostbat: { name: '서리 박쥐', sprite: 'frostbat', hp: 18, speed: 44, dmg: 8, xp: 3, r: 5, color: '#6ab4f0', fly: true, desc: '날갯짓마다 얼음 가루가 흩날린다.' },
    yeti: { name: '설인', sprite: 'yeti', hp: 120, speed: 19, dmg: 14, xp: 10, r: 9, color: '#fbf5ef', desc: '협곡을 지키는 거대한 짐승.' },
    shade: { name: '안개 그림자', sprite: 'shade', hp: 60, speed: 34, dmg: 12, xp: 7, r: 6, color: '#432a70', behavior: 'dash', fly: true, desc: '안개의 군주가 직접 빚어낸 병사.' },
    eye: { name: '안개의 눈', sprite: 'eye', hp: 100, speed: 24, dmg: 12, xp: 8, r: 7, color: '#7a48b8', behavior: 'ranged', shot: 'curse', fly: true, desc: '모든 것을 지켜보는 눈. 저주의 빛을 쏜다.' },
    husk: { name: '잿빛 껍데기', sprite: 'husk', hp: 160, speed: 22, dmg: 15, xp: 12, r: 8, color: '#574d66', desc: '안개에 삼켜진 마을 사람들의 껍데기.' }
};

// 보스: sprite는 art.js 이름(_boss는 2배 크기 붉은 윤곽), patterns를 차례로 쓴다
export const BOSSES = {
    slimeQueen: { name: '거대 슬라임 여왕', sprite: 'slime_boss', hp: 450, speed: 20, dmg: 14, xp: 60, color: '#55a850', patterns: ['summon:slime', 'ring', 'charge', 'hopslam'] },
    scareKing: { name: '허수아비 왕', sprite: 'scarecrow_boss', hp: 1050, speed: 24, dmg: 18, xp: 120, color: '#e0a83a', patterns: ['spiral', 'summon:scarecrow', 'charge', 'ring', 'rain'] },
    elderTree: { name: '고목 수호자', sprite: 'vine_boss', hp: 1200, speed: 15, dmg: 18, xp: 120, color: '#2d6a43', patterns: ['ring', 'summon:vine', 'spiral', 'rain'] },
    witch: { name: '숲의 마녀 모르가', sprite: 'witch_boss', hp: 2250, speed: 28, dmg: 20, xp: 200, color: '#7a48b8', patterns: ['teleport', 'spiral', 'summon:wolf', 'fan', 'rain', 'ring'] },
    graveKnight: { name: '묘지기 기사단장', sprite: 'knight_boss', hp: 2100, speed: 25, dmg: 24, xp: 200, color: '#cfc6d6', patterns: ['charge', 'fan', 'summon:zombie', 'charge', 'nova'] },
    lich: { name: '리치 엘드란', sprite: 'lich_boss', hp: 3650, speed: 22, dmg: 26, xp: 300, color: '#b8f4ff', patterns: ['spiral', 'summon:ghost', 'teleport', 'fan', 'rain', 'ring'] },
    yetiKing: { name: '설인 족장', sprite: 'yeti_boss', hp: 3350, speed: 23, dmg: 30, xp: 300, color: '#fbf5ef', patterns: ['charge', 'hopslam', 'summon:frostbat', 'charge', 'ring'] },
    frostDragon: { name: '서리 용 카르델', sprite: 'dragon_boss', hp: 6000, speed: 30, dmg: 32, xp: 500, color: '#6ab4f0', patterns: ['fan', 'spiral', 'charge', 'summon:wisp', 'rain', 'ring'] },
    shadowTwin: { name: '그림자 쌍둥이', sprite: 'shade_boss', hp: 5050, speed: 34, dmg: 32, xp: 400, color: '#432a70', patterns: ['teleport', 'fan', 'charge', 'summon:shade', 'nova'] },
    fogLord: { name: '안개의 군주 노크투르', sprite: 'foglord_boss', hp: 8750, speed: 24, dmg: 38, xp: 999, color: '#432a70', patterns: ['spiral', 'summon:shade', 'teleport', 'ring', 'rain', 'fan', 'summon:eye', 'nova', 'charge'] }
};

// 스테이지: waves는 [시작초, 적 목록, 초당 스폰 수, 최대 동시 수]
export const STAGES = [
    { id: 1, name: '1장 · 잿불 마을 외곽', short: '잿불 마을', theme: 'field', music: 0, hpScale: 1, fog: 0.42,
        waves: [[0, ['bat'], 1.3, 34], [25, ['bat', 'rat'], 2.1, 56], [60, ['slime', 'bat', 'rat'], 2.9, 84], [100, ['rat', 'slime'], 3.9, 112], [160, ['scarecrow', 'bat', 'slime'], 4.7, 140], [220, ['scarecrow', 'rat', 'slime', 'bat'], 6, 182]],
        events: [[45, 'swarm:bat'], [120, 'ring:slime'], [200, 'swarm:rat'], [262, 'ring:scarecrow']],
        midBoss: 'slimeQueen', boss: 'scareKing' },
    { id: 2, name: '2장 · 시든 숲', short: '시든 숲', theme: 'forest', music: 1, hpScale: 1.05, fog: 0.55,
        waves: [[0, ['vine', 'bat'], 2.6, 70], [40, ['wolf', 'vine', 'mushroom'], 3.6, 98], [80, ['archer', 'mushroom', 'bat'], 4.4, 126], [140, ['wolf', 'archer', 'vine'], 5.2, 154], [200, ['wolf', 'vine', 'archer', 'mushroom'], 6.5, 196]],
        events: [[60, 'swarm:wolf'], [130, 'ring:mushroom'], [230, 'swarm:bat']],
        midBoss: 'elderTree', boss: 'witch' },
    { id: 3, name: '3장 · 가라앉은 묘지', short: '가라앉은 묘지', theme: 'grave', music: 2, hpScale: 1.1, fog: 0.62,
        waves: [[0, ['ghost', 'rat', 'candle'], 3.1, 84], [40, ['ghost', 'archer', 'zombie'], 4.2, 112], [90, ['knight', 'zombie', 'candle'], 4.9, 140], [150, ['knight', 'archer', 'ghost'], 5.7, 168], [210, ['knight', 'zombie', 'ghost', 'candle'], 7, 210]],
        events: [[50, 'ring:zombie'], [120, 'swarm:ghost'], [240, 'ring:knight']],
        midBoss: 'graveKnight', boss: 'lich' },
    { id: 4, name: '4장 · 얼음 협곡', short: '얼음 협곡', theme: 'snow', music: 3, hpScale: 1.15, fog: 0.3,
        waves: [[0, ['frostbat', 'bat', 'wisp'], 3.6, 98], [40, ['wisp', 'frostbat', 'wolf'], 4.7, 126], [90, ['yeti', 'frostbat', 'wisp'], 5.5, 154], [150, ['yeti', 'wisp', 'wolf'], 6.2, 182], [210, ['yeti', 'frostbat', 'wisp', 'wolf'], 7.5, 224]],
        events: [[60, 'swarm:frostbat'], [140, 'ring:yeti'], [240, 'swarm:frostbat']],
        midBoss: 'yetiKing', boss: 'frostDragon' },
    { id: 5, name: '5장 · 안개의 심장', short: '안개의 심장', theme: 'void', music: 4, hpScale: 1.2, fog: 0.7,
        waves: [[0, ['bat', 'ghost', 'shade'], 3.9, 112], [40, ['shade', 'husk', 'ghost'], 5.2, 140], [90, ['eye', 'husk', 'shade', 'knight'], 6, 168], [150, ['husk', 'shade', 'eye', 'yeti'], 7, 196], [210, ['husk', 'shade', 'eye', 'knight', 'ghost'], 8.3, 252]],
        events: [[50, 'ring:shade'], [120, 'swarm:ghost'], [180, 'ring:husk'], [250, 'swarm:shade']],
        midBoss: 'shadowTwin', boss: 'fogLord' }
];

export const ENDLESS = { id: 0, name: '무한의 안개', short: '무한 모드', theme: 'grave', music: 4, hpScale: 1, fog: 0.6 };

// 대사의 말하는 이 → 초상화 스프라이트
export const SPEAKERS = { '촌장': 'hero_elder', '미르': 'hero_mir', '모르가': 'witch', '세라': 'hero_sera', '엘드란': 'lich', '바론': 'hero_baron', '녹스': 'hero_nox', '노크투르': 'foglord', '리아': 'hero_ria', '하로': 'hero_haro' };

export const STORY = {
    intro: [
        { who: '해설', text: '백 년 전, 바다 너머에서 "잿빛 안개"가 밀려왔다. 안개에 닿은 것은 모두 그림자가 되었다.' },
        { who: '해설', text: '사람들은 마지막 등대 마을 "잿불"에 모여, 꺼지지 않는 불꽃 "첫 등불"에 기대어 살아남았다.' },
        { who: '해설', text: '그러나 올겨울, 첫 등불이 흔들리기 시작했다. 안개의 심장에서 무언가가 불꽃을 빨아들이고 있었다.' },
        { who: '촌장', text: '등불지기들이여. 안개의 심장까지 가서 그 근원을 끊어 다오. 이 불씨를 나눠 주마.' },
        { who: '해설', text: '불씨를 받아 든 이들은 안개 속으로 걸어 들어갔다. 오래 버틸수록, 불꽃은 더 밝게 타오른다.' }
    ],
    stages: {
        1: {
            before: [
                { who: '촌장', text: '마을 바로 바깥부터 안개가 짙어졌다. 박쥐 떼가 밭을 뒤덮고 있어.' },
                { who: '촌장', text: '5분만 버텨라. 그러면 안개를 부르는 우두머리가 모습을 드러낼 게다.' }
            ],
            after: [
                { who: '해설', text: '허수아비 왕이 무너지자 그 속에서 검은 수정 조각이 굴러 나왔다.' },
                { who: '촌장', text: '안개의 파편… 숲에서 온 것이로군. 시든 숲의 마녀가 무언가 알고 있을 게다.' }
            ]
        },
        2: {
            before: [
                { who: '미르', text: '숲이 울고 있어. 늑대들이 안개에 홀려서 사냥꾼을 사냥하고 있다고.' },
                { who: '미르', text: '마녀 모르가는 원래 숲을 지키던 사람이었어. 대체 무슨 일이 있었던 걸까.' }
            ],
            after: [
                { who: '모르가', text: '…고맙다, 불씨의 아이야. 나는 안개의 속삭임에 너무 오래 귀를 기울였구나.' },
                { who: '모르가', text: '안개의 군주는 망자의 땅을 거쳐 힘을 모으고 있다. 가라앉은 묘지의 리치를 막아라.' }
            ]
        },
        3: {
            before: [
                { who: '세라', text: '묘지의 종이 멈췄어요. 잠들어야 할 이들이 다시 걷고 있어요.' },
                { who: '세라', text: '리치 엘드란… 한때 우리 수도원의 대사제였던 분이에요. 꼭 쉬게 해 드려야 해요.' }
            ],
            after: [
                { who: '엘드란', text: '아아… 빛이 보이는구나. 나는 영원히 살고 싶었을 뿐인데.' },
                { who: '엘드란', text: '군주는 북쪽 협곡의 서리 용을 깨웠다. 용의 심장이 안개의 심장으로 가는 문을 지키고 있다.' }
            ]
        },
        4: {
            before: [
                { who: '바론', text: '얼음 협곡이라… 전쟁 때 동료들을 여기서 잃었지.' },
                { who: '바론', text: '이번에는 아무도 잃지 않는다. 불꽃이 얼어붙기 전에 용을 쓰러뜨린다.' }
            ],
            after: [
                { who: '해설', text: '서리 용 카르델이 쓰러지자 협곡 끝의 얼음벽이 갈라지며 보랏빛 소용돌이가 나타났다.' },
                { who: '녹스', text: '저 너머가 안개의 심장이야. …나도 같이 가지. 군주에게 갚을 빚이 있거든.' }
            ]
        },
        5: {
            before: [
                { who: '녹스', text: '여기가 모든 그림자가 태어나는 곳. 군주는 첫 등불의 빛을 먹고 자라고 있어.' },
                { who: '노크투르', text: '작은 불씨들이여. 너희의 빛도 결국 내 안개의 일부가 될 것이다.' }
            ],
            after: [
                { who: '노크투르', text: '이럴 수가… 이 빛은… 나 역시 한때는… 등불지기였…' },
                { who: '해설', text: '안개의 군주가 흩어지자, 백 년 만에 처음으로 하늘에 해가 떴다.' },
                { who: '하로', text: '첫 등불이 다시 밝게 타오르는구나. 백 년을 기다린 보람이 있었어.' },
                { who: '해설', text: '— 끝. 하지만 안개는 아직 세상 어딘가에 남아 있다. (무한 모드에서 계속)' }
            ]
        }
    }
};

export const SHOP = [
    { id: 'might', name: '불꽃의 힘', icon: 'ring', max: 5, cost: 80, step: 60, per: 0.05, desc: '공격력 +5%' },
    { id: 'maxHp', name: '튼튼한 몸', icon: 'heart', max: 5, cost: 70, step: 50, per: 0.1, desc: '최대 체력 +10%' },
    { id: 'armor', name: '가죽 갑옷', icon: 'armor', max: 3, cost: 140, step: 100, per: 1, desc: '받는 피해 -1' },
    { id: 'regen', name: '약초 주머니', icon: 'moss', max: 5, cost: 100, step: 60, per: 0.1, desc: '초당 회복 +0.1' },
    { id: 'speed', name: '가벼운 발', icon: 'boots', max: 3, cost: 100, step: 70, per: 0.05, desc: '이동 속도 +5%' },
    { id: 'cooldown', name: '숙련', icon: 'clock', max: 3, cost: 180, step: 140, per: -0.03, desc: '쿨타임 -3%' },
    { id: 'area', name: '넓은 시야', icon: 'lens', max: 3, cost: 140, step: 100, per: 0.05, desc: '범위 +5%' },
    { id: 'duration', name: '오래 타는 심지', icon: 'hourglass', max: 3, cost: 130, step: 100, per: 0.05, desc: '지속 시간 +5%' },
    { id: 'magnet', name: '자철광', icon: 'magnet', max: 3, cost: 70, step: 60, per: 0.15, desc: '획득 범위 +15%' },
    { id: 'luck', name: '행운의 동전', icon: 'clover', max: 3, cost: 140, step: 100, per: 0.08, desc: '행운 +8%' },
    { id: 'growth', name: '현자의 노트', icon: 'tome', max: 5, cost: 130, step: 80, per: 0.04, desc: '경험치 +4%' },
    { id: 'greed', name: '욕심', icon: 'coinS', max: 5, cost: 80, step: 70, per: 0.1, desc: '금화 획득 +10%' },
    { id: 'revival', name: '불사조 깃털', icon: 'wings', max: 1, cost: 1050, step: 0, per: 1, desc: '쓰러지면 한 번 되살아남' },
    { id: 'reroll', name: '운명 다시 쓰기', icon: 'mirror', max: 3, cost: 210, step: 180, per: 1, desc: '레벨업 새로고침 +1' },
    { id: 'skip', name: '흘려보내기', icon: 'feather', max: 3, cost: 140, step: 100, per: 1, desc: '레벨업 건너뛰기 +1' },
    { id: 'banish', name: '봉인의 인장', icon: 'lock', max: 3, cost: 180, step: 140, per: 1, desc: '선택지 봉인 +1 (이번 판에서 제외)' }
];

// reward: 달성하면 주는 것 (gold: 금화, weapon: 무기를 레벨업 후보에 추가)
export const ACHIEVEMENTS = [
    { id: 'first_blood', name: '첫 불씨', desc: '적 100마리 처치', check: s => s.totalKills >= 100, reward: { gold: 100 } },
    { id: 'slayer', name: '안개 사냥꾼', desc: '누적 적 2,000마리 처치', check: s => s.totalKills >= 2000, reward: { text: '도도 해금' } },
    { id: 'slayer2', name: '안개 학살자', desc: '누적 적 20,000마리 처치', check: s => s.totalKills >= 20000, reward: { gold: 1000 } },
    { id: 'legion', name: '천 명의 적', desc: '한 판에 1,000마리 처치', check: s => s.bestKills >= 1000, reward: { gold: 300 } },
    { id: 'lv30', name: '타오르는 영혼', desc: '한 판에 레벨 30 달성', check: s => s.bestLevel >= 30, reward: { weapon: 'hammer' } },
    { id: 'lv60', name: '꺼지지 않는 불', desc: '한 판에 레벨 60 달성', check: s => s.bestLevel >= 60, reward: { gold: 800 } },
    { id: 'chests', name: '보물 사냥꾼', desc: '보물상자 누적 10개 열기', check: s => s.totalChests >= 10, reward: { weapon: 'spirit' } },
    { id: 'evolve', name: '진화', desc: '무기를 처음으로 진화', check: s => s.evolutions >= 1, reward: { gold: 200 } },
    { id: 'evolve5', name: '완전한 불꽃', desc: '서로 다른 진화 무기 5종 획득', check: s => Object.keys(s.evolvedSet || {}).length >= 5, reward: { gold: 1000 } },
    { id: 'evolve10', name: '모든 빛의 주인', desc: '진화 무기 10종 모두 획득', check: s => Object.keys(s.evolvedSet || {}).length >= 10, reward: { gold: 3000 } },
    { id: 'ch1', name: '마을을 지키다', desc: '1장 클리어', check: s => s.cleared >= 1, reward: { text: '미르 · 무한 모드 해금' } },
    { id: 'ch3', name: '망자의 안식', desc: '3장 클리어', check: s => s.cleared >= 3, reward: { text: '엘라 해금' } },
    { id: 'ending', name: '새벽', desc: '5장 클리어 (엔딩)', check: s => s.cleared >= 5, reward: { text: '하로 해금' } },
    { id: 'endless10', name: '끝없는 밤', desc: '무한 모드에서 10분 생존', check: s => s.endlessBest >= 600, reward: { gold: 1000 } },
    { id: 'endless20', name: '안개 속의 등대', desc: '무한 모드에서 20분 생존', check: s => s.endlessBest >= 1200, reward: { gold: 3000 } },
    { id: 'rich', name: '부자 등불지기', desc: '누적 금화 5,000 획득', check: s => s.totalGold >= 5000, reward: { gold: 500 } },
    { id: 'hard', name: '시련의 불꽃', desc: '어려움 난이도로 아무 장 클리어', check: s => s.hardClear, reward: { gold: 1000 } },
    { id: 'allheroes', name: '등불지기 일동', desc: '서로 다른 등불지기 5명으로 장 클리어', check: s => Object.keys(s.clearedWith || {}).length >= 5, reward: { gold: 1500 } }
];

export const DIFFICULTIES = {
    easy: { name: '쉬움', hp: 0.7, dmg: 0.5, spawn: 0.85, gold: 0.8 },
    normal: { name: '보통', hp: 1, dmg: 0.8, spawn: 1, gold: 1 },
    hard: { name: '어려움', hp: 1.45, dmg: 1.25, spawn: 1.2, gold: 1.5 }
};

// 처음부터 레벨업 후보에 나오는 무기 (나머지는 업적으로 해금)
export const BASE_WEAPONS = ['bolt', 'blade', 'boomerang', 'orbit', 'aura', 'lightning', 'holywater', 'frost'];
