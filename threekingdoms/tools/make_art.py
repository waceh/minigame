"""난세의 수호자 도트 그래픽 생성기.
실행: python3 tools/make_art.py  (threekingdoms 폴더 기준)
모든 그림은 1 도트 = 화면 2px 기준이다. 결과물은 art/ 아래 PNG로 저장된다."""
from PIL import Image, ImageDraw, ImageFont
import math, random, os, colorsys, sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
OUT = os.path.join(ROOT, 'art')
os.makedirs(OUT, exist_ok=True)


def hexc(h, a=255):
    h = h.lstrip('#')
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def mix(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(4))


def R(*hs):
    """색 단계: [밝음, 기본, 그림자, 깊은 그림자]"""
    return [hexc(h) for h in hs]


OUTLINE = hexc('1d1526')
SKIN = {
    'light': R('ffe2c4', 'f5bf96', 'd48d68', 'a8644a'),
    'tan': R('f6c99a', 'dfa06c', 'b07048', '7e4a30'),
    'dark': R('d29a6a', 'a8693f', '7a4528', '552e1c'),
    'red': R('f29a78', 'd2644c', 'a03e34', '6e2826'),
    'pale': R('fff0e0', 'f2d2bc', 'cfa28c', 'a07464'),
    'tiger': R('ffd27a', 'f29a32', 'b8621e', '7a3a14'),
}
HAIR = {
    'black': R('5a5470', '35304a', '221c30', '160f20'),
    'white': R('ffffff', 'dcdce8', 'a4a4bc', '6e6e88'),
    'gray': R('c4c4d4', '9090a8', '646480', '42425a'),
    'brown': R('a06a42', '6e442a', '4a2c1c', '301a10'),
    'purple': R('a87ac8', '74509a', '4c326a', '301e46'),
    'red': R('e86a4a', 'b03a2e', '7a2424', '4a1418'),
    'gold': R('fff0a0', 'f4c542', 'c08a24', '7a5418'),
}
CLOTH = {
    'shu': R('9ce07a', '4fae52', '2f7440', '1e4a2e'),
    'wei': R('8cbcf6', '4c7fd6', '30509c', '1f3366'),
    'wu': R('ffa184', 'dc5440', '9c3030', '5e1e24'),
    'steel': R('ffffff', 'c9d2de', '8a95aa', '596178'),
    'gold': R('fff3a6', 'f4c542', 'c48a22', '7c5418'),
    'leather': R('c8925e', '8e5c38', '623c24', '40261a'),
    'wood': R('d8a468', 'a4723e', '6e4826', '4a2e1a'),
    'white': R('ffffff', 'eceaf4', 'bdbad0', '8a86a2'),
    'purple': R('c896f0', '8e5ec8', '5e3c8e', '3a2458'),
    'black': R('7a7a94', '4c4c64', '30304a', '1e1e30'),
    'yellow': R('fff3a0', 'f7d04a', 'c89a2a', '8a6418'),
    'brown': R('b88a5c', '84603e', '5a3e28', '3a2618'),
    'teal': R('8ee8d8', '3fb4a4', '277a74', '1a4e4e'),
    'crimson': R('ff7a8a', 'd02c4a', '8e1a36', '561022'),
    'navy': R('6a7ac8', '3c4a96', '262e66', '181c42'),
    'orange': R('ffc46a', 'f08a2c', 'b4561c', '74320e'),
    'green_dark': R('6cbc6a', '3a8048', '24543a', '163626'),
    'sand': R('f8e6b4', 'e0c084', 'b08a58', '7a5c3a'),
    'pink': R('ffc8d8', 'f08aa8', 'b85a7a', '7a3452'),
    'jade': R('a8f0c8', '4ccc90', '2a8a64', '1a5a44'),
}
WHITE = hexc('ffffff')
BLACK = hexc('1d1526')
EYE = hexc('1d1526')
BLUSH = hexc('ff8a8a')
FIRE = R('fff6a0', 'ffb43a', 'f0622a', 'b02c2c')


class Spr:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.px = {}

    def put(self, x, y, c, over=True):
        if c is None:
            return
        x, y = int(x), int(y)
        if 0 <= x < self.w and 0 <= y < self.h:
            if over or (x, y) not in self.px:
                self.px[(x, y)] = c

    def get(self, x, y):
        return self.px.get((int(x), int(y)))

    def rect(self, x0, y0, x1, y1, c, over=True):
        for y in range(int(y0), int(y1) + 1):
            for x in range(int(x0), int(x1) + 1):
                self.put(x, y, c, over)

    def hline(self, x0, x1, y, c):
        for x in range(int(min(x0, x1)), int(max(x0, x1)) + 1):
            self.put(x, y, c)

    def vline(self, x, y0, y1, c):
        for y in range(int(min(y0, y1)), int(max(y0, y1)) + 1):
            self.put(x, y, c)

    def line(self, x0, y0, x1, y1, c):
        x0, y0, x1, y1 = int(x0), int(y0), int(x1), int(y1)
        dx, dy = abs(x1 - x0), -abs(y1 - y0)
        sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
        err = dx + dy
        while True:
            self.put(x0, y0, c)
            if x0 == x1 and y0 == y1:
                break
            e2 = 2 * err
            if e2 >= dy:
                err += dy
                x0 += sx
            if e2 <= dx:
                err += dx
                y0 += sy

    def disc(self, cx, cy, r, c, over=True):
        for y in range(int(cy - r - 1), int(cy + r + 2)):
            for x in range(int(cx - r - 1), int(cx + r + 2)):
                if (x - cx) ** 2 + (y - cy) ** 2 <= r * r + 0.3:
                    self.put(x, y, c, over)

    def outline(self, col=OUTLINE):
        add = []
        for y in range(self.h):
            for x in range(self.w):
                if (x, y) in self.px:
                    continue
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    if (x + dx, y + dy) in self.px and self.px[(x + dx, y + dy)][3] > 0:
                        add.append((x, y))
                        break
        for p in add:
            self.px[p] = col

    def image(self):
        im = Image.new('RGBA', (self.w, self.h), (0, 0, 0, 0))
        for (x, y), c in self.px.items():
            im.putpixel((x, y), c)
        return im


# ─────────────────────────── 인물 그리기 ───────────────────────────
DEFAULT = dict(skin='light', hair='black', hair_style='topknot', head=None, head_col='shu', plume=None,
               eyes='normal', beard=None, beard_col=None, outfit='armor', main='shu', trim='steel',
               cape=None, weapon='spear', big=False, blush=False, belly=False, extra=None, pants='brown',
               boss=False, sash=None)


def dims(spec):
    if spec.get('boss'):
        return dict(W=48, H=48, cx=22, feet=45, hw=12, hh=11, bw=14, bh=9, lh=6)
    if spec.get('big'):
        return dict(W=32, H=32, cx=15, feet=29, hw=12, hh=11, bw=12, bh=7, lh=4)
    return dict(W=32, H=32, cx=15, feet=29, hw=12, hh=11, bw=10, bh=6, lh=4)


def draw_person(spec, pose):
    s = dict(DEFAULT)
    s.update(spec)
    D = dims(s)
    S = Spr(D['W'], D['H'])
    cx, feet, hw, hh, bw, bh, lh = D['cx'], D['feet'], D['hw'], D['hh'], D['bw'], D['bh'], D['lh']
    lean = 1 if pose == 'strike' else (-1 if pose == 'wind' else 0)
    bob = 1 if pose in ('idle1', 'walk1') else 0
    sk = SKIN[s['skin']]
    hr = HAIR[s['hair']]
    mn = CLOTH[s['main']]
    tr = CLOTH[s['trim']]
    big = s['big'] or s['boss']

    leg_top = feet - lh + 1
    t_top = leg_top - bh + bob
    t_bot = leg_top - 1 + (1 if s['outfit'] == 'robe' else 0)
    tx0 = cx - bw // 2 + lean
    tx1 = tx0 + bw - 1
    hy1 = t_top + 1
    hy0 = hy1 - hh + 1
    hx0 = cx - hw // 2 + lean + (1 if big and not s['boss'] else 0)
    hx1 = hx0 + hw - 1
    ctx = dict(S=S, s=s, D=D, sk=sk, hr=hr, mn=mn, tr=tr, tx0=tx0, tx1=tx1, t_top=t_top, t_bot=t_bot,
               hx0=hx0, hx1=hx1, hy0=hy0, hy1=hy1, leg_top=leg_top, feet=feet, cx=cx + lean, pose=pose, lean=lean)

    # 1. 망토
    if s['cape']:
        cp = CLOTH[s['cape']]
        flap = 1 if pose in ('walk0', 'strike') else 0
        for y in range(t_top, feet):
            k = (y - t_top) / max(1, feet - t_top)
            x0 = tx0 - 2 - int(k * 3) - (flap if y > t_top + 3 else 0)
            S.hline(x0, tx0 + 2, y, cp[2] if y > t_top + 1 else cp[1])
            S.put(x0, y, cp[3])
        S.hline(tx0 - 1, tx1 - 2, t_top, cp[1])
    # 긴 머리(뒤)
    if s['hair_style'] in ('long', 'tied'):
        for y in range(hy0 + 4, hy1 + (5 if s['hair_style'] == 'long' else 3)):
            S.hline(hx0 - (1 if y > hy0 + 6 else 0), hx0 + 2, y, hr[2])
    # 뒤쪽 무기
    weapon_back(ctx)
    # 2. 다리
    legs(ctx)
    # 3. 몸통
    torso(ctx)
    # 4. 뒤팔
    ay = t_top + 1
    if s['weapon'] not in ('bow', 'crossbow', 'scroll'):
        sleeve = sk if s['outfit'] == 'bare' else mn
        S.vline(tx0 - 1, ay, ay + 2, sleeve[2])
        S.put(tx0 - 1, ay + 3, sk[2])
    # 5. 머리
    head(ctx)
    # 6. 앞팔과 무기
    weapon_front(ctx)
    if s.get('extra'):
        s['extra'](ctx)
    S.outline()
    return S


def legs(c):
    S, s, cx, lt, ft = c['S'], c['s'], c['cx'], c['leg_top'], c['feet']
    pants = CLOTH[s['pants']]
    boot = CLOTH['black'] if s['outfit'] == 'armor' else CLOTH['leather']
    gap = 1 if c['D']['bw'] <= 10 else 2
    lx = cx - 2 - gap // 2
    rx = cx + 1 + (gap + 1) // 2 - 1
    off = {'walk0': (-1, 1), 'walk1': (1, -1), 'strike': (-1, 1)}.get(c['pose'], (0, 0))
    if s['outfit'] == 'robe':
        return
    for i, (x, o) in enumerate(((lx, off[0]), (rx, off[1]))):
        for y in range(lt, ft + 1):
            col = pants[2 if i == 0 else 1]
            if y >= ft - 1:
                col = boot[2 if i == 0 else 1]
            S.put(x + o, y, col)
            S.put(x + o + 1, y, col if y < ft - 1 else boot[1])
        S.put(x + o + 2, ft, boot[2])


def torso(c):
    S, s, mn, tr, sk = c['S'], c['s'], c['mn'], c['tr'], c['sk']
    x0, x1, y0, y1 = c['tx0'], c['tx1'], c['t_top'], c['t_bot']
    ft = c['feet']
    o = s['outfit']
    if o == 'robe':
        for y in range(y0, ft + 1):
            k = (y - y0) / max(1, ft - y0)
            a = x0 - int(k * 1.6)
            b = x1 + int(k * 1.6)
            S.hline(a, b, y, mn[1])
            S.put(a, y, mn[2])
            S.put(b, y, mn[2])
            if y >= ft - 1:
                S.hline(a, b, y, mn[2])
        # 옷깃 V
        mid = (x0 + x1) // 2 + 1
        for i in range(3):
            S.put(mid - i, y0 + i, tr[1])
            S.put(mid + i, y0 + i, tr[1])
        S.put(mid, y0, sk[1])
        S.put(mid, y0 + 1, tr[2])
        # 띠
        sash = CLOTH[s['sash'] or s['trim']]
        S.hline(x0, x1, y0 + 4, sash[1])
        S.hline(x0, x1, y0 + 5, sash[2])
        S.vline(mid, y0 + 6, ft - 2, mn[2])
        S.hline(x0 - 1, x0 + 2, ft, mn[3])
        return
    if o == 'bare':
        S.rect(x0, y0, x1, y1, sk[1])
        S.vline(x1, y0, y1, sk[2])
        S.hline(x0 + 1, x1 - 1, y0 + 2, sk[2])
        if s['belly']:
            S.rect(x0 + 3, y0 + 3, x1, y1, sk[1])
            S.put(x1 + 1, y0 + 3, sk[2])
            S.put(x1 + 1, y0 + 4, sk[2])
        vc = CLOTH[s['main']] if s['main'] != 'shu' else CLOTH['leather']
        S.vline(x0, y0, y1, vc[2])
        S.vline(x0 + 1, y0, y1 - 1, vc[1])
        S.vline(x1, y0 + 1, y1 - 2, vc[1])
        S.put(x0 + 4, y0 + 2, sk[2])
        S.hline(x0, x1 + (1 if s['belly'] else 0), y1, CLOTH['leather'][2])
        S.put(x0 + 5, y1, CLOTH['gold'][1])
        return
    S.rect(x0, y0, x1, y1, mn[1])
    S.vline(x0, y0, y1, mn[2])
    S.vline(x1, y0 + 1, y1, mn[2])
    S.hline(x0 + 1, x1 - 1, y0, mn[0])
    if o == 'armor':
        # 가슴판과 비늘 무늬
        for y in range(y0 + 1, y1 - 1):
            for x in range(x0 + 2, x1 - 1):
                if (x + y) % 3 == 0:
                    S.put(x, y, tr[2])
        S.hline(x0 + 2, x1 - 2, y0 + 1, tr[1])
        # 어깨 갑옷
        S.rect(x0 - 1, y0, x0 + 1, y0 + 1, tr[1])
        S.put(x0 - 1, y0 + 1, tr[2])
        S.rect(x1 - 1, y0, x1 + 1, y0 + 1, tr[1])
        S.put(x1 + 1, y0 + 1, tr[2])
    # 허리띠
    by = y1 - 1
    S.hline(x0, x1, by, CLOTH['leather'][2])
    S.put((x0 + x1) // 2 + 1, by, CLOTH['gold'][1])
    # 치마 갑옷
    if o == 'armor':
        S.hline(x0, x1, y1, mn[2])
        S.hline(x0, x1, y1 + 1, mn[2])
        for x in range(x0, x1 + 1, 2):
            S.put(x, y1 + 1, mn[3])


# ── 머리: 12x11 템플릿 (오른쪽을 보는 3/4 정면) ──
HEAD_MASK = [
    "..xxxxxxxx..",
    ".xxxxxxxxxx.",
    "xxxxxxxxxxxx",
    "xxxxxxxxxxxx",
    "xxxxxxxxxxxx",
    "xxxxxxxxxxxx",
    "xxxxxxxxxxxx",
    "xxxxxxxxxxxx",
    ".xxxxxxxxxxx",
    "..sxxxxxxxs.",
    "....ssssss..",
]
HAIR_T = {
    'topknot': (0, [
        "..aaabbbbb..",
        ".aabbbbbbbb.",
        "abbbbbbbbbbb",
        "bbbbbbbbbbbc",
        "bbbbc.c...c.",
        "bbb.........",
        "bbc.........",
        "cb..........",
    ]),
    'wild': (-2, [
        ".b..b..b..b.",
        "bbb.bb.bb.bb",
        "baabbbbbbbb.",
        "aabbbbbbbbbb",
        "bbbbbbbbbbbb",
        "bbbbbbbbbbcb",
        "bbbbcbc.c.c.",
        "bbbc........",
        "bbc.........",
        "cbc.........",
        "c...........",
    ]),
    'long': (0, [
        "..aaabbbbb..",
        ".aabbbbbbbb.",
        "abbbbbbbbbbb",
        "bbbbbbbbbbbc",
        "bbbbc.c.....",
        "bbb.........",
        "bbc.........",
        "bbc.........",
        "bc..........",
    ]),
    'tied': (0, [
        "..aaabbbbb..",
        ".aabbbbbbbb.",
        "abbbbbbbbbbb",
        "bbbbbbbbbbcc",
        "bbbbc.c...c.",
        "bbb.........",
        "bbc.........",
        "cb..........",
    ]),
    'bald': (0, []),
}
BUN = ["...abb......", "..abbbc.....", "...kkkk....."]
BEARD_T = {
    'short': (7, [
        "......bbbb..",
        "......b.bb..",
        ".....bbbbbb.",
        "......bbbb..",
        ".......bb...",
    ]),
    'goatee': (7, [
        "......b...b.",
        "............",
        "............",
        "........bb..",
        "........c...",
    ]),
    'stubble': (8, [
        "......c.c.c.",
        ".....c.c.c..",
    ]),
    'long': (7, [
        "......abba..",
        "......b.bb..",
        "......bbbbb.",
        "......abbbb.",
        ".......bbbb.",
        ".......abbb.",
        ".......bbbc.",
        "........bb..",
        "........bc..",
        "........c...",
    ]),
    'white_long': (7, [
        "......abba..",
        "......b.bb..",
        "......bbbbb.",
        "......abbbb.",
        ".......bbbc.",
        ".......abb..",
        "........bc..",
    ]),
    'bushy': (6, [
        "....b.......",
        "....bb....bbb",
        "....bbb.r.bbb",
        "....bbbbbbbbbb",
        "....cbbbbbbbbc",
        ".....b.bcb.b..",
    ]),
}


def tmpl(S, x0, y0, rows, pal, top=0):
    for r, line in enumerate(rows):
        for i, ch in enumerate(line):
            if ch in pal and pal[ch] is not None:
                S.put(x0 + i, y0 + top + r, pal[ch])


def head(c):
    S, s, sk, hr = c['S'], c['s'], c['sk'], c['hr']
    x0, y0 = c['hx0'], c['hy0']
    x1, y1 = x0 + 11, y0 + 10
    tmpl(S, x0, y0, HEAD_MASK, {'x': sk[1], 's': sk[2]})
    S.put(x0 + 10, y0 + 8, sk[2])
    # 귀
    S.put(x0 + 3, y0 + 5, sk[2])
    S.put(x0 + 3, y0 + 6, sk[2])
    S.put(x0 + 2, y0 + 6, sk[1])
    st = s['hair_style']
    hp = {'a': hr[0], 'b': hr[1], 'c': hr[2], 'k': CLOTH[s.get('knot', 'crimson')][1] if s.get('knot') else hr[2]}
    if st == 'bald':
        S.hline(x0 + 3, x0 + 5, y0 + 1, sk[0])
        S.put(x0 + 3, y0 + 2, sk[0])
        S.vline(x0, y0 + 3, y0 + 7, sk[2])
    else:
        top, rows = HAIR_T[st]
        tmpl(S, x0, y0, rows, hp, top)
        if st in ('topknot', 'tied') and s.get('head') not in ('helmet', 'lion', 'pheasant', 'crown', 'cap', 'tall_hat', 'turban', 'bandana', 'scholar', 'hood'):
            tmpl(S, x0, y0, BUN, hp, -3)
        if st == 'tied':
            S.line(x0 - 1, y0 + 2, x0 - 3, y0 + 7, hr[1])
            S.line(x0 - 2, y0 + 2, x0 - 4, y0 + 6, hr[2])
            S.put(x0 - 1, y0 + 2, hp['k'])
    ey = y0 + 5
    e2, e1 = x0 + 9, x0 + 6
    eyes = s['eyes']
    brow = hr[2] if s['hair'] != 'white' else HAIR['white'][2]
    if eyes in ('normal', 'fierce', 'patch', 'sly', 'big'):
        for ex in (e1, e2):
            S.vline(ex, ey, ey + 1, EYE)
        if eyes == 'big':
            S.put(e2 - 1, ey, EYE)
            S.put(e2 - 1, ey + 1, EYE)
            S.put(e1 - 1, ey, EYE)
            S.put(e1 - 1, ey + 1, EYE)
            S.put(e2 - 1, ey, WHITE)
            S.put(e1 - 1, ey, WHITE)
        if eyes == 'fierce':
            S.put(e2 - 1, ey - 1, brow)
            S.put(e2, ey - 1, brow)
            S.put(e1, ey - 1, brow)
            S.put(e1 + 1, ey - 1, brow)
            S.put(e2 + 1, ey - 2, brow)
        if eyes == 'sly':
            S.put(e2, ey + 1, sk[2])
            S.put(e1, ey + 1, sk[2])
            S.put(e2 - 1, ey - 1, brow)
            S.put(e1 - 1, ey - 1, brow)
            S.put(e2 + 1, ey - 1, brow)
        if eyes == 'patch':
            S.rect(e2 - 1, ey - 1, e2 + 1, ey + 1, EYE)
            S.line(e2 - 1, ey - 1, x0 + 2, y0 + 3, EYE)
            S.put(e1 - 1, ey - 1, brow)
            S.put(e1, ey - 1, brow)
    elif eyes == 'old':
        S.hline(e2 - 1, e2, ey + 1, EYE)
        S.hline(e1 - 1, e1, ey + 1, EYE)
        S.hline(e2 - 1, e2 + 1, ey - 1, HAIR['white'][1])
        S.hline(e1 - 1, e1, ey - 1, HAIR['white'][1])
    elif eyes == 'calm':
        for ex in (e1, e2):
            S.put(ex - 1, ey + 1, EYE)
            S.put(ex, ey + 1, EYE)
            S.put(ex - 1, ey - 1, brow)
            S.put(ex, ey - 1, brow)
    if s['blush']:
        S.put(x0 + 10, ey + 2, BLUSH)
        S.put(x0 + 5, ey + 2, BLUSH)
    S.put(x0 + 8, ey + 3, sk[3])
    # 수염
    b = s['beard']
    if b:
        bc = HAIR[s['beard_col'] or s['hair']]
        top, rows = BEARD_T[b]
        tmpl(S, x0, y0, rows, {'a': bc[0], 'b': bc[1], 'c': bc[2], 'r': hexc('b83a3a')}, top)
    if s.get('scar'):
        S.put(x0 + 9, ey - 1, hexc('c84a4a'))
        S.put(x0 + 10, ey + 2, hexc('c84a4a'))
        S.put(x0 + 9, ey + 3, hexc('c84a4a'))
    headgear(c, ey)


def headgear(c, ey):
    S, s = c['S'], c['s']
    x0, y0 = c['hx0'], c['hy0']
    x1 = x0 + 11
    h = s['head']
    hc = CLOTH[s['head_col']]
    g = CLOTH['gold']
    if h is None:
        return
    if h == 'headband':
        S.hline(x0, x1, y0 + 3, hc[1])
        S.hline(x0 + 1, x1 - 1, y0 + 2, hc[0])
        S.put(x1 - 2, y0 + 3, g[1])
        for i, (dx, dy) in enumerate(((-1, 3), (-2, 4), (-3, 5), (-1, 4), (-2, 5), (-4, 6))):
            S.put(x0 + dx, y0 + dy, hc[1] if i < 3 else hc[2])
    elif h == 'turban':
        T = [
            "..abababab..",
            ".abababababa",
            "abababababab",
            "cccccccccccc",
        ]
        tmpl(S, x0, y0, T, {'a': hc[0], 'b': hc[1], 'c': hc[2]}, -1)
        S.put(x0 - 1, y0 + 3, hc[1])
        S.put(x0 - 2, y0 + 4, hc[1])
        S.put(x0 - 2, y0 + 5, hc[2])
    elif h in ('helmet', 'lion'):
        T = [
            "....aaaa....",
            "..aabbbbbb..",
            ".abbbbbbbbb.",
            "abbbbbbbbbbb",
            "bbbbbbbbbgbb",
            "cccccccccccc",
            "bb..........",
            "bb..........",
            "bc..........",
            "c...........",
        ]
        tmpl(S, x0, y0, T, {'a': hc[0], 'b': hc[1], 'c': hc[2], 'g': g[1]}, -2)
        if s['plume']:
            pc = CLOTH[s['plume']]
            P = [
                "..bb.....",
                ".abbb....",
                "abbcbb...",
                "....bc...",
            ]
            tmpl(S, x0 + 2, y0, P, {'a': pc[0], 'b': pc[1], 'c': pc[2]}, -6)
        if h == 'lion':
            S.hline(x1 - 5, x1 - 1, y0 + 2, g[1])
            S.put(x1 - 4, y0 + 1, g[2])
            S.put(x1 - 2, y0 + 1, g[2])
            S.put(x1 - 3, y0 + 1, EYE)
            for i in range(4):
                S.put(x0 - 1 - (i % 2), y0 + 1 + i * 2, CLOTH['white'][1])
                S.put(x0 - 1, y0 + 2 + i * 2, CLOTH['white'][2])
    elif h == 'cap':  # 문관의 관
        T = [
            "...abbba....",
            "...bbbbb....",
            "...bbbbbg...",
            "...cbbbb....",
            "..ccccccc...",
        ]
        tmpl(S, x0, y0, T, {'a': hc[0], 'b': hc[1], 'c': hc[2], 'g': g[1]}, -4)
    elif h == 'scholar':  # 윤건(두건)
        T = [
            "...aaaa.....",
            "..abbbbbb...",
            ".abbbbbbbb..",
            "abbbbbbbbbb.",
            "bbbbbbbbbbb.",
            "cccccccccccc",
            "bb..........",
            "bb..........",
            "bc..........",
        ]
        tmpl(S, x0, y0, T, {'a': hc[0], 'b': hc[1], 'c': hc[2]}, -2)
        S.vline(x0 - 1, y0 + 3, y0 + 8, hc[1])
        S.vline(x0 - 2, y0 + 5, y0 + 9, hc[2])
    elif h == 'crown':  # 면류관
        T = [
            ".aaaaaaaaaa.",
            "rgggggggggggr",
            "r..bbbbbb..r",
            "...bbbbbb...",
            "...cbbbbc...",
        ]
        tmpl(S, x0, y0, T, {'a': g[0], 'g': g[1], 'b': hc[1], 'c': hc[2], 'r': hexc('ff5a5a')}, -5)
        S.put(x0 + 6, y0 - 1, g[1])
    elif h == 'bandana':
        T = [
            "..bbbbbbbb..",
            ".bbabbbbbbb.",
            "bbbbbbbbbbbb",
            "cccccccccccc",
        ]
        tmpl(S, x0, y0, T, {'a': hc[0], 'b': hc[1], 'c': hc[2]}, 0)
        S.put(x0 - 1, y0 + 3, hc[1])
        S.put(x0 - 2, y0 + 3, hc[1])
        S.put(x0 - 2, y0 + 4, hc[2])
        S.put(x0 - 3, y0 + 5, hc[2])
        f = CLOTH[s['plume']] if s.get('plume') else CLOTH['white']
        S.line(x0 + 2, y0, x0 - 1, y0 - 4, f[1])
        S.put(x0 - 2, y0 - 5, f[0])
        S.put(x0, y0 - 3, f[2])
        if s.get('plume'):
            S.line(x0 + 4, y0, x0 + 2, y0 - 5, f[1])
            S.put(x0 + 2, y0 - 6, f[0])
        S.put(x0 + 3, y0 + 3, g[1])
    elif h == 'feather':
        cols = [CLOTH['crimson'], CLOTH['yellow'], CLOTH['teal']]
        S.hline(x0, x1, y0 + 2, g[1])
        S.hline(x0, x1, y0 + 3, g[2])
        for i, x in enumerate(range(x0 + 1, x1, 2)):
            cc = cols[i % len(cols)]
            S.vline(x, y0 - 3 - (i % 2), y0 + 1, cc[1])
            S.put(x, y0 - 4 - (i % 2), cc[0])
    elif h == 'pheasant':  # 꿩 깃 투구
        T = [
            "..aabbbbbb..",
            ".abbbbbbbbb.",
            "abbbbbbbbbbb",
            "bbbbbbbbbrbb",
            "cccccccccccc",
            "bb..........",
            "bc..........",
        ]
        tmpl(S, x0, y0, T, {'a': g[0], 'b': g[1], 'c': g[2], 'r': hexc('ff4a4a')}, -1)
        p = CLOTH['crimson']
        for i in range(13):
            S.put(x0 + 2 - i // 2, y0 - 2 - i, p[1] if i % 3 else p[0])
            S.put(x0 + 7 - i // 4, y0 - 2 - i, p[1] if i % 3 else p[2])
    elif h == 'tall_hat':
        T = [
            "...abbbb....",
            "...bbbbb....",
            "...bbrrb....",
            "...bbbbb....",
            "...bbbbb....",
            "..cccccccc..",
        ]
        tmpl(S, x0, y0, T, {'a': hc[0], 'b': hc[1], 'c': hc[2], 'r': CLOTH['crimson'][1]}, -5)
    elif h == 'circlet':
        S.hline(x0 + 1, x1 - 1, y0 + 3, g[1])
        gem = CLOTH[s.get('gem', 'jade')]
        S.put(x1 - 2, y0 + 3, gem[1])
        S.put(x1 - 2, y0 + 2, gem[0])
    elif h == 'hood':
        T = [
            "..aabbbbb...",
            ".abbbbbbbb..",
            "abbbbbbbbbb.",
            "bbbbbbbbbbb.",
            "bbbcccccccc.",
            "bbb.........",
            "bbb.........",
            "bbc.........",
            "bc..........",
        ]
        tmpl(S, x0, y0, T, {'a': hc[0], 'b': hc[1], 'c': hc[2]}, -1)



def hand_pos(c, pose):
    """앞손 위치"""
    x1, y = c['tx1'], c['t_top']
    if pose == 'wind':
        return x1 + 1, y - 1
    if pose == 'strike':
        return x1 + 3, y + 2
    return x1 + 1, y + 3


def arm(c, hx, hy):
    S, s = c['S'], c['s']
    sleeve = c['sk'] if s['outfit'] == 'bare' else c['mn']
    sx, sy = c['tx1'], c['t_top'] + 1
    S.line(sx, sy, hx, hy - 1 if hy > sy else hy + 1, sleeve[1])
    S.put(hx, hy, c['sk'][1])


def weapon_back(c):
    S, s = c['S'], c['s']
    w = s['weapon']
    if w == 'bow':
        # 화살통
        q = CLOTH['leather']
        x = c['tx0'] - 1
        S.line(x, c['t_top'] - 2, x - 2, c['t_top'] + 4, q[1])
        S.line(x + 1, c['t_top'] - 2, x - 1, c['t_top'] + 4, q[2])
        S.put(x, c['t_top'] - 3, CLOTH['white'][1])
        S.put(x + 1, c['t_top'] - 4, CLOTH['crimson'][1])
    if w in ('twin_swords',):
        st = CLOTH['steel']
        p = c['pose']
        x, y = c['tx0'] - 1, c['t_top'] + 3
        if p == 'wind':
            S.line(x, y, x - 3, y - 6, st[1])
        elif p == 'strike':
            S.line(x, y, x + 3, y - 4, st[1])
        else:
            S.line(x, y, x - 2, y + 4, st[1])


def weapon_front(c):
    S, s, pose = c['S'], c['s'], c['pose']
    w = s['weapon']
    st = CLOTH['steel']
    wd = CLOTH['wood']
    g = CLOTH['gold']
    hx, hy = hand_pos(c, pose)
    if w in ('spear', 'glaive', 'halberd', 'snake', 'trident', 'twin_halberd', 'twin_spears', 'staff', 'banner'):
        shaft = wd if w not in ('twin_halberd',) else CLOTH['black']
        if w == 'staff':
            shaft = CLOTH['brown']
        if pose == 'strike':
            # 찌르기/베기: 앞으로 길게
            ex, ey = hx + 11, hy - 3
            S.line(hx - 6, hy + 2, ex, ey, shaft[1])
            tip_dir = (1, 0)
            tip = (ex, ey)
        elif pose == 'wind':
            ex, ey = hx - 4, hy - 13
            S.line(hx + 3, hy + 5, ex, ey, shaft[1])
            tip = (ex, ey)
            tip_dir = (0, -1)
        else:
            top = hy - 14
            S.vline(hx + 1, top, min(c['feet'], hy + 8), shaft[1])
            S.put(hx + 1, hy + 8 if hy + 8 <= c['feet'] else c['feet'], shaft[2])
            tip = (hx + 1, top)
            tip_dir = (0, -1)
        blade(c, w, tip, tip_dir, pose)
        if w == 'twin_halberd' and pose != 'strike':
            # 둘째 극(뒤)
            S.vline(c['tx0'] - 2, c['t_top'] - 6, c['t_top'] + 6, shaft[2])
            S.rect(c['tx0'] - 4, c['t_top'] - 7, c['tx0'] - 2, c['t_top'] - 5, st[2])
        if w == 'banner':
            fc = CLOTH[s['main']]
            tx, ty = tip
            if pose != 'strike':
                S.rect(tx - 7, ty + 2, tx - 1, ty + 8, fc[1])
                S.vline(tx - 7, ty + 2, ty + 8, fc[2])
                S.put(tx - 4, ty + 5, g[1])
                S.put(tx - 4, ty + 4, g[1])
        arm(c, hx, hy)
        return
    if w in ('sword', 'twin_swords', 'sword_shield', 'big_sword', 'axe', 'mace', 'whip', 'club'):
        if w == 'sword_shield':
            shield(c)
        L = {'big_sword': 9, 'axe': 6, 'mace': 6, 'whip': 7, 'club': 6}.get(w, 7)
        if pose == 'wind':
            ex, ey = hx - 3, hy - L
        elif pose == 'strike':
            ex, ey = hx + L, hy + 1
        else:
            ex, ey = hx + 3, hy + L - 3
        col = st
        if w == 'club':
            col = wd
        if w == 'whip':
            col = CLOTH['black']
        S.line(hx, hy, ex, ey, col[1])
        if w in ('big_sword',):
            S.line(hx + (0 if pose != 'strike' else 0), hy - 1, ex, ey - 1, col[0])
        # 손잡이
        S.put(hx - (1 if pose != 'wind' else 0), hy + (0 if pose != 'wind' else 1), CLOTH['leather'][2])
        if w == 'whip':
            for i in range(0, 7, 2):
                t = i / 7
                S.put(int(hx + (ex - hx) * t), int(hy + (ey - hy) * t), CLOTH['black'][0])
        if w == 'axe':
            S.disc(ex, ey, 2, st[1])
            S.put(ex + 1, ey - 1, st[0])
        if w in ('mace', 'club'):
            S.disc(ex, ey, 2 if w == 'mace' else 1.5, (CLOTH['black'] if w == 'mace' else wd)[1])
            if w == 'mace':
                for dx, dy in ((0, -3), (3, 0), (0, 3), (-3, 0)):
                    S.put(ex + dx, ey + dy, st[1])
        if w not in ('axe', 'mace', 'club', 'whip'):
            # 칼끝 반짝
            S.put(ex, ey, st[0])
            gx, gy = (hx + (1 if pose == 'strike' else 0), hy - (1 if pose == 'strike' else 0))
            S.put(gx, gy, g[1])
        arm(c, hx, hy)
        return
    if w == 'bow':
        bx = hx + 1
        top, bot = hy - 7, hy + 6
        if pose == 'wind':
            bx = hx + 2
        for y in range(top, bot + 1):
            k = (y - top) / (bot - top)
            off = int(round(math.sin(k * math.pi) * 2))
            S.put(bx + off, y, wd[1] if 0 < y - top < bot - top else wd[2])
        pull = -3 if pose == 'wind' else (0 if pose != 'strike' else -1)
        S.line(bx, top, hx + pull, hy, CLOTH['white'][2])
        S.line(hx + pull, hy, bx, bot, CLOTH['white'][2])
        if pose == 'wind':
            S.hline(hx - 3, bx + 4, hy, wd[0])
            S.put(bx + 5, hy, st[0])
        arm(c, hx, hy)
        return
    if w == 'crossbow':
        y = c['t_top'] + 2
        x = c['tx1'] - 1
        S.hline(x, x + 7, y, wd[1])
        S.hline(x + 1, x + 6, y + 1, wd[2])
        S.vline(x + 6, y - 3, y + 3, wd[2])
        S.put(x + 7, y - 3, st[1])
        S.put(x + 7, y + 3, st[1])
        if pose != 'strike':
            S.hline(x + 2, x + 9, y - 1, st[1])
        S.put(x, y + 1, c['sk'][1])
        S.put(x - 2, y + 1, c['sk'][1])
        return
    if w == 'fan':
        f = CLOTH['white']
        if pose == 'wind':
            fx, fy = hx, hy - 6
        elif pose == 'strike':
            fx, fy = hx + 3, hy - 3
        else:
            fx, fy = hx + 1, hy - 3
        for i in range(5):
            S.hline(fx - i // 2, fx + i // 2 + 1, fy - i, f[1] if i < 4 else f[0])
        S.hline(fx - 2, fx + 3, fy - 5, f[0])
        S.put(fx, fy - 2, f[2])
        S.put(fx + 1, fy - 3, f[2])
        S.vline(fx, fy + 1, fy + 2, wd[2])
        arm(c, hx, hy)
        return
    if w == 'scroll':
        y = c['t_top'] + 2
        x = c['tx1'] - 2
        sc = CLOTH['sand']
        if pose == 'strike':
            S.rect(x, y - 3, x + 4, y + 3, sc[1])
            S.vline(x, y - 4, y + 4, wd[2])
            S.vline(x + 4, y - 4, y + 4, wd[2])
            for yy in range(y - 2, y + 3, 2):
                S.hline(x + 1, x + 3, yy, sc[3])
        else:
            S.rect(x, y, x + 3, y + 2, sc[1])
            S.vline(x + 4, y - 1, y + 3, wd[2])
        S.put(x, y + 1, c['sk'][1])
        return
    if w == 'flute':
        S.line(hx - 1, hy + 1, hx + 5, hy - 2, wd[1])
        S.put(hx + 5, hy - 2, CLOTH['jade'][1])
        arm(c, hx, hy)
        return
    if w == 'claws':
        S.put(hx + 1, hy, st[1])
        S.put(hx + 1, hy - 1, st[1])
        arm(c, hx, hy)
        return
    arm(c, hx, hy)


def blade(c, w, tip, d, pose):
    S = c['S']
    st = CLOTH['steel']
    x, y = tip
    red = CLOTH['crimson']
    if d == (0, -1):
        if w in ('spear', 'twin_spears', 'banner'):
            S.vline(x, y - 3, y, st[1])
            S.put(x, y - 3, st[0])
            S.put(x - 1, y - 1, st[2])
            S.put(x + 1, y - 1, st[2])
            S.put(x - 1, y + 1, red[1])
            S.put(x + 1, y + 2, red[2])
        elif w == 'snake':
            for i, dx in enumerate((0, 1, 0, -1, 0)):
                S.put(x + dx, y - i, st[1] if i else st[0])
            S.put(x, y - 5, st[0])
            S.put(x - 1, y + 1, red[1])
        elif w == 'glaive':
            # 청룡언월도: 큰 초승달 날
            S.vline(x, y - 4, y, st[1])
            S.vline(x + 1, y - 5, y, st[1])
            S.vline(x + 2, y - 4, y - 1, st[2])
            S.put(x + 1, y - 6, st[0])
            S.put(x - 1, y - 2, st[0])
            S.put(x - 1, y + 1, CLOTH['jade'][1])
            S.put(x, y + 1, CLOTH['gold'][1])
        elif w in ('halberd', 'twin_halberd'):
            S.vline(x, y - 3, y, st[1])
            S.put(x, y - 4, st[0])
            S.vline(x + 1, y - 1, y + 1, st[1])
            S.vline(x + 2, y - 2, y + 2, st[2])
            S.vline(x - 1, y, y + 1, st[2])
        elif w == 'trident':
            S.vline(x, y - 3, y, st[1])
            S.vline(x - 2, y - 2, y, st[1])
            S.vline(x + 2, y - 2, y, st[1])
            S.hline(x - 2, x + 2, y + 1, st[2])
        elif w == 'staff':
            S.disc(x, y - 1, 1.5, CLOTH['gold'][1])
            S.put(x, y - 1, CLOTH['jade'][0])
            S.put(x - 2, y + 1, CLOTH['white'][1])
            S.put(x - 2, y + 2, CLOTH['white'][2])
    elif d == (1, 0):
        if w in ('glaive',):
            S.hline(x, x + 3, y, st[1])
            S.hline(x, x + 4, y - 1, st[1])
            S.hline(x + 1, x + 3, y - 2, st[0])
            S.put(x + 5, y - 2, st[0])
        elif w == 'staff':
            S.disc(x, y, 1.5, CLOTH['gold'][1])
        else:
            S.hline(x, x + 3, y, st[1])
            S.put(x + 3, y, st[0])
            S.put(x + 1, y - 1, st[2])
            S.put(x + 1, y + 1, st[2])
            if w in ('halberd', 'twin_halberd'):
                S.vline(x, y - 2, y + 2, st[2])
                S.put(x + 1, y + 2, st[1])


def shield(c):
    S = c['S']
    s = c['s']
    sc = CLOTH[s['main']]
    x = c['tx0'] + 2
    y = c['t_top'] + 3
    S.disc(x, y, 3.2, sc[2])
    S.disc(x, y, 2.3, sc[1])
    S.put(x, y, CLOTH['gold'][1])
    S.put(x - 1, y - 2, sc[0])


# ─────────────────────────── 장수 목록 ───────────────────────────
F = {0: 'shu', 1: 'wei', 2: 'wu'}
FRAMES = ['idle0', 'idle1', 'walk0', 'walk1', 'wind', 'strike']


def gold_cape(spec, col):
    d = dict(spec)
    d['cape'] = col
    return d


BASE = {
    # 촉 (초상화와 같은 특징을 도트에도 넣는다)
    24: dict(main='shu', trim='steel', head='helmet', head_col='shu', plume='white', weapon='spear', eyes='big', blush=True),
    25: dict(main='shu', trim='leather', skin='dark', hair_style='wild', beard='short', weapon='glaive', outfit='light', eyes='fierce'),
    26: dict(main='jade', trim='gold', outfit='robe', head='cap', head_col='shu', weapon='scroll', beard='goatee', eyes='calm', sash='gold'),
    16: dict(main='shu', trim='gold', hair='white', beard='white_long', beard_col='white', head='helmet', head_col='shu', plume='gold', weapon='bow', eyes='old'),
    17: dict(main='white', trim='steel', head='lion', head_col='steel', plume='white', weapon='spear', eyes='fierce', cape='white'),
    2: dict(main='shu', trim='black', skin='tan', beard='bushy', hair_style='wild', weapon='snake', eyes='fierce', outfit='armor', big=True),
    0: dict(main='shu', trim='gold', head='crown', head_col='shu', weapon='twin_swords', outfit='armor', eyes='normal', beard='goatee', cape='yellow'),
    1: dict(main='shu', trim='gold', skin='red', head='scholar', head_col='shu', beard='long', weapon='glaive', outfit='robe', eyes='calm', sash='gold'),
    9: dict(main='white', trim='navy', head='tall_hat', head_col='black', weapon='fan', outfit='robe', eyes='calm', sash='navy', cape='navy'),
    15: dict(main='white', trim='steel', head='helmet', head_col='steel', plume='shu', weapon='spear', eyes='big', cape='shu', blush=True),
    # 위
    30: dict(main='wei', trim='steel', head='helmet', head_col='wei', weapon='sword_shield', eyes='normal', beard='short'),
    31: dict(main='wei', trim='leather', hair='brown', head='headband', head_col='navy', weapon='crossbow', outfit='light', eyes='normal'),
    32: dict(main='wei', trim='steel', head='headband', head_col='crimson', weapon='twin_swords', eyes='fierce', hair_style='wild'),
    4: dict(main='wei', trim='steel', hair_style='tied', knot='wei', weapon='spear', eyes='patch', beard='short', cape='navy'),
    19: dict(main='wei', trim='leather', skin='light', hair_style='topknot', beard='short', outfit='bare', belly=True, weapon='mace', eyes='fierce', big=True, blush=True),
    20: dict(main='navy', trim='steel', skin='tan', hair_style='wild', head='headband', head_col='gold', weapon='twin_halberd', eyes='fierce', beard='short', big=True),
    3: dict(main='navy', trim='gold', head='crown', head_col='gold', weapon='sword', eyes='sly', beard='goatee', cape='crimson'),
    18: dict(main='wei', trim='steel', head='helmet', head_col='steel', plume='navy', weapon='halberd', eyes='fierce', beard='short', cape='navy'),
    10: dict(main='black', trim='purple', head='tall_hat', head_col='purple', weapon='fan', outfit='robe', eyes='sly', beard='long', beard_col='gray', sash='purple', hair='gray'),
    5: dict(main='navy', trim='white', head='cap', head_col='black', weapon='scroll', outfit='robe', eyes='calm', sash='white'),
    # 오
    36: dict(main='wu', trim='steel', hair_style='wild', weapon='sword', eyes='fierce', beard='stubble', scar=True),
    37: dict(main='wu', trim='leather', head='headband', head_col='crimson', hair_style='tied', weapon='bow', outfit='light', eyes='normal', beard='goatee'),
    38: dict(main='wu', trim='gold', hair='white', beard='white_long', beard_col='white', weapon='sword_shield', eyes='old', head='helmet', head_col='brown', plume='crimson'),
    21: dict(main='wu', trim='gold', head='helmet', head_col='brown', plume='crimson', weapon='twin_spears', eyes='fierce', cape='orange'),
    22: dict(main='wu', trim='black', hair='gray', beard='short', beard_col='gray', weapon='whip', eyes='old', outfit='armor', head='headband', head_col='crimson'),
    23: dict(main='crimson', trim='gold', weapon='sword', eyes='big', blush=True, hair_style='tied', knot='crimson', cape='crimson'),
    6: dict(main='wu', trim='gold', head='crown', head_col='crimson', hair='brown', beard='short', beard_col='purple', weapon='sword', eyes='normal', cape='purple'),
    7: dict(main='teal', trim='gold', head='bandana', head_col='teal', weapon='bow', outfit='light', eyes='fierce', hair_style='wild', plume='crimson'),
    11: dict(main='crimson', trim='white', head='cap', head_col='crimson', hair='brown', weapon='sword', outfit='robe', eyes='big', sash='white', blush=True),
    # 새 전설
    12: dict(main='brown', trim='jade', head='hood', head_col='brown', weapon='scroll', outfit='robe', eyes='sly', beard='bushy', sash='jade', skin='tan'),
    13: dict(main='shu', trim='gold', head='pheasant', head_col='shu', weapon='spear', eyes='fierce', cape='navy', blush=True),
    14: dict(main='navy', trim='gold', head='scholar', head_col='navy', weapon='scroll', outfit='robe', eyes='sly', sash='gold', hair_style='long'),
    27: dict(main='wei', trim='steel', head='helmet', head_col='steel', plume='crimson', weapon='bow', eyes='fierce', cape='crimson', beard='goatee'),
    28: dict(main='crimson', trim='gold', head='headband', head_col='gold', hair_style='wild', weapon='glaive', eyes='fierce', cape='orange', outfit='armor'),
    29: dict(main='white', trim='steel', head='turban', head_col='white', weapon='sword', eyes='normal', beard='short', cape='wu'),
    8: dict(main='crimson', trim='gold', head='circlet', weapon='flute', outfit='robe', eyes='calm', hair_style='long', cape='orange', sash='gold', gem='crimson'),
}


def unit_spec(uid):
    """등급별 장수 외형 (같은 이름이라도 등급마다 장식이 다르다)"""
    import_roster = ROSTER[uid]
    art = import_roster.get('art', uid)
    spec = dict(BASE[art])
    rank = import_roster['rank']
    if art != uid:
        if rank == 1:  # 안흔함으로 성장한 흔함 장수: 투구와 강철 장식
            spec['trim'] = 'steel'
            if spec.get('head') in (None, 'headband'):
                spec['head'] = 'helmet'
                spec['head_col'] = 'steel'
                spec['plume'] = spec.get('main')
            spec['cape'] = spec.get('cape') or None
        elif rank == 2:  # 희귀로 성장
            spec['trim'] = 'gold'
            spec['cape'] = spec.get('cape') or spec['main']
            if spec.get('head') == 'helmet':
                spec['head_col'] = 'gold'
        elif rank == 3:  # 전설: 보랏빛 망토
            spec['trim'] = 'gold'
            spec['cape'] = 'purple'
        elif rank == 4:  # 히든: 어두운 각성
            spec['cape'] = 'black'
            spec['trim'] = 'gold'
            if spec.get('outfit') != 'robe':
                spec['main'] = 'black'
            else:
                spec['sash'] = 'crimson'
        elif rank == 5:  # 초월: 황금 각성
            spec['trim'] = 'gold'
            spec['cape'] = 'gold' if spec.get('cape') != 'gold' else 'white'
            if spec.get('outfit') == 'armor':
                spec['main'] = 'gold'
            else:
                spec['sash'] = 'gold'
                spec['main'] = 'white' if spec['main'] != 'white' else spec['main']
            if spec.get('head') == 'helmet':
                spec['head_col'] = 'gold'
    return spec


def parse_roster():
    text = open(os.path.join(ROOT, 'scripts', 'roster.gd'), encoding='utf-8').read()
    import re
    out = {}
    for m in re.finditer(r'\n\t(\d+): \{(.*?)\},', text):
        uid = int(m.group(1))
        body = m.group(2)
        rank = int(re.search(r'"rank": (\d+)', body).group(1))
        art = re.search(r'"art": (\d+)', body)
        name = re.search(r'"name": "(.*?)"', body).group(1)
        out[uid] = {'rank': rank, 'name': name}
        if art:
            out[uid]['art'] = int(art.group(1))
    return out


ROSTER = parse_roster()
UNIT_ORDER = sorted(ROSTER.keys())


def make_units():
    cell = 32
    sheet = Image.new('RGBA', (cell * len(FRAMES), cell * len(UNIT_ORDER)), (0, 0, 0, 0))
    for row, uid in enumerate(UNIT_ORDER):
        spec = unit_spec(uid)
        for col, fr in enumerate(FRAMES):
            im = draw_person(spec, fr).image()
            sheet.paste(im, (col * cell, row * cell), im)
    sheet.save(os.path.join(OUT, 'units.png'))
    with open(os.path.join(OUT, 'units_index.txt'), 'w') as f:
        f.write(','.join(str(u) for u in UNIT_ORDER))
    return sheet


# ─────────────────────────── 적 ───────────────────────────
ENEMY = [
    # 0 황건적
    dict(main='yellow', trim='leather', head='turban', head_col='yellow', weapon='club', outfit='light', eyes='fierce', skin='tan', pants='brown', beard='stubble'),
    # 1 서량 철기 (말 탄 병사)
    dict(main='orange', trim='leather', head='helmet', head_col='leather', weapon='spear', outfit='armor', eyes='fierce', skin='tan', horse='brown'),
    # 2 호뢰관 정예
    dict(main='crimson', trim='black', head='helmet', head_col='black', plume='crimson', weapon='halberd', outfit='armor', eyes='fierce', pants='black'),
    # 3 하북 대군
    dict(main='gold', trim='brown', head='helmet', head_col='gold', weapon='banner', outfit='armor', eyes='normal', pants='brown'),
    # 4 남만 맹수 (호랑이)
    dict(beast='tiger'),
    # 5 폭군 친위대
    dict(main='black', trim='crimson', head='helmet', head_col='black', plume='black', weapon='glaive', outfit='armor', eyes='fierce', pants='black'),
]
BOSS = [
    dict(name='장각', main='yellow', trim='gold', head='tall_hat', head_col='yellow', weapon='staff', outfit='robe', eyes='sly', hair='gray', hair_style='long', beard='long', beard_col='gray', boss=True, cape='crimson', sash='crimson'),
    dict(name='화웅', main='black', trim='gold', head='helmet', head_col='black', plume='crimson', weapon='big_sword', outfit='armor', eyes='fierce', skin='tan', beard='bushy', boss=True, cape='crimson', pants='black'),
    dict(name='여포', main='crimson', trim='gold', head='pheasant', weapon='halberd', outfit='armor', eyes='fierce', boss=True, cape='crimson', pants='black'),
    dict(name='원소', main='gold', trim='white', head='crown', head_col='gold', weapon='sword', outfit='armor', eyes='sly', beard='short', boss=True, cape='white'),
    dict(name='맹획', main='orange', trim='gold', head='feather', skin='dark', weapon='axe', outfit='bare', belly=True, eyes='fierce', beard='bushy', boss=True, pants='green_dark'),
    dict(name='동탁', main='purple', trim='gold', head='crown', head_col='black', weapon='sword', outfit='robe', eyes='sly', beard='bushy', beard_col='black', skin='tan', boss=True, cape='crimson', sash='gold', belly=True),
]
SIDE = [
    dict(name='산적 두목', main='brown', trim='leather', head='bandana', head_col='black', weapon='axe', outfit='light', eyes='patch', skin='tan', beard='bushy', boss=True, pants='black'),
    dict(beast='elephant'),
    dict(name='여포', main='crimson', trim='gold', head='pheasant', weapon='halberd', outfit='armor', eyes='fierce', boss=True, cape='black', pants='black', horse='red'),
]


def draw_horse(S, cx, feet, col, frame, big=False):
    hc = CLOTH[col] if col in CLOTH else HAIR[col]
    if col == 'red':
        hc = R('ff8a6a', 'd0462e', '8e2a22', '5a1a18')
    if col == 'brown':
        hc = R('c8925e', '94603a', '643e26', '402818')
    k = 1.5 if big else 1.0
    bx0, bx1 = int(cx - 8 * k), int(cx + 7 * k)
    by0, by1 = int(feet - 9 * k), int(feet - 4 * k)
    S.rect(bx0, by0, bx1, by1, hc[1])
    S.hline(bx0, bx1, by1, hc[2])
    S.hline(bx0 + 1, bx1 - 1, by0, hc[0])
    # 다리
    leg = [(-7, 0), (-4, 1), (3, 1), (6, 0)]
    for i, (dx, ph) in enumerate(leg):
        lx = int(cx + dx * k)
        sw = (1 if (frame + ph) % 2 else -1) if i % 2 == 0 else (-1 if (frame + ph) % 2 else 1)
        S.line(lx, by1, lx + sw, feet, hc[2 if i in (0, 2) else 1])
        S.put(lx + sw, feet, BLACK)
    # 목과 머리
    nx = bx1
    S.line(nx - 1, by0, nx + int(3 * k), by0 - int(5 * k), hc[1])
    S.line(nx, by0, nx + int(4 * k), by0 - int(5 * k), hc[1])
    S.rect(nx + int(3 * k), by0 - int(7 * k), nx + int(7 * k), by0 - int(4 * k), hc[1])
    S.put(nx + int(7 * k), by0 - int(4 * k), hc[2])
    S.put(nx + int(5 * k), by0 - int(6 * k), EYE)
    S.put(nx + int(3 * k), by0 - int(8 * k), hc[2])
    # 갈기와 꼬리
    mane = HAIR['black']
    S.line(nx - 1, by0 - 1, nx + int(3 * k), by0 - int(7 * k), mane[1])
    S.line(bx0 - 1, by0 + 1, bx0 - 3, by0 + int(5 * k), mane[1])
    S.line(bx0 - 2, by0 + 1, bx0 - 4, by0 + int(4 * k), mane[2])
    # 안장
    S.rect(cx - 2, by0 - 1, cx + 2, by0 + 1, CLOTH['crimson'][1])


def draw_tiger(frame):
    S = Spr(32, 32)
    t = SKIN['tiger']
    feet = 29
    S.rect(5, 18, 23, 24, t[1])
    S.hline(6, 22, 18, t[0])
    S.hline(5, 23, 24, t[2])
    S.rect(8, 25, 20, 25, CLOTH['white'][1])
    for x in range(7, 22, 3):
        S.vline(x, 18, 21, BLACK)
    for i, dx in enumerate((6, 10, 17, 21)):
        sw = (1 if (frame + i) % 2 else -1)
        S.vline(dx + (sw if i % 2 else 0), 25, feet, t[2] if i % 2 else t[1])
        S.put(dx + (sw if i % 2 else 0), feet, CLOTH['white'][1])
    # 머리
    S.rect(21, 13, 28, 21, t[1])
    S.hline(22, 27, 13, t[0])
    S.put(21, 12, t[1])
    S.put(27, 12, t[1])
    S.rect(25, 18, 29, 21, CLOTH['white'][1])
    S.put(29, 18, BLACK)
    S.put(26, 16, hexc('ffe04a'))
    S.put(27, 16, BLACK)
    S.vline(23, 14, 16, BLACK)
    S.put(28, 21, hexc('c84040'))
    # 꼬리
    S.line(5, 19, 1, 13 + frame, t[1])
    S.put(1, 12 + frame, BLACK)
    S.outline()
    return S


def draw_elephant(frame):
    S = Spr(48, 48)
    g = R('c4c8d8', '9298b0', '666c88', '44485e')
    feet = 45
    S.rect(6, 18, 34, 36, g[1])
    for y in range(18, 37):
        S.put(6, y, g[2])
    S.hline(8, 32, 17, g[0])
    S.hline(6, 34, 36, g[2])
    for i, x in enumerate((8, 14, 24, 30)):
        sw = 1 if (frame + i) % 2 else 0
        S.rect(x, 36, x + 4, feet - sw, g[2] if i % 2 == 0 else g[1])
        S.hline(x, x + 4, feet - sw, CLOTH['white'][2])
    # 머리와 코
    S.rect(30, 12, 42, 28, g[1])
    S.hline(31, 41, 12, g[0])
    S.rect(26, 14, 31, 26, g[2])  # 귀
    S.rect(27, 15, 30, 25, CLOTH['pink'][2])
    S.put(38, 18, EYE)
    S.put(38, 17, WHITE)
    for i in range(14):
        S.rect(39 + (i // 5), 28 + i, 41 + (i // 5) - (1 if i > 10 else 0), 28 + i, g[1] if i % 3 else g[2])
    S.line(36, 27, 33, 32, CLOTH['white'][0])
    S.line(37, 27, 34, 32, CLOTH['white'][1])
    # 등 위 가마
    S.rect(10, 9, 28, 17, CLOTH['crimson'][1])
    S.hline(10, 28, 9, CLOTH['gold'][1])
    S.hline(10, 28, 17, CLOTH['gold'][2])
    for x in range(12, 28, 4):
        S.vline(x, 4, 9, CLOTH['wood'][1])
    S.hline(10, 28, 3, CLOTH['gold'][1])
    S.rect(12, 18, 26, 22, CLOTH['gold'][1])
    S.line(5, 22, 2, 30 - frame, g[2])
    S.outline()
    return S


def draw_enemy(spec, frame):
    if spec.get('beast') == 'tiger':
        return draw_tiger(frame)
    if spec.get('beast') == 'elephant':
        return draw_elephant(frame)
    pose = 'walk0' if frame == 0 else 'walk1'
    if spec.get('horse'):
        boss = spec.get('boss')
        S0 = draw_person(dict(spec, pants=spec.get('pants', 'brown')), 'idle0' if frame == 0 else 'idle1')
        W = 48 if boss else 32
        S = Spr(W, W)
        draw_horse(S, W // 2 - 2, W - 3, spec['horse'], frame, big=boss)
        # 기수(위쪽만 사용)
        off_y = -9 if not boss else -13
        off_x = (W - S0.w) // 2 - 2
        cut = S0.h - (6 if not boss else 7)
        for (x, y), c in S0.px.items():
            if y < cut:
                S.put(x + off_x, y + off_y, c)
        S.outline()
        return S
    return draw_person(spec, pose)


def make_enemies():
    # 일반 적: 32x32 × 2프레임, 6종
    sh = Image.new('RGBA', (64, 32 * len(ENEMY)), (0, 0, 0, 0))
    for r, sp in enumerate(ENEMY):
        for f in range(2):
            im = draw_enemy(sp, f).image()
            sh.paste(im, (f * 32, r * 32), im)
    sh.save(os.path.join(OUT, 'enemies.png'))
    bs = Image.new('RGBA', (96, 48 * (len(BOSS) + len(SIDE))), (0, 0, 0, 0))
    for r, sp in enumerate(BOSS + SIDE):
        for f in range(2):
            S = draw_enemy(sp, f)
            im = S.image()
            if im.size != (48, 48):
                big = Image.new('RGBA', (48, 48), (0, 0, 0, 0))
                big.paste(im, ((48 - im.size[0]) // 2, 48 - im.size[1]), im)
                im = big
            bs.paste(im, (f * 48, r * 48), im)
    bs.save(os.path.join(OUT, 'bosses.png'))


if __name__ == '__main__':
    what = sys.argv[1:] or ['units', 'enemies']
    if 'units' in what:
        make_units()
    if 'enemies' in what:
        make_enemies()
    print('done', what)
