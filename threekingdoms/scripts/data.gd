extends RefCounted
# 난이도 · 장(배경과 적) · 도전 보스 · 미션 · 점괘

const DIFFS := [
	{"name": "입문", "desc": "처음이라면 여기서. 적 체력이 낮고 한도가 넉넉합니다.", "hp": 0.5, "cap": 100, "boss_time": 100.0, "color": Color("7ad38a")},
	{"name": "보통", "desc": "원래 손맛. 조합과 강화를 고루 써야 끝까지 갑니다.", "hp": 1.0, "cap": 80, "boss_time": 70.0, "color": Color("f4c542")},
	{"name": "난세", "desc": "적이 단단하고 한도가 빡빡합니다. 숙련자용.", "hp": 1.4, "cap": 70, "boss_time": 55.0, "color": Color("ff6a5a")},
]

const CHAPTERS := [
	{"title": "제1장 · 황건의 난", "grunt": "황건적", "boss": "장각", "sprite": 0, "boss_sprite": 0, "speed": 1.0, "hp": 1.0, "count": 1.0, "line": "누런 두건의 무리가 몰려온다!"},
	{"title": "제2장 · 서량의 철기", "grunt": "서량 철기", "boss": "화웅", "sprite": 1, "boss_sprite": 1, "speed": 1.3, "hp": 0.9, "count": 0.9, "line": "말발굽 소리가 들판을 울린다!"},
	{"title": "제3장 · 호뢰관", "grunt": "호뢰관 정예", "boss": "여포", "sprite": 2, "boss_sprite": 2, "speed": 0.85, "hp": 1.3, "count": 0.85, "line": "관문의 정예병이 밀고 내려온다!"},
	{"title": "제4장 · 하북 대군", "grunt": "하북병", "boss": "원소", "sprite": 3, "boss_sprite": 3, "speed": 1.0, "hp": 0.8, "count": 1.3, "line": "깃발이 하늘을 가릴 만큼 많다!"},
	{"title": "제5장 · 남만 정벌", "grunt": "남만 맹호", "boss": "맹획", "sprite": 4, "boss_sprite": 4, "speed": 1.35, "hp": 0.85, "count": 1.0, "line": "밀림에서 맹수들이 튀어나온다!"},
	{"title": "제6장 · 낙양 결전", "grunt": "폭군 친위대", "boss": "동탁", "sprite": 5, "boss_sprite": 5, "speed": 1.0, "hp": 1.2, "count": 1.0, "line": "폭군의 친위대가 마지막 진격을 시작한다!"},
]

# 적 특성: 진마다 섞여 나오는 병종. 맞춤 대응을 하게 만든다
const TRAITS := {
	"armor": {"name": "방패병", "icon": "shield", "desc": "원거리 공격 피해 절반", "tip": "근접 장수와 화염(화상)으로", "color": Color("a0c8ff")},
	"swift": {"name": "기병", "icon": "speed", "desc": "빠르고 둔화가 듣지 않음 · 기절 짧게", "tip": "높은 순간 피해로", "color": Color("ffe066")},
	"healer": {"name": "주술사", "icon": "heal", "desc": "주변 적의 체력을 회복", "tip": "집중 공격(A)으로 먼저", "color": Color("8cffa0")},
	"brute": {"name": "거한", "icon": "fist", "desc": "체력이 매우 많고 기절하지 않음", "tip": "강한 단일 공격으로", "color": Color("ffa070")},
}
# 진별 구성 [특성, 비율]. 비어 있으면 일반 병사만
const WAVE_TRAITS := [
	[], [], [["armor", 0.2]], [["swift", 0.3]], [],
	[["swift", 0.5]], [["swift", 0.35], ["armor", 0.2]], [["healer", 0.1]], [["swift", 0.55]], [["swift", 0.3]],
	[["armor", 0.4]], [["armor", 0.3], ["healer", 0.1]], [["brute", 0.15]], [["armor", 0.45]], [["armor", 0.3]],
	[["healer", 0.12]], [["armor", 0.3], ["swift", 0.3]], [["brute", 0.2], ["healer", 0.1]], [["swift", 0.45], ["healer", 0.1]], [["healer", 0.1]],
	[["swift", 0.6]], [["brute", 0.25]], [["swift", 0.4], ["healer", 0.12]], [["armor", 0.4], ["brute", 0.15]], [["swift", 0.4]],
	[["armor", 0.3], ["swift", 0.2], ["healer", 0.1]], [["brute", 0.25], ["healer", 0.12]], [["armor", 0.45], ["swift", 0.2]], [["armor", 0.2], ["swift", 0.2], ["brute", 0.15], ["healer", 0.12]], [["armor", 0.3], ["healer", 0.1]],
]

# 주간 도전: 주마다 바뀌는 규칙 (같은 주에는 모두 같은 규칙 · 같은 시작 난수)
const WEEKLY := [
	{"name": "기병의 주", "desc": "모든 진에 기병이 30% 더 섞여 옵니다"},
	{"name": "궁핍한 주", "desc": "소환 25금 · 대신 진 보상 1.5배"},
	{"name": "영웅의 주", "desc": "희귀 장수 둘과 시작 · 적 체력 +20%"},
	{"name": "카드의 주", "desc": "3진마다 강화 카드"},
]

# 진영 결속: 희귀 이상 '서로 다른' 같은 진영 장수 수 → 그 진영 장수가 강해진다
const SYN_STEPS := [3, 5, 7]
const SYNERGY := [
	{"name": "인의", "desc": "촉 장수 공격 속도", "vals": [0.1, 0.2, 0.3], "fmt": "+%d%%"},
	{"name": "패도", "desc": "위 장수가 적장·정예·도전 보스에게 주는 피해", "vals": [0.2, 0.4, 0.6], "fmt": "+%d%%"},
	{"name": "강동", "desc": "오 장수 치명타 확률", "vals": [0.06, 0.12, 0.18], "fmt": "+%d%%p"},
]

static func wave_traits(w: int) -> Array:
	if w < 1:
		return []
	return WAVE_TRAITS[(w - 1) % WAVE_TRAITS.size()]

static func trait_for(w: int, n: int) -> String:
	"""그 진의 n번째 병사 특성 (난수 없이 고르게 섞는다)"""
	var h := (n * 37 + w * 11) % 100
	var acc := 0.0
	for t in wave_traits(w):
		acc += float(t[1]) * 100.0
		if h < acc:
			return t[0]
	return ""

# 강화 카드: 정해진 진이 시작될 때 셋 중 하나를 고른다 (사람마다 따로)
const BOON_WAVES := [3, 8, 13, 18, 23, 28]
const BOONS := {
	"spear": {"name": "날 선 창끝", "desc": "근접 장수 공격력 +25%", "max": 3, "icon": "sword"},
	"bow": {"name": "강궁", "desc": "원거리 장수 공격력 +20%", "max": 3, "icon": "target"},
	"ration": {"name": "군량 보급", "desc": "소환 비용 -3금", "max": 2, "icon": "gold"},
	"draft": {"name": "징병령", "desc": "흔함 장수 4명이 보관소에 들어옵니다", "max": 9, "icon": "people"},
	"seal": {"name": "옥새 조각", "desc": "보옥 +6", "max": 9, "icon": "jade"},
	"merchant": {"name": "상단 호위", "desc": "적 처치 금화 +1", "max": 2, "icon": "gold"},
	"tactics": {"name": "병법서", "desc": "기력 충전 +35% (고유 기술을 더 자주)", "max": 2, "icon": "book"},
	"drill": {"name": "조련", "desc": "훈련 비용 -25%", "max": 2, "icon": "up"},
	"luck": {"name": "천운", "desc": "소환 운 +2단계 (훈련 최대치를 넘어서도)", "max": 2, "icon": "star"},
	"firearrow": {"name": "화공 준비", "desc": "모든 공격이 12% 확률로 불을 붙입니다", "max": 2, "icon": "bolt"},
	"crit": {"name": "일격필살", "desc": "치명타 확률 +8%p · 치명 피해 +50%", "max": 2, "icon": "sword2"},
	"wall": {"name": "성벽 보수", "desc": "적 한도 +8", "max": 3, "icon": "gate"},
	"heir": {"name": "명문가의 후예", "desc": "희귀 장수 1명이 보관소에 들어옵니다", "max": 9, "icon": "crown"},
	"chain": {"name": "연환계", "desc": "둔화·기절 지속 시간 +50%", "max": 1, "icon": "clock"},
	"loot": {"name": "전리품", "desc": "진마다 금화 +25", "max": 3, "icon": "gift"},
	"banner0": {"name": "촉의 깃발", "desc": "촉 결속을 셀 때 2명 더", "max": 1, "icon": "flag"},
	"banner1": {"name": "위의 깃발", "desc": "위 결속을 셀 때 2명 더", "max": 1, "icon": "flag"},
	"banner2": {"name": "오의 깃발", "desc": "오 결속을 셀 때 2명 더", "max": 1, "icon": "flag"},
}

# 도전 보스 (스스로 불러내는 보상 보스). sprite는 bosses.png의 행 번호
const CHALLENGES := [
	{"name": "산적 두목", "sprite": 6, "hp": 12.0, "gold": 60, "jade": 1, "cooldown": 60.0, "unlock": 1, "desc": "가볍게 잡는 군자금 보스"},
	{"name": "남만 코끼리", "sprite": 7, "hp": 30.0, "gold": 0, "jade": 3, "cooldown": 90.0, "unlock": 6, "desc": "단단하지만 보옥을 준다"},
	{"name": "비장 여포", "sprite": 8, "hp": 80.0, "gold": 0, "jade": 7, "cooldown": 150.0, "unlock": 11, "desc": "천하무쌍. 잡으면 보옥 대량"},
	{"name": "올돌골 (연합)", "sprite": 4, "hp": 150.0, "gold": 80, "jade": 5, "cooldown": 180.0, "unlock": 8, "time": 90.0, "coop": true, "desc": "두 진영을 오가며 보상은 모두에게"},
]
const CHALLENGE_TIME := 45.0

# 점괘 (원랜디식 도박)
const GAMBLES := [
	{"name": "안흔함 점괘", "cost_jade": 1, "cost_gold": 0, "desc": "안흔함 장수 1명을 무작위로 부른다"},
	{"name": "희귀 점괘", "cost_jade": 3, "cost_gold": 0, "desc": "희귀 장수 1명을 무작위로 부른다"},
	{"name": "전설 점괘", "cost_jade": 12, "cost_gold": 0, "desc": "전설 장수 9명 중 1명 (제갈량·방통·곽가·손책 등)"},
	{"name": "군자금 점괘", "cost_jade": 0, "cost_gold": 30, "desc": "금화를 걸고 운을 시험한다. 크게 벌 수도, 날릴 수도."},
]

const UPGRADE_NAMES := ["병졸 훈련", "장수 훈련", "영웅 훈련", "소환 운"]
const UPGRADE_DESCS := ["흔함·안흔함 공격력 +10%", "희귀·전설 공격력 +10%", "히든·초월 공격력 +10%", "높은 등급 소환 확률 증가"]
const UPGRADE_MAX := [20, 20, 20, 10]

# 미션: kind별 조건은 game.gd의 mission_progress()가 계산한다
const MISSIONS := [
	{"id": "first_merge", "name": "첫 조합", "desc": "조합 1회", "kind": "merges", "need": 1, "gold": 30, "jade": 0},
	{"id": "commons6", "name": "모병 완료", "desc": "흔함 장수 6종 동시 보유", "kind": "distinct_rank0", "need": 6, "gold": 0, "jade": 1},
	{"id": "uncommon6", "name": "정예 부대", "desc": "안흔함 장수 6명 동시 보유", "kind": "count_rank1", "need": 6, "gold": 0, "jade": 2},
	{"id": "rare", "name": "희귀의 시작", "desc": "희귀 장수 보유", "kind": "rank", "need": 2, "gold": 0, "jade": 2},
	{"id": "legend", "name": "전설의 탄생", "desc": "전설 장수 보유", "kind": "rank", "need": 3, "gold": 0, "jade": 3},
	{"id": "hidden", "name": "숨은 영웅", "desc": "히든 장수 보유", "kind": "rank", "need": 4, "gold": 0, "jade": 4},
	{"id": "transcend", "name": "초월", "desc": "초월 장수 보유", "kind": "rank", "need": 5, "gold": 0, "jade": 6},
	{"id": "awaken", "name": "각성", "desc": "초월 장수를 각성", "kind": "awaken", "need": 1, "gold": 0, "jade": 8},
	{"id": "oath", "name": "도원결의", "desc": "유비·관우·장비 함께 보유", "kind": "names", "names": ["유비", "관우", "장비"], "gold": 0, "jade": 3},
	{"id": "tigers", "name": "오호대장군", "desc": "관우·장비·조운·마초·황충", "kind": "names", "names": ["관우", "장비", "조운", "마초", "황충"], "gold": 0, "jade": 6},
	{"id": "wei", "name": "위의 맹장", "desc": "하후돈·허저·전위·장료 보유", "kind": "names", "names": ["하후돈", "허저", "전위", "장료"], "gold": 0, "jade": 4},
	{"id": "wu", "name": "강동의 호걸", "desc": "태사자·감녕·주태·능통 보유", "kind": "names", "names": ["태사자", "감녕", "주태", "능통"], "gold": 0, "jade": 4},
	{"id": "dragon_phoenix", "name": "와룡봉추", "desc": "제갈량·방통 함께 보유", "kind": "names", "names": ["제갈량", "방통"], "gold": 0, "jade": 4},
	{"id": "lords", "name": "삼국의 군주", "desc": "유비·조조·손권 함께 보유", "kind": "names", "names": ["유비", "조조", "손권"], "gold": 0, "jade": 5},
	{"id": "kills500", "name": "백전노장", "desc": "적 500명 처치", "kind": "kills", "need": 500, "gold": 100, "jade": 0},
	{"id": "kills2000", "name": "만부부당", "desc": "적 2000명 처치", "kind": "kills", "need": 2000, "gold": 0, "jade": 3},
	{"id": "gamble10", "name": "점술가", "desc": "점괘 10회", "kind": "gambles", "need": 10, "gold": 0, "jade": 1},
	{"id": "upgrade15", "name": "단련의 길", "desc": "훈련 단계 합계 15", "kind": "upgrades", "need": 15, "gold": 0, "jade": 2},
	{"id": "challenge3", "name": "토벌대", "desc": "도전 보스 3회 처치", "kind": "challenges", "need": 3, "gold": 80, "jade": 0},
]

const TIPS := [
	"전장 아래 보관소(Tab)에 장수를 모아 둘 수 있습니다. 보관소 장수도 조합 재료로 쓰입니다.",
	"윤회단(K)에 보관소의 같은 등급 셋을 올려 돌리면 하나가 됩니다. 가끔 한 단계 위가 나옵니다.",
	"같은 흔함 장수 3명은 안흔함으로, 다른 흔함 2~3명은 새 장수로 조합됩니다.",
	"장수를 고르면 오른쪽 아래에 그 장수로 만들 수 있는 조합이 뜹니다.",
	"보스는 제한 시간 안에 잡아야 합니다. 시간이 끝나면 성이 무너집니다.",
	"적이 한도까지 쌓이면 패배합니다. 위쪽 게이지를 늘 확인하세요.",
	"근접 장수는 길가에, 원거리 장수는 안쪽에 두면 좋습니다.",
	"보옥은 보스·도전·미션에서 얻고, 점괘로 높은 등급 장수를 부를 수 있습니다.",
	"희귀 이상 장수는 기력이 차면 고유 기술을 씁니다.",
	"N키로 다음 진을 일찍 부르면 남은 시간만큼 금화를 더 받습니다.",
]

static func chapter(wave: int) -> Dictionary:
	return CHAPTERS[chapter_index(wave)]

static func chapter_index(wave: int) -> int:
	if wave > 30:
		return ((wave - 1) / 5) % CHAPTERS.size()   # 무한 진격: 장을 다시 돈다
	return clampi((maxi(wave, 1) - 1) / 5, 0, CHAPTERS.size() - 1)
