"""도트 2배 정제본 만들기: make_art.py / make_world.py 결과(32px 원본)를 64px 디테일 버전으로.
실행: python3 tools/make_hd.py  (원본을 다시 만든 뒤 항상 이어서 실행)"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from PIL import Image
from refine import refine, refine2
from make_art import SKIN, HAIR, CLOTH, OUT

SKINS = {c[:3] for r in SKIN.values() for c in r}
HAIRS = {c[:3] for r in HAIR.values() for c in r}
METAL = {c[:3] for k in ('steel', 'gold') for c in CLOTH[k]}


def sheet(name, cell, detail=True):
    src = Image.open(os.path.join(OUT, name + '.png')).convert('RGBA')
    w, h = src.size
    out = Image.new('RGBA', (w * 2, h * 2), (0, 0, 0, 0))
    for y in range(0, h, cell):
        for x in range(0, w, cell):
            c = src.crop((x, y, x + cell, y + cell))
            if c.getbbox() is None:
                continue
            r = refine2(c, SKINS, HAIRS, METAL) if detail else refine(c, SKINS)
            out.paste(r, (x * 2, y * 2), r)
    out.save(os.path.join(OUT, name + '_hd.png'))


def background(i):
    src = Image.open(os.path.join(OUT, 'bg%d.png' % i)).convert('RGBA')
    refine(src).save(os.path.join(OUT, 'bg%d_hd.png' % i))


if __name__ == '__main__':
    sheet('units', 32)
    sheet('enemies', 32)
    sheet('bosses', 48)
    for i in range(6):
        background(i)
    print('hd done')
