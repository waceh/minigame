"""도트 2배 정제: 32px 도트를 디자인 그대로 64px로 키우고(Scale2x) 디테일을 더한다.
- 대각선 계단 매끈하게(Scale2x)
- 바깥 외곽선은 1px만 남기고 안쪽은 그 부분 색의 어두운 톤으로(셀아웃)
- 위쪽 가장자리 하이라이트, 아래쪽 그림자
- 눈에 반짝이"""
from PIL import Image

INK = (0x1d, 0x15, 0x26)


def scale2x(im):
    w, h = im.size
    src = im.load()
    out = Image.new('RGBA', (w * 2, h * 2), (0, 0, 0, 0))
    o = out.load()

    def g(x, y):
        if 0 <= x < w and 0 <= y < h:
            return src[x, y]
        return (0, 0, 0, 0)

    for y in range(h):
        for x in range(w):
            P = g(x, y)
            A, B, C, D = g(x, y - 1), g(x + 1, y), g(x - 1, y), g(x, y + 1)
            e0 = A if (C == A and C != D and A != B) else P
            e1 = B if (A == B and A != C and B != D) else P
            e2 = C if (D == C and D != B and C != A) else P
            e3 = D if (B == D and B != A and D != C) else P
            o[2 * x, 2 * y] = e0
            o[2 * x + 1, 2 * y] = e1
            o[2 * x, 2 * y + 1] = e2
            o[2 * x + 1, 2 * y + 1] = e3
    return out


def is_ink(c):
    return c[3] > 0 and abs(c[0] - INK[0]) < 6 and abs(c[1] - INK[1]) < 6 and abs(c[2] - INK[2]) < 6


def shade(c, k):
    if k > 0:
        return tuple(int(c[i] + (255 - c[i]) * k) for i in range(3)) + (c[3],)
    return tuple(int(c[i] * (1 + k)) for i in range(3)) + (c[3],)


def refine(im, skin_set=()):
    big = scale2x(im)
    w, h = big.size
    p = big.load()
    orig = big.copy()
    q = orig.load()

    def g(x, y):
        if 0 <= x < w and 0 <= y < h:
            return q[x, y]
        return (0, 0, 0, 0)
    # 1) 셀아웃: 투명과 닿지 않은 외곽선 픽셀은 옆 색의 어두운 톤
    for y in range(h):
        for x in range(w):
            c = q[x, y]
            if not is_ink(c):
                continue
            n4 = [g(x + 1, y), g(x - 1, y), g(x, y + 1), g(x, y - 1)]
            if any(n[3] == 0 for n in n4):
                continue
            # 2px 두께 외곽선의 안쪽 절반만 (반대편에 투명이 2칸 안에 있을 때)
            near_clear = any(g(x + dx * 2, y + dy * 2)[3] == 0 for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
            if not near_clear:
                continue
            cols = [n for n in n4 if n[3] > 0 and not is_ink(n)]
            if cols:
                base = max(cols, key=lambda n: n[0] + n[1] + n[2])
                p[x, y] = shade(base, -0.45)
    q2 = big.copy().load()

    def g2(x, y):
        if 0 <= x < w and 0 <= y < h:
            return q2[x, y]
        return (0, 0, 0, 0)
    # 2) 하이라이트/그림자: 같은 색 덩어리의 위 가장자리는 밝게, 아래는 어둡게
    for y in range(h):
        for x in range(w):
            c = q2[x, y]
            if c[3] == 0 or is_ink(c):
                continue
            up, dn = g2(x, y - 1), g2(x, y + 1)
            if (up[3] == 0 or is_ink(up)) and g2(x, y + 1)[:3] == c[:3]:
                p[x, y] = shade(c, 0.22)
            elif (dn[3] == 0 or is_ink(dn)) and g2(x, y - 1)[:3] == c[:3]:
                p[x, y] = shade(c, -0.18)
    # 3) 눈 반짝이: 피부에 둘러싸인 잉크 덩어리의 왼쪽 위
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            c = q[x, y]
            if not is_ink(c):
                continue
            if q[x - 1, y][:3] in skin_set and q[x, y - 1][:3] in skin_set and is_ink(q[x + 1, y]) and is_ink(q[x, y + 1]):
                # 2x2 이상 눈동자
                below2 = q[x, y + 2] if y + 2 < h else (0, 0, 0, 0)
                if is_ink(below2):
                    p[x, y] = (255, 255, 255, 255)
    return big


def refine2(im, skin_set=(), hair_set=(), metal_set=()):
    """refine + 질감: 머리카락 결, 갑옷 비늘/광택, 천 주름, 눈동자"""
    big = refine(im, skin_set)
    w, h = big.size
    p = big.load()
    src = big.copy()
    q = src.load()

    def g(x, y):
        if 0 <= x < w and 0 <= y < h:
            return q[x, y]
        return (0, 0, 0, 0)

    def inside(x, y, c):
        return all(g(x + dx, y + dy)[:3] == c[:3] for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
    for y in range(h):
        for x in range(w):
            c = q[x, y]
            if c[3] == 0 or is_ink(c):
                continue
            rgb = c[:3]
            if rgb in hair_set and inside(x, y, c):
                # 머리카락 결: 대각선 밝은 줄
                if (x - y) % 4 == 0:
                    p[x, y] = shade(c, 0.18)
                elif (x - y) % 4 == 2:
                    p[x, y] = shade(c, -0.12)
            elif rgb in skin_set:
                continue
            elif inside(x, y, c):
                if rgb in metal_set:
                    if (x + y) % 6 == 0:
                        p[x, y] = shade(c, 0.35)
                else:
                    # 천/갑옷 질감: 성긴 비늘 무늬
                    if y % 4 == 0 and x % 4 == 0:
                        p[x, y] = shade(c, -0.14)
                    elif y % 4 == 2 and x % 4 == 2:
                        p[x, y] = shade(c, -0.14)
    # 눈: 반짝이 아래 픽셀을 눈동자 색으로
    for y in range(1, h - 2):
        for x in range(1, w - 1):
            if q[x, y][:3] == (255, 255, 255) and is_ink(q[x, y + 2]) and q[x - 1, y][:3] in skin_set:
                p[x + 1, y + 2] = (0x5a, 0x3a, 0x6a, 255)
    return big
