/* 이야기 여행: 숫자 도서관 — 스테이지 데이터·별점·진행 저장 (Node에서도 검증 가능) */
(function (root) {
    'use strict';
    const KEY = 'minigame.sudoku.journey.v1';
    const WINGS = [
        { name: '입구 서가', color: '#8ddcc7', level: 'easy', par: 8 },
        { name: '별빛 열람실', color: '#9db8ff', level: 'normal', par: 12 },
        { name: '태엽 시계탑', color: '#f2c46d', level: 'normal', par: 10 },
        { name: '비밀 서고', color: '#e58ab0', level: 'hard', par: 20 },
    ];
    const STAGES = [
        { wing: 0, title: '흩어진 숫자들', before: '부엉 선생: 어젯밤 폭풍에 도서관의 숫자들이 모두 흩어져 버렸단다. 첫 번째 서가부터 정리를 도와주겠니?', after: '부엉 선생: 훌륭해! 숫자들이 제자리를 찾으니 책들이 다시 반짝이는구나.' },
        { wing: 0, title: '그림책 코너', before: '꼬마 독자 누리: 제 그림책 페이지 번호가 엉망이에요! 같은 숫자가 한 줄에 두 번 나오면 안 된대요.', after: '누리: 와, 다시 읽을 수 있어요! 고마워요!' },
        { wing: 0, title: '입구의 열쇠', before: '부엉 선생: 이 서가를 정리하면 별빛 열람실로 가는 열쇠가 나타날 거란다. 메모(N) 기능도 써 보렴.', after: '부엉 선생: 열쇠다! 이제 별빛 열람실로 가 보자.' },
        { wing: 1, title: '잠든 별자리', before: '별지기 미르: 열람실 천장의 별자리 지도가 지워졌어요. 숫자를 채우면 별이 다시 켜져요.', after: '미르: 첫 번째 별자리가 빛나요! 저기 북쪽 하늘이 보이시죠?' },
        { wing: 1, title: '은하수 목록', before: '미르: 이번엔 은하수 목록이에요. 조금 더 어렵지만, 후보 숫자를 메모하면 길이 보일 거예요.', after: '미르: 은하수가 흐르기 시작했어요!' },
        { wing: 1, title: '마지막 별', before: '부엉 선생: 마지막 별자리만 남았구나. 이걸 밝히면 시계탑 문이 열린단다.', after: '부엉 선생: 째깍, 째깍… 시계탑이 다시 움직이기 시작했어!' },
        { wing: 2, title: '멈춘 톱니바퀴', before: '시계공 토루: 톱니바퀴 아홉 개가 서로 맞물리지 않아요. 3×3 상자마다 1부터 9까지 하나씩!', after: '토루: 철컥! 첫 번째 톱니가 돌아가요.' },
        { wing: 2, title: '거꾸로 가는 시계', before: '토루: 이 시계는 거꾸로 가고 있어요. 서두르지 말고 한 칸씩 확인해요.', after: '토루: 이제 시곗바늘이 앞으로 가요!' },
        { wing: 2, title: '자정의 종', before: '부엉 선생: 자정의 종을 울리면 비밀 서고로 가는 계단이 나타난단다.', after: '뎅— 뎅— 종소리와 함께 바닥에서 나선 계단이 솟아올랐다.' },
        { wing: 3, title: '먼지 쌓인 고서', before: '부엉 선생: 여기가 비밀 서고야. 가장 오래된 책들이 잠들어 있지. 여기서부턴 정말 어렵단다.', after: '부엉 선생: 고서의 첫 장이 펼쳐졌어. 이 글씨… 도서관을 세운 사람의 일기로구나.' },
        { wing: 3, title: '봉인된 일기장', before: '일기장: "숫자를 사랑하는 이가 이곳을 지켜 주기를…" 마지막 봉인을 풀어 보세요.', after: '일기장의 봉인이 풀리며 금빛 문장 하나가 떠올랐다.' },
        { wing: 3, title: '도서관의 심장', before: '부엉 선생: 마지막 퍼즐이다. 이걸 풀면 도서관의 심장에 다시 불이 켜질 거야. 너를 믿는다!', after: '부엉 선생: 해냈구나! 도서관의 모든 숫자가 제자리를 찾았어. 오늘부터 너는 이 도서관의 명예 사서란다. — 엔딩 —' },
    ];
    function stars(stage, result) {
        const wing = WINGS[STAGES[stage].wing];
        let count = 1;
        if (!result.hints && !result.checks) count++;
        if (result.elapsed <= wing.par * 60000) count++;
        return count;
    }
    function read(storage) {
        try {
            const data = JSON.parse(storage.getItem(KEY) || '{}');
            const cleared = Array.isArray(data.cleared) ? data.cleared.slice(0, STAGES.length) : [];
            while (cleared.length < STAGES.length) cleared.push(0);
            return { cleared: cleared.map(n => Number.isInteger(n) && n >= 0 && n <= 3 ? n : 0), introSeen: Boolean(data.introSeen) };
        } catch { return { cleared: STAGES.map(() => 0), introSeen: false }; }
    }
    function write(storage, progress) {
        try { storage.setItem(KEY, JSON.stringify(progress)); return true; } catch { return false; }
    }
    function record(storage, stage, result) {
        const progress = read(storage), got = stars(stage, result);
        progress.cleared[stage] = Math.max(progress.cleared[stage], got);
        write(storage, progress);
        return { progress, stars: got };
    }
    const unlocked = (progress, stage) => stage === 0 || progress.cleared[stage - 1] > 0;
    const totalStars = progress => progress.cleared.reduce((a, b) => a + b, 0);
    const INTRO = '폭풍우가 몰아친 밤, 언덕 위 \'숫자 도서관\'의 숫자들이 모두 흩어져 버렸습니다. 도서관을 지키는 부엉이 사서 \'부엉 선생\'이 당신에게 도움을 청합니다. 서가마다 숨은 퍼즐을 풀어 숫자를 제자리에 돌려놓아 주세요.';
    const api = { WINGS, STAGES, INTRO, stars, read, write, record, unlocked, totalStars };
    if (typeof module !== 'undefined') module.exports = api;
    else root.SudokuJourney = api;
})(globalThis);
