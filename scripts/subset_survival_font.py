"""등불지기(survival)에 쓰는 글자만 남겨 Galmuri 글꼴을 작게 만든다.
필요: pip install fonttools brotli
실행: python3 scripts/subset_survival_font.py  (threekingdoms/fonts의 원본 TTF → css/fonts/galmuri/*.woff2)
게임 글자를 고친 뒤 다시 실행해야 새 글자가 보인다."""
import glob, os
from fontTools import subset

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, 'threekingdoms', 'fonts')
OUT = os.path.join(ROOT, 'css', 'fonts', 'galmuri')
os.makedirs(OUT, exist_ok=True)

text = set(chr(c) for c in range(0x20, 0x7f))
text |= set('★☆◀▶▲▼·…—–‘’“”「」『』×%~!?,.()[]♥')
for path in glob.glob(os.path.join(ROOT, 'js', 'survival', '*.js')) + [os.path.join(ROOT, 'survival.html')]:
    with open(path, encoding='utf-8') as f:
        text |= set(f.read())
text = ''.join(sorted(ch for ch in text if ch >= ' '))

for name in ('Galmuri11-Bold', 'Galmuri9'):
    opts = subset.Options()
    opts.flavor = 'woff2'
    opts.layout_features = ['*']
    font = subset.load_font(os.path.join(SRC, name + '.ttf'), opts)
    sub = subset.Subsetter(opts)
    sub.populate(text=text)
    sub.subset(font)
    out = os.path.join(OUT, name + '.woff2')
    subset.save_font(font, out, opts)
    print(name, len(text), 'glyphs ->', os.path.getsize(out), 'bytes')
