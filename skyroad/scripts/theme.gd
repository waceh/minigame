extends RefCounted
# 코스별 시각 테마: 하늘(성운)·안개·길·장식

const THEMES := [
	{ # 0 성운 산책로: 보라·청록 성운, 잔잔한 소행성
		"neb_a": Color("5a3aa8"), "neb_b": Color("1fb5c9"), "space": Color("060a22"),
		"fog": Color("1a1848"), "road": Color("1c2a5e"), "road2": Color("223470"), "edge": Color("6fe3ff"),
		"planet": Color("e8a0ff"), "planet_pos": Vector3(-0.55, 0.22, -0.8), "planet_size": 0.16, "ring": true,
		"deco": "asteroid", "rock": Color("4a4a6a"), "accent": Color("b48cff"),
	},
	{ # 1 유성 지대: 주황 유성우, 거친 바위
		"neb_a": Color("a8402a"), "neb_b": Color("e0a040"), "space": Color("120812"),
		"fog": Color("2a1420"), "road": Color("2a1e3a"), "road2": Color("332548"), "edge": Color("ffb35a"),
		"planet": Color("ff8a50"), "planet_pos": Vector3(0.6, 0.3, -0.75), "planet_size": 0.1, "ring": false,
		"deco": "meteor", "rock": Color("5a3a32"), "accent": Color("ff7a3a"),
	},
	{ # 2 푸른 성단: 짙은 파랑, 빛나는 성단, 수정
		"neb_a": Color("1a4ad0"), "neb_b": Color("60e0ff"), "space": Color("030a1e"),
		"fog": Color("0c1e4a"), "road": Color("142a5a"), "road2": Color("18326a"), "edge": Color("7affe6"),
		"planet": Color("60a0ff"), "planet_pos": Vector3(-0.4, 0.4, -0.8), "planet_size": 0.22, "ring": true,
		"deco": "crystal", "rock": Color("2a4a8a"), "accent": Color("7affe6"),
	},
	{ # 3 얼음 혜성길: 차가운 청백, 혜성 꼬리
		"neb_a": Color("3a6a9a"), "neb_b": Color("d0f0ff"), "space": Color("081420"),
		"fog": Color("1a3048"), "road": Color("2a4a6a"), "road2": Color("33587a"), "edge": Color("e0faff"),
		"planet": Color("c0e8ff"), "planet_pos": Vector3(0.5, 0.18, -0.85), "planet_size": 0.14, "ring": false,
		"deco": "ice", "rock": Color("a0c8e0"), "accent": Color("bff4ff"),
	},
	{ # 4 붉은 화산 위성: 붉은 하늘, 용암 바위
		"neb_a": Color("8a1a1a"), "neb_b": Color("ff6a2a"), "space": Color("140606"),
		"fog": Color("3a0e0a"), "road": Color("2e1a1e"), "road2": Color("3a2024"), "edge": Color("ff5a3a"),
		"planet": Color("ff4a2a"), "planet_pos": Vector3(-0.5, 0.12, -0.85), "planet_size": 0.3, "ring": false,
		"deco": "lava", "rock": Color("2a1a18"), "accent": Color("ffb03a"),
	},
	{ # 5 은하 중심 우체국: 금빛 은하 중심
		"neb_a": Color("6a3aa0"), "neb_b": Color("ffd27a"), "space": Color("0a0818"),
		"fog": Color("221a3a"), "road": Color("221e48"), "road2": Color("2a2656"), "edge": Color("ffe08a"),
		"planet": Color("fff0c0"), "planet_pos": Vector3(0.0, 0.25, -1.0), "planet_size": 0.12, "ring": true,
		"deco": "galaxy", "rock": Color("4a3a6a"), "accent": Color("ffe08a"),
	},
]

static func get_theme(level: int) -> Dictionary:
	return THEMES[clampi(level, 0, THEMES.size() - 1)]
