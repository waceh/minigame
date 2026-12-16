"""하늘 발판 도트 그래픽 생성기: python3 tools/make_art.py (jumpking 폴더에서 실행)
모든 그림은 1 도트 = 화면 2px 기준으로 그린다."""
from PIL import Image, ImageDraw, ImageFont
import math, random, os, sys

OUT = os.path.join(os.path.dirname(__file__), '..', 'art')
os.makedirs(OUT, exist_ok=True)

def hexc(h, a=255):
    h = h.lstrip('#')
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)

def mix(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(4))

OUTLINE = hexc('2a1824')
FOX = {
    'o': OUTLINE, 'f': hexc('f78c34'), 'd': hexc('d2602a'), 'c': hexc('fff0d6'), 'C': hexc('e8cfae'),
    'k': hexc('22161e'), 'w': hexc('ffffff'), 'p': hexc('ffa5b0'), 'r': hexc('ff8a96'),
    's': hexc('e23e48'), 'S': hexc('a82436'), 'y': hexc('ffd866'), 'Y': hexc('ffffff'),
}

def paint(rows, pal):
    h = len(rows); w = len(rows[0])
    im = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    for y, r in enumerate(rows):
        assert len(r) == w, (y, r, len(r), w)
        for x, ch in enumerate(r):
            if ch != '.' and ch != ' ':
                im.putpixel((x, y), pal[ch])
    return im

# ───────────── 여우 콩이 (16x16, 정면 기준 · 꼬리는 왼쪽 = 오른쪽을 바라봄) ─────────────
def M(left):
    return [l + l[::-1] for l in left]

def put_raw(g, r, c, ch, only_empty=False):
    put(g, r, c, ch, only_empty)

def put(g, r, c, ch, only_empty=False):
    if 0 <= r < len(g) and 0 <= c < len(g[0]):
        if only_empty and g[r][c] != '.':
            return
        g[r][c] = ch

def head(top_pad=0):
    h = M([
        "........",
        "..o.....",
        ".opo....",
        ".oppoooo",
        ".off.fff".replace('.', 'f', 1) if False else ".offffff",
        "offfffff",
        "offfffff",
        "offfffff",
        "offrfccc",
        "occccccc",
        ".occcccc",
    ])
    return ["." * 16] * top_pad + h

def body(kind):
    if kind == 'stand':
        b = M(["..osssss", "...offcc", "..offfcc", "..odffcc", "...odooo"])
    elif kind == 'walk1':
        b = M(["..osssss", "...offcc", "..offfcc", "..odffcc", "...odooo"])
        b[4] = "...oddoooooo.o.."[:16]
        b[4] = "..odo.ooooodo..."
    elif kind == 'walk2':
        b = M(["..osssss", "...offcc", "..offfcc", "..odffcc", "...odooo"])
        b[4] = "...odoooo.o.odo."[:16]
        b[4] = "...odooooo.odo.."
    elif kind == 'jump':
        b = M(["..osssss", "...offcc", "...offcc", "...odfcc", "....odo."])
    elif kind == 'squash':
        b = M([".oosssss", ".offffcc", ".oddffcc", "..oooooo"])
    return b

def face(g, top, eyes='open', mouth='smile', off=0, look=1):
    def put(g, r, c, ch, o=False): put_raw(g, r, c + off, ch, o)
    # 눈: 4-5열, 10-11열 / top 행부터 2줄
    for ex in (4, 10):
        if eyes == 'open':
            for dy in (0, 1):
                put(g, top + dy, ex, 'k'); put(g, top + dy, ex + 1, 'k')
            put(g, top, ex + (1 if look > 0 else 0), 'w')
        elif eyes == 'blink':
            put(g, top + 1, ex, 'k'); put(g, top + 1, ex + 1, 'k')
        elif eyes == 'happy':
            put(g, top, ex, 'k'); put(g, top, ex + 1, 'k')
            put(g, top + 1, ex - 1 if ex == 4 else ex + 2, 'k')
            put(g, top + 1, ex + 2 if ex == 4 else ex - 1, 'k')
            put(g, top, ex, 'k')
        elif eyes == 'focus':
            if ex == 4:
                put(g, top, ex, 'k'); put(g, top + 1, ex + 1, 'k'); put(g, top + 1, ex, 'f')
            else:
                put(g, top, ex + 1, 'k'); put(g, top + 1, ex, 'k')
        elif eyes == 'wide':
            for dy in (0, 1):
                put(g, top + dy, ex, 'k'); put(g, top + dy, ex + 1, 'k')
            put(g, top - 1, ex, 'k'); put(g, top - 1, ex + 1, 'k')
            put(g, top, ex, 'w'); put(g, top, ex + 1, 'w')
    put(g, top + 3, 7, 'k'); put(g, top + 3, 8, 'k')
    if mouth == 'smile':
        put(g, top + 4, 7, 'r'); put(g, top + 4, 8, 'r')
    elif mouth == 'open':
        put(g, top + 4, 7, 'S'); put(g, top + 4, 8, 'S'); put(g, top + 5, 7, 'k'); put(g, top + 5, 8, 'k')
    elif mouth == 'o':
        put(g, top + 4, 7, 'S'); put(g, top + 4, 8, 'S')
    elif mouth == 'flat':
        put(g, top + 4, 7, 'k'); put(g, top + 4, 8, 'k')

TAIL = [
    ".oo..",
    "occo.",
    "occfo",
    "offfo",
    ".offfo",
    "..oddo",
]

def pad(rows, l=2, r=2, t=2):
    w = len(rows[0]) + l + r
    return ["." * w] * t + ["." * l + x + "." * r for x in rows]

def stamp(g, art, row, col, only_empty=True):
    for dr, line in enumerate(art):
        for dc, ch in enumerate(line):
            if ch != '.':
                put(g, row + dr, col + dc, ch, only_empty)

def fox_frame(kind):
    # 16x16 몸을 그린 뒤 20x18로 넓혀 꼬리·목도리 끝·팔을 붙인다
    eyes, mouth, htop, bkind, tail_row, extra = 'open', 'none', 0, 'stand', 10, []
    if kind == 'blink': eyes = 'blink'
    if kind in ('walk1', 'walk2'): bkind = kind; tail_row = 10 if kind == 'walk1' else 11
    if kind == 'look_up': mouth = 'none'
    if kind == 'crouch': eyes, mouth, htop, bkind, tail_row = 'focus', 'flat', 1, 'squash', 12
    if kind == 'charged': eyes, mouth, htop, bkind, tail_row = 'wide', 'flat', 1, 'squash', 11
    if kind == 'jump': eyes, mouth, bkind, tail_row = 'happy', 'open', 'jump', 11; extra = [(9, 2, ["o", "c"]), (9, 17, ["o", "c"])]
    if kind == 'fall': eyes, mouth, bkind, tail_row = 'wide', 'o', 'jump', 8; extra = [(8, 1, ["oo", "oc"]), (8, 17, ["oo", "co"])]
    if kind == 'land': eyes, mouth, htop, bkind, tail_row = 'blink', 'smile', 1, 'squash', 12
    if kind == 'cheer': eyes, mouth, bkind, tail_row = 'happy', 'open', 'jump', 9; extra = [(7, 2, ["o", "c", "c"]), (7, 17, ["o", "c", "c"])]
    if kind == 'splat':
        return [
            "....................",
            "....................",
            "....................",
            "....................",
            "....................",
            "....................",
            "....................",
            "....................",
            "....................",
            "....................",
            "....................",
            "............o..o....",
            ".oo........opooopo..",
            "occo.oooo.offffffo..",
            "occfoffffoosfffkkfo.",
            ".offffffffssffffcckk",
            "..oddoddoooooooccco.",
            "...oo..odo.odo.ooo..",
        ]
    rows = head(htop) + body(bkind)
    rows = rows[:16]
    g = [list(r) for r in pad(rows)]
    ftop = 7 + htop if kind != 'look_up' else 6
    face(g, ftop, eyes, mouth, 2)
    stamp(g, TAIL, tail_row, 0)
    # 목도리 끝 (바람에 날림)
    srow = 13 + htop
    sc = 16
    stamp(g, ["ss", ".So", "..o"] if kind not in ('jump', 'fall', 'cheer') else ["sso", ".SSo", "..o"], srow, sc)
    for r_, c_, art in extra:
        stamp(g, art, r_, c_)
    return [''.join(r) for r in g]

FOX_FRAMES = ['idle', 'blink', 'walk1', 'walk2', 'crouch', 'charged', 'jump', 'fall', 'land', 'splat', 'cheer', 'look_up']

def make_fox():
    sheet = Image.new('RGBA', (20 * len(FOX_FRAMES), 18), (0, 0, 0, 0))
    for i, k in enumerate(FOX_FRAMES):
        rows = fox_frame(k)
        assert len(rows) == 18 and len(rows[0]) == 20, (k, len(rows), len(rows[0]))
        sheet.alpha_composite(paint(rows, FOX), (i * 20, 0))
    sheet.save(os.path.join(OUT, 'fox.png'))
    return sheet


# ───────────── 발판 타일: 구역마다 16x18 (왼끝 4 · 가운데 8 반복 · 오른끝 4) ─────────────
# 0-1행은 표면 위 장식, 2-10행은 실제 발판(9도트 = 18px), 11-17행은 아래로 늘어진 장식
TW, TH, TOP = 16, 18, 2

def tile_sheet():
    sheet = Image.new('RGBA', (TW, TH * 6), (0, 0, 0, 0))
    for z in range(6):
        sheet.alpha_composite(make_tile(z), (0, z * TH))
    sheet.save(os.path.join(OUT, 'tiles.png'))
    return sheet

def make_tile(z):
    im = Image.new('RGBA', (TW, TH), (0, 0, 0, 0))
    px = {}
    def lc(x):  # 가운데 조각은 8열 주기로 반복되도록
        return (x - 4) % 8 if 4 <= x < 12 else (None)
    def solid_mask(x, y):
        # 끝 모서리 둥글리기
        if y < TOP or y > TOP + 8:
            return False
        if x == 0 and (y == TOP or y >= TOP + 7): return False
        if x == 15 and (y == TOP or y >= TOP + 7): return False
        if x in (0, 15) and y == TOP + 6 and z in (2,): return False
        if x in (1, 14) and y == TOP + 8: return False
        if z == 2:  # 구름: 아래쪽이 더 둥글다
            if x in (0, 15) and y >= TOP + 5: return False
            if x in (1, 14) and y >= TOP + 7: return False
        return True
    rnd = random.Random(z * 101)
    if z == 0:   # 바람숲: 풀 + 흙
        g1, g2, g3 = hexc('a6e55a'), hexc('6cc04a'), hexc('3f8f3c')
        d1, d2, d3 = hexc('a0673a'), hexc('7e4a2a'), hexc('5c3420')
        for y in range(TH):
            for x in range(TW):
                if not solid_mask(x, y): continue
                k = (x * 7) % 8
                r = y - TOP
                if r == 0: c = g1
                elif r == 1: c = g2 if (x + 1) % 5 else g1
                elif r == 2: c = g3 if x % 3 != 1 else g2
                elif r == 3 and x % 4 == 2: c = g3
                else:
                    c = d1 if r < 6 else d2
                    if (x * 5 + r * 3) % 11 == 0: c = d3
                    if (x * 3 + r * 7) % 13 == 1: c = hexc('c08a52')
                px[(x, y)] = c
        for x in (1, 6, 9, 13):
            px[(x, 1)] = g1
        px[(6, 0)] = g1; px[(13, 0)] = g2
        for x, l in ((3, 3), (8, 2), (12, 4)):
            for i in range(l): px[(x, TOP + 9 + i)] = d3 if i < l - 1 else hexc('3c2418')
    elif z == 1:  # 잊힌 성벽: 이끼 낀 돌벽돌
        s1, s2, s3, mo = hexc('d6c3a4'), hexc('b09c82'), hexc('7c6a5c'), hexc('5e4e46')
        m1, m2 = hexc('8fc060'), hexc('5f9446')
        for y in range(TH):
            for x in range(TW):
                if not solid_mask(x, y): continue
                r = y - TOP
                c = s1 if r <= 1 else s2
                if r >= 6: c = s3
                if r in (3, 6): c = mo
                off = 0 if r < 3 else (4 if r < 6 else 0)
                if r not in (3, 6) and (x + off) % 8 == 0 and r > 0: c = mo
                if r == 0 and x % 5 in (1, 2): c = m1
                if r == 1 and x % 5 == 1: c = m2
                px[(x, y)] = c
        for x, l in ((5, 4), (10, 2)):
            for i in range(l): px[(x, TOP + 9 + i)] = m2 if i % 2 == 0 else m1
        px[(2, 1)] = m1; px[(9, 1)] = m1
    elif z == 2:  # 구름 다리
        w1, w2, w3 = hexc('ffffff'), hexc('e2ecff'), hexc('a8bce6')
        for y in range(TH):
            for x in range(TW):
                if not solid_mask(x, y): continue
                r = y - TOP
                c = w1 if r < 4 else (w2 if r < 7 else w3)
                if r == 3 and x % 6 == 3: c = w2
                px[(x, y)] = c
        # 위로 솟은 뭉게
        for x in (2, 3, 4, 8, 9, 13):
            px[(x, 1)] = w1
        for x in (3, 9):
            px[(x, 0)] = w1
        for x in (6, 11):
            px[(x, TOP + 9)] = w3
    elif z == 3:  # 얼음 첨탑
        sn, sn2 = hexc('ffffff'), hexc('d8ecff')
        i1, i2, i3 = hexc('9ad8f4'), hexc('5ea8dc'), hexc('3a74b0')
        for y in range(TH):
            for x in range(TW):
                if not solid_mask(x, y): continue
                r = y - TOP
                if r <= 1: c = sn
                elif r == 2: c = sn2 if x % 3 else sn
                else:
                    c = i1 if r < 5 else (i2 if r < 7 else i3)
                    if (x + r) % 8 == 0: c = hexc('e8f8ff')
                    if (x + r) % 8 == 1 and r < 7: c = hexc('c4ecff')
                px[(x, y)] = c
        for x in (2, 3, 7, 11, 12):
            px[(x, 1)] = sn
        px[(3, 0)] = sn; px[(11, 0)] = sn
        for x, l in ((2, 5), (6, 3), (10, 6), (14, 2)):
            for i in range(l):
                px[(x, TOP + 9 + i)] = hexc('c4ecff') if i < l - 1 else hexc('e8f8ff')
    elif z == 4:  # 별빛 정원: 자수정 받침 + 금테
        g1, g2 = hexc('ffe27a'), hexc('c89a30')
        p1, p2, p3 = hexc('8a62c8'), hexc('6a44a6'), hexc('4a2c7e')
        for y in range(TH):
            for x in range(TW):
                if not solid_mask(x, y): continue
                r = y - TOP
                if r == 0: c = g1
                elif r == 1: c = g2
                else:
                    c = p1 if r < 4 else (p2 if r < 7 else p3)
                    if (x * 3 + r) % 9 == 0: c = hexc('7cf4e0')
                px[(x, y)] = c
        for x, l in ((3, 4), (8, 2), (12, 5)):
            for i in range(l):
                px[(x, TOP + 9 + i)] = hexc('b89cff') if i < l - 1 else hexc('e4d8ff')
                if i < l - 2: px[(x + 1, TOP + 9 + i)] = hexc('8a62c8')
    else:  # 지름길 황금 발판
        a1, a2, a3 = hexc('fff2a0'), hexc('ffd24a'), hexc('d89a20')
        for y in range(TH):
            for x in range(TW):
                if not solid_mask(x, y): continue
                r = y - TOP
                c = a1 if r < 2 else (a2 if r < 6 else a3)
                if (x - r) % 8 == 0 and 1 < r < 7: c = hexc('fffbe0')
                px[(x, y)] = c
    # 외곽선: 투명과 맞닿은 칸 (가운데 조각은 좌우가 이어진 것으로 본다)
    def solid(x, y):
        if 4 <= x < 12 or x < 0 or x > 15:
            xx = 4 + ((x - 4) % 8)
        else:
            xx = x
        return (xx, y) in px
    outline = OUTLINE if z != 5 else hexc('8a5a10')
    if z == 2: outline = hexc('6a7cb8')
    if z == 3: outline = hexc('2a4a80')
    for y in range(TH):
        for x in range(TW):
            if (x, y) in px:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= ny < TH and solid(nx, ny):
                    if 4 <= x < 12 and dx != 0:
                        continue
                    im.putpixel((x, y), outline)
                    break
    for (x, y), c in px.items():
        im.putpixel((x, y), c)
    return im

# ───────────── 장식 소품: 구역마다 16x16 칸 4개 ─────────────
def deco_sheet():
    sheet = Image.new('RGBA', (16 * 4, 16 * 5), (0, 0, 0, 0))
    P = {'o': OUTLINE, 'g': hexc('6cc04a'), 'G': hexc('3f8f3c'), 'l': hexc('a6e55a'), 'r': hexc('ff6a7a'), 'y': hexc('ffd866'),
         'w': hexc('ffffff'), 'b': hexc('9a6a3a'), 'B': hexc('6a4228'), 'm': hexc('e84848'), 'c': hexc('fff0d6'), 'p': hexc('b89cff'),
         'P': hexc('7a56c0'), 't': hexc('7cf4e0'), 'T': hexc('3cb8b0'), 's': hexc('d6c3a4'), 'S': hexc('9c8878'), 'i': hexc('c4ecff'),
         'I': hexc('7ab8e0'), 'f': hexc('ffb030'), 'F': hexc('ff6020'), 'k': hexc('22161e'), 'n': hexc('ff9ab0'), 'v': hexc('5f9446')}
    art = [
        [  # 바람숲: 꽃, 버섯, 덤불, 작은 나무
            ["................"]*9 + ["....o.....o.....", "...oro...oyo....", "....o.....o.....", "....g..o..g.....", "....g.ogo.g.....", "...vgvogo.g.....", "...vvvvvvvv....."],
            ["................"]*8 + [".....ooooo......", "....ommwmmo.....", "...ommmmmwmo....", "...ooooooooo....", ".....ocwco......", ".....occco......", ".....occco......", "....oooooooo...."],
            ["................"]*9 + ["....oooo.oo.....", "...ogglgoggo....", "..oglllggglgo...", "..ogggggggggo...", "..oGgGggGggGo...", "..oGGGGGGGGGo...", "...oooooooooo..."],
            ["................"]*3 + [".......oo.......", "......oggo......", ".....ogllgo.....", ".....ogggGo.....", "....oglgggGo....", "....ogggGgGo....", "...ogglgggGGo...", "...oGgggGGGGo...", "....ooooooooo...", ".......oBo......", ".......obo......", ".......oBo......", ".....oooooo....."],
        ],
        [  # 성벽: 부러진 기둥, 등불, 돌무더기, 깃발
            ["................"]*3 + ["....oooooo......", "...ossssso......", "...osSssso......", "....osSso.......", "....ossSo.......", "....osSso.......", "....ossSo.......", "....osSso.......", "....ossSo.......", "...ossssso......", "..oSSSSSSSo.....", "..ooooooooo....."],
            ["................"]*5 + [".......o........", "......oyo.......", ".....oyfyo......", ".....ofFfo......", ".....oyfyo......", "......ooo.......", ".......o........", ".......o........", ".......o........", "......ooo......."],
            ["................"]*10 + [".....oooo.......", "....ossSo.oo....", "...osssSoosso...", "..ossSSssSSSso..", "..oooooooooooo.."],
            ["................"]*3 + ["....oooooo......", "....ommmmmo.....", "....omymmmo.....", "....ommmmo......", "....ommmo.......", "....oo..........", "....oB..........", "....oB..........", "....oB..........", "....oB..........", "....oB..........", "...oooo........."],
        ],
        [  # 구름: 작은 새, 무지개 조각, 바람개비, 뭉게
            ["................"]*10 + [".......oo.......", "......owwo......", ".....owwwoyo....", "....owwwwwo.....", ".....oooooo.....", "......o..o......"],
            ["................"]*9 + [".....oooooo.....", "....ommmmmmo....", "...offffffffo...", "..oyyo....oyyo..", "..ogo......ogo..", "..oo........oo..", "................"],
            ["................"]*5 + ["......o.........", ".....omo..o.....", "......omooyo....", ".......oBoo.....", "......oyooto....", ".....oy..oto....", "......o...o.....", ".......oBo......", ".......oBo......", ".......oBo......", "......ooooo....."],
            ["................"]*10 + [".....ooo........", "...oowwwoooo....", "..owwwwwwwwwo...", "..oiwwwwwwiio...", "...oooooooooo...", "................"],
        ],
        [  # 얼음: 눈사람, 눈더미, 얼음 결정, 펭귄 발자국 대신 작은 전나무
            ["................"]*4 + [".....oooo.......", "....owwwwo......", "....owkwko......", "....owwfwo......", ".....oooo.......", "...ommmmmmo.....", "...owwwwwwo.....", "..owwwkwwwwo....", "..owwwwwwwio....", "..owwwkwwwio....", "...oiiiiiio.....", "....oooooo......"],
            ["................"]*11 + [".....oooo.......", "...oowwwwoo.....", "..owwwwwwwwoo...", "..oiwwwwiiiwo...", "...oooooooooo..."],
            ["................"]*6 + [".......o........", "......oio.......", ".....oiwio......", "....oiwwwio.....", ".....oiwio......", "......oio.......", "......oIo.......", ".....oIIIo......", "....ooooooo....."],
            ["................"]*2 + [".......oo.......", "......owwo......", ".....owGwwo.....", "......oGGo......", ".....owGGwo.....", "....oGGwGGGo....", ".....oGGGwo.....", "....owGGGGwo....", "...oGGGwGGGGo...", "...ooooooooooo..", ".......oBo......", ".......oBo......", "......ooooo....."],
        ],
        [  # 별빛 정원: 빛나는 꽃, 수정 무리, 별 등불, 버섯
            ["................"]*8 + ["......oo........", ".....otto.......", "....ottwto......", ".....otto.......", "......oT........", "....oooTooo.....", "...oPTTTTTPo....", "...ooooooooo...."],
            ["................"]*6 + [".......o........", "......opo.......", "......opo...o...", "..o..opwpo.opo..", ".opo.oppPo.opo..", ".opPoopwpPoopPo.", ".oppoopppPoopPo.", ".oPPPPPPPPPPPPo.", "..oooooooooooo.."],
            ["................"]*3 + ["......oooo......", ".....oyyyyo.....", "....oyywyyyo....", "....oyyyyyyo....", ".....oyyyyo.....", "......oooo......", ".......oo.......", ".......oo.......", ".......oo.......", ".......oo.......", "......oooo......", ".....oPPPPo.....", ".....oooooo....."],
            ["................"]*7 + ["....oooooo......", "...otTttTtto....", "..otwttwtTtto...", "..oooooooooo....", ".....occo.......", ".....occo.......", ".....occo.......", "....oooooo......", "................"],
        ],
    ]
    for z in range(5):
        for i in range(4):
            rows = art[z][i]
            rows = (rows + ["." * 16] * 16)[:16]
            rows = [r.ljust(16, '.')[:16] for r in rows]
            sheet.alpha_composite(paint(rows, P), (i * 16, z * 16))
    sheet.save(os.path.join(OUT, 'deco.png'))

# ───────────── 아이템: 별(4프레임), 깃발(3), 종 신전(3) ─────────────
def star_poly(cx, cy, r1, r2, sx=1.0, rot=-math.pi / 2):
    pts = []
    for i in range(10):
        a = rot + i * math.pi / 5
        r = r1 if i % 2 == 0 else r2
        pts.append((cx + math.cos(a) * r * sx, cy + math.sin(a) * r))
    return pts

def items_sheet():
    sheet = Image.new('RGBA', (16 * 8, 16 * 3), (0, 0, 0, 0))
    # 별 반짝 회전: 너비 비율
    for i, sx in enumerate([1.0, 0.7, 0.25, 0.7]):
        im = Image.new('RGBA', (16, 16), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        d.polygon(star_poly(7.5, 8.2, 7.6, 3.4, sx), fill=OUTLINE)
        d.polygon(star_poly(7.5, 8.2, 6.2, 2.6, sx), fill=hexc('ffc93a'))
        d.polygon(star_poly(7.5, 7.6, 4.2, 1.8, sx * 0.9), fill=hexc('ffe98a'))
        if sx > 0.5:
            im.putpixel((6, 6), hexc('ffffff'))
            im.putpixel((6, 5), hexc('fffbe0'))
        sheet.alpha_composite(im, (i * 16, 0))
    # 별 반짝이 (작은 십자)
    for i, n in enumerate([1, 2, 3]):
        im = Image.new('RGBA', (16, 16), (0, 0, 0, 0))
        for k in range(-n, n + 1):
            im.putpixel((7 + k, 7), hexc('ffffff')); im.putpixel((7, 7 + k), hexc('ffffff'))
        sheet.alpha_composite(im, ((4 + i) * 16, 0))
    # 캠프 깃발: 0 내려감, 1-2 펄럭
    F = {'o': OUTLINE, 'B': hexc('6a4228'), 'b': hexc('9a6a3a'), 'g': hexc('8890a0'), 'G': hexc('5a6070'),
         'r': hexc('ff5a5a'), 'R': hexc('c03040'), 'y': hexc('ffd866'), 'w': hexc('ffffff')}
    flags = [
        ["..oo............", "..oyo...........", "..oo............", "..ob............", "..ob............", "..ob............", "..ob............", "..ob............", "..obooooo.......", "..obgggggo......", "..obggGgggo.....", "..obgggggo......", "..oboooooo......", "..ob............", ".oooo...........", "oBBBBo.........."],
        ["..oo............", "..oyo...........", "..oooooooo......", "..obrrrrrro.....", "..obrryrrrro....", "..obrryyrrrro...", "..obrrrrrrro....", "..obRRRRRRo.....", "..oboooooo......", "..ob............", "..ob............", "..ob............", "..ob............", "..ob............", ".oooo...........", "oBBBBo.........."],
        ["..oo............", "..oyo...........", "..ooooooo.......", "..obrrrrroo.....", "..obrryrrrrro...", "..obrryyrrrrro..", "..obrrrrrrrro...", "..obRRRRRoo.....", "..oboooo........", "..ob............", "..ob............", "..ob............", "..ob............", "..ob............", ".oooo...........", "oBBBBo.........."],
    ]
    for i, f in enumerate(flags):
        sheet.alpha_composite(paint(f, F), (i * 16, 16))
    # 정상의 종 (32x16 칸 두 개를 이어 씀: 0, 1, 2 기울기)
    for i, ang in enumerate([0, -0.35, 0.35]):
        im = Image.new('RGBA', (32, 32), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        # 기둥과 지붕
        d.rectangle((4, 8, 6, 31), fill=OUTLINE); d.rectangle((5, 9, 5, 31), fill=hexc('b0703a'))
        d.rectangle((25, 8, 27, 31), fill=OUTLINE); d.rectangle((26, 9, 26, 31), fill=hexc('b0703a'))
        d.polygon([(0, 9), (16, 0), (31, 9)], fill=OUTLINE)
        d.polygon([(3, 8), (16, 2), (28, 8)], fill=hexc('e04a4a'))
        d.line([(4, 8), (27, 8)], fill=hexc('a02838'))
        d.rectangle((6, 10, 25, 10), fill=OUTLINE)
        # 종
        bell = Image.new('RGBA', (32, 32), (0, 0, 0, 0))
        bd = ImageDraw.Draw(bell)
        bd.polygon([(16, 11), (11, 14), (10, 21), (8, 24), (24, 24), (22, 21), (21, 14)], fill=OUTLINE)
        bd.polygon([(16, 12), (12, 14), (11, 21), (9, 23), (23, 23), (21, 21), (20, 14)], fill=hexc('ffc93a'))
        bd.line([(13, 14), (12, 21)], fill=hexc('fff2a0'))
        bd.line([(10, 22), (22, 22)], fill=hexc('d89a20'))
        bd.rectangle((15, 24, 17, 26), fill=OUTLINE); bd.point((16, 25), fill=hexc('ffd866'))
        bell = bell.rotate(math.degrees(ang), center=(16, 11), resample=Image.NEAREST)
        im.alpha_composite(bell)
        sheet.alpha_composite(im, (i * 32, 32 - 16) if False else (64 + i * 0, 0)) if False else None
        big = sheet.crop((0, 0, 1, 1))
        items_bells.append(im)
    bells = Image.new('RGBA', (96, 32), (0, 0, 0, 0))
    for i, im in enumerate(items_bells):
        bells.alpha_composite(im, (i * 32, 0))
    sheet.save(os.path.join(OUT, 'items.png'))
    bells.save(os.path.join(OUT, 'bell.png'))

items_bells = []

# ───────────── HUD 아이콘·숫자 ─────────────
DIGITS = {
    '0': ["01110", "10011", "10101", "10101", "11001", "10001", "01110"],
    '1': ["00100", "01100", "00100", "00100", "00100", "00100", "01110"],
    '2': ["01110", "10001", "00001", "00110", "01000", "10000", "11111"],
    '3': ["11110", "00001", "00001", "01110", "00001", "00001", "11110"],
    '4': ["00010", "00110", "01010", "10010", "11111", "00010", "00010"],
    '5': ["11111", "10000", "11110", "00001", "00001", "10001", "01110"],
    '6': ["00110", "01000", "10000", "11110", "10001", "10001", "01110"],
    '7': ["11111", "00001", "00010", "00100", "01000", "01000", "01000"],
    '8': ["01110", "10001", "10001", "01110", "10001", "10001", "01110"],
    '9': ["01110", "10001", "10001", "01111", "00001", "00010", "01100"],
    'm': ["00000", "00000", "11010", "10101", "10101", "10101", "10101"],
    ':': ["00000", "00100", "00100", "00000", "00100", "00100", "00000"],
    '.': ["00000", "00000", "00000", "00000", "00000", "01100", "01100"],
    '/': ["00001", "00010", "00010", "00100", "01000", "01000", "10000"],
    'x': ["00000", "00000", "10001", "01010", "00100", "01010", "10001"],
    '+': ["00000", "00100", "00100", "11111", "00100", "00100", "00000"],
    '-': ["00000", "00000", "00000", "11111", "00000", "00000", "00000"],
    '!': ["00100", "00100", "00100", "00100", "00100", "00000", "00100"],
    ' ': ["00000"] * 7,
}
DIGIT_ORDER = "0123456789m:./x+-! "

def digits_sheet():
    # 각 글자 7x9 칸 (5x7 + 1도트 외곽선)
    im = Image.new('RGBA', (7 * len(DIGIT_ORDER), 9), (0, 0, 0, 0))
    for i, ch in enumerate(DIGIT_ORDER):
        g = DIGITS[ch]
        for y in range(7):
            for x in range(5):
                if g[y][x] == '1':
                    for dx in (-1, 0, 1):
                        for dy in (-1, 0, 1):
                            q = (i * 7 + 1 + x + dx, 1 + y + dy)
                            if im.getpixel(q)[3] == 0:
                                im.putpixel(q, OUTLINE)
        for y in range(7):
            for x in range(5):
                if g[y][x] == '1':
                    im.putpixel((i * 7 + 1 + x, 1 + y), (255, 255, 255, 255))
    im.save(os.path.join(OUT, 'digits.png'))

def icons_sheet():
    # 12x12: 별, 시계, 낙하, 깃발, 점프, 높이
    P = {'o': OUTLINE, 'y': hexc('ffc93a'), 'Y': hexc('ffe98a'), 'w': hexc('ffffff'), 'b': hexc('8fd0ff'), 'B': hexc('4a88d0'),
         'r': hexc('ff5a5a'), 'R': hexc('c03040'), 'f': hexc('f78c34'), 'c': hexc('fff0d6'), 'g': hexc('a6e55a'), 'k': hexc('22161e'), 'n': hexc('9a6a3a')}
    icons = [
        ["....oo......", "...oyyo.....", "..oyYYyo....", "ooyyYyyyoo..", "oyyyyyyyyo..", ".oyyyyyyo...", "..oyyyyo....", ".oyyoyyyo...", ".oyo..oyo...", ".oo....oo...", "............", "............"],
        ["...oooo.....", "..owwwwo....", ".owwkwwwo...", "owwwkwwwwo..", "owwwkkkwwo..", "owwwwwwwwo..", ".owwwwwwo...", "..owwwwo....", "...oooo.....", "............", "............", "............"],
        ["..o....o....", ".ofo..ofo...", ".offoooffo..", ".offffffo...", "offkfkfffo..", "offffffffo..", ".offccffo...", "..oooooo....", "....ww......", "...w..w.....", "....ww......", "............"],
        ["oo..........", "oyo.........", "oooooooo....", "onrrrrrro...", "onrrwrrrro..", "onrrrrrro...", "onRRRRRo....", "onoooooo....", "on..........", "on..........", "oooo........", "............"],
        ["....oo......", "...owwo.....", "..owwwwo....", ".owwwwwwo...", "oooowwoooo..", "...owwo.....", "...owwo.....", "...owwo.....", "...oooo.....", "............", "............", "............"],
    ]
    im = Image.new('RGBA', (12 * len(icons), 12), (0, 0, 0, 0))
    for i, a in enumerate(icons):
        im.alpha_composite(paint(a, P), (i * 12, 0))
    im.save(os.path.join(OUT, 'icons.png'))

# ───────────── 배경 (구역마다 먼 층 · 가까운 층, 480x200) ─────────────
BG_W, BG_H = 480, 200

def ridge(rnd, base, amp, freq, octaves=3):
    phases = [rnd.random() * 10 for _ in range(octaves)]
    out = []
    for x in range(BG_W):
        v = 0.0
        for o in range(octaves):
            f = freq * (2 ** o)
            v += math.sin(x * f + phases[o]) * amp / (1.7 ** o)
        out.append(base + v)
    return out

def bayer(x, y):
    m = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
    return (m[y % 4][x % 4] + 0.5) / 16.0

def fill_below(im, heights, col, col2=None, band=0):
    for x in range(BG_W):
        h = int(round(heights[x]))
        for y in range(max(0, h), BG_H):
            c = col
            if col2 is not None and band > 0:
                t = min(1.0, (y - h) / band)
                c = col if bayer(x, y) > t else col2
            im.putpixel((x, y), c)
        if 0 <= h - 1 < BG_H and h < BG_H:
            pass

def tree_pine(im, x, base, h, col, col2=None):
    for i in range(h):
        w = int((i / h) * h * 0.45) + 1
        y = base - h + i
        for dx in range(-w, w + 1):
            if 0 <= x + dx < BG_W and 0 <= y < BG_H:
                c = col
                if col2 and dx < -w * 0.3 and i % 3 != 0: c = col2
                im.putpixel((x + dx, y), c)
    for y in range(base, BG_H):
        if 0 <= x < BG_W: im.putpixel((x, y), col)

def blob(im, cx, cy, r, col, highlight=None, shade=None):
    for y in range(int(cy - r - 1), int(cy + r + 2)):
        for x in range(int(cx - r - 1), int(cx + r + 2)):
            if 0 <= x < BG_W and 0 <= y < BG_H:
                d = math.hypot(x - cx, (y - cy) * 1.05)
                if d <= r:
                    c = col
                    if shade and (y - cy) > r * 0.35: c = shade
                    if highlight and (x - cx) < -r * 0.2 and (y - cy) < -r * 0.3: c = highlight
                    im.putpixel((x, y), c)

def backgrounds():
    for z in range(5):
        rnd = random.Random(z * 77 + 3)
        far = Image.new('RGBA', (BG_W, BG_H), (0, 0, 0, 0))
        mid = Image.new('RGBA', (BG_W, BG_H), (0, 0, 0, 0))
        if z == 0:
            fill_below(far, ridge(rnd, 110, 14, 0.012), hexc('8cc6b4'), hexc('78b4a4'), 40)
            fill_below(far, ridge(rnd, 140, 10, 0.02), hexc('6fae96'), hexc('5c9c88'), 30)
            for i in range(60):
                x = rnd.randrange(BG_W); h = rnd.randrange(8, 16)
                tree_pine(far, x, 150 + rnd.randrange(-4, 6), h, hexc('5c9c88'))
            hs = ridge(rnd, 150, 8, 0.03)
            fill_below(mid, hs, hexc('3f8a5c'), hexc('2f7050'), 24)
            for i in range(75):
                x = rnd.randrange(BG_W); h = rnd.randrange(22, 44)
                tree_pine(mid, x, int(hs[x]) + 4, h, hexc('2f7a50'), hexc('256444'))
        elif z == 1:
            fill_below(far, ridge(rnd, 140, 10, 0.015), hexc('b86a7a'), hexc('a05a70'), 40)
            for i in range(9):
                x = rnd.randrange(10, BG_W - 30); w = rnd.randrange(10, 22); h = rnd.randrange(40, 90)
                for y in range(140 - h, BG_H):
                    for dx in range(w):
                        far.putpixel((x + dx, y), hexc('a05a70'))
                for dx in range(0, w, 4):
                    for y in range(140 - h - 4, 140 - h):
                        for k in range(2): far.putpixel((min(BG_W - 1, x + dx + k), y), hexc('a05a70'))
                far.putpixel((x + w // 2, 140 - h + 12), hexc('ffd27a'))
                far.putpixel((x + w // 2, 140 - h + 13), hexc('ffd27a'))
            fill_below(mid, ridge(rnd, 165, 6, 0.03), hexc('5a3450'))
            for i in range(6):
                x = rnd.randrange(0, BG_W - 60); w = rnd.randrange(40, 70); h = rnd.randrange(30, 60); top = 165 - h
                for y in range(top, BG_H):
                    for dx in range(w):
                        inside_arch = (dx > 8 and dx < w - 8 and y > top + 14 and math.hypot(dx - w / 2, (y - (top + 22)) * 1.2) > 0 and not (y < top + 22 and math.hypot(dx - w / 2, y - (top + 22)) > (w / 2 - 8)))
                        if inside_arch and y > top + 12:
                            continue
                        mid.putpixel((x + dx, y), hexc('5a3450'))
                for dx in range(0, w, 6):
                    for y in range(top - 4, top):
                        for k in range(3): mid.putpixel((min(BG_W - 1, x + dx + k), y), hexc('5a3450'))
        elif z == 2:
            for i in range(26):
                blob(far, rnd.randrange(BG_W), rnd.randrange(120, 170), rnd.randrange(14, 30), hexc('dfeeff'), hexc('ffffff'), hexc('c4d8f4'))
            fill_below(far, [168] * BG_W, hexc('c4d8f4'))
            for i in range(22):
                blob(mid, rnd.randrange(BG_W), rnd.randrange(150, 190), rnd.randrange(12, 24), hexc('ffffff'), None, hexc('e2ecff'))
            fill_below(mid, [188] * BG_W, hexc('e2ecff'))
        elif z == 3:
            hs = list(ridge(rnd, 120, 12, 0.02))
            for i in range(9):
                cx = rnd.randrange(BG_W); top = rnd.randrange(30, 90); half = rnd.randrange(50, 90)
                for x in range(max(0, cx - half), min(BG_W, cx + half)):
                    hs[x] = min(hs[x], top + abs(x - cx) * (150 - top) / half)
            for x in range(BG_W):
                for y in range(int(hs[x]), BG_H):
                    c = hexc('9cc0e0')
                    if y < hs[x] + 10 + (x * 7) % 5: c = hexc('f4fbff')
                    elif (x + y) % 9 == 0 and y < hs[x] + 30: c = hexc('b8d4ee')
                    far.putpixel((x, y), c)
            for i in range(16):
                x = rnd.randrange(BG_W); h = rnd.randrange(30, 80); w = rnd.randrange(3, 7)
                for k in range(h):
                    ww = int(w * (k / h)) + 1
                    for dx in range(-ww, ww + 1):
                        if 0 <= x + dx < BG_W:
                            mid.putpixel((x + dx, BG_H - h + k), hexc('5e8cc0') if dx < 0 else hexc('7aa8d8'))
            fill_below(mid, ridge(rnd, 180, 5, 0.04), hexc('5e8cc0'))
        elif z == 4:
            # 큰 달
            for y in range(BG_H):
                for x in range(BG_W):
                    d = math.hypot(x - 360, y - 50)
                    if d < 30:
                        c = hexc('fff4d0')
                        if math.hypot(x - 352, y - 44) < 6 or math.hypot(x - 370, y - 60) < 4 or math.hypot(x - 365, y - 38) < 3: c = hexc('ead8a8')
                        if d > 26 and bayer(x, y) < 0.5: c = hexc('ead8a8')
                        far.putpixel((x, y), c)
            for (cx, cy, w) in ((70, 120, 26), (190, 95, 18), (270, 140, 34), (430, 115, 22)):
                for y in range(cy - 3, cy + w):
                    for x in range(cx - w, cx + w + 1):
                        if y < cy:
                            ok = abs(x - cx) <= w - (cy - y)
                            c = hexc('7cc0a0') if y == cy - 3 or abs(x - cx) == w - (cy - y) else hexc('5aa088')
                        else:
                            half = w * (1 - (y - cy) / w) ** 1.6
                            ok = abs(x - cx) <= half
                            c = hexc('4a3a7a') if (x - cx) < half * 0.3 else hexc('3a2a62')
                        if ok and 0 <= x < BG_W:
                            far.putpixel((x, y), c)
                far.putpixel((cx - w // 2, cy - 4), hexc('7cf4e0')); far.putpixel((cx + w // 3, cy - 4), hexc('ffe27a'))
            fill_below(mid, ridge(rnd, 175, 6, 0.03), hexc('24184a'))
            for i in range(14):
                x = rnd.randrange(BG_W); h = rnd.randrange(16, 40)
                for k in range(h):
                    if 0 <= x < BG_W: mid.putpixel((x, BG_H - 25 - k if BG_H - 25 - k >= 0 else 0), hexc('24184a'))
                blob(mid, x, BG_H - 25 - h, rnd.randrange(5, 10), hexc('24184a'))
                for k in range(4):
                    gx, gy = x + rnd.randrange(-8, 8), BG_H - 25 - h + rnd.randrange(-6, 6)
                    if 0 <= gx < BG_W and 0 <= gy < BG_H: mid.putpixel((gx, gy), hexc('7cf4e0'))
        far.save(os.path.join(OUT, f'bg{z}_far.png'))
        mid.save(os.path.join(OUT, f'bg{z}_mid.png'))

# ───────────── 구름 조각 (하늘을 떠다님) ─────────────
def clouds():
    im = Image.new('RGBA', (64 * 3, 24), (0, 0, 0, 0))
    rnd = random.Random(5)
    for i in range(3):
        c = Image.new('RGBA', (64, 24), (0, 0, 0, 0))
        d = ImageDraw.Draw(c)
        puffs = [(12, 15, 7), (24, 11, 10), (38, 12, 9), (50, 16, 6)] if i == 0 else ([(14, 14, 8), (28, 12, 9), (42, 15, 7)] if i == 1 else [(16, 15, 6), (28, 13, 8), (40, 16, 5)])
        for (x, y, r) in puffs:
            d.ellipse((x - r, y - r, x + r, y + r), fill=hexc('ffffff'))
        d.rectangle((puffs[0][0], 16, puffs[-1][0], 21), fill=hexc('ffffff'))
        for x in range(64):
            for y in range(24):
                p = c.getpixel((x, y))
                if p[3] and y > 17: c.putpixel((x, y), hexc('dce8fa'))
        im.alpha_composite(c, (i * 64, 0))
    im.save(os.path.join(OUT, 'clouds.png'))

# ───────────── 시작 마을 (480x70: 위 50도트 풍경 + 아래 20도트 땅, 땅 윗면 = 세계 y 500) ─────────────
def village():
    W, H, G = 480, 70, 50
    im = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    rnd = random.Random(11)
    # 땅
    for x in range(W):
        for y in range(G, H):
            r = y - G
            c = hexc('a6e55a') if r == 0 else (hexc('6cc04a') if r == 1 else (hexc('3f8f3c') if r == 2 else hexc('8a5a34')))
            if r == 2 and x % 3 == 0: c = hexc('6cc04a')
            if r > 3 and (x * 5 + r * 3) % 11 == 0: c = hexc('6e4228')
            if r > 3 and (x * 3 + r * 7) % 17 == 0: c = hexc('b07a48')
            im.putpixel((x, y), c)
    for x in range(0, W, 3):
        if rnd.random() < 0.5: im.putpixel((x, G - 1), hexc('a6e55a'))
    # 큰 나무 (왼쪽 끝, 오른쪽 끝)
    for tx in (18, 455):
        d.rectangle((tx - 3, G - 22, tx + 3, G - 1), fill=OUTLINE)
        d.rectangle((tx - 2, G - 22, tx + 2, G - 1), fill=hexc('8a5a34'))
        d.point((tx - 1, G - 15), fill=hexc('6e4228'))
        for (dx, dy, r) in ((0, -32, 13), (-10, -24, 9), (10, -25, 10), (0, -42, 9)):
            d.ellipse((tx + dx - r - 1, G + dy - r - 1, tx + dx + r + 1, G + dy + r + 1), fill=OUTLINE)
        for (dx, dy, r) in ((0, -32, 13), (-10, -24, 9), (10, -25, 10), (0, -42, 9)):
            d.ellipse((tx + dx - r, G + dy - r, tx + dx + r, G + dy + r), fill=hexc('4aa048'))
        for (dx, dy, r) in ((-3, -36, 6), (-12, -27, 4), (6, -45, 4)):
            d.ellipse((tx + dx - r, G + dy - r, tx + dx + r, G + dy + r), fill=hexc('7ccc5a'))
        for k in range(5):
            d.point((tx + rnd.randrange(-12, 12), G - 30 + rnd.randrange(-10, 10)), fill=hexc('ff6a7a'))
    # 집 (콩이네)
    hx = 70
    d.rectangle((hx - 1, G - 27, hx + 41, G - 1), fill=OUTLINE)
    d.rectangle((hx, G - 26, hx + 40, G - 1), fill=hexc('f4d8a8'))
    for y in range(G - 24, G - 1, 4): d.line((hx, y, hx + 40, y), fill=hexc('e2c090'))
    d.rectangle((hx, G - 4, hx + 40, G - 1), fill=hexc('9c8878'))
    d.polygon([(hx - 6, G - 26), (hx + 20, G - 44), (hx + 46, G - 26)], fill=OUTLINE)
    d.polygon([(hx - 4, G - 27), (hx + 20, G - 42), (hx + 44, G - 27)], fill=hexc('e04a4a'))
    for k in range(3):
        y = G - 31 - k * 4
        d.line((hx + 2 + k * 6, y, hx + 38 - k * 6, y), fill=hexc('b83440'))
    d.rectangle((hx + 28, G - 46, hx + 33, G - 36), fill=OUTLINE); d.rectangle((hx + 29, G - 45, hx + 32, G - 37), fill=hexc('9c8878'))
    d.rectangle((hx + 16, G - 16, hx + 25, G - 1), fill=OUTLINE); d.rectangle((hx + 17, G - 15, hx + 24, G - 1), fill=hexc('9a6a3a'))
    d.point((hx + 23, G - 8), fill=hexc('ffd866'))
    for wx in (hx + 4, hx + 30):
        d.rectangle((wx - 1, G - 20, wx + 8, G - 11), fill=OUTLINE); d.rectangle((wx, G - 19, wx + 7, G - 12), fill=hexc('ffe39a'))
        d.line((wx + 3, G - 19, wx + 3, G - 12), fill=OUTLINE); d.line((wx, G - 16, wx + 7, G - 16), fill=OUTLINE)
        d.rectangle((wx - 1, G - 10, wx + 8, G - 9), fill=hexc('6cc04a'))
        d.point((wx + 1, G - 11), fill=hexc('ff6a7a')); d.point((wx + 5, G - 11), fill=hexc('ffd866'))
    # 우물
    wx = 170
    d.rectangle((wx - 1, G - 11, wx + 17, G - 1), fill=OUTLINE); d.rectangle((wx, G - 10, wx + 16, G - 1), fill=hexc('a8a8b8'))
    for y in (G - 7, G - 4): d.line((wx, y, wx + 16, y), fill=hexc('80808e'))
    d.rectangle((wx + 1, G - 26, wx + 2, G - 11), fill=OUTLINE); d.rectangle((wx + 14, G - 26, wx + 15, G - 11), fill=OUTLINE)
    d.polygon([(wx - 3, G - 24), (wx + 8, G - 31), (wx + 19, G - 24)], fill=OUTLINE)
    d.polygon([(wx - 1, G - 25), (wx + 8, G - 30), (wx + 17, G - 25)], fill=hexc('e04a4a'))
    d.line((wx + 8, G - 24, wx + 8, G - 16), fill=OUTLINE); d.rectangle((wx + 6, G - 16, wx + 10, G - 13), fill=hexc('9a6a3a'))
    # 표지판 (위쪽 화살표)
    sx = 400
    d.rectangle((sx, G - 14, sx + 1, G - 1), fill=hexc('6a4228'))
    d.rectangle((sx - 7, G - 22, sx + 8, G - 13), fill=OUTLINE); d.rectangle((sx - 6, G - 21, sx + 7, G - 14), fill=hexc('e8c080'))
    for i in range(4):
        d.line((sx - i, G - 20 + i, sx + 1 + i, G - 20 + i), fill=hexc('e04a4a'))
    d.rectangle((sx, G - 17, sx + 1, G - 15), fill=hexc('e04a4a'))
    # 울타리
    for k in range(9):
        x = 300 + k * 9
        d.rectangle((x, G - 10, x + 2, G - 1), fill=OUTLINE); d.point((x + 1, G - 11), fill=OUTLINE)
        d.rectangle((x + 1, G - 9, x + 1, G - 1), fill=hexc('e8c080'))
    d.line((299, G - 7, 380, G - 7), fill=hexc('b08a5a')); d.line((299, G - 4, 380, G - 4), fill=hexc('b08a5a'))
    # 꽃·풀
    for k in range(40):
        x = rnd.randrange(4, W - 4)
        if 60 < x < 125 or 165 < x < 192: continue
        c = [hexc('ffd866'), hexc('ff6a7a'), hexc('ffffff'), hexc('b89cff')][k % 4]
        if k % 3 == 0:
            im.putpixel((x, G - 1), hexc('3f8f3c')); im.putpixel((x, G - 2), c)
        else:
            im.putpixel((x, G - 1), hexc('6cc04a')); im.putpixel((x + 1, G - 2), hexc('6cc04a'))
    im.save(os.path.join(OUT, 'village.png'))

# ───────────── 로고 ─────────────
def logo():
    path = os.path.join(os.path.dirname(__file__), '..', 'fonts', 'NotoSansKR.ttf')
    font = ImageFont.truetype(path, 30)
    try: font.set_variation_by_name('Black')
    except Exception: pass
    text = "하늘 발판"
    tmp = Image.new('L', (220, 60), 0)
    d = ImageDraw.Draw(tmp)
    d.fontmode = '1'
    d.text((8, 2), text, font=font, fill=255)
    bbox = tmp.getbbox()
    tmp = tmp.crop((bbox[0] - 4, bbox[1] - 4, bbox[2] + 4, bbox[3] + 6))
    w, h = tmp.size
    im = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    mask = [[tmp.getpixel((x, y)) > 127 for x in range(w)] for y in range(h)]
    top = min(y for y in range(h) for x in range(w) if mask[y][x]); bot = max(y for y in range(h) for x in range(w) if mask[y][x])
    # 그림자 (2도트 아래)
    for y in range(h):
        for x in range(w):
            if mask[y][x]:
                for dy in (1, 2, 3):
                    for dx in (-1, 0, 1):
                        if 0 <= y + dy < h and 0 <= x + dx < w: im.putpixel((x + dx, y + dy), hexc('2a1824'))
    for y in range(h):
        for x in range(w):
            if mask[y][x]:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, -1), (1, -1), (-1, 1)):
                    if 0 <= y + dy < h and 0 <= x + dx < w and not mask[y + dy][x + dx]: im.putpixel((x + dx, y + dy), hexc('2a1824'))
    for y in range(h):
        for x in range(w):
            if mask[y][x]:
                t = (y - top) / max(1, bot - top)
                c = hexc('fffbe0') if t < 0.3 else (hexc('ffd866') if t < 0.62 else hexc('ff9a3a'))
                if 0.28 < t < 0.36 and bayer(x, y) < 0.5: c = hexc('ffd866')
                if 0.6 < t < 0.68 and bayer(x, y) < 0.5: c = hexc('ffd866')
                im.putpixel((x, y), c)
    im.save(os.path.join(OUT, 'logo.png'))

if __name__ == '__main__':
    make_fox(); tile_sheet(); deco_sheet(); items_sheet(); digits_sheet(); icons_sheet(); backgrounds(); clouds(); village(); logo()
    if len(sys.argv) > 1:
        names = ['fox', 'tiles', 'deco', 'items', 'bell', 'digits', 'icons', 'clouds', 'logo', 'village'] + [f'bg{z}_{l}' for z in range(5) for l in ('far', 'mid')]
        ims = [Image.open(os.path.join(OUT, n + '.png')) for n in names]
        y = 0; sheet = Image.new('RGBA', (1000, 4000), hexc('6eb4d8')); xx = 0; rowh = 0
        for im in ims:
            k = 4 if im.width < 200 else 2
            im = im.resize((im.width * k, im.height * k), Image.NEAREST)
            if xx + im.width > 1000: xx = 0; y += rowh + 8; rowh = 0
            sheet.alpha_composite(im, (xx, y)); xx += im.width + 8; rowh = max(rowh, im.height)
        sheet.crop((0, 0, 1000, y + rowh)).save(sys.argv[1])
