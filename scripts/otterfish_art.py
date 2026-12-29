"""수달의 달빛 낚시 도트 그래픽 생성기. 실행(저장소 루트): python3 scripts/otterfish_art.py
결과는 img/otterfish/ 에 저장한다. 1도트 = PNG 1픽셀이며 게임에서 정수 배율로 키운다."""
from pathlib import Path
import math, random
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parents[1] / 'img' / 'otterfish'
OUT.mkdir(parents=True, exist_ok=True)
INK = '1d1526'


def c(h, a=255):
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def R(*hs):  # 밝음, 기본, 그림자, 깊은 그림자
    return [c(h) for h in hs]


FUR = R('d79a66', 'a96b42', '7a472e', '4f2b22')
CREAM = R('fff4dc', 'f6dcb4', 'd3ab84', '9e7658')
RED = R('ff8d7a', 'e04a4a', 'a52c40', '661b32')
STRAW = R('fff0a0', 'ecc456', 'bd8a30', '7c5420')
SILVER = R('f4fbff', 'b8cede', '7c94b4', '4c5c84')
OLIVE = R('dcd27c', 'a8a044', '737030', '464820')
ORANGE = R('ffd07a', 'ff8a2e', 'd0541e', '8a2c18')
PUFF = R('fff6b8', 'f0d058', 'c0902c', '7e5a20')
EEL = R('86c8a0', '3e8a78', '285a62', '18343e')
MOON = R('ffffff', 'c8e6ff', '8aa8f0', '5460b0')
BOOT = R('a8b86a', '6e8444', '48602e', '2a3a1e')
CAT = R('a8a8d0', '6a6a9c', '45456e', '2b2a48')
KOI = R('fff8ec', 'f0e0d0', 'b8a4b0', '7a6482')
JELLY = R('ffd8f0', 'f296d0', 'b85ea8', '6e3878')
ANGLER = R('b890d8', '7a58a8', '523878', '30204c')
WOOD = R('d8a468', 'a4723e', '6e4628', '40261a')
SHELL = R('b8e890', '6cae5c', '417a48', '234a34')


def new(w, h):
    im = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def outline(im, col=c(INK)):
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


def blob(d, box, ramp):
    """타원을 4단계로 음영 처리."""
    x0, y0, x1, y1 = box
    cx, cy, rx, ry = (x0 + x1) / 2, (y0 + y1) / 2, (x1 - x0 + 1) / 2, (y1 - y0 + 1) / 2
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            u, v = (x - cx) / rx, (y - cy) / ry
            if u * u + v * v > 1:
                continue
            k = u * .45 + v * .9
            d.point((x, y), ramp[0 if k < -.55 else 1 if k < .25 else 2 if k < .7 else 3])


# ───────── 수달 (32x32, 오른쪽을 봄) ─────────
def otter(pose):
    im, d = new(32, 32)
    bob = 1 if pose in ('idle1', 'reel1', 'happy1') else 0
    lean = -2 if pose in ('reel0', 'reel1') else (2 if pose == 'cast' else 0)
    droop = 2 if pose == 'sad' else 0
    # 꼬리
    tail = [(9, 27), (6, 27), (4, 26), (3, 24 - bob)]
    d.line(tail, fill=FUR[2], width=3)
    d.line([(9, 26), (6, 26), (4, 25), (3, 23 - bob)], fill=FUR[1])
    # 몸과 배
    blob(d, (8, 18 + bob, 21, 29), FUR)
    blob(d, (13, 20 + bob, 20, 28), CREAM)
    # 발
    blob(d, (9, 27, 14, 30), FUR)
    blob(d, (17, 27, 23, 30), FUR)
    hx, hy = 8 + lean, 5 + bob + droop
    # 귀
    for ex in (hx, hx + 13):
        blob(d, (ex, hy + 1, ex + 4, hy + 5), FUR)
        d.point((ex + 2, hy + 3), CREAM[2])
    # 머리
    blob(d, (hx, hy + 2, hx + 17, hy + 16), FUR)
    blob(d, (hx + 6, hy + 10, hx + 17, hy + 16), CREAM)
    # 눈
    ey = hy + 8
    for ex in (hx + 8, hx + 14):
        if pose.startswith('happy'):
            d.point([(ex - 1, ey + 1), (ex, ey), (ex + 1, ey + 1)], c(INK))
        elif pose == 'sad':
            d.line([(ex - 1, ey + 1), (ex + 1, ey + 1)], c(INK))
            d.point((ex, ey + 3), MOON[1])
        elif pose.startswith('reel'):
            d.line([(ex - 1, ey), (ex + 1, ey + (1 if ex < hx + 10 else -1))], c(INK))
            d.point((ex, ey + 1), c(INK))
        else:
            d.rectangle((ex - 1, ey - 1, ex, ey + 1), c(INK))
            d.point((ex - 1, ey - 1), c('ffffff'))
    # 코, 입, 볼
    d.rectangle((hx + 11, hy + 11, hx + 13, hy + 12), c(INK))
    d.point((hx + 11, hy + 11), c('6a5a70'))
    if pose.startswith('happy') or pose == 'cast':
        d.rectangle((hx + 11, hy + 14, hx + 13, hy + 15), RED[2])
    else:
        d.point([(hx + 10, hy + 14), (hx + 12, hy + 13), (hx + 14, hy + 14)], CREAM[3])
    d.point([(hx + 6, hy + 11), (hx + 7, hy + 11), (hx + 16, hy + 11)], RED[0])
    # 밀짚모자
    d.rectangle((hx + 4, hy - 1, hx + 13, hy + 2), STRAW[1])
    d.line([(hx + 5, hy - 2), (hx + 12, hy - 2)], STRAW[0])
    d.line([(hx + 4, hy + 2), (hx + 13, hy + 2)], RED[1])
    d.line([(hx + 1, hy + 3), (hx + 16, hy + 3)], STRAW[1])
    d.line([(hx + 1, hy + 4), (hx + 16, hy + 4)], STRAW[2])
    # 목도리
    d.rectangle((11 + lean // 2, 19 + bob + droop // 2, 21 + lean // 2, 21 + bob + droop // 2), RED[1])
    d.line([(11 + lean // 2, 21 + bob), (21 + lean // 2, 21 + bob)], RED[2])
    d.rectangle((9 + lean // 2, 21 + bob, 11 + lean // 2, 24 + bob), RED[2])
    # 팔 (낚싯대 손잡이는 (23, 23) 부근)
    if pose.startswith('happy'):
        blob(d, (4, 13 + bob, 8, 20 + bob), FUR)
        blob(d, (25, 13 + bob, 29, 20 + bob), FUR)
    else:
        ay = 21 + bob + (-3 if pose == 'cast' else 0)
        d.line([(18, ay), (23, 23 + (bob if pose != 'cast' else -3))], fill=FUR[2], width=3)
        blob(d, (21, ay, 25, ay + 3), FUR)
    return outline(im)


def otter_sheet():
    poses = ['idle0', 'idle1', 'cast', 'reel0', 'reel1', 'happy0', 'happy1', 'sad']
    sheet, _ = new(32 * len(poses), 32)
    for i, p in enumerate(poses):
        sheet.paste(otter(p), (i * 32, 0))
    sheet.save(OUT / 'otter.png')


# ───────── 물고기 (32x32, 왼쪽을 봄) ─────────
def eye(d, x, y, big=False):
    d.rectangle((x - 1, y - 1, x + (2 if big else 1), y + (2 if big else 1)), c('ffffff'))
    d.rectangle((x, y, x + (1 if big else 0), y + 1), c(INK))


def fish_body(d, f, ramp, x0, y0, x1, y1, fin):
    cy = (y0 + y1) // 2
    sw = 2 if f else -1
    d.polygon([(x1 - 3, cy), (x1 + 5, cy - 6 + sw), (x1 + 3, cy + sw), (x1 + 5, cy + 6 + sw)], fill=fin[2])
    d.line([(x1 - 1, cy), (x1 + 4, cy - 4 + sw)], fin[1])
    d.polygon([(x0 + 6, y0 + 2), (x0 + 11, y0 - 4), (x1 - 5, y0 + 1)], fill=fin[2])
    d.line([(x0 + 8, y0 - 1), (x0 + 11, y0 - 3)], fin[1])
    blob(d, (x0, y0, x1, y1), ramp)


def pectoral(d, f, x, y, fin):
    d.polygon([(x, y), (x + 5, y + (2 if f else 0)), (x + 2, y + 4)], fill=fin[2])
    d.line([(x + 1, y + 1), (x + 4, y + 2)], fin[0])


def scales(d, pts, col):
    for x, y in pts:
        d.point([(x, y), (x + 1, y + 1), (x, y + 2)], col)


def fish(kind, f):
    im, d = new(32, 32)
    if kind == 'minnow':
        fish_body(d, f, SILVER, 7, 13, 22, 20, SILVER)
        d.line([(12, 16), (21, 16)], c('6ae0e8'))
        eye(d, 10, 15)
        pectoral(d, f, 13, 18, SILVER)
    elif kind == 'crucian':
        fish_body(d, f, OLIVE, 4, 9, 23, 23, OLIVE)
        scales(d, [(13, 12), (17, 12), (15, 15), (19, 15), (13, 18), (17, 18)], OLIVE[3])
        d.arc((8, 9, 14, 23), -60, 60, fill=OLIVE[3])
        eye(d, 8, 14, True)
        d.line([(4, 18), (6, 18)], c(INK))
        pectoral(d, f, 12, 18, OLIVE)
    elif kind == 'goldfish':
        fish_body(d, f, ORANGE, 6, 9, 21, 23, ORANGE)
        sw = 2 if f else -1
        d.polygon([(19, 16), (29, 5 + sw), (25, 16 + sw), (29, 27 + sw)], fill=ORANGE[1])
        d.line([(21, 15), (27, 8 + sw)], ORANGE[0])
        d.line([(21, 17), (27, 24 + sw)], CREAM[0])
        blob(d, (9, 17, 17, 22), CREAM)
        eye(d, 9, 13, True)
        d.point([(6, 18), (7, 18)], RED[2])
        pectoral(d, f, 13, 19, ORANGE)
    elif kind == 'puffer':
        sw = 1 if f else -1
        for a in range(0, 360, 30):
            x, y = 15 + math.cos(math.radians(a)) * 11, 16 + math.sin(math.radians(a)) * 11
            d.line([(15, 16), (round(x), round(y))], PUFF[3])
        d.polygon([(22, 16), (30, 11 + sw), (30, 21 + sw)], fill=PUFF[2])
        blob(d, (6, 7, 24, 25), PUFF)
        blob(d, (8, 18, 21, 25), CREAM)
        d.point([(17, 9), (20, 12), (15, 12), (21, 16), (18, 15)], PUFF[3])
        eye(d, 10, 13, True)
        eye(d, 17, 13)
        d.ellipse((6, 17, 9, 20), fill=RED[2])
        d.point([(11, 18), (12, 18)], RED[0])
        pectoral(d, f, 17, 18, PUFF)
    elif kind == 'eel':
        pts = [(x, 16 + round(math.sin(x / 3.6 + (1.8 if f else 0)) * 3.5 * min(1, (x - 4) / 8))) for x in range(5, 30)]
        for i, (x, y) in enumerate(pts):
            r = 4 if i < 14 else 3 if i < 20 else 2 if i < 23 else 1
            d.line([(x, y - r), (x, y + r)], EEL[1])
            d.point((x, y - r), EEL[0])
            d.line([(x, y + r - 1), (x, y + r)], CREAM[2] if i < 18 else EEL[2])
        blob(d, (3, 11, 11, 21), EEL)
        eye(d, 6, 13, True)
        d.line([(3, 18), (6, 18)], c(INK))
    elif kind == 'mooncarp':
        fish_body(d, f, MOON, 4, 10, 23, 23, MOON)
        scales(d, [(13, 13), (17, 13), (15, 16), (19, 16), (13, 19)], MOON[0])
        d.arc((12, 13, 18, 19), 40, 290, fill=c('fff3a0'))
        eye(d, 8, 14, True)
        d.line([(4, 19), (2, 22 + f)], MOON[2])
        pectoral(d, f, 11, 19, MOON)
        for x, y in ((3, 6), (27, 7), (25, 26)) if f else ((6, 4), (29, 25), (15, 28)):
            d.point([(x, y), (x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)], c('fff3a0'))
        return im if False else outline(im)
    elif kind == 'boot':
        d.polygon([(15, 6), (25, 6), (24, 25), (5, 25), (4, 21), (6, 18), (12, 17), (16, 15)], fill=BOOT[1])
        d.line([(17, 8), (18, 17)], BOOT[0])
        d.line([(7, 20), (12, 19)], BOOT[0])
        d.line([(23, 8), (22, 23)], BOOT[2])
        d.rectangle((14, 5, 26, 8), BOOT[2])
        d.line([(14, 5), (26, 5)], BOOT[0])
        d.rectangle((4, 24, 24, 27), BOOT[3])
        for x in range(5, 24, 4):
            d.rectangle((x, 27, x + 1, 28), BOOT[3])
        d.line([(17, 13), (22, 15), (17, 17)], CREAM[2])
        blob(d, (18 + f, 1, 22 + f, 5), EEL)
    elif kind == 'jelly':
        sw = 2 if f else -2
        blob(d, (6, 4, 25, 23 - f), JELLY)
        d.rectangle((6, 17, 25, 23), c('000000', 0))
        for i, x in enumerate((9, 13, 18, 22)):
            s = sw if i % 2 else -sw
            d.line([(x, 17), (x + s, 21), (x - s // 2, 25), (x + s, 29)], fill=JELLY[2])
            d.point((x + s, 29), JELLY[0])
        d.line([(7, 16), (24, 16)], JELLY[3])
        for x in (8, 12, 16, 20):
            d.point([(x, 17), (x + 1, 18), (x + 2, 17)], JELLY[1])
        eye(d, 11, 11, True)
        eye(d, 19, 11, True)
        d.point([(15, 14), (16, 14)], c(INK))
        d.point([(9, 14), (22, 14)], RED[0])
        d.point([(15, 6), (14, 7), (15, 7), (16, 7), (15, 8)], c('fff3a0'))
    elif kind == 'angler':
        fish_body(d, f, ANGLER, 4, 9, 24, 26, ANGLER)
        d.rectangle((4, 18, 16, 22), RED[3])
        d.point([(5, 18), (8, 18), (11, 18), (14, 18), (7, 22), (10, 22), (13, 22)], c('ffffff'))
        d.line([(4, 23), (16, 23)], ANGLER[0])
        eye(d, 9, 13, True)
        d.line([(12, 9), (10, 3), (5, 2), (3, 5 + f)], ANGLER[1])
        d.rectangle((1, 5 + f, 4, 8 + f), c('ffd86a'))
        d.rectangle((2, 6 + f, 3, 7 + f), c('fffbe4'))
        d.point([(18, 13), (21, 17), (17, 19)], c('6ae0e8'))
        pectoral(d, f, 17, 20, ANGLER)
    elif kind == 'chest':
        d.rectangle((5, 14, 26, 27), WOOD[1])
        d.rectangle((5, 23, 26, 27), WOOD[2])
        d.pieslice((5, 6, 26, 22), 180, 360, fill=WOOD[1])
        d.line([(9, 9), (22, 9)], WOOD[0])
        for x in (8, 22):
            d.rectangle((x, 8, x + 1, 27), STRAW[2])
            d.line([(x, 9), (x, 26)], STRAW[1])
        d.rectangle((5, 14, 26, 15), STRAW[1])
        d.line([(5, 16), (26, 16)], WOOD[3])
        d.rectangle((13, 13, 18, 19), STRAW[1])
        d.rectangle((15, 15, 16, 17), c(INK))
        d.line([(13, 13), (18, 13)], STRAW[0])
        # 반짝임과 거품
        for x, y in ((3, 7), (28, 11)) if f else ((27, 5), (4, 12)):
            d.point([(x, y), (x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)], c('fff3a0'))
        d.point([(17, 3 - f), (19, 1 + f)], MOON[1])
    return outline(im)


def boss(kind, f):
    im, d = new(48, 48)
    sw = 3 if f else -2
    if kind == 'catking':
        d.polygon([(34, 26), (46, 14 + sw), (42, 26 + sw), (46, 39 + sw)], fill=CAT[2])
        d.polygon([(19, 16), (26, 7), (34, 17)], fill=CAT[2])
        blob(d, (4, 14, 37, 39), CAT)
        blob(d, (6, 27, 28, 39), CREAM)
        eye(d, 11, 21, True)
        eye(d, 21, 20, True)
        d.line([(9, 17), (14, 19)], c(INK))
        d.line([(19, 18), (24, 16)], c(INK))
        d.rectangle((5, 29, 19, 32), RED[3])
        d.point([(7, 29), (10, 29), (13, 29), (16, 29), (9, 32), (14, 32)], c('ffffff'))
        d.line([(8, 27), (2, 24 - f * 2), (1, 33)], CAT[0])
        d.line([(19, 28), (25, 33 + f * 2), (23, 42)], CAT[0])
        d.polygon([(28, 30), (38, 33 + sw), (30, 38)], fill=CAT[1])
        # 왕관
        d.polygon([(10, 15), (9, 5), (13, 9), (16, 3), (19, 9), (23, 5), (22, 14)], fill=STRAW[1])
        d.line([(10, 13), (22, 12)], STRAW[2])
        d.line([(10, 7), (11, 12)], STRAW[0])
        d.rectangle((15, 9, 17, 11), RED[1])
    elif kind == 'turtle':
        blob(d, (12, 8, 42, 38), SHELL)
        d.rectangle((10, 33, 43, 38), c('000000', 0))
        for box in ((10, 32, 18, 43 - f * 2), (29, 32, 37, 41 + f * 2)):
            blob(d, box, OLIVE)
        d.polygon([(39, 30), (46, 32 + sw), (39, 35)], fill=OLIVE[2])
        d.rectangle((14, 31, 40, 34), STRAW[2])
        d.line([(14, 31), (40, 31)], STRAW[0])
        # 등딱지 무늬와 초승달
        for pts in ([(20, 14), (30, 12), (35, 19)], [(20, 14), (19, 24), (28, 27), (36, 24), (35, 19)], [(19, 24), (14, 28)], [(36, 24), (40, 28)], [(28, 27), (28, 31)]):
            d.line(pts, SHELL[3])
        d.ellipse((24, 15, 31, 22), fill=c('fff3c0'))
        d.ellipse((27, 14, 33, 20), fill=SHELL[1])
        # 머리, 흰 눈썹과 수염
        blob(d, (1, 16, 17, 32), OLIVE)
        eye(d, 6, 22, True)
        eye(d, 12, 22)
        d.line([(3, 19), (8, 18)], c('ffffff'), width=2)
        d.line([(11, 18), (15, 20)], c('ffffff'), width=2)
        d.line([(2, 27), (8, 28)], c(INK))
        d.polygon([(5, 30), (13, 30), (10, 36 + f), (8, 33), (6, 40 - f)], fill=CREAM[0])
        d.line([(8, 33), (10, 35)], CREAM[2])
    else:  # dragonkoi
        d.polygon([(33, 24), (47, 8 + sw), (41, 24 + sw), (47, 42 + sw)], fill=RED[1])
        d.line([(36, 23), (45, 11 + sw)], RED[0])
        d.polygon([(14, 16), (22, 3), (26, 10), (32, 7), (33, 18)], fill=RED[1])
        blob(d, (3, 13, 37, 37), KOI)
        for box in ((15, 14, 25, 23), (26, 24, 33, 31), (6, 14, 12, 18)):
            blob(d, box, RED)
        scales(d, [(20, 27), (24, 30), (29, 20), (16, 30), (32, 24), (22, 24)], KOI[2])
        eye(d, 9, 21, True)
        d.line([(3, 28), (10, 29)], c(INK))
        d.line([(5, 27), (1, 34 + f * 2), (6, 42)], STRAW[1])
        d.line([(9, 29), (13, 37 - f * 2), (19, 41)], STRAW[1])
        d.line([(12, 14), (9, 6), (13, 8)], STRAW[1], width=2)
        d.line([(20, 13), (22, 7)], STRAW[0])
        d.polygon([(20, 30), (31, 36 + sw), (21, 40)], fill=RED[2])
    return outline(im)


def fish_sheets():
    names = ['minnow', 'crucian', 'goldfish', 'puffer', 'eel', 'mooncarp', 'boot', 'jelly', 'angler', 'chest']
    s, _ = new(64, 32 * len(names))
    for i, n in enumerate(names):
        for f in (0, 1):
            s.paste(fish(n, f), (f * 32, i * 32))
    s.save(OUT / 'fish.png')
    bosses = ['catking', 'dragonkoi', 'turtle']
    b, _ = new(96, 48 * len(bosses))
    for i, n in enumerate(bosses):
        for f in (0, 1):
            b.paste(boss(n, f), (f * 48, i * 48))
    b.save(OUT / 'bosses.png')


# ───────── 배경 (180x240). 수면 y=104, 나루터 윗면 y=106 ─────────
BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def gradient(px, y0, y1, cols):
    n = len(cols) - 1
    for y in range(y0, y1):
        t = (y - y0) / (y1 - y0) * n
        i = min(int(t), n - 1)
        for x in range(180):
            px[x, y] = cols[i + 1] if t - i > (BAYER[y % 4][x % 4] + .5) / 16 else cols[i]


def background():
    rnd = random.Random(7)
    im, d = new(180, 240)
    px = im.load()
    gradient(px, 0, 104, [c('16123a'), c('252566'), c('3a3f8e'), c('6a5aa8'), c('b47aa8')])
    for _ in range(70):
        x, y = rnd.randrange(180), rnd.randrange(60)
        px[x, y] = c('fff6c0') if rnd.random() < .3 else c('a8b0f0')
    for x, y in ((24, 14), (96, 9), (60, 34), (166, 46)):
        d.point([(x, y), (x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)], c('ffffff'))
    d.ellipse((126, 12, 158, 44), fill=c('6a64b0'))
    d.ellipse((129, 15, 155, 41), fill=c('fff3c0'))
    d.ellipse((132, 18, 148, 34), fill=c('fffbe4'))
    for box in ((146, 22, 151, 27), (137, 32, 141, 36), (148, 33, 150, 35)):
        d.ellipse(box, fill=c('e8d494'))
    for cx, cy, w in ((40, 48, 34), (118, 40, 26), (150, 62, 40)):
        d.rectangle((cx - w // 2, cy, cx + w // 2, cy + 2), c('6a5aa8'))
        d.rectangle((cx - w // 3, cy - 2, cx + w // 4, cy), c('7c6ab4'))
    # 산
    for base, amp, col, hi, ph in ((80, 16, '3a3478', '524a92', 0.4), (92, 10, '262658', '34346e', 2.6)):
        for x in range(180):
            y = int(base - amp * abs(math.sin(x / 33 + ph)) - 3 * math.sin(x / 9 + ph))
            d.line([(x, y), (x, 104)], c(col))
            d.point((x, y), c(hi))
    # 건너편 소나무
    x = 0
    while x < 180:
        h = rnd.randint(9, 17)
        for k in range(h):
            w = (k % 5) + k // 4
            d.line([(x - w, 103 - h + k), (x + w, 103 - h + k)], c('14283e'))
            if w:
                d.point((x - w, 103 - h + k), c('24465a'))
        x += rnd.randint(6, 11)
    d.rectangle((0, 101, 179, 103), c('14283e'))
    for x, y in ((88, 97), (132, 99), (160, 96)):
        d.rectangle((x, y, x + 1, y + 1), c('ffd86a'))
    # 물속
    gradient(px, 104, 240, [c('4a6ab8'), c('2c5298'), c('1e3a78'), c('172a5a'), c('121c40')])
    d.line([(0, 104), (179, 104)], c('c8e6ff'))
    d.line([(0, 105), (179, 105)], c('7aa0e0'))
    for k in range(9):
        y = 108 + k * 3
        w = 14 - k + rnd.randint(-2, 2)
        d.line([(142 - w, y), (142 + w // 2, y)], c('fff3c0') if k < 3 else c('a8c0e8'))
    for x0 in (20, 75, 130):  # 달빛 기둥
        for y in range(106, 190):
            for k in range(10):
                x = x0 + k + (y - 106) // 3
                if x < 180 and BAYER[y % 4][x % 4] < 3 - (y - 106) // 34:
                    px[x, y] = c('6a90d0')
    # 바닥
    for x in range(180):
        y = int(226 + 4 * math.sin(x / 17) + 2 * math.sin(x / 5))
        d.line([(x, y), (x, 239)], c('2a2440'))
        d.point((x, y), c('5a4a68'))
        d.point((x, y + 1), c('43375a'))
    for _ in range(45):
        x, y = rnd.randrange(180), rnd.randrange(231, 239)
        d.rectangle((x, y, x + rnd.randint(1, 3), y + 1), c(rnd.choice(['4a3e60', '1c182e', '5a4a68'])))
    for x in (8, 16, 62, 97, 104, 150, 171):  # 물풀
        h = rnd.randint(14, 36)
        for k in range(h):
            sx = x + int(2 * math.sin(k / 4 + x))
            y = 230 - k
            d.line([(sx, y), (sx + 1, y)], c('2a7a5a'))
            d.point((sx, y), c('46a86e'))
            if k % 7 == 3:
                d.line([(sx + 2, y), (sx + 4, y - 2)], c('2a7a5a'))
    # 갈대
    for x in (166, 170, 173, 177):
        h = rnd.randint(14, 24)
        d.line([(x, 104), (x - 2, 104 - h)], c('3e7a4e'))
        d.rectangle((x - 3, 104 - h - 5, x - 2, 104 - h), c('a8683a'))
        d.point((x - 3, 104 - h - 5), c('d8945a'))
    # 나루터
    for x in (6, 30, 48):
        d.rectangle((x, 108, x + 5, 150), c(INK))
        d.rectangle((x + 1, 108, x + 4, 149), c('623c24'))
        d.line([(x + 1, 108), (x + 1, 149)], c('8e5c38'))
    d.rectangle((0, 100 + 5, 57, 113), c(INK))
    d.rectangle((0, 106, 56, 112), c('8e5c38'))
    d.line([(0, 106), (56, 106)], c('d8a468'))
    d.line([(0, 107), (56, 107)], c('a4723e'))
    d.line([(0, 112), (56, 112)], c('40261a'))
    for x in range(10, 57, 12):
        d.line([(x, 107), (x, 112)], c('40261a'))
        d.point((x - 3, 109), c('2a1a14'))
    # 초롱
    d.line([(4, 82), (4, 105)], c('40261a'), width=2)
    d.line([(4, 82), (11, 82)], c('40261a'))
    d.rectangle((8, 84, 14, 93), c(INK))
    d.rectangle((9, 85, 13, 92), c('ffb43a'))
    d.rectangle((10, 86, 11, 90), c('fff6a0'))
    d.line([(8, 84), (14, 84)], c('a52c40'))
    im.save(OUT / 'bg.png')


def weather():
    # 16x16 칸: 0~1 빗방울, 2~3 별똥별, 4~5 안개
    s, d = new(96, 16)
    for i, n in enumerate((7, 5)):
        x0 = i * 16
        for k in range(n):
            d.point((x0 + 9 - k // 3, 4 + k), c('c8e6ff', 90 + k * 22))
    for i in range(2):
        x0 = 32 + i * 16
        for k in range(10):
            d.point((x0 + 6 + k, 9 - k * 6 // 10), c('fff3c0' if k < 5 else 'b47aa8', 255 - k * 20))
        r = 3 if i else 2
        d.line([(x0 + 4 - r, 10), (x0 + 4 + r, 10)], c('fff6a0'))
        d.line([(x0 + 4, 10 - r), (x0 + 4, 10 + r)], c('fff6a0'))
        d.rectangle((x0 + 3, 9, x0 + 5, 11), c('ffffff'))
    for i in range(2):
        for y in range(16):
            for x in range(16):
                k = math.sin((x + i * 16) / 32 * math.tau) * 3 + 7
                dist = abs(y - k)
                if dist < 5 and BAYER[y % 4][x % 4] < 11 - dist * 2:
                    d.point((64 + i * 16 + x, y), c('d8dcf4', 70))
    s.save(OUT / 'weather.png')


def ui():
    # 창 테두리(9칸 분할, 한 칸 8px)
    im, d = new(24, 24)
    d.rectangle((1, 0, 22, 23), c(INK))
    d.rectangle((0, 1, 23, 22), c(INK))
    d.rectangle((1, 1, 22, 22), c('ecc456'))
    d.line([(1, 1), (22, 1)], c('fff0a0'))
    d.line([(1, 22), (22, 22)], c('bd8a30'))
    d.rectangle((3, 3, 20, 20), c(INK))
    d.rectangle((4, 4, 19, 19), c('2a2352'))
    d.line([(4, 4), (19, 4)], c('3c3470'))
    for x, y in ((2, 2), (20, 2), (2, 20), (20, 20)):
        d.rectangle((x, y, x + 1, y + 1), c('e04a4a'))
    im.save(OUT / 'frame.png')
    # 아이콘 16x16: 달 동전, 지렁이 미끼
    s, _ = new(32, 16)
    a, d = new(16, 16)
    blob(d, (2, 2, 13, 13), STRAW)
    d.arc((5, 4, 11, 11), 50, 300, fill=c('fffbe4'), width=2)
    s.paste(outline(a), (0, 0))
    b, d = new(16, 16)
    d.line([(3, 12), (5, 8), (8, 11), (11, 6), (11, 3)], fill=RED[0], width=3, joint='curve')
    d.line([(3, 13), (6, 10), (8, 12), (12, 7)], fill=RED[2])
    d.point((11, 3), c(INK))
    s.paste(outline(b), (16, 0))
    s.save(OUT / 'icons.png')


if __name__ == '__main__':
    otter_sheet()
    fish_sheets()
    background()
    ui()
    weather()
    print('ok')
