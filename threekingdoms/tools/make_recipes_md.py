#!/usr/bin/env python3
"""RECIPES.md를 scripts/roster.gd에서 다시 만든다 (머리말은 그대로 둔다).

    python3 tools/make_recipes_md.py
"""
import os
import re

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RANKS = ['흔함', '안흔함', '희귀', '전설', '히든', '초월']


def parse():
    src = open(os.path.join(ROOT, 'scripts', 'roster.gd'), encoding='utf-8').read()
    data = {}
    for m in re.finditer(r'\n\t(\d+): \{"name": "([^"]+)".*?"rank": (\d)', src):
        data[int(m.group(1))] = (m.group(2), int(m.group(3)))
    recipes = []
    for m in re.finditer(r'\{"result":(\d+),"base":(\d+),"materials":\[(.*?)\]\}', src):
        mats = [(int(a), int(b)) for a, b in re.findall(r'\[(\d+),(\d+)\]', m.group(3))]
        recipes.append((int(m.group(1)), int(m.group(2)), mats))
    return data, recipes


def title(data, i):
    name, rank = data[i]
    return '%s %s' % (RANKS[rank], name)


def main():
    data, recipes = parse()
    path = os.path.join(ROOT, 'RECIPES.md')
    old = open(path, encoding='utf-8').read()
    # 머리말: 첫 제목부터 '장수 N종' 줄 앞까지
    head = old.split('\n장수 ')[0].rstrip() + '\n'
    counts = [sum(1 for v in data.values() if v[1] == r) for r in range(6)]
    out = [head]
    out.append('장수 %d종 · 단일 조합식 %d개. %s.' % (len(data), len(recipes), ' / '.join('%s %d' % (RANKS[r], counts[r]) for r in range(6))))
    out.append('각 흔함 유닛은 기준 유닛으로서 두 가지 선택지를 가집니다. 보조 재료 유닛에는 결과 아이콘이 표시되지 않습니다. 같은 등급·이름의 결과에는 오직 하나의 조합식만 존재합니다.')
    out.append('')
    out.append('## 시작 유닛의 두 갈래')
    out.append('')
    out.append('| 기준 유닛 | 조합 결과 1 | 조합 결과 2 |')
    out.append('| --- | --- | --- |')
    commons = sorted([i for i, v in data.items() if v[1] == 0])
    for c in commons:
        res = [title(data, r[0]) for r in recipes if r[1] == c]
        while len(res) < 2:
            res.append('-')
        out.append('| %s | %s | %s |' % (title(data, c), res[0], res[1]))
    out.append('')
    out.append('## 전체 조합')
    out.append('')
    out.append('| 결과 | 기준 유닛 | 전체 재료 |')
    out.append('| --- | --- | --- |')
    for res, base, mats in sorted(recipes, key=lambda r: (data[r[0]][1], recipes.index(r))):
        parts = [title(data, a) + (' ×%d' % n if n > 1 else '') for a, n in mats]
        out.append('| %s | %s | %s |' % (title(data, res), title(data, base), ' + '.join(parts)))
    out.append('')
    out.append('## 각성')
    out.append('')
    out.append('초월 장수 하나에 같은 진영 전설 1명과 보옥 15를 바치면 각성합니다. 각성한 장수는 공격력 ×1.6, 기력 충전 +30%이고 금빛 기운을 두릅니다. 한 장수는 한 번만 각성합니다.')
    out.append('')
    open(path, 'w', encoding='utf-8').write('\n'.join(out))
    print('RECIPES.md: %d명, 조합 %d개' % (len(data), len(recipes)))


if __name__ == '__main__':
    main()
