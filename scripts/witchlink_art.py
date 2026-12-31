"""한붓 마녀 도트 그래픽 생성기. 실행(저장소 루트): python3 scripts/witchlink_art.py
결과는 img/witchlink/ 에 저장한다. 1도트 = PNG 1픽셀이며 게임에서 정수 배율로 키운다."""
from pathlib import Path
import math, random
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parents[1] / 'img' / 'witchlink'
OUT.mkdir(parents=True, exist_ok=True)
INK = '1d1526'


def c(h, a=255):
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def R(*hs):  # 밝음, 기본, 그림자, 깊은 그림자
    return [c(h) for h in hs]


SKIN = R('ffe2c4', 'f5bf96', 'd48d68', 'a8644a')
HAIR = R('ffb45a', 'e8762c', 'b04a22', '6e2a1c')
HAT = R('b488ee', '7e52c4', '54348e', '33205c')
ROBE = R('6fd8c8', '35a89c', '23726e', '163e46')
GOLD = R('fff6b0', 'ffce3c', 'd08c20', '845216')
RED = R('ff9a8a', 'ee4a58', 'aa2846', '641834')
BLUE = R('c0ecff', '5ab4f4', '3470c4', '23428a')
STEEL = R('f6fbff', 'bccade', '8090b0', '4c5880')
WOOD = R('d8a468', 'a4723e', '6e4628', '40261a')
GREEN = R('c4f47a', '74cc4a', '3e8e3c', '22583a')
PINK = R('ffc8e4', 'f27ab8', 'b4488c', '6c285e')
BAT = R('a484d4', '6c4ca4', '483072', '2c1c4a')
SHROOM = R('ffa070', 'e45a36', 'a83226', '661c22')
CREAM = R('fff8e4', 'f4dcb0', 'cca87c', '8e6c52')
GHOST = R('ffffff', 'd4ecfa', '9abce0', '647cb4')
TOAD = R('b8e070', '6ea640', '46722e', '2a461e')
PUMP = R('ffc050', 'f07c1c', 'bc4c14', '742c10')
INKY = R('8aa0f0', '5058bc', '343884', '202054')
WHITE, BLACK = c('ffffff'), c(INK)


def new(w, h):
    im = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def outline(im, col=BLACK):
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


def eye(d, x, y, tall=3):
    d.rectangle((x, y, x + 1, y + tall - 1), BLACK)
    d.point((x, y), WHITE)


# ───────── 판 위의 조각 (28x28, 2프레임) ─────────
def star(f):
    im, d = new(28, 28)
    cx, cy = 16, 10 + f
    d.line([(5, 24), (13, 15)], WOOD[2], width=4)
    d.line([(5, 23), (13, 15)], WOOD[0], width=1)
    d.rectangle((3, 23, 6, 26), HAT[1])
    pts = []
    for i in range(10):
        a = -math.pi / 2 + i * math.pi / 5
        r = 10 if i % 2 == 0 else 4.6
        pts.append((round(cx + r * math.cos(a)), round(cy + r * math.sin(a))))
    d.polygon(pts, GOLD[1])
    d.polygon([pts[0], pts[1], (cx, cy), pts[9]], GOLD[0])
    d.polygon([pts[4], pts[5], pts[6], (cx, cy)], GOLD[2])
    d.line([pts[3], pts[4]], GOLD[2])
    for x, y in ([(4, 6), (25, 19)] if f == 0 else [(7, 11), (23, 23)]):
        d.line([(x - 1, y), (x + 1, y)], WHITE)
        d.line([(x, y - 1), (x, y + 1)], WHITE)
    return outline(im)


def potion(f):
    im, d = new(28, 28)
    d.rectangle((11, 3, 16, 6), WOOD[1])
    d.line([(11, 3), (16, 3)], WOOD[0])
    d.rectangle((11, 7, 16, 11), STEEL[1])
    d.line([(12, 7), (12, 11)], WHITE)
    blob(d, (5, 9, 22, 26), STEEL)
    for y in range(9, 27):
        for x in range(5, 23):
            if im.getpixel((x, y))[3] and y >= 15 + (1 if (x + f * 3) % 6 < 3 else 0) and (x - 13.5) ** 2 + (y - 17.5) ** 2 < 60:
                k = (x - 13.5) * .45 + (y - 19) * .9
                d.point((x, y), RED[0 if k < -2.5 else 1 if k < 2 else 2 if k < 5 else 3])
    d.line([(8, 14), (8, 18)], WHITE)
    d.point([(9, 13), (8, 20)], WHITE)
    d.point([(17, 20 - f * 2), (13, 22 - f)], RED[0])
    return outline(im)


def shield(f):
    im, d = new(28, 28)
    outer = [(4, 4), (13, 2), (23, 4), (23, 15), (19, 21), (13, 26), (8, 21), (4, 15)]
    d.polygon(outer, STEEL[1])
    d.polygon([(7, 6), (13, 5), (20, 6), (20, 14), (17, 19), (13, 22), (10, 19), (7, 14)], BLUE[1])
    d.polygon([(14, 5), (20, 6), (20, 14), (17, 19), (14, 22)], BLUE[2])
    d.line([(7, 6), (13, 5)], BLUE[0])
    d.line([(5, 5), (13, 3)], STEEL[0])
    d.line([(5, 5), (5, 14)], STEEL[0])
    d.line([(22, 8), (22, 15), (18, 20), (14, 24)], STEEL[2])
    # 초승달 문장
    d.ellipse((9, 8, 18, 17), GOLD[1])
    d.ellipse((12, 6, 21, 14), BLUE[2])
    d.point([(10, 12), (10, 13), (11, 15)], GOLD[0])
    x = 7 + f * 9
    d.line([(x, 9), (x + 2, 7)], WHITE)
    return outline(im)


def gem(f):
    im, d = new(28, 28)
    d.polygon([(8, 5), (19, 5), (25, 12), (14, 25), (13, 25), (2, 12)], GREEN[1])
    d.polygon([(8, 5), (19, 5), (17, 12), (10, 12)], GREEN[0])
    d.polygon([(2, 12), (8, 5), (10, 12)], GREEN[1])
    d.polygon([(19, 5), (25, 12), (17, 12)], GREEN[2])
    d.polygon([(2, 12), (10, 12), (13, 25)], GREEN[2])
    d.polygon([(25, 12), (17, 12), (14, 25)], GREEN[3])
    d.line([(3, 12), (24, 12)], GREEN[0])
    x, y = (9, 8) if f == 0 else (18, 16)
    d.line([(x - 2, y), (x + 2, y)], WHITE)
    d.line([(x, y - 2), (x, y + 2)], WHITE)
    return outline(im)


def slime(f):
    im, d = new(28, 28)
    top = 8 + f * 2
    blob(d, (3 - f, top, 24 + f, 26 + (26 - top)), PINK)
    d.rectangle((0, 26, 27, 27), (0, 0, 0, 0))
    d.rectangle((0, 28 - 1, 27, 27), (0, 0, 0, 0))
    d.line([(4, 25), (23, 25)], PINK[3])
    blob(d, (12, top - 4 + f, 17, top + 1 + f), PINK)
    eye(d, 9, 16 + f, 4)
    eye(d, 17, 16 + f, 4)
    d.line([(12, 21 + f), (15, 21 + f)], PINK[3])
    d.point([(7, 21 + f), (6, 21 + f), (20, 21 + f), (21, 21 + f)], RED[0])
    d.line([(7, top + 4), (9, top + 2)], WHITE)
    return outline(im)


def bat(f):
    im, d = new(28, 28)
    wy = -4 if f == 0 else 4
    for s in (-1, 1):
        X = lambda v: 13.5 + s * v
        d.polygon([(X(4), 12), (X(13), 9 + wy), (X(12), 17 + wy // 2), (X(9), 15 + wy // 3), (X(7), 19), (X(4), 18)], BAT[2])
        d.line([(X(4), 12), (X(13), 9 + wy)], BAT[0])
    blob(d, (7, 8, 20, 22), BAT)
    d.polygon([(8, 11), (8, 3), (13, 9)], BAT[1])
    d.polygon([(19, 11), (19, 3), (14, 9)], BAT[1])
    d.point([(9, 7), (9, 8), (18, 7), (18, 8)], PINK[1])
    for x in (10, 15):
        d.rectangle((x, 12, x + 2, 15), GOLD[0])
        d.rectangle((x + 1, 13, x + 1, 15), BLACK)
    d.line([(11, 18), (16, 18)], BLACK)
    d.point([(12, 19), (15, 19)], WHITE)
    d.point([(11, 23), (16, 23)], BAT[3])
    return outline(im)


def shroom(f):
    im, d = new(28, 28)
    blob(d, (7, 13 + f, 20, 26), CREAM)
    for y in range(2, 17):
        for x in range(2, 26):
            u, v = (x - 13.5) / 12, (y - 15) / 12
            if u * u + v * v <= 1 and v <= 0:
                k = u * .5 + v + .5
                d.point((x, y + f), SHROOM[0 if k < -.3 else 1 if k < .25 else 2])
    d.line([(3, 15 + f), (24, 15 + f)], SHROOM[3])
    for x, y in ((8, 7), (18, 5), (20, 11)):
        d.rectangle((x, y + f, x + 2, y + 1 + f), CREAM[0])
    eye(d, 10, 18 + f)
    eye(d, 16, 18 + f)
    d.line([(9, 16 + f), (12, 17 + f)], BLACK)
    d.line([(18, 16 + f), (15, 17 + f)], BLACK)
    d.line([(12, 23), (15, 23)], CREAM[3])
    return outline(im)


def ghost(f):
    im, d = new(28, 28)
    y = f * 2
    blob(d, (5, 2 + y, 22, 20 + y), GHOST)
    d.rectangle((5, 11 + y, 22, 21 + y), GHOST[1])
    d.line([(21, 9 + y), (21, 21 + y)], GHOST[2])
    d.line([(22, 11 + y), (22, 21 + y)], GHOST[2])
    for i, x in enumerate((5, 11, 17)):
        t = 24 + y - (1 if (i + f) % 2 else 0)
        d.polygon([(x, 21 + y), (x + 5, 21 + y), (x + 2 + (f if i == 1 else 0), t + 1)], GHOST[1])
    for x in (9, 16):
        d.rectangle((x, 9 + y, x + 2, 13 + y), BLACK)
        d.point((x, 9 + y), WHITE)
    d.ellipse((12, 15 + y, 15, 18 + y), INKY[3])
    d.point([(7, 14 + y), (8, 14 + y), (19, 14 + y), (20, 14 + y)], PINK[0])
    d.line([(1, 14 + y), (4, 16 + y)], GHOST[1], width=2)
    d.line([(26, 14 + y), (23, 16 + y)], GHOST[1], width=2)
    return outline(im)


# ───────── 대장 (48x48, 2프레임) ─────────
def crown(d, x, y, w=12):
    d.polygon([(x, y + 6), (x, y), (x + w // 4, y + 3), (x + w // 2, y - 1), (x + w - w // 4, y + 3), (x + w, y), (x + w, y + 6)], GOLD[1])
    d.line([(x, y + 6), (x + w, y + 6)], GOLD[2])
    d.line([(x + 1, y + 1), (x + 1, y + 4)], GOLD[0])
    d.point((x + w // 2, y + 4), RED[1])


def toad(f):
    im, d = new(48, 48)
    for x in (3, 32):
        blob(d, (x, 34, x + 12, 46), TOAD)
    blob(d, (5, 16 + f, 42, 45), TOAD)
    blob(d, (12, 30 + f, 35, 45), CREAM)
    for x in (9, 27):
        blob(d, (x, 10 + f, x + 11, 22 + f), TOAD)
        d.ellipse((x + 2, 12 + f, x + 9, 19 + f), GOLD[0])
        d.rectangle((x + 4, 14 + f, x + 7, 17 + f), BLACK)
        d.point((x + 4, 14 + f), WHITE)
    d.line([(10, 27 + f), (15, 30 + f), (32, 30 + f), (37, 27 + f)], TOAD[3], width=2)
    if f:
        d.rectangle((20, 31 + f, 27, 35 + f), RED[2])
        d.line([(21, 35 + f), (26, 35 + f)], PINK[1])
    for x, y in ((9, 27), (37, 24), (39, 33), (8, 36)):
        d.rectangle((x, y + f, x + 1, y + 1 + f), TOAD[0])
    for x in (8, 34):
        d.line([(x, 45), (x + 6, 45)], TOAD[3])
    crown(d, 17, 8 + f, 13)
    return outline(im)


def pumpkin(f):
    im, d = new(48, 48)
    y = f
    d.polygon([(8, 24 + y), (2, 44), (16, 46), (20, 30 + y)], HAT[2])
    d.polygon([(39, 24 + y), (45, 44), (31, 46), (27, 30 + y)], HAT[2])
    d.rectangle((15, 33 + y, 32, 42), STEEL[2])
    d.rectangle((15, 33 + y, 23, 42), STEEL[1])
    d.line([(15, 37 + y), (32, 37 + y)], GOLD[1])
    for x in (15, 26):
        d.rectangle((x, 42, x + 6, 46), STEEL[3])
    for box in ((7, 8, 24, 34), (23, 8, 40, 34), (14, 7, 33, 35)):
        blob(d, (box[0], box[1] + y, box[2], box[3] + y), PUMP)
    d.line([(24, 8 + y), (24, 3 + y), (28, 1 + y)], GREEN[2], width=3)
    for x in (13, 28):
        d.polygon([(x, 22 + y), (x + 3, 15 + y), (x + 7, 22 + y)], GOLD[0])
        d.point([(x + 3, 20 + y), (x + 4, 20 + y)], BLACK)
    d.polygon([(13, 26 + y), (17, 29 + y), (20, 27 + y), (24, 30 + y), (27, 27 + y), (31, 29 + y), (35, 26 + y), (31, 33 + y), (17, 33 + y)], GOLD[1])
    d.line([(42, 4), (42, 44)], WOOD[1], width=2)
    d.polygon([(42, 4), (46, 8), (42, 16), (38, 8)], STEEL[0])
    blob(d, (38, 28 + y, 45, 35 + y), STEEL)
    return outline(im)


def octo(f):
    im, d = new(48, 48)
    for i, x in enumerate((6, 13, 21, 29, 36, 42)):
        s = 3 if (i + f) % 2 else -3
        pts = [(12 + i * 5, 30), (x, 37), (x + s, 41), (x + s // 2 + (i - 2), 45)]
        d.line(pts, INKY[2], width=5, joint='curve')
        d.line(pts[:3], INKY[1], width=2)
        d.point((x + s, 40), PINK[0])
    blob(d, (7, 5 + f, 40, 36 + f), INKY)
    for x in (13, 27):
        d.ellipse((x, 19 + f, x + 7, 27 + f), WHITE)
        d.rectangle((x + 3, 22 + f, x + 5, 26 + f), BLACK)
        d.point((x + 3, 22 + f), WHITE)
    d.line([(12, 17 + f), (20, 20 + f)], BLACK, width=2)
    d.line([(35, 17 + f), (27, 20 + f)], BLACK, width=2)
    d.ellipse((21, 29 + f, 26, 33 + f), INKY[3])
    d.line([(13, 10 + f), (18, 7 + f)], INKY[0], width=2)
    crown(d, 18, 2 + f, 12)
    return outline(im)


def mini(kind, f):
    """판에 놓이는 28px 대장 조각."""
    im, d = new(28, 28)
    y = f
    if kind == 'toad':
        blob(d, (3, 11 + y, 24, 26), TOAD)
        blob(d, (8, 19 + y, 19, 26), CREAM)
        for x in (4, 16):
            blob(d, (x, 7 + y, x + 7, 15 + y), TOAD)
            d.rectangle((x + 2, 9 + y, x + 5, 12 + y), GOLD[0])
            d.rectangle((x + 3, 10 + y, x + 4, 11 + y), BLACK)
        d.line([(7, 18 + y), (10, 19 + y), (17, 19 + y), (20, 18 + y)], TOAD[3])
    elif kind == 'pumpkin':
        for box in ((2, 8, 16, 25), (11, 8, 25, 25), (6, 7, 21, 26)):
            blob(d, (box[0], box[1] + y, box[2], box[3] + y), PUMP)
        for x in (7, 16):
            d.polygon([(x, 17 + y), (x + 2, 13 + y), (x + 4, 17 + y)], GOLD[0])
        d.polygon([(7, 20 + y), (10, 22 + y), (13, 20 + y), (17, 22 + y), (20, 20 + y), (17, 24 + y), (10, 24 + y)], GOLD[1])
    elif kind == 'queen':
        blob(d, (3, 7 + y, 22, 23 + y), HAT)
        d.polygon([(8, 19 + y), (17, 19 + y), (22, 25), (3, 25)], GHOST[1])
        d.polygon([(15, 19 + y), (17, 19 + y), (22, 25), (16, 25)], GHOST[2])
        blob(d, (6, 9 + y, 19, 20 + y), GHOST)
        d.polygon([(6, 13 + y), (8, 9 + y), (17, 9 + y), (19, 13 + y), (13, 11 + y), (12, 13 + y)], HAT[1])
        for x in (9, 15):
            d.rectangle((x, 13 + y, x + 1, 16 + y), BLACK)
            d.point((x, 13 + y), WHITE)
        d.line([(12, 18 + y), (13, 18 + y)], HAT[3])
        d.rectangle((21, 15 + y, 25, 21 + y), GOLD[2])
        d.rectangle((22, 16 + y, 24, 20 + y), GOLD[0])
    else:
        for i, x in enumerate((4, 9, 17, 22)):
            d.line([(8 + i * 4, 18), (x + ((i + f) % 2) * 2 - 1, 26)], INKY[2], width=3)
        blob(d, (4, 6 + y, 23, 22 + y), INKY)
        for x in (8, 16):
            d.rectangle((x, 13 + y, x + 3, 17 + y), WHITE)
            d.rectangle((x + 1, 15 + y, x + 2, 17 + y), BLACK)
    crown(d, 9, 2 + y, 9)
    return outline(im)


def mimic(f):
    im, d = new(28, 28)
    y = f
    d.rectangle((4, 16, 23, 25), WOOD[1])
    d.rectangle((17, 16, 23, 25), WOOD[2])
    d.line([(4, 25), (23, 25)], WOOD[3])
    lid = 4 - y * 2
    d.polygon([(4, lid + 5), (7, lid), (20, lid), (23, lid + 5), (23, lid + 7), (4, lid + 7)], WOOD[1])
    d.line([(7, lid + 1), (20, lid + 1)], WOOD[0])
    d.rectangle((4, lid + 8, 23, 15), INKY[3])
    for x in range(5, 23, 4):
        d.polygon([(x, lid + 8), (x + 3, lid + 8), (x + 1, lid + 11)], WHITE)
        d.polygon([(x + 1, 15), (x + 4, 15), (x + 2, 13)], WHITE)
    for x in (9, 17):
        d.rectangle((x, lid + 3, x + 2, lid + 6), GOLD[0])
        d.point((x + 1, lid + 5), BLACK)
    for x in (6, 20):
        d.line([(x, 16), (x, 25)], GOLD[2], width=2)
    d.rectangle((12, 17, 15, 20), GOLD[1])
    d.point((13, 19), BLACK)
    d.line([(12, 15), (12, 17 + y)], RED[1], width=2)
    return outline(im)


def queen(f):
    """48px 대장: 등불을 든 유령 여왕."""
    im, d = new(48, 48)
    y = f
    # 뒤로 길게 흐르는 머리카락
    blob(d, (6, 7 + y, 37, 36 + y), HAT)
    d.polygon([(6, 22 + y), (14, 22 + y), (10, 40 + y), (2, 37 + y)], HAT[1])
    d.polygon([(30, 22 + y), (37, 22 + y), (40, 38 + y), (33, 39 + y)], HAT[2])
    # 드레스
    d.polygon([(15, 28 + y), (28, 28 + y), (37, 43 + y), (6, 43 + y)], GHOST[1])
    d.polygon([(24, 28 + y), (28, 28 + y), (37, 43 + y), (27, 43 + y)], GHOST[2])
    for i, x in enumerate((6, 14, 22, 30)):
        d.polygon([(x, 43 + y), (x + 7, 43 + y), (x + 3, 46 - (i + f) % 2)], GHOST[2])
    d.polygon([(19, 29 + y), (24, 29 + y), (22, 43 + y), (21, 43 + y)], HAT[1])
    # 얼굴과 앞머리
    blob(d, (11, 11 + y, 32, 29 + y), GHOST)
    d.polygon([(11, 19 + y), (12, 11 + y), (31, 11 + y), (32, 19 + y), (27, 15 + y), (23, 13 + y), (21, 17 + y), (20, 13 + y), (16, 15 + y)], HAT[1])
    for x, s in ((15, -1), (25, 1)):
        d.rectangle((x, 19 + y, x + 2, 23 + y), BLACK)
        d.point((x, 19 + y), WHITE)
        d.line([(x + 1 + s, 19 + y), (x + 1 + s * 3, 18 + y)], BLACK)
    d.point([(13, 24 + y), (14, 24 + y), (29, 24 + y), (30, 24 + y)], PINK[1])
    d.line([(20, 25 + y), (21, 26 + y), (22, 26 + y), (23, 25 + y)], HAT[3])
    d.line([(16, 30 + y), (27, 30 + y)], GOLD[1])
    d.rectangle((21, 31 + y, 22, 32 + y), GREEN[1])
    crown(d, 13, 5 + y, 17)
    # 팔과 등불
    d.line([(29, 33 + y), (40, 23 + y)], GHOST[1], width=3)
    d.line([(42, 17), (42, 23 + y)], GOLD[2])
    d.polygon([(38, 24 + y), (46, 24 + y), (44, 21 + y), (40, 21 + y)], GOLD[1])
    d.rectangle((38, 24 + y, 46, 35 + y), GOLD[2])
    d.rectangle((40, 26 + y, 44, 33 + y), GREEN[0] if f else GOLD[0])
    d.line([(42, 28 + y), (42, 31 + y)], WHITE)
    d.line([(38, 36 + y), (46, 36 + y)], GOLD[1])
    return outline(im)


def bomb(f):
    """별폭죽: 별 문양이 박힌 둥근 폭죽."""
    im, d = new(28, 28)
    blob(d, (4, 8, 22, 26), INKY)
    d.rectangle((11, 5, 16, 9), STEEL[1])
    d.line([(11, 5), (11, 9)], STEEL[0])
    d.line([(14, 5), (16, 2), (20, 2)], WOOD[0], width=1)
    pts = []
    for i in range(10):
        a = -math.pi / 2 + i * math.pi / 5
        r = 6 if i % 2 == 0 else 2.6
        pts.append((round(13.5 + r * math.cos(a)), round(18 + r * math.sin(a))))
    d.polygon(pts, GOLD[f])
    d.line([(7, 14), (9, 11)], WHITE)
    for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)) + (((2, 0), (-2, 0), (0, 2), (2, -2), (-2, -2)) if f else ((1, 1), (-1, -1))):
        d.point((22 + dx, 3 + dy), RED[0] if (dx or dy) else GOLD[0])
    return outline(im)


# ───────── 마녀 (32x32) ─────────
def witch(pose, hair=HAIR, hat=HAT, robe=ROBE, band=GOLD):
    im, d = new(32, 32)
    b = 1 if pose in ('idle1', 'happy1') else 0
    lean = 2 if pose == 'cast' else (-2 if pose == 'hurt' else 0)
    # 머리카락(뒤)
    blob(d, (6 + lean, 10 + b, 24 + lean, 25 + b), hair)
    # 로브와 발
    d.polygon([(12, 21 + b), (20, 21 + b), (24, 29), (8, 29)], robe[1])
    d.polygon([(17, 21 + b), (20, 21 + b), (24, 29), (19, 29)], robe[2])
    d.line([(8, 29), (24, 29)], GOLD[2])
    d.rectangle((11, 30, 14, 30), WOOD[2])
    d.rectangle((18, 30, 21, 30), WOOD[2])
    d.rectangle((14, 22 + b, 16, 23 + b), GOLD[1])
    # 얼굴
    hx, hy = 8 + lean, 10 + b
    blob(d, (hx, hy, hx + 15, hy + 12), SKIN)
    d.polygon([(hx, hy + 1), (hx + 15, hy + 1), (hx + 14, hy + 4), (hx + 9, hy + 3), (hx + 5, hy + 5), (hx + 1, hy + 4)], hair[1])
    for ex in (hx + 6, hx + 11):
        if pose.startswith('happy'):
            d.point([(ex - 1, hy + 8), (ex, hy + 7), (ex + 1, hy + 8)], BLACK)
        elif pose == 'hurt':
            s = 1 if ex < hx + 8 else -1
            d.line([(ex - s, hy + 6), (ex + s, hy + 7), (ex - s, hy + 8)], BLACK)
        else:
            eye(d, ex, hy + 6)
    d.point([(hx + 3, hy + 9), (hx + 4, hy + 9), (hx + 13, hy + 9), (hx + 14, hy + 9)], RED[0])
    if pose in ('cast', 'happy0', 'happy1', 'hurt'):
        d.rectangle((hx + 8, hy + 10, hx + 9, hy + 11), RED[2])
    else:
        d.line([(hx + 8, hy + 10), (hx + 9, hy + 10)], SKIN[3])
    # 모자
    tip = -4 if pose == 'hurt' else (3 if b else 4)
    d.polygon([(hx + 2, hy), (hx + 13, hy), (hx + 9, hy - 6), (hx + 8 + tip, hy - 9), (hx + 5, hy - 6)], hat[1])
    d.polygon([(hx + 10, hy - 1), (hx + 13, hy), (hx + 9, hy - 6), (hx + 8 + tip, hy - 9)], hat[2])
    d.line([(hx + 5, hy - 5), (hx + 4, hy - 2)], hat[0])
    d.line([(hx + 2, hy - 1), (hx + 13, hy - 1)], band[1])
    blob(d, (hx - 3, hy, hx + 18, hy + 3), hat)
    # 팔과 지팡이
    if pose == 'cast':
        d.line([(20, 23), (25, 20)], robe[1], width=3)
        d.line([(24, 22), (29, 14)], WOOD[1], width=2)
        for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1), (0, -2), (2, 0), (-2, 0), (0, 2)):
            d.point((29 + dx, 12 + dy), GOLD[0])
    else:
        d.line([(19, 23 + b), (24, 25 + b)], robe[1], width=3)
        d.line([(25, 28), (27, 17 + b)], WOOD[1], width=2)
        d.rectangle((26, 14 + b, 29, 17 + b), GOLD[1])
        d.point((26, 14 + b), GOLD[0])
    d.rectangle((23, 23 + (0 if pose == 'cast' else 1 + b), 25, 25 + (0 if pose == 'cast' else 1 + b)), SKIN[1])
    return outline(im)


def sheet(path, cell, rows):
    im, _ = new(cell * 2, cell * len(rows))
    for r, fn in enumerate(rows):
        for f in range(2):
            im.paste(fn(f), (f * cell, r * cell))
    im.save(OUT / path)


def background():
    W, H = 180, 252
    im = Image.new('RGBA', (W, H), c('2a2048'))
    d = ImageDraw.Draw(im)
    rnd = random.Random(7)
    # 지하실 벽돌
    for row in range(9):
        y = row * 7
        for x in range(-(row % 2) * 8, W, 16):
            col = rnd.choice(['3c2e62', '42336a', '372a5a'])
            d.rectangle((x + 1, y + 1, x + 15, y + 6), c(col))
            d.line([(x + 1, y + 1), (x + 15, y + 1)], c('54427e'))
    # 창문의 달
    d.rectangle((76, 6, 103, 33), c(INK))
    d.rectangle((78, 8, 101, 31), c('1c2a62'))
    d.ellipse((84, 11, 96, 23), c('fff4c0'))
    d.ellipse((88, 9, 99, 20), c('1c2a62'))
    for x, y in ((81, 26), (97, 27), (81, 12), (95, 24)):
        d.point((x, y), c('ffffff'))
    d.line([(89, 8), (89, 31)], c('6e4628'))
    d.line([(78, 21), (101, 21)], c('6e4628'))
    # 선반과 병
    for sx in (44, 112):
        d.rectangle((sx, 30, sx + 24, 32), c('a4723e'))
        d.line([(sx, 33), (sx + 24, 33)], c('40261a'))
        for i, col in enumerate(('ee4a58', '5ab4f4', '74cc4a')):
            x = sx + 2 + i * 8
            d.rectangle((x, 23, x + 5, 29), c(col))
            d.rectangle((x + 2, 20, x + 3, 22), c('bccade'))
            d.point((x + 1, 24), c('ffffff'))
    # 마룻바닥
    d.rectangle((0, 58, W, 68), c('6e4628'))
    d.line([(0, 58), (W, 58)], c('d8a468'))
    for x in range(0, W, 23):
        d.line([(x, 59), (x, 68)], c('40261a'))
    d.line([(0, 68), (W, 68)], c(INK))
    d.line([(0, 69), (W, 69)], c(INK))
    # 돌판 (6x6, 30px 칸, y=72부터)
    d.rectangle((0, 70, W, H), c('17102a'))
    for r in range(6):
        for col in range(6):
            x, y = col * 30, 72 + r * 30
            base = '362a58' if (r + col) % 2 else '2e244e'
            d.rectangle((x + 1, y + 1, x + 28, y + 28), c(base))
            d.line([(x + 1, y + 1), (x + 28, y + 1)], c('4a3a74'))
            d.line([(x + 1, y + 1), (x + 1, y + 28)], c('4a3a74'))
            d.line([(x + 2, y + 28), (x + 28, y + 28)], c('1f1838'))
            for _ in range(6):
                d.point((x + rnd.randrange(3, 27), y + rnd.randrange(3, 27)), c('42346a'))
    im.save(OUT / 'bg.png')


def frame():
    im, d = new(24, 24)
    d.rectangle((0, 0, 23, 23), BLACK)
    d.rectangle((1, 1, 22, 22), GOLD[2])
    d.line([(1, 1), (22, 1)], GOLD[0])
    d.line([(1, 1), (1, 22)], GOLD[0])
    d.rectangle((3, 3, 20, 20), BLACK)
    d.rectangle((4, 4, 19, 19), HAT[3])
    d.rectangle((5, 5, 18, 18), c('2a1e4c'))
    for x, y in ((3, 3), (19, 3), (3, 19), (19, 19)):
        d.rectangle((x, y, x + 1, y + 1), GOLD[1])
    im.save(OUT / 'frame.png')


def icons():
    heart, d = new(16, 16)
    blob(d, (2, 3, 8, 9), RED)
    blob(d, (7, 3, 13, 9), RED)
    d.polygon([(2, 7), (13, 7), (8, 13), (7, 13)], RED[1])
    d.point([(4, 5), (5, 4)], WHITE)
    outline(heart)
    sh, d = new(16, 16)
    d.polygon([(2, 2), (13, 2), (13, 8), (8, 14), (7, 14), (2, 8)], STEEL[1])
    d.polygon([(4, 4), (11, 4), (11, 8), (8, 11), (7, 11), (4, 8)], BLUE[1])
    d.line([(3, 3), (10, 3)], STEEL[0])
    outline(sh)
    gm, d = new(16, 16)
    d.polygon([(5, 3), (10, 3), (14, 7), (8, 14), (7, 14), (1, 7)], GREEN[1])
    d.polygon([(5, 3), (10, 3), (9, 7), (6, 7)], GREEN[0])
    d.polygon([(14, 7), (9, 7), (8, 14)], GREEN[2])
    outline(gm)
    st, d = new(16, 16)
    d.polygon([(8, 1), (10, 6), (14, 6), (11, 9), (12, 14), (8, 11), (4, 14), (5, 9), (1, 6), (6, 6)], GOLD[1])
    d.line([(8, 3), (6, 7)], GOLD[0])
    outline(st)
    im, _ = new(64, 16)
    for i, s in enumerate((heart, sh, gm, st)):
        im.paste(s, (i * 16, 0))
    im.save(OUT / 'icons.png')


# 줄 순서는 js/witchlink/data.js 의 row 와 같다.
sheet('tiles.png', 28, [star, potion, shield, gem, slime, bat, shroom, ghost,
                        lambda f: mini('toad', f), lambda f: mini('pumpkin', f), lambda f: mini('octo', f),
                        mimic, lambda f: mini('queen', f), bomb])
sheet('bosses.png', 48, [toad, pumpkin, octo, queen])
poses = ['idle0', 'idle1', 'cast', 'hurt', 'happy0', 'happy1']
# 줄 순서는 data.js 의 WITCHES row 와 같다: 루루, 소다, 밤이
LOOKS = [{},
         dict(hair=R('d8f4ff', '8cd4f0', '4c92c4', '2c588c'), hat=BLUE, robe=CREAM, band=STEEL),
         dict(hair=R('8a7ab0', '50406c', '342848', '201830'), hat=SHROOM, robe=BAT, band=CREAM)]
ws, _ = new(32 * len(poses), 32 * len(LOOKS))
for row, look in enumerate(LOOKS):
    for i, p in enumerate(poses):
        ws.paste(witch(p, **look), (i * 32, row * 32))
ws.save(OUT / 'witch.png')
background()
frame()
icons()
print('ok')
