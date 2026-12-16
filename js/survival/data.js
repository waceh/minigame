// 등불지기: 잿빛 안개 — 게임 데이터 (캐릭터, 무기, 패시브, 적, 스테이지, 이야기, 상점, 업적)

export const STAGE_LENGTH = 300; // 초. 150초 중간 보스, 300초 최종 보스

export const CHARACTERS = [
    {
        id: 'ria', name: '리아', title: '견습 등불지기',
        color: '#ffb347', hair: '#7a3b1d', cloth: '#3d6fb6',
        weapon: 'bolt',
        stats: { cooldown: -0.08 },
        trait: '등불탄으로 시작 · 쿨타임 8% 감소',
        bio: '마지막 등대 마을의 견습생. 스승이 남긴 등불을 들고 안개 속으로 걸어 들어간다.',
        unlock: null
    },
    {
        id: 'baron', name: '바론', title: '퇴역 성기사',
        color: '#c9d3e0', hair: '#5a5a5a', cloth: '#8b2e2e',
        weapon: 'blade',
        stats: { maxHp: 0.4, speed: -0.1, armor: 1 },
        trait: '대검으로 시작 · 체력 40%↑ 방어 +1 · 이속 10%↓',
        bio: '안개 전쟁에서 살아남은 단 한 명의 기사. 녹슨 대검으로 다시 한 번 맹세를 지킨다.',
        unlock: null
    },
    {
        id: 'mir', name: '미르', title: '바람 사냥꾼',
        color: '#7fd18b', hair: '#2f4f2f', cloth: '#5b7f3a',
        weapon: 'boomerang',
        stats: { speed: 0.15, magnet: 0.3 },
        trait: '바람 부메랑으로 시작 · 이속 15%↑ · 자석 30%↑',
        bio: '시든 숲에서 자란 사냥꾼. 바람의 흐름을 읽어 안개의 빈틈을 찾아낸다.',
        unlock: { type: 'clear', stage: 1, text: '1장 클리어' }
    },
    {
        id: 'sera', name: '세라', title: '정화의 사제',
        color: '#f3e7b3', hair: '#e8d9a0', cloth: '#f4f4f4',
        weapon: 'holywater',
        stats: { regen: 0.4, area: 0.1 },
        trait: '성수로 시작 · 초당 회복 0.4 · 범위 10%↑',
        bio: '가라앉은 수도원의 마지막 사제. 성수 한 방울이면 망자도 잠든다고 믿는다.',
        unlock: { type: 'clear', stage: 2, text: '2장 클리어' }
    },
    {
        id: 'nox', name: '녹스', title: '그림자 계약자',
        color: '#9d7bd8', hair: '#1c1030', cloth: '#2b1f45',
        weapon: 'lightning',
        stats: { might: 0.25, maxHp: -0.3, luck: 0.2 },
        trait: '낙뢰로 시작 · 공격력 25%↑ 행운 20%↑ · 체력 30%↓',
        bio: '안개와 계약해 힘을 얻은 자. 왜 등불의 편에 섰는지는 아무도 모른다.',
        unlock: { type: 'clear', stage: 4, text: '4장 클리어' }
    }
];

// 무기: 레벨별 성장은 levels 배열 (index 0 = Lv1)
export const WEAPONS = {
    bolt: {
        name: '등불탄', icon: '✦', color: '#ffd36b', evo: 'starstorm', evoPassive: 'clock',
        desc: '가장 가까운 적에게 불씨를 발사합니다.',
        levels: [
            { damage: 10, cooldown: 0.8, amount: 1, pierce: 1, speed: 540 },
            { amount: 1, note: '투사체 +1' },
            { damage: 5, note: '피해 +5' },
            { amount: 1, note: '투사체 +1' },
            { pierce: 1, note: '관통 +1' },
            { amount: 1, note: '투사체 +1' },
            { damage: 5, note: '피해 +5' },
            { pierce: 1, cooldown: -0.2, note: '관통 +1 · 쿨 -0.2초' }
        ]
    },
    blade: {
        name: '대검', icon: '⚔', color: '#e6ecff', evo: 'dawnblade', evoPassive: 'ring',
        desc: '바라보는 방향으로 넓게 베어냅니다.',
        levels: [
            { damage: 18, cooldown: 1.1, amount: 1, area: 1 },
            { amount: 1, note: '반대 방향 베기' },
            { damage: 6, note: '피해 +6' },
            { area: 0.15, note: '범위 +15%' },
            { damage: 6, note: '피해 +6' },
            { cooldown: -0.15, note: '쿨 -0.15초' },
            { area: 0.15, note: '범위 +15%' },
            { damage: 10, note: '피해 +10' }
        ]
    },
    boomerang: {
        name: '바람 부메랑', icon: '➰', color: '#8ef0b0', evo: 'galewing', evoPassive: 'boots',
        desc: '적을 관통하며 날아갔다 돌아옵니다.',
        levels: [
            { damage: 14, cooldown: 1.4, amount: 1, speed: 420, area: 1 },
            { damage: 4, note: '피해 +4' },
            { amount: 1, note: '부메랑 +1' },
            { area: 0.2, note: '크기 +20%' },
            { damage: 6, note: '피해 +6' },
            { amount: 1, note: '부메랑 +1' },
            { speed: 80, note: '속도 증가' },
            { damage: 8, amount: 1, note: '피해 +8 · 부메랑 +1' }
        ]
    },
    orbit: {
        name: '수호 등불', icon: '◎', color: '#ffb347', evo: 'sunorbit', evoPassive: 'lens',
        desc: '주위를 도는 등불이 적을 태웁니다.',
        levels: [
            { damage: 9, cooldown: 3.5, amount: 2, duration: 2.5, area: 1, speed: 3.2 },
            { amount: 1, note: '등불 +1' },
            { damage: 4, note: '피해 +4' },
            { duration: 0.5, area: 0.15, note: '지속·범위 증가' },
            { amount: 1, note: '등불 +1' },
            { damage: 5, note: '피해 +5' },
            { duration: 0.6, speed: 0.6, note: '지속·회전 증가' },
            { amount: 1, damage: 5, note: '등불 +1 · 피해 +5' }
        ]
    },
    aura: {
        name: '성역의 빛', icon: '❂', color: '#9fe6ff', evo: 'lifesanctum', evoPassive: 'heart',
        desc: '주변의 적에게 지속 피해를 주고 밀어냅니다.',
        levels: [
            { damage: 5, cooldown: 0.5, area: 1 },
            { area: 0.2, note: '범위 +20%' },
            { damage: 2, note: '피해 +2' },
            { cooldown: -0.08, note: '틱 간격 감소' },
            { area: 0.2, note: '범위 +20%' },
            { damage: 2, note: '피해 +2' },
            { area: 0.2, note: '범위 +20%' },
            { damage: 3, cooldown: -0.08, note: '피해 +3 · 틱 감소' }
        ]
    },
    lightning: {
        name: '낙뢰', icon: 'ϟ', color: '#c4a7ff', evo: 'judgement', evoPassive: 'mirror',
        desc: '화면 안의 무작위 적에게 번개를 내립니다.',
        levels: [
            { damage: 18, cooldown: 2.0, amount: 2, area: 1 },
            { amount: 1, note: '번개 +1' },
            { damage: 8, note: '피해 +8' },
            { area: 0.3, note: '폭발 범위 증가' },
            { amount: 1, note: '번개 +1' },
            { damage: 8, note: '피해 +8' },
            { amount: 1, note: '번개 +1' },
            { cooldown: -0.4, damage: 10, note: '쿨 -0.4초 · 피해 +10' }
        ]
    },
    holywater: {
        name: '성수', icon: '⚱', color: '#6fc7ff', evo: 'purespring', evoPassive: 'moss',
        desc: '성수를 던져 불타는 웅덩이를 만듭니다.',
        levels: [
            { damage: 6, cooldown: 3.0, amount: 1, duration: 2.5, area: 1 },
            { amount: 1, note: '병 +1' },
            { area: 0.2, note: '범위 +20%' },
            { damage: 3, duration: 0.5, note: '피해 +3 · 지속 증가' },
            { amount: 1, note: '병 +1' },
            { area: 0.2, note: '범위 +20%' },
            { damage: 3, duration: 0.5, note: '피해 +3 · 지속 증가' },
            { amount: 1, damage: 3, note: '병 +1 · 피해 +3' }
        ]
    },
    frost: {
        name: '서리창', icon: '❄', color: '#bfe9ff', evo: 'glacier', evoPassive: 'armor',
        desc: '이동 방향으로 관통하는 창을 던지고 적을 둔화시킵니다.',
        levels: [
            { damage: 14, cooldown: 1.3, amount: 1, pierce: 3, speed: 600 },
            { damage: 5, note: '피해 +5' },
            { amount: 1, note: '창 +1' },
            { pierce: 2, note: '관통 +2' },
            { damage: 6, note: '피해 +6' },
            { amount: 1, note: '창 +1' },
            { cooldown: -0.2, note: '쿨 -0.2초' },
            { amount: 1, damage: 8, note: '창 +1 · 피해 +8' }
        ]
    }
};

export const EVOLUTIONS = {
    starstorm: { name: '별빛 폭풍', base: 'bolt', icon: '✷', color: '#fff2a8', desc: '쉬지 않고 쏟아지는 별빛 탄환. 관통이 무한해집니다.' },
    dawnblade: { name: '여명의 대검', base: 'blade', icon: '☀', color: '#fff1c4', desc: '사방을 베는 거대한 빛의 검. 피해의 일부를 체력으로 흡수합니다.' },
    galewing: { name: '폭풍의 날개', base: 'boomerang', icon: '༄', color: '#c1ffd7', desc: '부메랑이 플레이어 주위를 휘감으며 계속 날아다닙니다.' },
    sunorbit: { name: '태양 궤도', base: 'orbit', icon: '☼', color: '#ffcf6b', desc: '등불이 꺼지지 않고 영원히 돕니다.' },
    lifesanctum: { name: '생명의 성역', base: 'aura', icon: '✚', color: '#b8ffe8', desc: '성역 안에서 적을 처치하면 체력을 회복합니다.' },
    judgement: { name: '천벌', base: 'lightning', icon: '☈', color: '#e3d0ff', desc: '하늘이 갈라지며 연쇄 번개가 쏟아집니다.' },
    purespring: { name: '정화의 샘', base: 'holywater', icon: '❦', color: '#a8e4ff', desc: '웅덩이가 플레이어를 따라다니며 커집니다.' },
    glacier: { name: '빙하 창', base: 'frost', icon: '❅', color: '#e6f8ff', desc: '적을 얼려 멈추게 하는 거대한 빙하를 날립니다.' }
};

export const PASSIVES = {
    heart: { name: '강인한 심장', icon: '♥', max: 5, desc: '최대 체력 +20%', stat: 'maxHp', per: 0.2 },
    moss: { name: '재생의 이끼', icon: '❀', max: 5, desc: '초당 체력 회복 +0.3', stat: 'regen', per: 0.3 },
    boots: { name: '바람 장화', icon: '➶', max: 5, desc: '이동 속도 +10%', stat: 'speed', per: 0.1 },
    clock: { name: '태엽 시계', icon: '◷', max: 5, desc: '쿨타임 -8%', stat: 'cooldown', per: -0.08 },
    lens: { name: '확대경', icon: '◉', max: 5, desc: '공격 범위 +10%', stat: 'area', per: 0.1 },
    mirror: { name: '쌍둥이 거울', icon: '❖', max: 2, desc: '투사체 수 +1', stat: 'amount', per: 1 },
    magnet: { name: '자석석', icon: '⊛', max: 5, desc: '획득 범위 +25%', stat: 'magnet', per: 0.25 },
    clover: { name: '네잎클로버', icon: '☘', max: 5, desc: '행운 +10% (선택지·드롭)', stat: 'luck', per: 0.1 },
    armor: { name: '강철 갑옷', icon: '⛨', max: 5, desc: '받는 피해 -1', stat: 'armor', per: 1 },
    ring: { name: '힘의 반지', icon: '◈', max: 5, desc: '공격력 +10%', stat: 'might', per: 0.1 },
    tome: { name: '성장의 서', icon: '✎', max: 5, desc: '경험치 획득 +8%', stat: 'growth', per: 0.08 }
};

// 적 종류. sprite는 render.js의 그리기 함수 이름
export const ENEMIES = {
    bat: { name: '안개 박쥐', sprite: 'bat', hp: 6, speed: 95, dmg: 5, xp: 1, r: 12, color: '#6b5b8a', desc: '안개에서 태어난 작은 박쥐. 무리를 지어 다닌다.' },
    slime: { name: '진흙 슬라임', sprite: 'slime', hp: 14, speed: 55, dmg: 7, xp: 2, r: 15, color: '#7dbb5a', desc: '느리지만 끈질기다. 물렁한 몸이 공격을 흡수한다.' },
    rat: { name: '들쥐 망령', sprite: 'rat', hp: 8, speed: 120, dmg: 5, xp: 1, r: 11, color: '#a08f7a', desc: '버려진 곡식창고를 떠돌던 쥐들의 혼.' },
    scarecrow: { name: '허수아비병', sprite: 'scarecrow', hp: 40, speed: 50, dmg: 10, xp: 5, r: 18, color: '#d9a441', desc: '안개가 깃든 허수아비. 쓰러져도 다시 일어나려 한다.' },
    vine: { name: '덩굴 괴물', sprite: 'vine', hp: 22, speed: 60, dmg: 9, xp: 3, r: 16, color: '#3f8f4f', desc: '시든 숲의 덩굴이 뭉쳐 걷기 시작했다.' },
    wolf: { name: '잿빛 늑대', sprite: 'wolf', hp: 26, speed: 80, dmg: 10, xp: 3, r: 15, color: '#8a8f99', behavior: 'dash', desc: '먹잇감을 노려보다 순식간에 돌진한다.' },
    archer: { name: '해골 궁수', sprite: 'skeleton', hp: 22, speed: 55, dmg: 8, xp: 4, r: 14, color: '#e8e2cf', behavior: 'ranged', desc: '멀리서 뼈화살을 쏜다. 가까이 붙으면 약하다.' },
    ghost: { name: '떠도는 유령', sprite: 'ghost', hp: 24, speed: 75, dmg: 9, xp: 3, r: 14, color: '#c8e4ff', behavior: 'phase', desc: '반투명할 때는 어떤 공격도 통하지 않는다.' },
    zombie: { name: '묘지 망자', sprite: 'zombie', hp: 55, speed: 45, dmg: 12, xp: 4, r: 16, color: '#7a9a6b', desc: '느리지만 엄청나게 질기다.' },
    knight: { name: '해골 기사', sprite: 'knight', hp: 100, speed: 52, dmg: 14, xp: 8, r: 19, color: '#b8bcc8', desc: '녹슨 갑옷을 입은 망자의 기사.' },
    wisp: { name: '얼음 정령', sprite: 'wisp', hp: 40, speed: 90, dmg: 11, xp: 4, r: 13, color: '#9fe3ff', behavior: 'ranged', desc: '서리 구슬을 날려 발을 묶는다.' },
    yeti: { name: '설인', sprite: 'yeti', hp: 160, speed: 48, dmg: 17, xp: 10, r: 24, color: '#e9f2f7', desc: '협곡을 지키는 거대한 짐승.' },
    frostbat: { name: '서리 박쥐', sprite: 'bat', hp: 30, speed: 115, dmg: 10, xp: 3, r: 12, color: '#6fa8d8', desc: '날개짓마다 얼음 가루가 흩날린다.' },
    shade: { name: '안개 그림자', sprite: 'shade', hp: 70, speed: 85, dmg: 13, xp: 7, r: 16, color: '#3a2d55', behavior: 'dash', desc: '안개의 군주가 직접 빚어낸 병사.' },
    eye: { name: '안개의 눈', sprite: 'eye', hp: 100, speed: 60, dmg: 12, xp: 8, r: 18, color: '#6d3fa0', behavior: 'ranged', desc: '모든 것을 지켜보는 눈. 저주의 빛을 쏜다.' },
    husk: { name: '잿빛 껍데기', sprite: 'zombie', hp: 200, speed: 55, dmg: 17, xp: 12, r: 20, color: '#55506a', desc: '안개에 삼켜진 마을 사람들의 껍데기.' }
};

// 보스: pattern 목록을 순환
export const BOSSES = {
    slimeQueen: { name: '거대 슬라임 여왕', sprite: 'slime', hp: 700, speed: 50, dmg: 14, r: 46, color: '#5fae46', xp: 60, patterns: ['summon:slime', 'ring', 'charge'] },
    scareKing: { name: '허수아비 왕', sprite: 'scarecrow', hp: 1600, speed: 60, dmg: 18, r: 50, color: '#e0a83a', xp: 120, patterns: ['spiral', 'summon:scarecrow', 'charge', 'ring'] },
    elderTree: { name: '고목 수호자', sprite: 'vine', hp: 1800, speed: 38, dmg: 18, r: 56, color: '#2f6f3b', xp: 120, patterns: ['ring', 'summon:vine', 'spiral'] },
    witch: { name: '숲의 마녀 모르가', sprite: 'witch', hp: 3400, speed: 70, dmg: 20, r: 40, color: '#7b3fa0', xp: 200, patterns: ['teleport', 'spiral', 'summon:wolf', 'fan', 'ring'] },
    graveKnight: { name: '묘지기 기사단장', sprite: 'knight', hp: 3200, speed: 62, dmg: 24, r: 48, color: '#9aa0b5', xp: 200, patterns: ['charge', 'fan', 'summon:zombie', 'charge'] },
    lich: { name: '리치 엘드란', sprite: 'lich', hp: 5500, speed: 55, dmg: 26, r: 44, color: '#7fe0c0', xp: 300, patterns: ['spiral', 'summon:ghost', 'teleport', 'fan', 'ring'] },
    yetiKing: { name: '설인 족장', sprite: 'yeti', hp: 5000, speed: 58, dmg: 30, r: 58, color: '#f0f7ff', xp: 300, patterns: ['charge', 'ring', 'summon:frostbat', 'charge'] },
    frostDragon: { name: '서리 용 카르델', sprite: 'dragon', hp: 9000, speed: 75, dmg: 32, r: 60, color: '#8fd4ff', xp: 500, patterns: ['fan', 'spiral', 'charge', 'summon:wisp', 'ring'] },
    shadowTwin: { name: '그림자 쌍둥이', sprite: 'shade', hp: 7500, speed: 85, dmg: 32, r: 44, color: '#4a3570', xp: 400, patterns: ['teleport', 'fan', 'charge', 'summon:shade'] },
    fogLord: { name: '안개의 군주 노크투르', sprite: 'foglord', hp: 13000, speed: 60, dmg: 38, r: 70, color: '#2a1d44', xp: 999, patterns: ['spiral', 'summon:shade', 'teleport', 'ring', 'fan', 'summon:eye', 'charge'] }
};

// 스테이지: waves는 [시작초, 적 목록, 초당 스폰 수, 최대 동시 수]
export const STAGES = [
    {
        id: 1, name: '1장 · 잿불 마을 외곽', short: '잿불 마을',
        ground: ['#2e3a24', '#34422a'], deco: ['grass', 'flower', 'rock', 'fence'], tint: 'rgba(160,160,170,0.10)',
        hpScale: 1, music: 0,
        waves: [
            [0, ['bat'], 2.6, 64], [30, ['bat', 'rat'], 4.0, 96], [60, ['slime', 'bat'], 4.8, 128],
            [100, ['rat', 'slime'], 6.2, 160], [160, ['scarecrow', 'bat', 'slime'], 6.6, 192], [220, ['scarecrow', 'rat', 'slime'], 7.9, 240]
        ],
        events: [[45, 'swarm:bat'], [120, 'ring:slime'], [200, 'swarm:rat'], [260, 'ring:scarecrow']],
        midBoss: 'slimeQueen', boss: 'scareKing'
    },
    {
        id: 2, name: '2장 · 시든 숲', short: '시든 숲',
        ground: ['#1f2f22', '#243826'], deco: ['tree', 'mushroom', 'grass', 'stump'], tint: 'rgba(80,140,90,0.10)',
        hpScale: 1.4, music: 1,
        waves: [
            [0, ['vine', 'bat'], 4.4, 112], [40, ['wolf', 'vine'], 5.3, 144], [80, ['archer', 'vine', 'bat'], 6.2, 176],
            [140, ['wolf', 'archer', 'vine'], 7.0, 208], [200, ['wolf', 'vine', 'archer', 'scarecrow'], 8.4, 256]
        ],
        events: [[60, 'swarm:wolf'], [130, 'ring:vine'], [230, 'swarm:bat']],
        midBoss: 'elderTree', boss: 'witch'
    },
    {
        id: 3, name: '3장 · 가라앉은 묘지', short: '가라앉은 묘지',
        ground: ['#26262f', '#2c2c37'], deco: ['grave', 'cross', 'rock', 'candle'], tint: 'rgba(120,140,200,0.12)',
        hpScale: 1.9, music: 2,
        waves: [
            [0, ['ghost', 'rat', 'zombie'], 4.8, 128], [40, ['ghost', 'archer', 'zombie'], 6.2, 176], [90, ['knight', 'zombie', 'ghost'], 6.6, 208],
            [150, ['knight', 'archer', 'ghost'], 7.5, 240], [210, ['knight', 'zombie', 'ghost', 'archer'], 8.8, 288]
        ],
        events: [[50, 'ring:zombie'], [120, 'swarm:ghost'], [240, 'ring:knight']],
        midBoss: 'graveKnight', boss: 'lich'
    },
    {
        id: 4, name: '4장 · 얼음 협곡', short: '얼음 협곡',
        ground: ['#cfdbe6', '#c6d3df'], deco: ['ice', 'snowtree', 'rock', 'snow'], tint: 'rgba(180,220,255,0.10)', dark: false,
        hpScale: 2.3, music: 3,
        waves: [
            [0, ['frostbat', 'bat', 'wisp'], 5.3, 144], [40, ['wisp', 'frostbat', 'wolf'], 6.6, 192], [90, ['yeti', 'frostbat', 'wisp'], 7.0, 224],
            [150, ['yeti', 'wisp', 'wolf'], 7.9, 256], [210, ['yeti', 'frostbat', 'wisp', 'wolf'], 9.2, 304]
        ],
        events: [[60, 'swarm:frostbat'], [140, 'ring:yeti'], [240, 'swarm:frostbat']],
        midBoss: 'yetiKing', boss: 'frostDragon'
    },
    {
        id: 5, name: '5장 · 안개의 심장', short: '안개의 심장',
        ground: ['#1b1426', '#20182d'], deco: ['crystal', 'rune', 'rock', 'bones'], tint: 'rgba(120,60,180,0.14)',
        hpScale: 2.7, music: 4,
        waves: [
            [0, ['bat', 'ghost', 'shade'], 5.7, 160], [40, ['shade', 'husk', 'ghost'], 7.0, 208], [90, ['eye', 'husk', 'shade', 'knight'], 7.9, 256],
            [150, ['husk', 'shade', 'eye', 'yeti'], 8.8, 288], [210, ['husk', 'shade', 'eye', 'knight', 'ghost'], 10.1, 352]
        ],
        events: [[50, 'ring:shade'], [120, 'swarm:ghost'], [180, 'ring:husk'], [250, 'swarm:shade']],
        midBoss: 'shadowTwin', boss: 'fogLord'
    }
];

export const ENDLESS = {
    id: 0, name: '무한의 안개', short: '무한 모드',
    ground: ['#232030', '#272436'], deco: ['grave', 'rock', 'crystal', 'grass'], tint: 'rgba(140,120,200,0.10)',
    hpScale: 1, music: 4
};

// 이야기 대사. speaker 키는 render에서 초상화 색상으로 사용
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
                { who: '해설', text: '첫 등불은 다시 밝게 타올랐고, 사람들은 그 불꽃을 "등불지기의 불"이라 불렀다.' },
                { who: '해설', text: '— 끝. 하지만 안개는 아직 세상 어딘가에 남아 있다. (무한 모드에서 계속)' }
            ]
        }
    }
};

export const SHOP = [
    { id: 'might', name: '불꽃의 힘', icon: '◈', max: 5, cost: 120, step: 80, per: 0.05, desc: '공격력 +5%' },
    { id: 'maxHp', name: '튼튼한 몸', icon: '♥', max: 5, cost: 100, step: 70, per: 0.1, desc: '최대 체력 +10%' },
    { id: 'armor', name: '가죽 갑옷', icon: '⛨', max: 3, cost: 200, step: 150, per: 1, desc: '받는 피해 -1' },
    { id: 'regen', name: '약초 주머니', icon: '❀', max: 5, cost: 150, step: 90, per: 0.1, desc: '초당 회복 +0.1' },
    { id: 'speed', name: '가벼운 발', icon: '➶', max: 3, cost: 150, step: 100, per: 0.05, desc: '이동 속도 +5%' },
    { id: 'cooldown', name: '숙련', icon: '◷', max: 3, cost: 250, step: 200, per: -0.03, desc: '쿨타임 -3%' },
    { id: 'area', name: '넓은 시야', icon: '◉', max: 3, cost: 200, step: 150, per: 0.05, desc: '범위 +5%' },
    { id: 'magnet', name: '자철광', icon: '⊛', max: 3, cost: 100, step: 80, per: 0.15, desc: '획득 범위 +15%' },
    { id: 'luck', name: '행운의 동전', icon: '☘', max: 3, cost: 200, step: 150, per: 0.08, desc: '행운 +8%' },
    { id: 'growth', name: '현자의 노트', icon: '✎', max: 5, cost: 180, step: 120, per: 0.04, desc: '경험치 +4%' },
    { id: 'greed', name: '욕심', icon: '❂', max: 5, cost: 120, step: 100, per: 0.1, desc: '금화 획득 +10%' },
    { id: 'revival', name: '불사조 깃털', icon: '✺', max: 1, cost: 1500, step: 0, per: 1, desc: '죽으면 한 번 부활' },
    { id: 'reroll', name: '운명 다시 쓰기', icon: '↻', max: 3, cost: 300, step: 250, per: 1, desc: '레벨업 새로고침 +1' },
    { id: 'skip', name: '흘려보내기', icon: '⤼', max: 3, cost: 200, step: 150, per: 1, desc: '레벨업 건너뛰기(+금화) +1' }
];

export const ACHIEVEMENTS = [
    { id: 'first_blood', name: '첫 불씨', desc: '적 100마리 처치', check: s => s.totalKills >= 100 },
    { id: 'slayer', name: '안개 사냥꾼', desc: '누적 적 5,000마리 처치', check: s => s.totalKills >= 5000 },
    { id: 'legion', name: '천 명의 적', desc: '한 판에 1,000마리 처치', check: s => s.bestKills >= 1000 },
    { id: 'evolve', name: '진화', desc: '무기를 처음으로 진화', check: s => s.evolutions >= 1 },
    { id: 'evolve_all', name: '완전한 불꽃', desc: '서로 다른 진화 무기 5종 획득', check: s => Object.keys(s.evolvedSet || {}).length >= 5 },
    { id: 'ch1', name: '마을을 지키다', desc: '1장 클리어', check: s => s.cleared >= 1 },
    { id: 'ch3', name: '망자의 안식', desc: '3장 클리어', check: s => s.cleared >= 3 },
    { id: 'ending', name: '새벽', desc: '5장 클리어 (엔딩)', check: s => s.cleared >= 5 },
    { id: 'lv50', name: '타오르는 영혼', desc: '한 판에 레벨 50 달성', check: s => s.bestLevel >= 50 },
    { id: 'endless10', name: '끝없는 밤', desc: '무한 모드에서 10분 생존', check: s => s.endlessBest >= 600 },
    { id: 'rich', name: '부자 등불지기', desc: '누적 금화 5,000 획득', check: s => s.totalGold >= 5000 },
    { id: 'hard', name: '시련의 불꽃', desc: '어려움 난이도로 아무 장 클리어', check: s => s.hardClear }
];

export const DIFFICULTIES = {
    easy: { name: '쉬움', hp: 0.7, dmg: 0.6, spawn: 0.8, gold: 0.8 },
    normal: { name: '보통', hp: 1, dmg: 1, spawn: 1, gold: 1 },
    hard: { name: '어려움', hp: 1.5, dmg: 1.5, spawn: 1.25, gold: 1.5 }
};
