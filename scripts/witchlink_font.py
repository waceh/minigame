"""게임에 쓰는 글자만 담은 Galmuri 부분 글꼴을 만든다. 문구를 바꾸면 다시 실행한다.
실행(저장소 루트): pip install fonttools brotli && python3 scripts/witchlink_font.py"""
from pathlib import Path
import shutil
from fontTools import subset

root = Path(__file__).resolve().parents[1]
sources = [root / 'witchlink.html', *sorted((root / 'js' / 'witchlink').glob('*.js'))]
text = ''.join(p.read_text(encoding='utf-8') for p in sources)
text += ''.join(map(chr, range(32, 127))) + '←·…×—Ⅱ'
out = root / 'css' / 'fonts' / 'witchlink'
out.mkdir(parents=True, exist_ok=True)
for name in ('Galmuri9', 'Galmuri11-Bold'):
    options = subset.Options(flavor='woff2')
    font = subset.load_font(str(root / 'threekingdoms' / 'fonts' / f'{name}.ttf'), options)
    subsetter = subset.Subsetter(options)
    subsetter.populate(text=text)
    subsetter.subset(font)
    missing = sorted(c for c in set(text) if '가' <= c <= '힣' and ord(c) not in font.getBestCmap())
    if missing:
        raise SystemExit(f'{name} 에 없는 글자: {"".join(missing)}')
    subset.save_font(font, str(out / f'{name}.woff2'), options)
shutil.copy2(root / 'threekingdoms' / 'fonts' / 'OFL-Galmuri.txt', out / 'OFL.txt')
print('ok')
