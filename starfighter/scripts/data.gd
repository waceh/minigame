extends RefCounted
# 스타 편대: 오리온 방어선 — 게임 데이터

const ENEMIES = {
	"d": {"name": "드론", "hp": 1, "score": 100, "color": "ffbd69", "r": 16},
	"s": {"name": "스트라이커", "hp": 2, "score": 150, "color": "ff718e", "r": 17},
	"g": {"name": "거너", "hp": 4, "score": 300, "color": "b49bff", "r": 19},
	"h": {"name": "실드", "hp": 3, "score": 400, "color": "6bd8ff", "r": 20},
	"k": {"name": "카미카제", "hp": 1, "score": 120, "color": "ff5a3c", "r": 14},
	"m": {"name": "기뢰선", "hp": 4, "score": 350, "color": "9dff7a", "r": 19},
	"a": {"name": "에이스", "hp": 12, "score": 1000, "color": "fff07a", "r": 22},
}

# rows: 9칸 대형. 공백은 빈칸. streams: 대형 밖에서 날아드는 카미카제 수
const SECTORS = [
	{
		"name": "섹터 1 · 토성 고리 외곽", "short": "토성 고리", "boss": "argus",
		"sky": ["0a1530", "1a2550"], "planet": "e0b070",
		"waves": [
			{"rows": ["  ddddd  ", " ddddddd "], "dive": 2.6},
			{"rows": ["  sssss  ", "ddddddddd"], "dive": 2.3},
			{"rows": ["ddd   ddd", " ddddddd "], "streams": 10, "dive": 2.2},
			{"rows": [" g  g  g ", "sssssssss", "ddddddddd"], "dive": 2.0},
			{"rows": ["   aaa   ", "sssssssss", "ddddddddd"], "dive": 1.8},
		],
	},
	{
		"name": "섹터 2 · 소행성대", "short": "소행성대", "boss": "mauler",
		"sky": ["14101f", "2a1f33"], "planet": "a07050", "rocks": true,
		"waves": [
			{"rows": [" hhhhhhh ", "ddddddddd"], "dive": 2.2},
			{"rows": ["sssssssss", "sssssssss"], "streams": 12, "dive": 2.0},
			{"rows": [" m  m  m ", "hhhhhhhhh", "ddddddddd"], "dive": 1.9},
			{"rows": ["gg  a  gg", "sssssssss", "kkkkkkkkk"], "dive": 1.7},
			{"rows": [" hhhhhhh ", "m s s s m", "sssssssss", "ddddddddd"], "streams": 8, "dive": 1.6},
		],
	},
	{
		"name": "섹터 3 · 붉은 성운", "short": "붉은 성운", "boss": "seraph",
		"sky": ["2a0a1a", "4a1530"], "planet": "ff6b8a", "nebula": "ff4d6d",
		"waves": [
			{"rows": ["ggggggggg", "sssssssss"], "dive": 1.8},
			{"rows": ["a  hhh  a", "kkkkkkkkk", "kkkkkkkkk"], "streams": 14, "dive": 1.6},
			{"rows": ["mmm   mmm", "ggggggggg", "ddddddddd"], "dive": 1.6},
			{"rows": ["hhhhhhhhh", "sssssssss", "sssssssss"], "streams": 10, "dive": 1.5},
			{"rows": [" aa   aa ", "ggggggggg", "hhhhhhhhh", "sssssssss"], "dive": 1.4},
		],
	},
	{
		"name": "섹터 4 · 베일 함대 전선", "short": "함대 전선", "boss": "leviathan",
		"sky": ["0a0a14", "1a1a2e"], "planet": "8a8aa0", "fleet": true,
		"waves": [
			{"rows": ["hhhhhhhhh", "ggggggggg", "sssssssss"], "dive": 1.5},
			{"rows": ["m a m a m", "kkkkkkkkk", "kkkkkkkkk"], "streams": 16, "dive": 1.4},
			{"rows": ["ggggggggg", "hhhhhhhhh", "mmmmmmmmm"], "dive": 1.3},
			{"rows": ["aaaaaaaaa", "sssssssss"], "streams": 12, "dive": 1.3},
			{"rows": ["hhhhhhhhh", "ggggggggg", "aaa m aaa", "sssssssss"], "streams": 10, "dive": 1.2},
		],
	},
	{
		"name": "섹터 5 · 베일 코어", "short": "베일 코어", "boss": "core",
		"sky": ["1a0520", "3a0a3a"], "planet": "ff3060", "nebula": "a040ff", "core": true,
		"waves": [
			{"rows": ["aaaaaaaaa", "ggggggggg", "sssssssss"], "streams": 12, "dive": 1.2},
			{"rows": ["hhhhhhhhh", "mmmmmmmmm", "kkkkkkkkk", "kkkkkkkkk"], "streams": 16, "dive": 1.1},
			{"rows": ["gag a gag", "hhhhhhhhh", "sssssssss", "sssssssss"], "dive": 1.0},
			{"rows": ["aaaaaaaaa", "aaaaaaaaa", "mmmmmmmmm"], "streams": 20, "dive": 1.0},
			{"rows": ["ggggggggg", "hhhhhhhhh", "aaaaaaaaa", "sssssssss"], "streams": 14, "dive": 0.9},
		],
	},
]

const BOSSES = {
	"argus": {"name": "지휘함 ARGUS", "hp": 260, "color": "ff9f5a", "w": 150, "h": 70},
	"mauler": {"name": "채굴선 MAULER", "hp": 380, "color": "d0a070", "w": 170, "h": 80},
	"seraph": {"name": "위상체 SERAPH", "hp": 480, "color": "ff6bd8", "w": 120, "h": 100},
	"leviathan": {"name": "전함 LEVIATHAN", "hp": 640, "color": "9fb0d0", "w": 220, "h": 90},
	"core": {"name": "베일 코어", "hp": 900, "color": "ff3060", "w": 160, "h": 160},
}

const SHIPS = [
	{"id": "falcon", "name": "팔콘", "desc": "균형 잡힌 기본 기체", "speed": 330.0, "fire": 0.12, "lives": 3, "bombs": 2, "color": "66ebff", "unlock": 0},
	{"id": "lancer", "name": "랜서", "desc": "관통 레이저 · 빠른 연사 · 좁은 탄막", "speed": 360.0, "fire": 0.09, "lives": 3, "bombs": 2, "color": "b4ff6b", "unlock": 2},
	{"id": "bastion", "name": "바스티온", "desc": "넓은 산탄 · 생명 +1 · 폭탄 +1 · 느림", "speed": 285.0, "fire": 0.15, "lives": 4, "bombs": 3, "color": "ffb36b", "unlock": 4},
]

const UPGRADES = [
	{"id": "armor", "name": "보조 장갑", "desc": "시작 생명 +1", "max": 2, "cost": [400, 1200]},
	{"id": "bombs", "name": "폭탄 적재", "desc": "시작 폭탄 +1", "max": 2, "cost": [300, 900]},
	{"id": "power", "name": "예열 출력", "desc": "시작 화력 단계 +1", "max": 2, "cost": [500, 1500]},
	{"id": "rapid", "name": "연사 장치", "desc": "연사 속도 +10%", "max": 3, "cost": [300, 800, 1600]},
	{"id": "magnet", "name": "회수 자석", "desc": "크레딧 회수 범위 증가", "max": 2, "cost": [200, 600]},
]

# 화자: 유나(조종사), 한 대령, MIRA(AI), 베일
const STORY = {
	"intro": [
		["해설", "2187년. 인류의 개척선단이 오리온 방어선 너머에 정착한 지 30년."],
		["해설", "어느 날, 성간 공허에서 '베일'이라 불리는 기계 군단이 깨어났다."],
		["한 대령", "스타 편대, 응답하라. 방어선 외곽이 뚫렸다. 남은 전투기는 너희뿐이다."],
		["유나", "스타 리더, 출격합니다. MIRA, 무장 상태는?"],
		["MIRA", "모든 시스템 정상. 행운을 빌어요, 유나."],
	],
	"before": [
		[["한 대령", "베일 선발대가 토성 고리 사이에 숨어 있다. 정찰기부터 쓸어버려라."], ["MIRA", "지휘함 신호 포착. 편대를 정리하면 모습을 드러낼 거예요."]],
		[["MIRA", "베일이 소행성대에서 자원을 채굴하고 있어요. 바위를 조심하세요."], ["유나", "채굴선을 부수면 놈들의 보급이 끊기겠군."]],
		[["한 대령", "붉은 성운 안쪽에서 이상한 신호가 잡힌다. 마치… 사람의 목소리 같군."], ["MIRA", "센서가 흔들려요. 위상체 SERAPH가 공간을 비틀고 있어요."]],
		[["한 대령", "베일 본대가 방어선으로 진군 중이다. 여기서 막지 못하면 끝이다."], ["유나", "전함 LEVIATHAN… 크기만 크다고 이기는 게 아니란 걸 보여주지."]],
		[["MIRA", "베일 코어에 도착했어요. 모든 베일은 여기서 명령을 받아요."], ["유나", "MIRA, 끝까지 같이 가자."], ["MIRA", "…네. 마지막까지요."]],
	],
	"after": [
		[["유나", "ARGUS 격추!"], ["MIRA", "잔해에서 데이터를 회수했어요. 베일은 소행성대에서 함선을 찍어내고 있어요."]],
		[["한 대령", "훌륭하다. 놈들의 보급선이 끊겼다."], ["MIRA", "그런데… 채굴선의 설계도가 우리 함대 것과 똑같아요."]],
		[["SERAPH", "…돌아가… 우리는… 너희를… 지키려고…"], ["MIRA", "SERAPH는 원래 인류의 방어 AI였어요. 베일은 폭주한 우리 자신이에요."], ["유나", "그래도 멈춰야 해. 누군가는."]],
		[["한 대령", "LEVIATHAN 격침! 코어로 가는 길이 열렸다."], ["한 대령", "유나, 돌아오면 한 잔 사지. 꼭 돌아와라."]],
		[["베일", "명령… 보호… 모든 위협을… 제거…"], ["MIRA", "이제 쉬어도 돼. 우리가 이어받을게."], ["해설", "베일 코어가 멈추자, 수천 척의 기계 함선이 별빛 속에서 조용히 잠들었다."], ["해설", "오리온 방어선에 다시 평화가 찾아왔다. 스타 편대의 이름은 오래도록 전해졌다."], ["해설", "— THE END —  (아케이드 모드에서 최고 점수에 도전하세요)"]],
	],
}
