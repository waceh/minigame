"""전장 배경(6장)·UI 아이콘·로고 생성기. 실행: python3 tools/make_world.py"""
from PIL import Image, ImageDraw, ImageFont
import math, random, os
from make_art import hexc, mix, Spr, CLOTH, OUTLINE, OUT, ROOT

W, H = 640, 280
# 길 중심선 (도트 단위) — game.gd의 PATH와 같다 (화면 = 도트 × 2)
PL, PR, PT, PB = 64, 576, 48, 238
HALF = 12


def bayer(x, y):
    m = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
    return (m[y % 4][x % 4] + 0.5) / 16


def vnoise(seed, scale):
    rnd = random.Random(seed)
    gw, gh = 2 * W // scale + 4, 2 * H // scale + 4
    grid = [[rnd.random() for _ in range(gw)] for _ in range(gh)]

    def f(x, y):
        gx, gy = x / scale, y / scale
        x0, y0 = int(gx), int(gy)
        tx, ty = gx - x0, gy - y0
        tx = tx * tx * (3 - 2 * tx)
        ty = ty * ty * (3 - 2 * ty)
        a = grid[y0][x0] * (1 - tx) + grid[y0][x0 + 1] * tx
        b = grid[y0 + 1][x0] * (1 - tx) + grid[y0 + 1][x0 + 1] * tx
        return a * (1 - ty) + b * ty
    return f


def on_path(x, y, pad=0):
    h = HALF + pad
    if PL - h <= x <= PR + h and (abs(y - PT) <= h or abs(y - PB) <= h):
        return True
    if PT - h <= y <= PB + h and (abs(x - PL) <= h or abs(x - PR) <= h):
        return True
    return False


def inside_camp(x, y):
    return PL + HALF < x < PR - HALF and PT + HALF < y < PB - HALF


THEMES = [
    dict(name='봄 들판', ground=['3f7a3a', '4f9444', '62a94e', '7cbf5a'], camp=['6a9a48', '7cab52', '8fba5e'],
         road=['8a6a48', 'a5845a', 'bf9e6e', 'd6b888'], edge='5e4630', flowers=['ffd0e0', 'fff07a', 'ffffff', 'f7a0c0'],
         tree='round', tree_cols=['2f6e3a', '3f8a44', '5aa84e', '7cc45e'], rock=['7a7a8a', '9a9aa8', 'c4c4cc'], extra='blossom'),
    dict(name='서량 황야', ground=['a88a4e', 'bfa060', 'd2b572', 'e2c888'], camp=['b89a5e', 'c8aa6a', 'd8bb7c'],
         road=['8a6a44', 'a07c50', 'b8925e', 'cca874'], edge='6a5034', flowers=['a8b85a', '8a9a48', 'e8d8a0'],
         tree='dry', tree_cols=['5a4a30', '7a6440', '8a9a48', 'a8b85a'], rock=['8a6a50', 'a8846a', 'c8a688'], extra='bones', dirt=True),
    dict(name='호뢰관 산길', ground=['4a5a4a', '5a6c56', '6c7e64', '829474'], camp=['6a7462', '7a846e', '8c947c'],
         road=['5a5a64', '70707a', '8a8a94', 'a4a4ac'], edge='3a3a44', flowers=['c8c8d8', 'a8c080'],
         tree='pine', tree_cols=['24443a', '2e5a46', '3e7050', '5a8a5e'], rock=['5a5a6a', '7a7a8a', 'a0a0ae'], extra='cliff'),
    dict(name='하북 설원', ground=['b8c8dc', 'cad8e8', 'dce6f2', 'eef4fa'], camp=['c4d0de', 'd2dce8', 'e2eaf2'],
         road=['8a8a9e', 'a0a0b4', 'b8b8ca', 'ccccdc'], edge='6a6a80', flowers=['ffffff', 'a8c8e8'],
         tree='snowpine', tree_cols=['2a4a4a', '3a6058', 'e8f0f8', 'ffffff'], rock=['7a8494', '98a2b2', 'c0c8d4'], extra='snow'),
    dict(name='남만 밀림', ground=['1f5a3a', '2a6e44', '3a8650', '4e9a5a'], camp=['3e7a48', '4a8a52', '5a9a5c'],
         road=['6a5038', '7e6244', '947652', 'aa8c64'], edge='4a3424', flowers=['ff6a8a', 'ffd04a', 'c070ff'],
         tree='palm', tree_cols=['1a4a30', '2a6a3e', '3e8a48', '6ab05a'], rock=['4a5a5a', '6a7a78', '8a9a96'], extra='water', dirt=True),
    dict(name='낙양 결전', ground=['3a2838', '4a3044', '5a3a4e', '6e4658'], camp=['4e3646', '5e4052', '6e4a5c'],
         road=['4a3a3a', '5e4a48', '745c58', '8a706a'], edge='2a1e24', flowers=['ff7a4a', 'ffb84a', 'ff4a4a'],
         tree='burnt', tree_cols=['1e1418', '2e2024', '4a3034', '6a4044'], rock=['4a3a44', '5e4c56', '7a6670'], extra='embers'),
]


def pal(lst):
    return [hexc(h) for h in lst]


def tree(S, x, y, kind, cols, rnd):
    c = pal(cols)
    trunk = [hexc('4a2e1a'), hexc('6e4826')]
    if kind in ('round', 'blossom'):
        S.rect(x - 1, y - 5, x, y, trunk[1])
        S.vline(x - 1, y - 5, y, trunk[0])
        for (dx, dy, r, k) in ((0, -10, 6, 1), (-4, -8, 4, 1), (4, -8, 4, 1), (-1, -12, 4, 2), (2, -13, 2.5, 3)):
            S.disc(x + dx, y + dy, r, c[k])
        S.disc(x - 3, y - 6, 2.5, c[0])
        for _ in range(6):
            S.put(x + rnd.randint(-5, 5), y - 10 + rnd.randint(-4, 3), c[3])
    elif kind in ('pine', 'snowpine'):
        S.rect(x - 1, y - 3, x, y, trunk[1])
        for i, (hw, dy) in enumerate(((7, -4), (6, -8), (4, -12), (2, -15))):
            for r in range(4):
                S.hline(x - hw + r, x + hw - 1 - r, y + dy - r, c[1] if r else c[0])
            S.hline(x - hw + 1, x - 1, y + dy, c[0])
            if kind == 'snowpine':
                S.hline(x - hw + 3, x + hw - 4, y + dy - 3, c[3])
                S.put(x - hw + 2, y + dy - 2, c[2])
        S.put(x - 1, y - 18, c[1])
        S.put(x, y - 18, c[1])
    elif kind == 'palm':
        for i in range(12):
            S.put(x + (i // 5), y - i, trunk[1] if i % 2 else trunk[0])
        tx, ty = x + 2, y - 12
        for ang in (-2.8, -2.2, -1.6, -0.9, -0.3):
            for k in range(8):
                px = tx + int(math.cos(ang) * k)
                py = ty + int(math.sin(ang) * k * 0.5 + k * k * 0.06)
                S.put(px, py, c[2] if k < 6 else c[1])
                S.put(px, py + 1, c[1])
        S.disc(tx, ty + 1, 1.2, hexc('8a5a2a'))
    elif kind == 'dry':
        S.vline(x, y - 9, y, trunk[0])
        S.line(x, y - 5, x - 4, y - 9, trunk[0])
        S.line(x, y - 7, x + 4, y - 11, trunk[0])
        S.disc(x - 4, y - 10, 2, c[2])
        S.disc(x + 4, y - 12, 2.5, c[3])
        S.disc(x, y - 11, 2, c[2])
    elif kind == 'burnt':
        S.vline(x, y - 12, y, c[1])
        S.vline(x + 1, y - 10, y, c[0])
        S.line(x, y - 6, x - 4, y - 10, c[1])
        S.line(x, y - 8, x + 4, y - 13, c[1])
        S.put(x - 4, y - 11, hexc('ff7a3a'))
        S.put(x + 2, y - 4, hexc('ff7a3a'))


def rock(S, x, y, cols, r=3):
    c = pal(cols)
    S.disc(x, y, r, c[1])
    S.disc(x - 1, y - 1, max(1, r - 1.5), c[2])
    S.hline(x - r + 1, x + r - 1, y + r - 1, c[0])


def tent(S, x, y, col, rnd):
    c = CLOTH[col]
    w, h = 14, 10
    for r in range(h):
        hw = int(r * w / (2 * h)) + 1
        S.hline(x - hw, x + hw, y - h + r, c[1] if r < h - 1 else c[2])
        S.put(x - hw, y - h + r, c[2])
    for r in range(2, h):
        S.put(x, y - h + r, c[3])
    S.rect(x - 1, y - 4, x + 1, y - 1, hexc('2a1e24'))
    S.vline(x, y - h - 3, y - h, hexc('6e4826'))
    S.put(x + 1, y - h - 3, CLOTH['crimson'][1])
    S.put(x + 2, y - h - 3, CLOTH['crimson'][1])
    S.put(x + 1, y - h - 2, CLOTH['crimson'][2])


def weapon_rack(S, x, y):
    wd = CLOTH['wood']
    S.hline(x - 5, x + 5, y - 6, wd[1])
    S.vline(x - 5, y - 7, y, wd[2])
    S.vline(x + 5, y - 7, y, wd[2])
    for i, dx in enumerate((-3, 0, 3)):
        S.vline(x + dx, y - 12, y - 1, wd[0])
        S.put(x + dx, y - 13, CLOTH['steel'][1])
        S.put(x + dx, y - 14, CLOTH['steel'][0])


def stones_color(x, y, rd, seed):
    """조약돌 포장: 지터 격자의 가장 가까운 점으로 돌을 나눈다"""
    cell = 7
    gx, gy = x // cell, y // cell
    best = (1e9, 0, 0, 0)
    second = 1e9
    for oy in (-1, 0, 1):
        for ox in (-1, 0, 1):
            cx, cy = gx + ox, gy + oy
            h = (cx * 73856093 ^ cy * 19349663 ^ seed) & 0xffff
            px = cx * cell + (h % cell)
            py = cy * cell + ((h >> 4) % cell)
            d = (x - px) ** 2 + ((y - py) * 1.3) ** 2
            if d < best[0]:
                second = best[0]
                best = (d, h, px, py)
            elif d < second:
                second = d
    d, h, px, py = best
    if math.sqrt(second) - math.sqrt(d) < 1.1:
        return rd[0]
    shade = 1 + (h >> 8) % 2
    if x < px and y < py and d > 4:
        shade = 3
    elif x > px + 1 and y > py:
        shade = max(1, shade - 1) if shade == 2 else 1
    return rd[min(3, shade)]


def palisade(S, x0, y0, x1, y1, gaps):
    wd = CLOTH['wood']
    for x in range(x0, x1 + 1, 3):
        if any(a <= x <= b for a, b in gaps):
            continue
        S.vline(x, y0 - 5, y0, wd[1])
        S.put(x, y0 - 6, wd[0])
        S.put(x + 1, y0 - 4, wd[2])
        S.put(x + 1, y0 - 3, wd[2])
    S.hline(x0, x1, y0 - 3, wd[3])


def make_bg(ti):
    T = THEMES[ti]
    rnd = random.Random(100 + ti)
    n1 = vnoise(ti * 7 + 1, 28)
    n2 = vnoise(ti * 7 + 2, 9)
    g = pal(T['ground'])
    cp = pal(T['camp'])
    rd = pal(T['road'])
    rd_dark = [mix(c, hexc('1d1526'), 0.35) for c in rd]
    im = Image.new('RGBA', (W, H))
    px = im.load()
    for y in range(H):
        for x in range(W):
            v = n1(x, y) * 0.75 + n2(x, y) * 0.25
            if inside_camp(x, y):
                k = 0.35 + v * 1.4 + (bayer(x, y) - 0.5) * 0.7
                px[x, y] = cp[max(0, min(len(cp) - 1, int(round(k))))]
            else:
                k = v * (len(g) - 1) + (bayer(x, y) - 0.5) * 0.8
                px[x, y] = g[max(0, min(len(g) - 1, int(round(k))))]
    # 길 (적 입구: 왼쪽 위에서 들어온다)
    def road_at(x, y):
        return on_path(x, y) or (x < PL and abs(y - PT) <= HALF)
    for y in range(H):
        for x in range(W):
            if road_at(x, y):
                if T.get('dirt'):
                    v = n2(x * 2, y * 2)
                    k = 1.2 + v * 1.6 + (bayer(x, y) - 0.5) * 0.8
                    c = rd[max(0, min(3, int(round(k))))]
                else:
                    c = stones_color(x, y, rd_dark if False else rd, ti * 991)
                # 가장자리 그림자/빛
                if not road_at(x, y - 2):
                    c = mix(c, hexc('1d1526'), 0.3)
                elif not road_at(x, y + 1):
                    c = mix(c, hexc('ffffff'), 0.15)
                px[x, y] = c
            elif road_at(x, y - 1) or road_at(x, y + 1) or road_at(x - 1, y) or road_at(x + 1, y):
                px[x, y] = hexc(T['edge'])
    S = Spr(W, H)
    # 연석
    for i in range(500):
        x, y = rnd.randint(0, W - 1), rnd.randint(0, H - 1)
        if on_path(x, y, 3) and not on_path(x, y, 1):
            rock(S, x, y, T['rock'], 1)
    # 풀 포기 · 꽃무리 · 흙자국
    fl = pal(T['flowers'])
    for i in range(1500):
        x, y = rnd.randint(0, W - 1), rnd.randint(2, H - 1)
        if on_path(x, y, 3) or (x < PL and abs(y - PT) < HALF + 3):
            continue
        r = rnd.random()
        camp = inside_camp(x, y)
        if r < 0.6:
            c = (cp[2] if camp else g[3])
            c2 = (cp[0] if camp else g[1])
            S.put(x, y, c2)
            S.put(x - 1, y - 1, c)
            S.put(x + 1, y - 1, c)
            S.put(x, y - 2, c)
        elif r < 0.7 and not camp:
            c = fl[rnd.randrange(len(fl))]
            for (dx, dy) in ((0, 0), (2, 1), (-2, 1), (1, -2)):
                if rnd.random() < 0.8:
                    S.put(x + dx, y + dy, c)
                    if T['extra'] != 'snow':
                        S.put(x + dx, y + dy + 1, g[0])
        elif r < 0.72 and not camp:
            rock(S, x, y, T['rock'], rnd.choice((2, 2, 3)))
    for i in range(18):
        x, y = rnd.randint(PL + 30, PR - 30), rnd.randint(PT + 30, PB - 30)
        rx, ry = rnd.randint(8, 22), rnd.randint(4, 9)
        for yy in range(y - ry, y + ry):
            for xx in range(x - rx, x + rx):
                d = ((xx - x) / rx) ** 2 + ((yy - y) / ry) ** 2
                if d < 1 and bayer(xx, yy) < (1 - d) * 0.9:
                    S.put(xx, yy, cp[0], over=False)
    for i in range(500):
        x, y = rnd.randint(PL + 14, PR - 14), rnd.randint(PT + 16, PB - 14)
        if inside_camp(x, y):
            c = g[3] if T['extra'] not in ('snow',) else hexc('ffffff')
            S.put(x, y, g[1])
            S.put(x - 1, y - 1, c)
            S.put(x + 1, y - 1, c)
    ex = T['extra']
    if ex == 'water':
        for (cx, cy, rx, ry) in ((612, 150, 22, 64), (24, 200, 20, 28)):
            for y in range(cy - ry, cy + ry):
                for x in range(cx - rx, cx + rx):
                    d = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2
                    if d < 1 and not on_path(x, y, 4):
                        S.put(x, y, hexc('7ad0e8') if d > 0.86 else (hexc('2a6a8a') if (x * 3 + y * 7) % 23 else hexc('5ab0d0')))
    if ex == 'snow':
        for i in range(400):
            x, y = rnd.randint(0, W - 1), rnd.randint(0, H - 1)
            if not on_path(x, y, 1):
                S.put(x, y, hexc('ffffff'))
    if ex == 'embers':
        for i in range(160):
            x, y = rnd.randint(0, W - 1), rnd.randint(0, H - 1)
            if not on_path(x, y, 1):
                S.put(x, y, hexc('ff7a3a') if rnd.random() < 0.5 else hexc('8a2a2a'))
                S.put(x + 1, y, hexc('2a1e24'))
        # 갈라진 땅
        for i in range(40):
            x, y = rnd.randint(0, W - 1), rnd.randint(0, H - 1)
            for k in range(rnd.randint(4, 10)):
                x += rnd.choice((-1, 0, 1))
                y += 1
                if not on_path(x, y, 2):
                    S.put(x, y, hexc('ff5a2a') if k % 3 == 0 else hexc('1d1526'))
    if ex == 'bones':
        for i in range(30):
            x, y = rnd.randint(0, W - 1), rnd.randint(0, H - 1)
            if not on_path(x, y, 3) and not inside_camp(x, y):
                S.hline(x, x + 3, y, hexc('f0e8d0'))
                S.put(x, y - 1, hexc('f0e8d0'))
                S.put(x + 3, y + 1, hexc('f0e8d0'))
    im.alpha_composite(S.image())
    # 진영 장식 (외곽선 있는 레이어)
    D = Spr(W, H)
    palisade(D, PL + HALF + 4, PT + HALF + 7, PR - HALF - 4, 0, [(300, 340)]) if False else None
    camp_col = ['shu', 'wei', 'wu', 'white']
    for i, (x, y) in enumerate(((96, 80), (544, 80), (96, 222), (544, 222))):
        tent(D, x, y, camp_col[i], rnd)
    weapon_rack(D, 124, 78)
    weapon_rack(D, 516, 78)
    # 군량 더미
    for (x, y) in ((124, 222), (516, 222)):
        for j, (dx, dy) in enumerate(((0, 0), (5, 0), (2, -4))):
            D.rect(x + dx - 2, y + dy - 3, x + dx + 2, y + dy, CLOTH['sand'][1 if j < 2 else 0])
            D.hline(x + dx - 2, x + dx + 2, y + dy, CLOTH['sand'][2])
            D.put(x + dx, y + dy - 3, CLOTH['brown'][2])
    D.outline()
    im.alpha_composite(D.image())
    # 소환진 받침
    C = Spr(W, H)
    cx, cy = 320, 142
    st = pal(T['rock'])
    for y in range(cy - 16, cy + 17):
        for x in range(cx - 30, cx + 31):
            d = ((x - cx) / 30) ** 2 + ((y - cy) / 16) ** 2
            if d < 1:
                C.put(x, y, st[0] if d > 0.84 else (st[2] if d > 0.7 else (st[1] if d > 0.3 else st[2])))
    for a in range(0, 360, 45):
        r = math.radians(a)
        C.put(cx + int(math.cos(r) * 27), cy + int(math.sin(r) * 14.5), hexc('f4c542'))
    C.outline(mix(st[0], hexc('1d1526'), 0.5))
    im.alpha_composite(C.image())
    # 바깥 숲 (외곽선 포함, 뒤에서부터)
    spots = []
    for x in range(-4, W + 8, 8):
        spots.append((x + rnd.randint(-2, 2), 16 + rnd.randint(-4, 6)))
        spots.append((x + rnd.randint(-2, 2), 4 + rnd.randint(-2, 2)))
        spots.append((x + rnd.randint(-2, 2), H + 4 + rnd.randint(-2, 3)))
        spots.append((x + rnd.randint(-2, 2), H - 6 + rnd.randint(-2, 2)) if rnd.random() < 0.5 else (x, -99))
    for y in range(52, H - 20, 11):
        if not (ex == 'water'):
            spots.append((630 + rnd.randint(-6, 4), y + rnd.randint(-2, 2)))
            spots.append((618 + rnd.randint(-4, 4), y + 5 + rnd.randint(-2, 2)) if rnd.random() < 0.6 else (0, -99))
        if y > PT + HALF + 18:
            spots.append((12 + rnd.randint(-5, 4), y + rnd.randint(-2, 2)))
            spots.append((28 + rnd.randint(-4, 4), y + 5 + rnd.randint(-2, 2)) if rnd.random() < 0.6 else (0, -99))
    spots.sort(key=lambda p: p[1])
    blossom = ['c86a8a', 'e890b0', 'f8b8d0', 'ffe0ec']
    for (x, y) in spots:
        if y < -50 or on_path(x, y, 3) or on_path(x, y - 10, 2) or (x < PL + 4 and abs(y - PT) < HALF + 20):
            continue
        L = Spr(W, H)
        if ex == 'blossom' and rnd.random() < 0.4:
            tree(L, x, y, 'round', blossom, rnd)
        else:
            tree(L, x, y, T['tree'], T['tree_cols'], rnd)
        L.outline()
        im.alpha_composite(L.image())
    if ex == 'cliff':
        L = Spr(W, H)
        for x in range(0, W):
            h = 10 + int(5 * math.sin(x * 0.05) + 3 * math.sin(x * 0.17))
            for y in range(0, h):
                c = pal(T['rock'])[2 if y > h - 3 else 1]
                if (x * 5 + y * 3) % 13 == 0:
                    c = pal(T['rock'])[0]
                L.put(x, y, c)
        # 관문 성벽
        for x in range(250, 390):
            for y in range(0, 22):
                L.put(x, y, hexc('6a6a78') if (x // 6 + y // 4) % 2 else hexc('7e7e8c'))
            if x % 8 < 4:
                L.rect(x, 22, x, 24, hexc('6a6a78'))
        L.rect(306, 8, 334, 22, hexc('3a2a2a'))
        L.rect(296, 0, 344, 6, CLOTH['crimson'][2])
        L.outline()
        im.alpha_composite(L.image())
    # 적 입구: 길 양쪽 적군 깃발
    G = Spr(W, H)
    for (fx, fy) in ((24, PT - HALF - 3), (40, PT + HALF + 10)):
        G.vline(fx, fy - 16, fy, CLOTH['wood'][2])
        G.put(fx, fy - 17, CLOTH['gold'][1])
        G.rect(fx + 1, fy - 15, fx + 8, fy - 8, CLOTH['yellow'][1])
        G.hline(fx + 1, fx + 8, fy - 8, CLOTH['yellow'][2])
        G.put(fx + 4, fy - 12, CLOTH['crimson'][1])
        G.put(fx + 5, fy - 12, CLOTH['crimson'][1])
        G.put(fx + 4, fy - 11, CLOTH['crimson'][2])
        G.put(fx + 5, fy - 11, CLOTH['crimson'][2])
    G.outline()
    im.alpha_composite(G.image())
    im.save(os.path.join(OUT, 'bg%d.png' % ti))
    return im


# ─────────────────────────── UI 아이콘 (12x12) ───────────────────────────
ICONS = {
    'gold': ["....aaaa....", "..abbbbbba..", ".abbccccbbc.", ".abcbbbbcbc.", "abbcbaabcbbc", "abbcbaabcbbc", "abbcbbbbcbbc", ".abbccccbbc.", ".cbbbbbbbbc.", "..cccbbccc..", "....cccc....", "............"],
    'jade': ["............", ".....aa.....", "....abba....", "...abbbbc...", "..abbbbbbc..", ".abbbbbbbbc.", ".cbbbbbbbbc.", "..cbbbbbbc..", "...cbbbbc...", "....cbbc....", ".....cc.....", "............"],
    'skull': ["............", "...aaaaaa...", "..abbbbbbb..", ".abbbbbbbbc.", ".bkkbbbkkbc.", ".bkkbbbkkbc.", ".bbbbkbbbbc.", "..cbbbbbbc..", "...bkbkbk...", "...cbcbcb...", "............", "............"],
    'flag': ["..k.........", "..kbbbbbb...", "..kbbbbbbbb.", "..kbbabbbb..", "..kbbbbbbbb.", "..kbbbbbb...", "..k.........", "..k.........", "..k.........", "..k.........", ".kkk........", "............"],
    'clock': ["....kkkk....", "..kkaaaakk..", ".kaaaakaaak.", ".kaaaakaaak.", "kaaaaakaaaak", "kaaaaakkkaak", "kaaaaaaaaaak", ".kaaaaaaaak.", ".kaaaaaaaak.", "..kkaaaakk..", "....kkkk....", "............"],
    'sword': [".........aa.", "........aba.", ".......aba..", "......aba...", ".....aba....", "..k.aba.....", "...kba......", "...gk.......", "..g..k......", ".g..........", "g...........", "............"],
    'shield': ["............", ".kkkkkkkkkk.", ".kbbbbbbbbk.", ".kbbbggbbbk.", ".kbbggggbbk.", ".kbbbggbbbk.", ".kbbbbbbbbk.", "..kbbbbbbk..", "...kbbbbk...", "....kbbk....", ".....kk.....", "............"],
    'stop': ["............", "..kkkkkkkk..", ".kbbbbbbbbk.", ".kbaaaaaabk.", ".kbabbbbabk.", ".kbabbbbabk.", ".kbabbbbabk.", ".kbaaaaaabk.", ".kbbbbbbbbk.", "..kkkkkkkk..", "............", "............"],
    'book': ["............", ".kkkkk.kkkkk", ".kaaaakkaaak", ".kabbakkabbk", ".kaaaakkaaak", ".kabbakkabbk", ".kaaaakkaaak", ".kabbakkabbk", ".kaaaakkaaak", ".kkkkkkkkkkk", "......kk....", "............"],
    'up': [".....kk.....", "....kaak....", "...kaaaak...", "..kaaaaaak..", ".kkkaaaakkk.", "...kaaaak...", "...kaaaak...", "...kaaaak...", "...kbbbbk...", "...kkkkkk...", "............", "............"],
    'dice': ["............", ".kkkkkkkkkk.", ".kaaaaaaaak.", ".kakkaaaaak.", ".kakkaaaaak.", ".kaaaakkaak.", ".kaaaakkaak.", ".kaaaaaakkk.", ".kaaaaaakkk.", ".kkkkkkkkkk.", "............", "............"],
    'scroll': ["............", ".kkkkkkkkk..", "kbakaaaaaak.", "kbkaaaaaaak.", ".kkabbbbbak.", "..kaaaaaaak.", "..kabbbbak..", "..kaaaaaaakk", "..kaaaaaaakb", "..kkkkkkkkkk", "............", "............"],
    'speed': ["............", "............", ".kk...kk....", ".kak..kak...", ".kaak.kaak..", ".kaaakkaaak.", ".kaaak.kaak.", ".kaak..kak..", ".kak..kak...", ".kk...kk....", "............", "............"],
    'pause': ["............", "..kkk..kkk..", "..kak..kak..", "..kak..kak..", "..kak..kak..", "..kak..kak..", "..kak..kak..", "..kak..kak..", "..kak..kak..", "..kkk..kkk..", "............", "............"],
    'sound': ["............", ".....kk.....", "....kak..k..", ".kkkaak.k.k.", ".kaaaak..k.k", ".kaaaak..k.k", ".kkkaak.k.k.", "....kak..k..", ".....kk.....", "............", "............", "............"],
    'mute': ["............", ".....kk.....", "....kak.....", ".kkkaak.k..k", ".kaaaak..kk.", ".kaaaak..kk.", ".kkkaak.k..k", "....kak.....", ".....kk.....", "............", "............", "............"],
    'star': [".....kk.....", ".....kak....", "....kaak....", "kkkkkaakkkkk", ".kaaaaaaaak.", "..kaaaaaak..", "...kaaaak...", "..kaakkaak..", "..kak..kak..", ".kk......kk.", "............", "............"],
    'crown': ["............", "a....a....a.", "kk..kak..kk.", "kak.kak.kak.", "kaakaaakaak.", "kaaaaaaaaak.", "kaaagaagaak.", "kaaaaaaaaak.", "kkkkkkkkkkk.", "............", "............", "............"],
    'bolt': ["......kkk...", ".....kaak...", "....kaak....", "...kaak.....", "..kaaakkk...", "..kkkaaak...", "....kaak....", "...kaak.....", "...kak......", "..kk........", "............", "............"],
    'sword2': ["............", "a.........a.", ".a.......a..", "..a.....a...", "...a...a....", "....a.a.....", ".....a......", "....a.a.....", "..kg...gk...", "..g.....g...", ".k.......k..", "............"],
    'gate': ["............", "..kkkkkkkk..", ".kbbbbbbbbk.", "kbbkkkkkkbbk", "kbk......kbk", "kbk......kbk", "kbk......kbk", "kbk......kbk", "kbbkkkkkkbbk", "kkkkkkkkkkkk", "............", "............"],
    'people': ["............", "...kk...kk..", "..kaak.kaak.", "..kaak.kaak.", "...kk...kk..", "..kbbk.kbbk.", ".kbbbbkbbbbk", ".kbbbbkbbbbk", ".kbbbbkbbbbk", ".kkkkkkkkkkk", "............", "............"],
    'lock': ["....kkkk....", "...kaaaak...", "..kak..kak..", "..kak..kak..", "..kak..kak..", ".kkkkkkkkkk.", ".kbbbbbbbbk.", ".kbbbkkbbbk.", ".kbbbkkbbbk.", ".kcbbbbbbck.", ".kkkkkkkkkk.", "............"],
    'pin': ["....kkkk....", "...kaaaak...", "...kabbak...", "...kabbak...", "..kkabbakk..", ".kaaaaaaaak.", ".kkkkkkkkkk.", ".....kk.....", ".....kk.....", ".....kk.....", "......k.....", "............"],
    'heal': ["............", "....kkkk....", "....kaak....", "....kabk....", ".kkkkabkkkk.", ".kaaaabbbbk.", ".kabbbbbbck.", ".kkkkbbkkkk.", "....kbck....", "....kcck....", "....kkkk....", "............"],
    'card': ["..kkkkkkk...", "..kaaaaaak..", "..kabbbbak..", "..kabggbak..", "..kabggbak..", "..kabbbbak..", "..kabbbbak..", "..kabggbak..", "..kabbbbak..", "..kaaaaaak..", "..kkkkkkkk..", "............"],
    'fist': ["............", "..kkkkkkk...", ".kaakaakak..", ".kabkabkabk.", ".kabkabkabk.", ".kbbbbbbbbk.", ".kbbbbbbbbk.", "..kbbbbbbk..", "..kbbbbbck..", "...kccccck..", "...kkkkkk...", "............"],
    'gift': ["............", "..kk...kk...", ".kaak.kaak..", "..kkakakk...", ".kkkkkkkkkk.", ".kbbbbabbbk.", ".kkkkkakkkk.", "..kbbbabbk..", "..kbbbabbk..", "..kbbbabbk..", "..kkkkkkkk..", "............"],
    'chat': ["............", ".kkkkkkkkkk.", ".kaaaaaaaak.", ".kabbbbbbak.", ".kaaaaaaaak.", ".kabbbbaaak.", ".kaaaaaaaak.", ".kkkkaakkkk.", "....kak.....", "....kk......", "............", "............"],
    'target': ["....kkkk....", "..kkaaaakk..", ".kaakkkkaak.", ".kakaaaakak.", "kakaakkaakak", "kakakaakakak", "kakakaakakak", "kakaakkaakak", ".kakaaaakak.", ".kaakkkkaak.", "..kkaaaakk..", "....kkkk...."],
}
ICON_COLORS = {
    'gold': ('fff3a6', 'f4c542', 'b07a1e'), 'jade': ('c8ffe0', '4ccc90', '237a5a'), 'skull': ('ffffff', 'e8e4f0', 'a8a4bc'),
    'flag': ('ffb0a0', 'e04a3a', '9a2a2a'), 'clock': ('ffffff', 'e8e4f0', 'a8a4bc'), 'sword': ('ffffff', 'c9d2de', '8a95aa'),
    'shield': ('a0c8ff', '4c7fd6', '30509c'), 'stop': ('ffb0a0', 'e04a3a', '9a2a2a'), 'book': ('fff6dc', 'c8a070', '8a5a3a'),
    'up': ('a8ffb0', '4fc85a', '2a7a40'), 'dice': ('ffffff', 'e8e4f0', 'a8a4bc'), 'scroll': ('fff6dc', 'e0c084', 'a08050'),
    'speed': ('fff3a6', 'f4c542', 'b07a1e'), 'pause': ('ffffff', 'e8e4f0', 'a8a4bc'), 'sound': ('ffffff', 'e8e4f0', 'a8a4bc'),
    'mute': ('ffffff', 'e8e4f0', 'a8a4bc'), 'star': ('fff3a6', 'f4c542', 'b07a1e'), 'crown': ('fff3a6', 'f4c542', 'b07a1e'),
    'bolt': ('fff3a6', 'f4e042', 'b07a1e'), 'sword2': ('ffffff', 'c9d2de', '8a95aa'), 'gate': ('c8a070', '8a5a3a', '5a3a26'),
    'people': ('ffd8b8', '4c7fd6', '30509c'), 'target': ('ffb0a0', 'e04a3a', '9a2a2a'),
    'lock': ('e8e4f0', 'f4c542', 'b07a1e'), 'pin': ('ffb0a0', 'e04a3a', '9a2a2a'), 'heal': ('c8ffd0', '4fc85a', '2a7a40'),
    'card': ('fff6dc', 'c8a070', '8a5a3a'), 'fist': ('ffe0c8', 'e0a070', '9a6040'), 'gift': ('fff3a6', 'e04a3a', '9a2a2a'),
    'chat': ('ffffff', 'a8a4bc', '6a6480'),
}
ICON_ORDER = list(ICONS.keys())


def make_icons():
    sh = Image.new('RGBA', (12 * len(ICON_ORDER), 12), (0, 0, 0, 0))
    for i, k in enumerate(ICON_ORDER):
        a, b, c = [hexc(h) for h in ICON_COLORS[k]]
        p = {'a': a, 'b': b, 'c': c, 'k': OUTLINE, 'g': hexc('f4c542')}
        for y, row in enumerate(ICONS[k]):
            for x, ch in enumerate(row[:12]):
                if ch in p:
                    sh.putpixel((i * 12 + x, y), p[ch])
    sh.save(os.path.join(OUT, 'icons.png'))
    with open(os.path.join(OUT, 'icons_index.txt'), 'w') as f:
        f.write(','.join(ICON_ORDER))


def make_logo():
    font = ImageFont.truetype(os.path.join(ROOT, 'fonts', 'Galmuri11-Bold.ttf'), 24)
    text = '난세의 수호자'
    tmp = Image.new('L', (400, 60), 0)
    d = ImageDraw.Draw(tmp)
    d.fontmode = '1'
    d.text((4, 4), text, font=font, fill=255)
    bb = tmp.getbbox()
    tmp = tmp.crop((bb[0], bb[1], bb[2], bb[3]))
    w, h = tmp.size
    im = Image.new('RGBA', (w + 6, h + 8), (0, 0, 0, 0))
    top, mid, bot = hexc('fff6c0'), hexc('f4c542'), hexc('c86a22')
    for y in range(h):
        t = y / max(1, h - 1)
        col = mix(top, mid, t / 0.5) if t < 0.5 else mix(mid, bot, (t - 0.5) / 0.5)
        for x in range(w):
            if tmp.getpixel((x, y)):
                im.putpixel((x + 3, y + 3), col)
    # 외곽선 2겹 + 그림자
    base = im.copy()
    S = Spr(im.size[0], im.size[1])
    for y in range(im.size[1]):
        for x in range(im.size[0]):
            p = base.getpixel((x, y))
            if p[3]:
                S.px[(x, y)] = p
    S.outline(hexc('5a1e24'))
    S.outline(OUTLINE)
    out = S.image()
    shadow = Image.new('RGBA', (out.size[0], out.size[1] + 3), (0, 0, 0, 0))
    sh = Image.new('RGBA', out.size, (29, 21, 38, 150))
    shadow.paste(sh, (0, 3), out)
    shadow.alpha_composite(out, (0, 0))
    shadow.save(os.path.join(OUT, 'logo.png'))


if __name__ == '__main__':
    import sys
    what = sys.argv[1:] or ['bg', 'icons', 'logo']
    if 'bg' in what:
        for i in range(len(THEMES)):
            make_bg(i)
    if 'icons' in what:
        make_icons()
    if 'logo' in what:
        make_logo()
    print('done', what)
