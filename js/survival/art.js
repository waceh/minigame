// 등불지기 도트 그림: 한 글자 = 한 도트. 윤곽선은 자동으로 둘러진다.
// 모든 스프라이트는 오른쪽을 보고 그리며, 왼쪽은 좌우 반전해서 쓴다.

export const PAL = {
    k: '#1a1224', K: '#2e2140',
    w: '#fbf5ef', W: '#cfc6d6', g: '#8b8199', G: '#574d66',
    s: '#f5c9a3', S: '#d9946e', q: '#9a5a48',
    r: '#e8473f', R: '#a02a3a',
    o: '#f59a3a', O: '#c0612a',
    y: '#ffe066', Y: '#e0a83a',
    l: '#a6e06a', e: '#55a850', E: '#2d6a43', d: '#1e4434',
    b: '#6ab4f0', B: '#3a6cc0', n: '#263572',
    c: '#b8f4ff', C: '#4cc0d8',
    p: '#c08af0', P: '#7a48b8', v: '#432a70',
    t: '#c98a52', T: '#8a5434', u: '#523222',
    m: '#ff9ecb', M: '#d25891',
    i: '#efe2bf', I: '#b9a77f',
    x: '#ff4f6e', z: '#ffffff'
};

// 좌우 대칭 그림: 왼쪽 절반만 적고 가운데 열을 포함해 뒤집어 붙인다
function sym(rows, odd = true) {
    return rows.map(r => r + [...(odd ? r.slice(0, -1) : r)].reverse().join(''));
}
function swap(rows, map) {
    return rows.map(r => [...r].map(ch => map[ch] ?? ch).join(''));
}
function withRows(rows, alt) {
    const out = rows.slice();
    for (const [i, row] of Object.entries(alt)) out[+i < 0 ? out.length + +i : +i] = row;
    return out;
}

// ───────────────────────── 장수(등불지기) ─────────────────────────
const HERO = {
    ria: [[
        '....TTTTT.....',
        '...TttttTT....',
        '..TtTTTTTTT...',
        '.TTTTTTTsssT..',
        '.TTTTTssssss..',
        'TTTTTssksssk..',
        'TTTTTssksssk..',
        '.TTTTSsssssS..',
        '.TT..mSSSSS...',
        '..T...kkkk....',
        '....BbbbBBs...',
        '...BbbBBBBs.k.',
        '...BbBBBBBkyok',
        '...BBBByBBkooy',
        '...BBBBBBB.yy.',
        '...nnnnnnn.kk.',
        '....uu..uu....',
        '....uk..uk....'
    ], { 16: '.....uuu......', 17: '.....uuk......' }],
    baron: [[
        '.....rr........',
        '....rRr.....w..',
        '...WWWWWW...Ww.',
        '..WWWWWWWW..Ww.',
        '.WgWWWWWWWW.Ww.',
        '.WgWWkkkkkW.Ww.',
        '.WgWWWWWWWW.Ww.',
        '..gWgggggggWWw.',
        '...GGGGGGG..Ww.',
        '..WWrrrrrWW.Ww.',
        '.WgWrRyRrWgYYYY',
        '.WgWrrRrrWWssu.',
        '.gGWrrRrrW..u..',
        '...WrrRrrW.....',
        '...gRRRRRg.....',
        '...GG...GG.....',
        '...gg...gg.....',
        '..GGG..GGG.....'
    ], { 15: '....GG.GG......', 16: '....gg.gg......', 17: '...GGG.GG......' }],
    mir: [[
        '....eeee......',
        '...elllee.....',
        '..elleeeeer...',
        '.EeeTTTTTer...',
        'EE.TTsssssr...',
        'E..TTssksk....',
        '...TTssksk....',
        '....TSsssS....',
        '.....SSSS.....',
        '....eelee..t..',
        '...elleeee.tt.',
        '...eleeeees..t',
        '...eeuyuuEs.t.',
        '...eeeeeeE.t..',
        '....EEEEE.....',
        '....TT..TT....',
        '....TT..TT....',
        '....uu..uu....'
    ], { 15: '.....TTTT.....', 16: '.....TTT......', 17: '.....uuu......' }],
    sera: [[
        '....wwwww.....',
        '...wwyyyww....',
        '..wwWwwwwwW...',
        '..wWWssssww...',
        '.wwWsssssss...',
        '.wWWsskssk....',
        '.wWWsskssk....',
        '.wWWsSsmsS....',
        '.wWW.SSSS.....',
        '.WW.wwywww....',
        '..wwwwywwws.b.',
        '..wWwwywwwskbk',
        '..wWwwywwW.bcb',
        '..wWwwwwwW.bbb',
        '.wWWwwwwwWW...',
        '.WWWWWWWWWW...',
        '..YYYYYYYYY...',
        '...uu...uu....'
    ], { 17: '....uu.uu.....' }],
    nox: [[
        '.....vvvv.....',
        '....vPPPPv....',
        '...vPPPPPPv...',
        '..vPPKKKKPPv..',
        '..vPKKKKKKPv..',
        '..vPKKcKKcPv..',
        '..vPKKcKKcP...',
        '..vPPKKKKPP...',
        '.vvPPPPPPPv...',
        '.vPvvPPPvvPv..',
        '.vPPvpPpvPPv.p',
        'vPPPPvpvPPPsP.',
        'vPPPPPvPPPPs.p',
        'vvPPPPpPPPv...',
        '.vPPPPPPPPv...',
        '.vvvPPPPvvv...',
        '...vv..vv.....',
        '...KK..KK.....'
    ], { 16: '....vvvv......', 17: '....KKK.......' }],
    dodo: [[
        '..............',
        '...ooOoo......',
        '..oooooOo.....',
        '.oOooooooo....',
        '.OoobcCbcbo...',
        '.OooWbWWbWo...',
        '.Oossssssss...',
        '.OossskssksT..',
        '..ossSsssSsTT.',
        '...ssSSSSSTggg',
        '...ttttttTsggg',
        '..tTTttttTsWgg',
        '..tTTTttTTs.T.',
        '..tTTTTTTT..T.',
        '..uTTTTTTu..T.',
        '...uu..uu.....',
        '...gg..gg.....',
        '...GG..GG.....'
    ], { 15: '....uuuu......', 16: '....ggg.......', 17: '....GGG.......' }],
    ella: [[
        '.........n....',
        '........nB....',
        '.......nBB....',
        '......nBBB....',
        '.....nBBbBB...',
        '..nnnnnnnnnnn.',
        '...wwWsssssw..',
        '..wwWsskssk...',
        '..wwWsskssk..c',
        '..wwWSssmsS.cC',
        '..www.SSSS..c.',
        '...wBbbbbBB.T.',
        '...BbbBBBBBsT.',
        '..BBbBBBBBBsT.',
        '..BBBBcBBBB.T.',
        '.BBBBBcBBBBB..',
        '.nnnnnnnnnnn..',
        '...uu...uu....'
    ], { 17: '....uu.uu.....' }],
    haro: [[
        '.....YYYY.....',
        '....YyyyYY....',
        '...YyyyyyYY...',
        '..YYYYYYYYYYY.',
        '...WWsssssW...',
        '...WWskssk....',
        '...WWskssk....',
        '...WwwSSSww...',
        '...wwwwwwww...',
        '....wwwwww.y..',
        '...yYwwwwYskok',
        '..yyYYwwYYsooy',
        '..yYYYYYYY.yy.',
        '..yYYYYYYY.kk.',
        '..yYYYYYYY.T..',
        '...YYYYYYY.T..',
        '....uu..uu.T..',
        '....uk..uk.T..'
    ], { 16: '.....uuu...T..', 17: '.....uuk...T..' }],
    elder: [[
        '..............',
        '.....ssss.....',
        '....ssssss....',
        '...sssssssS...',
        '...ssksskSS...',
        '...WwwSSwwW...',
        '...WwwwwwwW...',
        '....Wwwwww....',
        '....tWwwwt....',
        '...tttWwtttT..',
        '..tTtttWtttsT.',
        '..tTttttttts.T',
        '..tTTttttTT..T',
        '..tTTTTTTTT..T',
        '..TTTTTTTTT..T',
        '...TTTTTTT...T',
        '....uu..uu...T',
        '....uu..uu...T'
    ], {}]
};

// ───────────────────────── 적 ─────────────────────────
const BAT = [
    sym(['P......', 'Pp.....', 'PPp..P.', 'PPPp.PP', '.PPPPPr', '..PPPPP', '...PP.P', '.......']),
    sym(['.......', '.......', '.....P.', '...p.PP', '.PPPPPr', 'PPPPPPP', 'PP..PPP', 'P....P.'])
];
const SLIME = [
    sym(['........', '.....eee', '...eelll', '..eelllw', '.eellwll', '.eelllll', 'eeelkkll', 'eeelkkll', 'eeeellll', 'Eeeeeeee', '.EEEEEEE']),
    sym(['........', '........', '........', '....eeee', '..eellll', '.eellwll', 'eeellkkl', 'eeeelkkl', 'eeeeelll', 'EEeeeeee', '.EEEEEEE'])
];
const ENEMY = {
    bat: BAT,
    slime: SLIME,
    rat: [[
        '..........WW...',
        '.........gWWg..',
        '........ggggkg.',
        '...ggggggggggmm',
        '.ggGggggggggg..',
        'mGGGGgggggggg..',
        'm..GGGGGGGGG...',
        'm...G..G..G....'
    ], [
        '..........WW...',
        '.........gWWg..',
        '........ggggkg.',
        '...ggggggggggmm',
        '.ggGggggggggg..',
        'mGGGGgggggggg..',
        '.m.GGGGGGGGG...',
        '..m..G..G.G....'
    ]],
    scarecrow: [[
        '.....YYYYY.....',
        '....YyyyyyY....',
        '..YYYYYYYYYYY..',
        '.....iiiii.....',
        '.....ikiki.....',
        '.....iiiii.....',
        '.....ikkki.....',
        'TTTTTrrRrrTTTTT',
        'y.TT.rRrrr.TT.y',
        '.....rrrRr.....',
        '.....yrrry.....',
        '......T.T......',
        '......T.T......',
        '.......T.......',
        '.......T.......'
    ], [
        '.....YYYYY.....',
        '....YyyyyyY....',
        '..YYYYYYYYYYY..',
        '.....iiiii.....',
        '.....ikiki.....',
        '.....iiiii.....',
        '.....ikkki.....',
        'yTTTTrrRrrTTTTy',
        '..TT.rRrrr.TT..',
        '.....rrrRr.....',
        '.....yrrry.....',
        '......T.T......',
        '.......T.......',
        '.......T.......',
        '.......T.......'
    ]],
    vine: [
        sym(['....e...', '...ele..', '..eleEe.', '.eEe.ee.', '.eeEeerr', 'e.eEerRr', '..eeErry', '.eEeeerr', 'eeEdEeEe', 'e.dEEdEE', '..dEddEd', '.dd.d..d']),
        sym(['........', '...e.e..', '..ele.e.', '.eEe.ee.', 'eeeEeerr', '..eEerRr', '.eeeErry', 'eeEeeerr', 'e.EdEeEe', '..dEEdEE', '.ddEddEd', 'd..d.d..'])
    ],
    wolf: [[
        '............gg..',
        '...........gWg..',
        '..........gggggg',
        '.g.......gggrgGk',
        'gg.gggggggWggg..',
        'gGgggggggggWg...',
        '.GGgggggggggW...',
        '..GGGgGGGGgg....',
        '..GG.G...GG.G...',
        '..G..G...G..G...'
    ], [
        '............gg..',
        '...........gWg..',
        '..........gggggg',
        'g........gggrgGk',
        '.g.gggggggWggg..',
        '.Ggggggggggg....',
        '..GgggggggggW...',
        '..GGGgGGGGgg....',
        '.GG...G.GG..G...',
        '.G.....GG....G..'
    ]],
    archer: [[
        '....iiii.....',
        '...iiiiii..T.',
        '...ikiiki..Tw',
        '...iiiIii.T.w',
        '....ikIk..T.w',
        '.....ii..T..w',
        '....IiiiIT..w',
        '...I.iIi.T..w',
        '...i.iIi..T.w',
        '.....iIi...Tw',
        '.....I.I....T',
        '....i...i....',
        '....I...I....'
    ], [
        '....iiii.....',
        '...iiiiii..T.',
        '...ikiiki..Tw',
        '...iiiIii.T.w',
        '....ikIk..T.w',
        '.....ii..T..w',
        '....IiiiIT..w',
        '...I.iIi.T..w',
        '...i.iIi..T.w',
        '.....iIi...Tw',
        '.....I.I....T',
        '.....i.i.....',
        '.....I.I.....'
    ]],
    ghost: [
        sym(['...www', '..wwww', '.wwwww', '.wkkww', '.wkkww', 'wwwwww', 'wwwwkk', 'Wwwwww', 'WWwwww', 'WWWwWw', 'W.WW.W', '....W.']),
        sym(['...www', '..wwww', '.wwwww', '.wkkww', '.wkkww', 'wwwwww', 'wwwwwk', 'Wwwwww', 'WWwwww', 'WWWWwW', '.WW.WW', 'W....W'])
    ],
    zombie: [[
        '....eeeee....',
        '...eeEeeee...',
        '...eErekre...',
        '...eeeeeee...',
        '...eEkkkEe...',
        '....EEeEE....',
        '...BBBBBBeeee',
        '..BnBBBBBEeee',
        '..BnBBBBB....',
        '..eeBBnBB....',
        '....nnnnn....',
        '....GG.GG....',
        '....GG..GG...',
        '....uu..uu...'
    ], [
        '....eeeee....',
        '...eeEeeee...',
        '...eErekre...',
        '...eeeeeee...',
        '...eEkkkEe...',
        '....EEeEE....',
        '...BBBBBBeeee',
        '..BnBBBBBEeee',
        '..BnBBBBB....',
        '..eeBBnBB....',
        '....nnnnn....',
        '.....GGGG....',
        '.....GGG.....',
        '.....uuu.....'
    ]],
    knight: [[
        '....WWWWW.....',
        '...WWWWWWW....',
        '...WgiiigW..W.',
        '...WgxixiW..W.',
        '...WgiiiiW..W.',
        '...gGgkkgG..W.',
        '..WWgGGGgWW.W.',
        '.WgWWRRRWWgYYY',
        '.WgWRRRRRWgWs.',
        '.gG.RRxRR.Gg..',
        '...WRRRRRW....',
        '...gGGGGGg....',
        '...WW...WW....',
        '...gg...gg....',
        '..GGG..GGG....'
    ], [
        '....WWWWW.....',
        '...WWWWWWW....',
        '...WgiiigW..W.',
        '...WgxixiW..W.',
        '...WgiiiiW..W.',
        '...gGgkkgG..W.',
        '..WWgGGGgWW.W.',
        '.WgWWRRRWWgYYY',
        '.WgWRRRRRWgWs.',
        '.gG.RRxRR.Gg..',
        '...WRRRRRW....',
        '...gGGGGGg....',
        '....WW.WW.....',
        '....gg.gg.....',
        '...GGG.GG.....'
    ]],
    wisp: [
        sym(['....c', '...cc', '..cwc', '.ccwc', '.cwww', 'ccwkw', 'ccwww', 'Cccww', '.CCcc', '..CCC']),
        sym(['.....', '..c.c', '..ccc', '.ccwc', 'ccwww', 'cwwkw', 'ccwww', 'Cccww', '.CCcc', '..CCC'])
    ],
    yeti: [[
        '.....wwwwww.......',
        '....wwwwwwww......',
        '...wwwCbbbbww.....',
        '...wwCbkbbkbw.....',
        '..wwwCbbbbbbw.....',
        '..wwwwCbwwbCw.....',
        '.wwwwwwCbbCww.....',
        'wwwWwwwwwwwwwww...',
        'wwWwwwwwwwwwWwww..',
        'wWWwwwwwwwwwWWww..',
        'wW.wwwwWwwwww.Wcc.',
        'cc.wwwWWwwwww.ccc.',
        'cc.WwwWWWwwwW.....',
        '...WWWW.WWWWW.....',
        '...WWW...WWW......',
        '..cccc..cccc......'
    ], [
        '.....wwwwww.......',
        '....wwwwwwww......',
        '...wwwCbbbbww.....',
        '...wwCbkbbkbw.....',
        '..wwwCbbbbbbw.....',
        '..wwwwCbwwbCw.....',
        '.wwwwwwCbbCww.....',
        'wwwWwwwwwwwwwww...',
        'wwWwwwwwwwwwWwww..',
        'wWWwwwwwwwwwWWww..',
        'wW.wwwwWwwwww.Wcc.',
        'cc.wwwWWwwwww.ccc.',
        'cc.WwwWWWwwwW.....',
        '...WWWWWWWWW......',
        '....WWW.WWW.......',
        '...cccc.ccc.......'
    ]],
    shade: [
        sym(['...vvv', '..vPPP', '.vPKKK', '.vPKcK', '.vPKKK', 'vvPPKK', 'vPPPPP', 'vPvPPP', 'vPvPPv', '.vvPvP', '.v.vP.', '...v..']),
        sym(['...vvv', '..vPPP', '.vPKKK', '.vPKcK', '.vPKKK', 'vvPPKK', 'vPPPPP', 'vPvPPP', 'vvvPPv', '.vPvvP', 'v..vP.', '..v..v'])
    ],
    eye: [
        sym(['.....vv', '...vvPP', '..vPwww', '.vPwwww', '.vwwwPP', 'vPwwPpk', 'vPwwPkk', 'vPwwPpk', '.vwwwPP', '.vPwwww', '..vPwww', '...vvPP', '..v.v.v', '.v..v..']),
        sym(['.....vv', '...vvPP', '..vPwww', '.vPwwww', '.vwwwPP', 'vPwwPpk', 'vPwwPkk', 'vPwwPpk', '.vwwwPP', '.vPwwww', '..vPwww', '...vvPP', '...v.v.', '..v..v.'])
    ],
    mushroom: [
        sym(['...rrr', '..rrwr', '.rwwrr', 'rrrrrr', 'Rrrwrr', 'RRRRRR', '..iiii', '..ikii', '..iiii', '..IiiI', '...I.I']),
        sym(['......', '...rrr', '..rrwr', '.rwwrr', 'rrrrrr', 'RRRRRR', '.iiiii', '.iikii', '..iiii', '..IiiI', '..I..I'])
    ],
    candle: [
        sym(['..y', '.yo', '.yw', '..k', '.ii', 'iii', 'iki', 'iii', 'Iii', 'IIi', 'III']),
        sym(['...', '.y.', 'yoy', '.w.', '.ii', 'iii', 'iki', 'iii', 'Iii', 'IIi', 'III'])
    ]
};
ENEMY.frostbat = ENEMY.bat.map(f => swap(f, { P: 'B', p: 'b', r: 'c' }));
ENEMY.husk = ENEMY.zombie.map(f => swap(f, { e: 'g', E: 'G', B: 'v', n: 'K', r: 'p', k: 'K' }));
ENEMY.icewisp = ENEMY.wisp;

// ───────────────────────── 보스(전용 그림) ─────────────────────────
const BOSS = {
    witch: [[
        '.........vv...........',
        '........vPv...........',
        '.......vPPv...........',
        '......vPPPPv..........',
        '.....vPPPPPv..........',
        '....vPPPPpPPv.........',
        '..vvvvvvvvvvvvv.......',
        '...eelllllllle........',
        '..eeellkllkll.........',
        '..eeellkllkll.........',
        '..eeelllllll.....y....',
        '..ee..llRRl.....yoy...',
        '.ee..vvvvvvv.....T....',
        '.e..vPPPPPPPv...T.....',
        '...vPPpPPPPPPv.T......',
        '...vPPpPPPPPlllT......',
        '..vPPPpPPPPP.lT.......',
        '..vPPPPPPPPPPT........',
        '.vPPPPPpPPPPv.........',
        '.vPPPPPPPPPPPv........',
        'vPPPPPPPPPPPPPv.......',
        'vvvvvvvvvvvvvvv.......',
        '....uu....uu..........'
    ], { 22: '.....uu..uu...........' }],
    lich: [[
        '...y....y....y...',
        '...yy..yyy..yy...',
        '...yYyyyYyyyYy...',
        '....iiiiiiiii....',
        '...iiiiiiiiiii...',
        '...iikkiiikkii...',
        '...iikciiikcii...',
        '...iiiiikiiiii..c',
        '....iIiiiiiIi..ccc',
        '.....ikikiki...cwc',
        '..vvvPiiiiiPvvv.ccc',
        '.vPPPPPPPPPPPPPv.T.',
        'vPPpPPPPyPPPPpPPPT.',
        'vPpPPPPPyPPPPPpPiT.',
        'iiPPPPPyyyPPPPPPPT.',
        'i.PPPPPPyPPPPPP..T.',
        '..PPPPPPyPPPPPP..T.',
        '..vPPPPPPPPPPPv..T.',
        '..vPPPPPPPPPPPv..T.',
        '.vPPPPPPPPPPPPPv.T.',
        '.vvPvPvPvPvPvPvv...',
        '..v.v.v.v.v.v.v....'
    ], { 21: '...v.v.v.v.v.v.v...' }],
    dragon: [[
        '..........bb....................',
        '.........bBBb..........bb.......',
        '........bBBBBb........bBBb......',
        '.......bBBnBBBb......bBBBBb.....',
        '......bBBnnBBBBb...bbBBBBBBb....',
        '.....bBBnnnBBBBBbbbBBBBBBBBBc...',
        '....bBBnnnBBBBBBBBBBBBBBBBBbbcc.',
        '...bBBnnnBBBBBBBBBBBBBBBbbkbbbcc',
        '...bBnnnBBBBBBBBBBBBBBBbbbbbbbb.',
        '..bBBnnBBBBBBBbbbbbbbBBBBbwbwb..',
        '..bBnnBBBBBBBbcccccccbBBBB......',
        '.bBnnBBBBBBBbcccwcccccbBBB......',
        '.bBnBBBBBBBBbccwccccccbBB.......',
        '.bnnBBBBBBBBbcccccccccbB........',
        'bBnBBBBBBBBBBbcccccccbBB........',
        'bnnBBBBBBBBBBBbbbbbbbBBB........',
        'bnBBB.BBBBBBBBBBBBBBBBB.........',
        'bn.....bBBBB.....bBBB...........',
        'b......bBBb......bBBb...........',
        '.......cBc.......cBc............',
        '......cc.cc.....cc.cc...........'
    ], {
        0: '................................',
        1: '................................',
        2: '..........bb..........bb........',
        3: '.........bBBb........bBBb.......',
        4: '........bBnBBb.....bbBBBBb......',
        5: '.......bBnnBBBbbbbbBBBBBBBc.....',
        19: '........cBc......cBc............',
        20: '.......cc.cc....cc.cc...........'
    }],
    foglord: [[
        '...p.......vvvvvvv.......p...',
        '...Pp....vvKKKKKKKvv....pP...',
        '....Pp..vKKKKKKKKKKKv..pP....',
        '.....PpvKKKKKKKKKKKKKvpP.....',
        '......PKKKKKKKKKKKKKKKP......',
        '......vKKKKKKKKKKKKKKKv......',
        '.....vKKKKccKKKKKccKKKKv.....',
        '.....vKKKKcwcKKKcwcKKKKv.....',
        '.....vKKKKKccKKKccKKKKKv.....',
        '.....vKKKKKKKKKKKKKKKKKv.....',
        '......vKKKKKxxxxxKKKKKv......',
        '......vvKKKKKKKKKKKKKvv......',
        '....vvPPvvKKKKKKKKKvvPPvv....',
        '..vvPPPPPPvvvvvvvvvPPPPPPvv..',
        '.vPPPPpPPPPPPPpPPPPPPPpPPPPv.',
        'vPPPpPPPPPPPPPpPPPPPPPPpPPPPv',
        'vPPpPPPPPPPPPpppPPPPPPPPpPPPv',
        'vPpPPPPvPPPPPPpPPPPPPvPPPpPPv',
        'vPpPPPvvPPPPPPpPPPPPPvvPPPpPv',
        'vPPPPvKvPPPPPPpPPPPPPvKvPPPPv',
        '.vPPvK.vPPPPPPPPPPPPPv.KvPPv.',
        '.vPv....vPPPPPPPPPPPv....vPv.',
        '..v......vPPvPPPvPPv......v..',
        '..........vv.vPv.vv..........',
        '..............v..............'
    ], {
        21: '.vPv....vPPPPPPPPPPPv....vPv.',
        22: '.v.......vPvPPPPPvPv.......v.',
        23: '.........v..vPPPv..v.........',
        24: '.............vPv.............'
    }]
};

// ───────────────────────── 아이템과 투사체 ─────────────────────────
const ITEM = {
    gem1: ['..c..', '.cbB.', 'cbbBn', 'bbBBn', '.bBn.', '..n..'],
    gem2: ['...l...', '..llE..', '.lleEE.', 'lleeEEd', '.eeEEd.', '..eEd..', '...d...'],
    gem3: ['...w...', '..wrR..', '.wrrRR.', 'wrrrRRR', 'rrrRRRR', '.rRRRR.', '..RRR..', '...R...'],
    coin: ['.yyy.', 'yywyY', 'ywyyY', 'yyyyY', '.YYY.'],
    bag: ['..uu..', '.TttT.', 'TttytT', 'TtyYtT', 'TttytT', '.TTTT.'],
    soup: ['..W..W.', '.W..W..', '.......', 'WrrrrrW', 'tWWWWWt', 'TtttttT', '.TTTTT.'],
    magnet: ['RR..WW', 'rR..wW', 'rR..wW', 'rR..wW', 'rRRwwW', '.rrww.'],
    bomb: ['..k...', '..ko..', '.wwy..', 'oyyyo.', 'oyoyo.', 'oyyyo.', '.OOO..'],
    hourglass: ['YYYYY', '.iwi.', '.iyi.', '..y..', '.i.i.', '.iyi.', 'YYYYY'],
    chest: ['..TTTTTTTTTT..', '.TttttttttttT.', 'TtYYYYYYYYYYtT', 'TTTTTTyyTTTTTT', 'TttttYkkYttttT', 'TttttYyyYttttT', 'TttttttttttttT', 'TuuuuuuuuuuuuT', 'TTTTTTTTTTTTTT'],
    chestGold: ['..YYYYYYYYYY..', '.YyyyyyyyyyyY.', 'YyWWWWWWWWWWyY', 'YYYYYYrrYYYYYY', 'YyyyyWkkWyyyyY', 'YyyyyWrrWyyyyY', 'YyyyyyyyyyyyyY', 'YOOOOOOOOOOOOY', 'YYYYYYYYYYYYYY'],
    post: [['..y..', '.yoy.', '.owo.', 'kyoyk', 'kkkkk', '..T..', '..T..', '..T..', '..T..', '..T..', '..T..', '.TTT.', 'TuuuT'],
        ['.....', '..y..', '.yoy.', 'kowok', 'kkkkk', '..T..', '..T..', '..T..', '..T..', '..T..', '..T..', '.TTT.', 'TuuuT']],
    // 투사체
    bolt: ['..yy..', '.ywwy.', 'ywwwwo', 'ywwwyo', '.oyyo.', '..OO..'],
    star: ['...y...', '...y...', '..ywy..', 'yywwwyy', '..ywy..', '.y...y.', 'y.....y'],
    boom: ['ll.....', 'eel....', '.eel...', '..eell.', '...eell', '..eel..', '.eel...', 'eel....', 'll.....'],
    gale: ['cc.....', 'CCc....', '.CCc...', '..CCcc.', '...CCcc', '..CCc..', '.CCc...', 'CCc....', 'cc.....'],
    spear: ['...........c..', 'ccccccccccwwc.', 'CCCCCCCCCCwwwc', 'ccccccccccwwc.', '...........c..'],
    glacier: ['.................cc...', '..........cccccccwwc..', 'cccccccccccwwwwwwwwwc.', 'CCCCCCCCCCwwwwwwwwwwwc', 'cccccccccccwwwwwwwwwc.', '..........cccccccwwc..', '.................cc...'],
    hammer: ['.gWWWg.', '.gWWWg.', '.gGGGg.', '...T...', '...T...', '...T...', '...u...'],
    flask: ['.k.', 'www', 'wbw', 'bcb', 'bbb', '.B.'],
    lantern: ['..k..', '.kkk.', 'kyyyk', 'kywyk', 'koyok', '.kkk.'],
    sun: ['...y...', '.y.y.y.', '..yyy..', 'yyywyyy', '..yyy..', '.y.y.y.', '...y...'],
    firefly: ['W.W', '.l.', 'lyl', '.y.'],
    bone: ['i...', 'Iii.', '..Ii'],
    frostorb: ['.c.', 'cwc', '.c.'],
    curse: ['.p.', 'pwp', '.p.'],
    bigorb: ['.rRr.', 'rRxRr', 'RxwxR', 'rRxRr', '.rRr.'],
    feather: ['....y', '...yo', '..yo.', '.yo..', 'yo...'],
    crown: ['y.y.y', 'yYyYy', 'YYYYY'],
    arrow: ['..y..', '.yyy.', 'yyyyy', '..y..', '..y..']
};

// ───────────────────────── 배경 장식 ─────────────────────────
const DECO = {
    grass: ['.e..e.', '.ee.e.', 'eleele', 'dEeEEd'],
    flower: ['.y.', 'ywy', '.y.', '.e.', 'ee.'],
    flower2: ['.m.', 'mwm', '.m.', '.e.', '.ee'],
    rock: ['..WWg...', '.WWggg..', 'WWgggGg.', 'WggggGGg', 'gGGGGGGG'],
    fence: ['.t....t....t', 'tttttttttttt', 'TtTTTtTTTTtT', '.t....t....t', 'tttttttttttt', 'TtTTTtTTTTtT', '.T....T....T'],
    tree: ['.....eee.....', '...eelllee...', '..eellleeEe..', '.eelleeeeeEe.', '.elleeEeeeEE.', 'eeleeeEeeEEEe', 'eeeeEEeeEEEEe', 'EeeEEeEEEEEdE', '.EEEEEEEEEdd.', '..dEEdEEddd..', '....ddtTd....', '.....tTT.....', '.....tTT.....', '.....tTu.....', '....ttTTu....', '...uu.u.uu...'],
    deadtree: ['..T......T..', '...T.T..T...', 'T..TT..T..T.', '.T..TTTT.TT.', '..TT.TTT.T..', '....TTT.....', '....TTT.....', '....tTT.....', '....tTT.....', '...ttTTu....', '..uu.u.uu...'],
    mush: ['.rrr.', 'rwrwr', '.iii.', '..i..'],
    stump: ['.tttttt.', 'tTtttTtt', 'TttTTttT', 'TTTTTTTT', 'uTTuTTuT'],
    grave: ['..WWWW..', '.WWggWW.', 'WWgkkgWW', 'WWggggWW', 'WgkkkkgW', 'WggggggW', 'WggggggW', 'GGGGGGGG', 'uuuuuuuu'],
    cross: ['..T..', '.tTt.', 'tTTTt', '..T..', '..T..', '..T..', '.uTu.'],
    candle: ['.y.', 'yoy', '.k.', 'iii', 'iIi', 'iIi', 'III'],
    ice: ['...c....', '..cwc..c', '..cwc.cw', '.ccwC.cw', '.cwwCcwC', 'ccwCCcwC', 'cCCCCCCC'],
    snowtree: ['.....w.....', '....wwW....', '...wwwWw...', '...EwwWE...', '..wwwWWWw..', '..EEwwwEE..', '.wwwwwWWWw.', '.EEEwwwEEE.', 'wwwwwwwWWWw', 'EEEEEEEEEEE', '....tTu....', '....tTu....'],
    crystal: ['..p..', '.ppP.', '.pwP.', 'ppwPP', 'pwpPv', 'ppPPv', '.PPv.'],
    rune: ['.p.....p.', 'p.p.p.p.p', '.p..p..p.'],
    bones: ['i...ii...', 'Ii.iIIi.i', '.IiI..Iii'],
    snow: ['.w.', 'wWw', '.w.']
};

// ───────────────────────── 아이콘 (12x12) ─────────────────────────
const ICON = {
    bolt: ['............', '........yy..', '.......ywwy.', '......ywwwwo', '....ooywwwyo', '...oo.ywyyo.', '..oo..oyyo..', '.oo..oo.OO..', '.o..oo......', '...oo.......', '..o.........', '............'],
    blade: ['..........ww', '.........wWw', '........wWw.', '.......wWw..', '......wWw...', '.....wWw....', '.YY.wWw.....', '..YYWw......', '...YY.......', '..uYYY......', '.uu..Y......', 'uu..........'],
    boomerang: ['............', '.lll........', '.leel.......', '..leel......', '...eel......', '....eel.....', '....eelll...', '...eeeeeel..', '..eeEEEEEe..', '..EE.....E..', '............', '............'],
    orbit: ['.....kk.....', '....kyyk....', '...kkkkkk...', '...kyyyyk...', '..kyywwyyk..', '..kyywwyyk..', '..koyyyyok..', '...kooook...', '....kkkk....', '.....kk.....', '.....kk.....', '............'],
    aura: ['....cccc....', '..cc....cc..', '.c..cccc..c.', '.c.cwwwwc.c.', 'c.cwwwwwwc.c', 'c.cwwwwwwc.c', 'c.cwwwwwwc.c', 'c.cwwwwwwc.c', '.c.cwwwwc.c.', '.c..cccc..c.', '..cc....cc..', '....cccc....'],
    lightning: ['......pppp..', '.....pwwp...', '....pwwp....', '...pwwp.....', '..pwwwppp...', '..ppppwwp...', '.....pwwp...', '....pwwp....', '...pwwp.....', '..pwp.......', '..pp........', '.p..........'],
    holywater: ['....kk......', '....ww......', '...wbbw.....', '..wbbbbw....', '.wbccccbw...', '.wbcwccbw...', '.wbccccbw...', '.wbbbbbbw...', '..wwwwww..b.', '.........bcb', '..........b.', '............'],
    frost: ['..........cw', '.........cww', '........cwc.', '.......cwc..', '......cwc...', '.....cwc....', '....cwc.....', '...cwc......', '..cwc.......', '.cCc........', 'cCc.........', 'Cc..........'],
    hammer: ['..gggg......', '.gWWWWg.....', '.gWWWWgg....', '.gGGGGgT....', '..gggg.T....', '......T.....', '.....T......', '....T.......', '...T........', '..u.........', '.u..........', '............'],
    spirit: ['............', '..WW..WW....', '.W..WW..W...', '.W..ll..W...', '..WlyylW....', '...lyyl.....', '...yyyy.....', '....yy..y...', '..y.....yy..', '.yy.......y.', '..y.........', '............'],
    heart: ['............', '..rr...rr...', '.rwrr.rrrr..', '.rwrrrrrrR..', '.rrrrrrrrR..', '.rrrrrrrRR..', '..rrrrrrR...', '...rrrrR....', '....rrR.....', '.....R......', '............', '............'],
    moss: ['............', '.......ll...', '.....llel...', '....leeel...', '...leeEe....', '..leeEE.....', '..eEEE......', '.eE.........', '.d..........', 'd...........', '............', '............'],
    boots: ['............', '...tttt.....', '...tTTt.....', '...tTTt.....', '...tTTt.....', '...tTTt.....', '...tTTtt....', '..ttTTTttt..', '..tTTTTTTTt.', '..TTTTTTTTT.', '..uuuuuuuuu.', '............'],
    clock: ['....yyyy....', '..yyiiiiyy..', '.yiiiikiiiy.', '.yiiiikiiiy.', 'yiiiiikiiiiY', 'yiiiiikkkiiY', 'yiiiiiiiiiiY', 'yiiiiiiiiiiY', '.YiiiiiiiiY.', '.YiiiiiiiiY.', '..YYiiiiYY..', '....YYYY....'],
    lens: ['...gggg.....', '..gccccg....', '.gcwwcccg...', '.gcwcccCg...', '.gccccCCg...', '.gcccCCCg...', '..gCCCCg....', '...ggggTT...', '.......TTT..', '........TTu.', '.........uu.', '............'],
    mirror: ['............', '..YYYY......', '.YcwcY......', '.YwcCY.YYYY.', '.YcCCY.YcwcY', '.YCCCY.YwcCY', '..YYY..YcCCY', '...Y...YCCCY', '...Y....YYY.', '..YYY....Y..', '.........Y..', '........YYY.'],
    magnet: ['............', '..rr....ww..', '.rrr....www.', '.rR......wW.', '.rR......wW.', '.rR......wW.', '.rRr....wwW.', '..rRrrwwwW..', '...RRRWWW...', '............', '............', '............'],
    clover: ['............', '...ll.ll....', '..llleell...', '..lleeeel...', '...lleel....', '.ll.ee.ll...', 'lleeeeeeell.', 'lleel.leell.', '.ll..e..ll..', '.....E......', '....E.......', '...E........'],
    armor: ['............', '.WWWWWWWWW..', '.WggggggGW..', '.WgWWWWWGW..', '.WgWyyWWGW..', '.WgWyyWWGW..', '.WgWWWWWGW..', '..WgWWWGW...', '..WgggGGW...', '...WggGW....', '....WGW.....', '.....W......'],
    ring: ['............', '.....pp.....', '....pwwp....', '.....pp.....', '...yyyyyy...', '..yY....Yy..', '.yY......Yy.', '.yY......Yy.', '.yY......Yy.', '..yY....Yy..', '...YYYYYY...', '............'],
    tome: ['............', '..RRRRRRRR..', '.RrrrrrrrrR.', '.RrryyyyrrR.', '.RrryYYyrrR.', '.RrryyyyrrR.', '.RrrrrrrrrR.', '.RrrrrrrrrR.', '.RwwwwwwwwR.', '.RWWWWWWWWR.', '..RRRRRRRR..', '............'],
    hourglass: ['............', '..YYYYYYYY..', '...iwwwwi...', '...iyyyyi...', '....iyyi....', '.....yy.....', '....iyyi....', '...iyyyyi...', '...iyyyyi...', '..YYYYYYYY..', '............', '............'],
    wings: ['............', '.......wwww.', '.....wwwWWW.', '...wwwWWWW..', '..wwWWWWg...', '.wwWWWgg....', '.wWWggg.....', 'wWWgg.......', 'wWg.........', 'Wg..........', 'g...........', '............'],
    feather: ['............', '.........ww.', '........wWw.', '.......wWw..', '......wWw...', '.....wWW....', '....wWW.....', '...wWg......', '...Wg.......', '..u.........', '.u..........', 'u...........'],
    // HUD
    skull: ['.wwww.', 'wwwwww', 'wkwwkw', 'wwwwww', '.wkkw.', '.w.w..'],
    coinS: ['.yyy.', 'yywyY', 'ywyyY', 'yyyyY', '.YYY.'],
    heartS: ['.r.r.', 'rwrrr', 'rrrrR', '.rrR.', '..R..'],
    lock: ['.ggg.', 'g...g', 'g...g', 'yyyyy', 'yYkYy', 'yYYYy', 'YYYYY']
};

// 진화 무기 아이콘은 기본 아이콘의 색을 바꾸고 반짝임을 더한다
const EVO_ICON = {
    starstorm: ['bolt', { o: 'p', O: 'P', y: 'y', w: 'w' }],
    dawnblade: ['blade', { w: 'y', W: 'o', Y: 'w', u: 'O' }],
    galewing: ['boomerang', { l: 'c', e: 'C', E: 'B' }],
    sunorbit: ['orbit', { y: 'o', w: 'y', k: 'R', o: 'r' }],
    lifesanctum: ['aura', { c: 'l', w: 'w' }],
    judgement: ['lightning', { p: 'y', w: 'w' }],
    purespring: ['holywater', { b: 'C', c: 'w', w: 'c' }],
    glacier: ['frost', { c: 'b', w: 'w', C: 'B' }],
    titanhammer: ['hammer', { g: 'Y', W: 'y', G: 'O', T: 'R' }],
    swarm: ['spirit', { l: 'm', y: 'w', W: 'p' }]
};

// ───────────────────────── 만들기 ─────────────────────────
function parse(rows) {
    const h = rows.length;
    const w = Math.max(...rows.map(r => r.length));
    const px = [];
    for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
        const ch = rows[y][x] || '.';
        px.push(ch === '.' ? null : PAL[ch] || null);
    }
    return { w, h, px };
}

function canvas(w, h) {
    const c = document.createElement('canvas');
    c.width = w; c.height = h;
    return c;
}

// outline: 윤곽선 색 (null이면 없음), fill: 모든 도트를 한 색으로 (피격 번쩍임, 그림자)
function bake(rows, { outline = PAL.k, fill = null, scale = 1 } = {}) {
    const { w, h, px } = parse(rows);
    const pad = outline ? 1 : 0;
    const W = w + pad * 2, H = h + pad * 2;
    const c = canvas(W * scale, H * scale);
    const g = c.getContext('2d');
    const at = (x, y) => (x < 0 || y < 0 || x >= w || y >= h) ? null : px[y * w + x];
    for (let y = -pad; y < h + pad; y++) for (let x = -pad; x < w + pad; x++) {
        let col = at(x, y);
        if (col) col = fill || col;
        else if (outline && (at(x - 1, y) || at(x + 1, y) || at(x, y - 1) || at(x, y + 1))) col = fill || outline;
        if (!col) continue;
        g.fillStyle = col;
        g.fillRect((x + pad) * scale, (y + pad) * scale, scale, scale);
    }
    return c;
}

function flipped(src) {
    const c = canvas(src.width, src.height);
    const g = c.getContext('2d');
    g.translate(src.width, 0);
    g.scale(-1, 1);
    g.drawImage(src, 0, 0);
    return c;
}

// 스프라이트 묶음: 프레임별 [오른쪽, 왼쪽, 흰 번쩍임, 그림자 실루엣]
function sprite(frames, opts = {}) {
    const out = { frames: [], left: [], white: [], ice: [], w: 0, h: 0 };
    for (const rows of frames) {
        const c = bake(rows, opts);
        out.frames.push(c);
        out.left.push(flipped(c));
        out.white.push(bake(rows, { ...opts, fill: '#ffffff' }));
        out.ice.push(bake(rows, { ...opts, fill: '#9fe3ff' }));
    }
    out.w = out.frames[0].width;
    out.h = out.frames[0].height;
    return out;
}

export const SPR = {};
export const ICONS = {};
export const ICON_SRC = {};

export function buildArt() {
    for (const [id, [rows, alt]] of Object.entries(HERO)) {
        SPR['hero_' + id] = sprite([rows, withRows(rows, alt)]);
    }
    for (const [id, frames] of Object.entries(ENEMY)) {
        SPR[id] = sprite(frames);
        SPR[id + '_elite'] = sprite(frames, { outline: PAL.y });
        SPR[id + '_x2'] = sprite(frames, { scale: 2 });
        SPR[id + '_boss'] = sprite(frames, { scale: 2, outline: PAL.x });
        SPR[id + '_eliteBig'] = sprite(frames, { scale: 2, outline: PAL.y });
    }
    for (const [id, [rows, alt]] of Object.entries(BOSS)) {
        SPR[id] = sprite([rows, withRows(rows, alt)]);
        SPR[id + '_boss'] = sprite([rows, withRows(rows, alt)], { scale: 2, outline: PAL.x });
    }
    for (const [id, rows] of Object.entries(ITEM)) {
        SPR[id] = Array.isArray(rows[0]) ? sprite(rows) : sprite([rows]);
    }
    SPR.boom_big = sprite([ITEM.boom], { scale: 2 });
    SPR.hammer_big = sprite([ITEM.hammer], { scale: 2 });
    SPR.bolt_big = sprite([swap(ITEM.bolt, { o: 'p', O: 'P', y: 'm' })]);
    SPR.sun_big = sprite([ITEM.sun], { scale: 2 });
    SPR.firefly_big = sprite([swap(ITEM.firefly, { l: 'm', y: 'w' })], { scale: 2 });
    for (const [id, rows] of Object.entries(DECO)) SPR['deco_' + id] = sprite([rows]);
    for (const [id, rows] of Object.entries(ICON)) { ICON_SRC[id] = rows; ICONS[id] = bake(rows); }
    for (const [id, [base, map]] of Object.entries(EVO_ICON)) {
        const rows = swap(ICON[base], map);
        // 오른쪽 위 반짝임
        const r = rows.map(x => [...x]);
        r[0][1] = 'w'; r[1][0] = 'w'; r[1][1] = 'y'; r[1][2] = 'w'; r[2][1] = 'w';
        ICON_SRC[id] = r.map(x => x.join(''));
        ICONS[id] = bake(ICON_SRC[id], { outline: PAL.k });
    }
    buildDigits();
}

// ───────────────────────── 숫자 도트 글꼴 (피해 숫자) ─────────────────────────
const DIGITS = {
    0: ['www', 'w.w', 'w.w', 'w.w', 'www'], 1: ['.w.', 'ww.', '.w.', '.w.', 'www'], 2: ['www', '..w', 'www', 'w..', 'www'],
    3: ['www', '..w', '.ww', '..w', 'www'], 4: ['w.w', 'w.w', 'www', '..w', '..w'], 5: ['www', 'w..', 'www', '..w', 'www'],
    6: ['www', 'w..', 'www', 'w.w', 'www'], 7: ['www', '..w', '..w', '.w.', '.w.'], 8: ['www', 'w.w', 'www', 'w.w', 'www'],
    9: ['www', 'w.w', 'www', '..w', 'www'], '+': ['...', '.w.', 'www', '.w.', '...'], '!': ['.w.', '.w.', '.w.', '...', '.w.']
};
export const DIGIT = {};
function buildDigits() {
    for (const [col, key] of [['#ffffff', 'w'], ['#ffe066', 'y'], ['#7dff9a', 'g'], ['#ff6b6b', 'r'], ['#b8f4ff', 'c']]) {
        DIGIT[key] = {};
        for (const [ch, rows] of Object.entries(DIGITS)) DIGIT[key][ch] = recolor(rows, col);
    }
}
function recolor(rows, col) {
    const saved = PAL.w;
    PAL.w = col;
    const c = bake(rows);
    PAL.w = saved;
    return c;
}

// 숫자 문자열 그리기 (4px 간격)
export function drawNumber(g, str, x, y, color = 'w') {
    const set = DIGIT[color] || DIGIT.w;
    const s = String(str);
    let cx = Math.round(x - s.length * 2);
    for (const ch of s) {
        const c = set[ch];
        if (c) g.drawImage(c, cx, Math.round(y));
        cx += 4;
    }
}

// HTML 화면에 쓰는 아이콘 캔버스 (CSS로 키우고 image-rendering: pixelated)
export function iconCanvas(id, size = 3) {
    const src = ICONS[id];
    const c = canvas(src.width * size, src.height * size);
    const g = c.getContext('2d');
    g.imageSmoothingEnabled = false;
    g.drawImage(src, 0, 0, c.width, c.height);
    c.className = 'px-icon';
    c.dataset.scale = size;
    return c;
}

export function spriteCanvas(key, size = 4, frame = 0, opts = {}) {
    const s = SPR[key];
    const src = opts.white ? s.white[frame] : s.frames[frame];
    const c = canvas(src.width * size, src.height * size);
    const g = c.getContext('2d');
    g.imageSmoothingEnabled = false;
    if (opts.silhouette) g.filter = 'brightness(0)';
    g.drawImage(src, 0, 0, c.width, c.height);
    c.className = 'px-sprite';
    c.dataset.scale = size;
    return c;
}

// 미리보기용 목록
export const ART_LISTS = { HERO: Object.keys(HERO), ENEMY: Object.keys(ENEMY), BOSS: Object.keys(BOSS), ITEM: Object.keys(ITEM), DECO: Object.keys(DECO), ICON: Object.keys(ICON), EVO: Object.keys(EVO_ICON) };
