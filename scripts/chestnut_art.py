"""밤송이 수비대 도트 그래픽 생성기. 실행(저장소 루트): python3 scripts/chestnut_art.py
결과는 img/chestnut/ 에 저장한다. 1도트 = PNG 1픽셀이며 게임에서 정수 배율로 키운다."""
from pathlib import Path
import math, random
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parents[1] / 'img' / 'chestnut'
OUT.mkdir(parents=True, exist_ok=True)


def c(h, a=255):
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def R(*hs):  # 밝음, 기본, 그림자, 깊은 그림자
    return [c(h) for h in hs]


INK, WHITE = c('1d1526'), c('ffffff')
CREAM = R('fff4dc', 'f6d8a8', 'd4a876', '96704e')
QUILL = R('c89a70', '96664a', '643e34', '3e2430')
RED = R('ff9a7a', 'e8483e', 'aa2838', '661830')
SHROOM_B = R('d0a8f4', '9a68d0', '6a4298', '40285e')
SHELL = R('ffd06a', 'ee9430', 'b45a1e', '6e3014')
SNAIL = R('c8f0a0', '84c860', '4e8c48', '2a5434')
WASP = R('fff09a', 'f8c428', 'c48416', '7a4c10')
WING = R('ffffff', 'd4ecfa', '9abce0', '647cb4')
WOOD = R('d8a468', 'a4723e', '6e4628', '40261a')
GREEN = R('c4f47a', '74cc4a', '3e8e3c', '22583a')
SCARF = R('8ee8d8', '3fb4a4', '277a74', '1a4e4e')
GOLD = R('fff6b0', 'ffce3c', 'd08c20', '845216')


def new(w, h):
    im = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def outline(im, col=INK):
    w, h = im.size
    src = im.copy().load()
    out = im.load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                if 0 <= x + dx < w and 0 <= y + dy < h and src[x + dx, y + dy][3]:
                    out[x, y] = col
                    break
    return im


def blob(d, box, ramp, keep=None):
    """타원을 4단계로 음영 처리. keep(x,y)가 거짓이면 그리지 않는다."""
    x0, y0, x1, y1 = box
    cx, cy, rx, ry = (x0 + x1) / 2, (y0 + y1) / 2, (x1 - x0 + 1) / 2, (y1 - y0 + 1) / 2
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            u, v = (x - cx) / rx, (y - cy) / ry
            if u * u + v * v > 1 or (keep and not keep(x, y)):
                continue
            k = u * .45 + v * .9
            d.point((x, y), ramp[0 if k < -.55 else 1 if k < .25 else 2 if k < .7 else 3])


def eye(d, x, y, tall=3):
    d.rectangle((x, y, x + 1, y + tall - 1), INK)
    d.point((x, y), WHITE)


def sheet(name, frames, w, h):
    im = Image.new('RGBA', (w * len(frames[0]), h * len(frames)), (0, 0, 0, 0))
    for j, row in enumerate(frames):
        for i, f in enumerate(row):
            im.paste(f, (i * w, j * h))
    im.save(OUT / name)


# ───────── 주인공 고슴도치 (36x34): 대기 2, 던지기, 아픔, 기쁨 ─────────
def hedgehog(pose):
    im, d = new(36, 34)
    b = 1 if pose == 'idle1' else 0
    # 등 가시: 뒤로 뻗은 삼각형 여러 겹
    cx, cy = 17, 15 + b
    for ring, (rad, col) in enumerate([(17, QUILL[3]), (15, QUILL[2]), (12, QUILL[1])]):
        for i in range(11):
            a = math.pi * (0.86 + i * 0.128) + ring * .06
            tip = (cx + rad * math.cos(a), cy + rad * .93 * math.sin(a))
            l = (cx + 8 * math.cos(a - .32), cy + 8 * math.sin(a - .32))
            r = (cx + 8 * math.cos(a + .32), cy + 8 * math.sin(a + .32))
            d.polygon([tip, l, r], col)
    blob(d, (7, 6 + b, 28, 26 + b), QUILL)
    for x, y in [(11, 7), (17, 5), (23, 7), (8, 12)]:
        d.line([(x, y + b), (x + 1, y + 1 + b)], QUILL[0])
    # 발
    blob(d, (10, 28, 16, 32), CREAM)
    blob(d, (20, 28, 26, 32), CREAM)
    # 몸과 큰 얼굴
    blob(d, (11, 21 + b, 25, 31), CREAM)
    blob(d, (8, 9 + b, 28, 25 + b), CREAM)
    for x, y in [(8, 9), (9, 8), (27, 9)]:
        blob(d, (x - 1, y + b, x + 3, y + 4 + b), CREAM)
    d.polygon([(13, 9 + b), (18, 13 + b), (23, 9 + b), (21, 7 + b), (15, 7 + b)], QUILL[2])
    d.line([(15, 8 + b), (18, 11 + b)], QUILL[1])
    if pose == 'hurt':
        for x in (13, 22):
            d.line([(x - 1, 14), (x + 1, 16), (x - 1, 18)] if x < 18 else [(x + 1, 14), (x - 1, 16), (x + 1, 18)], INK)
    elif pose == 'happy':
        for x in (13, 22):
            d.line([(x - 1, 17), (x, 15), (x + 1, 15), (x + 2, 17)], INK)
    else:
        eye(d, 12, 14 + b, 4)
        eye(d, 22, 14 + b, 4)
    d.rectangle((9, 19 + b, 11, 20 + b), c('ff8a8a'))
    d.rectangle((25, 19 + b, 27, 20 + b), c('ff8a8a'))
    d.rectangle((16, 18 + b, 20, 20 + b), INK)
    d.point((17, 18 + b), WHITE)
    if pose in ('throw', 'happy'):
        d.rectangle((17, 22, 19, 23), RED[2])
    else:
        d.line([(16, 22 + b), (18, 23 + b), (20, 22 + b)], INK)
    # 목도리
    d.rectangle((10, 25 + b, 26, 27 + b), SCARF[1])
    d.line([(10, 25 + b), (26, 25 + b)], SCARF[0])
    d.polygon([(23, 27 + b), (27, 27 + b), (28, 31), (25, 31)], SCARF[2])
    # 손
    if pose == 'throw':
        blob(d, (27, 12, 32, 17), CREAM)
        blob(d, (6, 25, 11, 30), CREAM)
    elif pose == 'happy':
        blob(d, (3, 14, 8, 19), CREAM)
        blob(d, (28, 14, 33, 19), CREAM)
    else:
        blob(d, (8, 25 + b, 13, 29 + b), CREAM)
        blob(d, (23, 25 + b, 28, 29 + b), CREAM)
    return outline(im)


sheet('hog.png', [[hedgehog(p) for p in ('idle0', 'idle1', 'throw', 'hurt', 'happy')]], 36, 34)


# ───────── 적 (28x26, 2프레임 + 맞았을 때) ─────────
def mushroom(f, cap=RED):
    im, d = new(28, 26)
    s = f
    blob(d, (7, 11 + s, 21, 24), CREAM)
    blob(d, (6, 21, 12, 24), CREAM)
    blob(d, (16, 21, 22, 24), CREAM)
    blob(d, (2, 1 + s * 2, 25, 21 + s), cap, keep=lambda x, y: y <= 12 + s)
    d.line([(4, 12 + s), (23, 12 + s)], cap[3])
    for x, y, r in [(6, 6, 3), (17, 3, 4), (21, 8, 2)]:
        d.ellipse((x, y + s * 2, x + r, y + r - 1 + s * 2), WHITE)
    eye(d, 9, 15 + s)
    eye(d, 17, 15 + s)
    d.line([(8, 14 + s), (11, 15 + s)], INK)
    d.line([(20, 14 + s), (17, 15 + s)], INK)
    d.line([(12, 21), (13, 20), (15, 20), (16, 21)], INK)
    return outline(im)


def snail(f):
    im, d = new(28, 26)
    s = f
    blob(d, (2, 18, 26 - s, 24), SNAIL)
    blob(d, (3, 8 + s, 14, 21), SNAIL)
    for x in (5, 11):
        d.line([(x, 9 + s), (x - 1 + s, 4 + s)], SNAIL[2], width=2)
        blob(d, (x - 3 + s, 1 + s, x + 1 + s, 5 + s), SNAIL)
    blob(d, (10 - s, 3 + s, 26 - s, 20), SHELL)
    d.arc((13 - s, 6 + s, 23 - s, 16 + s), 0, 300, SHELL[3])
    d.arc((16 - s, 9 + s, 20 - s, 13 + s), 120, 420, SHELL[3])
    d.arc((12 - s, 5 + s, 22 - s, 15 + s), 190, 260, SHELL[0])
    eye(d, 5, 12 + s)
    eye(d, 10, 12 + s)
    d.line([(6, 17 + s), (9, 17 + s)], INK)
    d.point([(4, 15 + s), (12, 15 + s)], c('ff8a8a'))
    return outline(im)


def wasp(f):
    im, d = new(28, 26)
    s = f
    wy = 1 if f == 0 else 6
    blob(d, (1, wy, 10, wy + 8), WING)
    blob(d, (18, wy, 26, wy + 8), WING)
    blob(d, (7, 5 + s, 21, 23 + s), WASP)
    for y in (17, 21):
        d.line([(8, y + s), (20, y + s)], INK, width=2)
    d.polygon([(12, 23 + s), (16, 23 + s), (14, 25)], WING[3])
    for x in (10, 17):
        d.line([(x, 5 + s), (x - 2 if x < 14 else x + 2, 1 + s)], INK)
    eye(d, 10, 10 + s)
    eye(d, 17, 10 + s)
    d.line([(9, 8 + s), (12, 10 + s)], INK)
    d.line([(19, 8 + s), (16, 10 + s)], INK)
    d.line([(12, 14 + s), (16, 14 + s)], INK)
    d.point((13, 15 + s), WHITE)
    return outline(im)


def stump(f):
    im, d = new(28, 26)
    s = f
    d.polygon([(5, 6 + s), (23, 6 + s), (24, 21), (27, 25), (19, 23), (14, 25), (9, 23), (1, 25), (4, 21)], WOOD[1])
    d.polygon([(19, 7 + s), (23, 7 + s), (24, 21), (26, 24), (19, 22)], WOOD[2])
    for x in (8, 13, 21):
        d.line([(x, 19), (x, 22)], WOOD[3])
    d.line([(6, 8 + s), (6, 19)], WOOD[0])
    blob(d, (5, 2 + s, 23, 10 + s), CREAM)
    d.arc((9, 4 + s, 19, 8 + s), 0, 360, CREAM[2])
    blob(d, (17, 0 + s, 24, 5 + s), GREEN)
    d.rectangle((8, 13 + s, 11, 16 + s), INK)
    d.rectangle((17, 13 + s, 20, 16 + s), INK)
    d.rectangle((9, 14 + s, 10, 15 + s), GOLD[1])
    d.rectangle((18, 14 + s, 19, 15 + s), GOLD[1])
    d.line([(7, 11 + s), (12, 13 + s)], WOOD[3])
    d.line([(21, 11 + s), (16, 13 + s)], WOOD[3])
    d.line([(11, 20), (13, 18), (15, 20), (17, 18)], INK)
    return outline(im)


def flash(im):
    out = im.copy()
    p = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = p[x, y]
            if a and (r, g, b) != INK[:3]:
                p[x, y] = ((r + 510) // 3, (g + 510) // 3, (b + 510) // 3, a)
    return out


def beetle(f):
    im, d = new(28, 26)
    s = f
    shell = R('9ab4f0', '4c68c0', '30448c', '1c2858')
    for x in (3, 21):                      # 다리
        d.line([(x + 2, 17 + s), (x - s, 22)], INK, width=2)
        d.line([(x + 2, 21), (x + s, 25)], INK, width=2)
    blob(d, (4, 7 + s, 23, 23), shell)
    d.line([(14, 16 + s), (14, 22)], shell[3])
    blob(d, (7, 7 + s, 20, 17 + s), R('6a6a90', '45456a', '2e2e4c', '1e1e34'))
    d.polygon([(12, 8 + s), (12, 4 + s), (8, 1 + s), (10, 0 + s), (14, 3 + s), (18, 0 + s), (20, 1 + s), (16, 4 + s), (16, 8 + s)], WOOD[1])
    d.line([(13, 4 + s), (13, 7 + s)], WOOD[0])
    for x in (9, 16):
        d.rectangle((x, 11 + s, x + 2, 13 + s), WHITE)
        d.rectangle((x + 1, 12 + s, x + 2, 13 + s), INK)
    # 밑을 감싼 쇠 배받이 (아래에서는 안 통한다는 표시)
    d.rectangle((6, 21, 21, 24), R('ffffff', 'c9d2de', '8a95aa', '596178')[1])
    d.line([(7, 21), (20, 21)], WHITE)
    d.line([(6, 24), (21, 24)], c('596178'))
    for x in (8, 13, 19):
        d.point((x, 22), c('596178'))
    return outline(im)


rows = []
for fn in (mushroom, snail, wasp, stump, beetle):
    frames = [fn(0), fn(1)]
    rows.append(frames + [flash(frames[0])])
sheet('foes.png', rows, 28, 26)


# ───────── 대장: 포자 임금 (56x52) ─────────
def king(f):
    im, d = new(56, 52)
    s = f
    blob(d, (12, 24 + s, 43, 49), CREAM)
    blob(d, (10, 43, 23, 50), CREAM)
    blob(d, (32, 43, 45, 50), CREAM)
    blob(d, (3, 6 + s * 2, 52, 44 + s), SHROOM_B, keep=lambda x, y: y <= 26 + s)
    d.line([(6, 26 + s), (49, 26 + s)], SHROOM_B[3])
    for x, y, r in [(9, 16, 7), (38, 12, 8), (25, 20, 4), (46, 21, 3)]:
        blob(d, (x, y + s * 2, x + r, y + r - 2 + s * 2), R('ffffff', 'fff0a0', 'e8c860', 'b89030'))
    d.polygon([(19, 11 + s * 2), (19, 1 + s * 2), (23, 5 + s * 2), (28, 0 + s * 2), (33, 5 + s * 2), (37, 1 + s * 2), (37, 11 + s * 2)], GOLD[1])
    d.line([(20, 10 + s * 2), (36, 10 + s * 2)], GOLD[2])
    d.line([(20, 3 + s * 2), (20, 9 + s * 2)], GOLD[0])
    d.rectangle((27, 5 + s * 2, 29, 8 + s * 2), RED[1])
    for x in (18, 33):
        d.rectangle((x, 30 + s, x + 4, 35 + s), INK)
        d.rectangle((x + 1, 31 + s, x + 2, 32 + s), WHITE)
        d.point((x + 3, 34 + s), RED[1])
    d.line([(15, 27 + s), (24, 30 + s)], INK, width=2)
    d.line([(40, 27 + s), (31, 30 + s)], INK, width=2)
    # 콧수염
    blob(d, (15, 36 + s, 28, 41 + s), R('ffffff', 'e8e4f4', 'b8b4cc', '807c98'))
    blob(d, (27, 36 + s, 40, 41 + s), R('ffffff', 'e8e4f4', 'b8b4cc', '807c98'))
    d.rectangle((25, 42 + s, 30, 44 + s), RED[3])
    return outline(im)


def queen(f):
    im, d = new(56, 52)
    s = f
    wy = 10 if f == 0 else 18
    blob(d, (1, wy, 19, wy + 15), WING)
    blob(d, (36, wy, 54, wy + 15), WING)
    for x in (8, 45):
        d.line([(x, wy + 4), (x + 3, wy + 10)], WING[2])
    blob(d, (15, 24 + s, 40, 49), WASP)                 # 배
    for y in (36, 43):
        d.rectangle((18, y, 37, y + 2), INK)
    d.polygon([(25, 48), (30, 48), (28, 51)], WING[3])
    blob(d, (12, 8 + s, 43, 33 + s), WASP)              # 큰 머리
    for x, tx in ((18, 12), (37, 43)):
        d.line([(x, 10 + s), (tx, 2 + s)], INK, width=2)
        blob(d, (tx - 2, 0 + s, tx + 2, 4 + s), QUILL)
    d.polygon([(20, 11 + s), (19, 2 + s), (24, 6 + s), (28, 0 + s), (32, 6 + s), (36, 2 + s), (35, 11 + s)], GOLD[1])
    d.line([(21, 10 + s), (34, 10 + s)], GOLD[2])
    d.line([(21, 5 + s), (21, 8 + s)], GOLD[0])
    d.rectangle((27, 5 + s, 29, 8 + s), RED[1])
    for x in (18, 32):
        d.rectangle((x, 18 + s, x + 5, 24 + s), INK)
        d.rectangle((x + 1, 19 + s, x + 2, 20 + s), WHITE)
        d.point((x + 4, 23 + s), RED[0])
        d.line([(x, 17 + s), (x - 2 if x < 28 else x + 7, 15 + s)], INK)
    d.line([(17, 14 + s), (24, 17 + s)], INK, width=2)
    d.line([(38, 14 + s), (31, 17 + s)], INK, width=2)
    d.rectangle((14, 25 + s, 17, 26 + s), c('ff8a8a'))
    d.rectangle((38, 25 + s, 41, 26 + s), c('ff8a8a'))
    d.polygon([(25, 27 + s), (31, 27 + s), (28, 30 + s)], RED[2])
    d.polygon([(19, 32 + s), (28, 37 + s), (37, 32 + s), (34, 31 + s), (22, 31 + s)], R('ffffff', 'e8e4f4', 'b8b4cc', '807c98')[1])
    return outline(im)


def elder(f):
    im, d = new(56, 52)
    s = f
    d.polygon([(11, 12 + s), (44, 12 + s), (46, 42), (54, 50), (40, 46), (34, 50), (28, 46), (21, 50), (15, 46), (1, 50), (9, 42)], WOOD[1])
    d.polygon([(37, 13 + s), (44, 13 + s), (46, 42), (52, 49), (38, 45)], WOOD[2])
    for x in (15, 22, 34, 40):
        d.line([(x, 38), (x - 1, 45)], WOOD[3])
    d.line([(13, 15 + s), (12, 38)], WOOD[0], width=2)
    for box, ramp in (((3, 4, 20, 17), GREEN), ((36, 4, 53, 17), GREEN), ((14, 0, 42, 13), GREEN)):
        blob(d, (box[0], box[1] + s, box[2], box[3] + s), ramp)
    for x, y in ((9, 8), (26, 3), (47, 9)):
        d.ellipse((x, y + s, x + 2, y + 2 + s), RED[1])
    for x in (17, 32):
        d.rectangle((x, 21 + s, x + 6, 26 + s), INK)
        d.rectangle((x + 2, 23 + s, x + 4, 25 + s), GOLD[1])
        d.point((x + 2, 23 + s), WHITE)
    moss = R('dce8c0', 'b0c890', '80a064', '547442')
    blob(d, (13, 16 + s, 26, 21 + s), moss)
    blob(d, (29, 16 + s, 42, 21 + s), moss)
    blob(d, (25, 25 + s, 30, 33 + s), WOOD)
    blob(d, (13, 30 + s, 28, 39 + s), moss)
    blob(d, (27, 30 + s, 42, 39 + s), moss)
    d.polygon([(20, 37 + s), (35, 37 + s), (28, 45)], moss[2])
    d.rectangle((25, 36 + s, 30, 37 + s), INK)
    # 단단한 밑동 테
    d.rectangle((10, 45, 45, 48), c('8a95aa'))
    d.line([(11, 45), (44, 45)], c('ffffff'))
    d.line([(10, 48), (45, 48)], c('596178'))
    for x in range(14, 45, 7):
        d.point((x, 46), c('596178'))
    return outline(im)


boss_rows = []
for fn in (king, queen, elder):
    frames = [fn(0), fn(1)]
    boss_rows.append(frames + [flash(frames[0])])
sheet('boss.png', boss_rows, 56, 52)


# ───────── 밤송이(공) 9x9 2프레임 ─────────
def burr(f, spike=GREEN, core=QUILL):
    im, d = new(9, 9)
    pts = [(4, 0), (8, 4), (4, 8), (0, 4)] if f == 0 else [(1, 1), (7, 1), (7, 7), (1, 7)]
    for p in pts:
        d.line([(4, 4), p], spike[0])
    blob(d, (2, 2, 6, 6), core)
    d.point((3, 3), CREAM[0])
    return outline(im)


# 행: 보통, 불, 관통
sheet('burr.png', [[burr(0, s, k), burr(1, s, k)] for s, k in ((GREEN, QUILL), (GOLD[1:] + GOLD[:1], RED), (WING, R('ffffff', '8cbcf6', '4c7fd6', '30509c')))], 9, 9)


# ───────── 재주 아이콘 16x16 (perks.png 칸 순서는 data.js 의 icon) ─────────
def perk(kind):
    im, d = new(16, 16)
    steel = R('ffffff', 'c9d2de', '8a95aa', '596178')
    if kind == 'fire':
        d.polygon([(8, 1), (11, 5), (13, 4), (14, 9), (12, 14), (4, 14), (2, 9), (4, 5), (6, 7)], RED[1])
        d.polygon([(8, 6), (11, 10), (10, 14), (6, 14), (5, 10)], GOLD[1])
        d.rectangle((7, 11, 8, 13), GOLD[0])
    elif kind == 'pierce':
        d.polygon([(13, 1), (14, 2), (9, 11), (5, 7)], steel[1])
        d.line([(12, 3), (7, 8)], steel[0])
        d.line([(4, 7), (9, 12)], GOLD[1], width=2)
        d.line([(5, 11), (2, 14)], WOOD[1], width=2)
    elif kind == 'bank':
        d.rectangle((1, 1, 3, 14), WOOD[1])
        d.line([(1, 1), (1, 14)], WOOD[0])
        d.line([(12, 14), (5, 8), (12, 3)], GOLD[1], width=2)
        d.polygon([(14, 1), (9, 2), (13, 7)], GOLD[0])
    elif kind == 'more':
        blob(d, (2, 5, 13, 14), WOOD)
        d.rectangle((5, 3, 10, 5), WOOD[2])
        d.line([(4, 5), (11, 5)], RED[1])
        d.line([(8, 8), (8, 12)], GREEN[0], width=2)
        d.line([(6, 10), (10, 10)], GREEN[0], width=2)
    elif kind == 'heart':
        d.polygon([(2, 8), (14, 8), (12, 13), (10, 14), (6, 14), (4, 13)], CREAM[1])
        d.line([(3, 8), (13, 8)], SHELL[1], width=2)
        d.line([(6, 2), (5, 4), (6, 6)], WHITE)
        d.line([(10, 2), (9, 4), (10, 6)], WHITE)
    elif kind == 'guard':
        for x in (1, 5, 9):
            blob(d, (x, 5, x + 5, 12), GREEN)
        for x in (3, 11):
            d.rectangle((x, 7, x + 1, 14), WOOD[1])
        d.line([(1, 10), (14, 10)], WOOD[0])
    else:
        d.polygon([(7, 1), (8, 1), (14, 7), (13, 12), (10, 14), (5, 14), (2, 12), (1, 7)], SHELL[2])
        blob(d, (3, 4, 12, 13), SHELL)
        d.rectangle((4, 12, 11, 13), CREAM[1])
        d.line([(11, 2), (13, 4)], WHITE)
        d.line([(13, 2), (11, 4)], WHITE)
    return outline(im)


sheet('perks.png', [[perk(k) for k in ('fire', 'pierce', 'bank', 'more', 'heart', 'guard', 'lucky')]], 16, 16)


# ───────── 타격 연출 24x24 4프레임: 펑(쓰러짐), 타닥(맞음), 챙(튕김) ─────────
def fx(kind, f):
    im, d = new(24, 24)
    if kind == 'poof':
        for i in range(6):
            a = i * math.pi / 3 + .3
            x, y, r = 12 + math.cos(a) * (2 + f * 2.4), 12 + math.sin(a) * (2 + f * 2.4), 4 - f
            d.ellipse((x - r, y - r, x + r, y + r), WHITE if f < 2 else c('d4ecfa'))
        return outline(im) if f < 3 else im
    ramp = GOLD if kind == 'hit' else R('ffffff', 'd4ecfa', '9abce0', '647cb4')
    for i in range(4 if kind == 'hit' else 3):
        a = i * math.pi / 2 + math.pi / 4 if kind == 'hit' else math.pi * (.2 + .3 * i)
        r0, r1 = 2 + f * 2, 5 + f * 2
        d.line([(12 + math.cos(a) * r0, 12 + math.sin(a) * r0), (12 + math.cos(a) * r1, 12 + math.sin(a) * r1)], ramp[min(f, 2)], width=2 if f < 2 else 1)
    return im


sheet('fx.png', [[fx(k, f) for f in range(4)] for k in ('poof', 'hit', 'clank')], 24, 24)


# ───────── 아이템 20x20 2프레임: 밤톨(+1), 폭죽, 번개꽃 ─────────
def ring(d, f, col):
    r = 9 - f
    d.ellipse((10 - r, 10 - r, 9 + r, 9 + r), outline=col)


def item(kind, f):
    im, d = new(20, 20)
    glow, dg = new(20, 20)
    ring(dg, f, {'nut': GREEN[0], 'bomb': RED[0], 'bolt': WING[1]}[kind])
    if kind == 'nut':
        d.polygon([(9, 3), (10, 3), (16, 9), (15, 14), (12, 16), (7, 16), (4, 14), (3, 9)], SHELL[2])
        blob(d, (4, 6, 15, 16), R('e09a58', 'b0602c', '7c3a1e', '4e2016'))
        d.rectangle((6, 14, 13, 16), CREAM[1])
        d.line([(6, 9), (8, 7)], CREAM[0])
        eye(d, 7, 10, 2)
        eye(d, 11, 10, 2)
    elif kind == 'bomb':
        blob(d, (3, 6, 16, 17), RED)
        d.rectangle((8, 4, 11, 6), WOOD[1])
        d.line([(10, 3), (13, 2)], WOOD[0])
        d.point([(14, 1 + f), (15, 2), (13 + f, 1)], GOLD[0])
        d.line([(6, 9), (7, 8)], WHITE)
        d.line([(5, 13), (14, 13)], GOLD[1])
    else:
        d.polygon([(11, 2), (5, 11), (9, 11), (7, 18), (15, 8), (11, 8), (14, 2)], GOLD[1])
        d.line([(11, 3), (6, 10)], GOLD[0])
        d.line([(14, 9), (9, 15)], GOLD[2])
    outline(im)
    glow.alpha_composite(im)
    return glow


sheet('items.png', [[item(k, 0), item(k, 1)] for k in ('nut', 'bomb', 'bolt')], 20, 20)


# ───────── HUD 아이콘 16x16: 하트, 빈 하트, 밤송이 ─────────
def heart(ramp):
    im, d = new(16, 16)
    d.polygon([(2, 4), (4, 2), (6, 2), (8, 4), (9, 4), (11, 2), (13, 2), (14, 5), (14, 8), (8, 14), (2, 8)], ramp[1])
    d.line([(3, 5), (5, 3)], ramp[0])
    d.line([(13, 8), (8, 13)], ramp[2])
    return outline(im)


def big_burr():
    im, d = new(16, 16)
    for i in range(12):
        a = i * math.pi / 6
        d.line([(8, 8), (round(8 + 7 * math.cos(a)), round(8 + 7 * math.sin(a)))], GREEN[1 if i % 2 else 0])
    blob(d, (4, 4, 11, 11), QUILL)
    d.point((6, 6), CREAM[0])
    return outline(im)


sheet('icons.png', [[heart(RED), heart(R('8a86a2', '5c5874', '3e3a54', '2a2640')), big_burr()]], 16, 16)


# ───────── 창 테두리 18x18 (6px 9-slice) ─────────
def frame():
    im, d = new(18, 18)
    d.rectangle((0, 0, 17, 17), INK)
    d.rectangle((1, 1, 16, 16), WOOD[1])
    d.line([(1, 1), (16, 1)], WOOD[0])
    d.line([(1, 1), (1, 16)], WOOD[0])
    d.line([(2, 16), (16, 16)], WOOD[2])
    d.line([(16, 2), (16, 16)], WOOD[2])
    d.rectangle((4, 4, 13, 13), INK)
    d.rectangle((5, 5, 12, 12), c('2c1e3c'))
    for x in (2, 14):
        for y in (2, 14):
            d.rectangle((x, y, x + 1, y + 1), GOLD[1])
            d.point((x, y), GOLD[0])
    im.save(OUT / 'frame.png')


frame()


# ───────── 배경 180x260: 가을 숲 빈터 ─────────
def background():
    rnd = random.Random(7)
    W, H = 180, 260
    im = Image.new('RGBA', (W, H), c('5a7a44'))
    d = ImageDraw.Draw(im)
    bayer = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
    shades = [c('486a3e'), c('557740'), c('628446'), c('71924c')]
    noise = [[rnd.random() for _ in range(W // 20 + 2)] for _ in range(H // 20 + 2)]
    for y in range(H):
        for x in range(W):
            gx, gy = x // 20, y // 20
            tx, ty = x % 20 / 20, y % 20 / 20
            v = (noise[gy][gx] * (1 - tx) + noise[gy][gx + 1] * tx) * (1 - ty) + (noise[gy + 1][gx] * (1 - tx) + noise[gy + 1][gx + 1] * tx) * ty
            k = min(3, max(0, int(v * 3.4 + (bayer[y % 4][x % 4] / 16 - .5))))
            im.putpixel((x, y), shades[k])
    for _ in range(260):  # 풀포기
        x, y = rnd.randrange(W), rnd.randrange(8, 222)
        d.line([(x, y), (x - 1, y - 2)], c('8cae58'))
        d.line([(x + 1, y), (x + 2, y - 2)], c('3e5e38'))
    for _ in range(70):  # 낙엽
        x, y = rnd.randrange(W - 4), rnd.randrange(4, 222)
        col = rnd.choice([c('e8883a'), c('d0562e'), c('f0bc48'), c('a8542c')])
        d.line([(x, y), (x + 2, y)], col)
        d.point([(x + 1, y - 1), (x + 1, y + 1)], col)
    # 흙바닥
    d.rectangle((0, 228, W, H), c('8a6444'))
    for y in range(228, H):
        for x in range(W):
            if bayer[y % 4][x % 4] < (y - 228) / 2:
                d.point((x, y), c('765238'))
    for x in range(0, W, 4):
        d.polygon([(x, 228), (x + 2, 225 + rnd.randrange(3)), (x + 4, 228)], c('71924c'))
    d.line([(0, 229), (W, 229)], c('4e3428'))
    for _ in range(45):
        x, y = rnd.randrange(W - 3), rnd.randrange(233, H - 2)
        d.rectangle((x, y, x + 2, y + 1), c('a8825a'))
        d.point((x, y + 2), c('4e3428'))
    # 양옆 덤불
    for side in (-1, 1):
        for y in range(6, 222, 17):
            x = (1 if side < 0 else W - 2) + rnd.randrange(-2, 3)
            col = rnd.choice([R('ffb45a', 'e8762c', 'b04a22', '6e2a1c'), R('ffd870', 'e8a830', 'b07020', '6e4418'), R('a8d060', '6c9c40', '427034', '244a2c')])
            t = Image.new('RGBA', (W, H), (0, 0, 0, 0))
            blob(ImageDraw.Draw(t), (x - 7, y - 7, x + 7, y + 8), col, keep=lambda a, b: 0 <= a < W)
            im.alpha_composite(outline(t))
    im.save(OUT / 'bg.png')


background()
print('ok')
