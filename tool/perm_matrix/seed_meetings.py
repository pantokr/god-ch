"""모임 일정 시험 데이터: 테스트 교회(fs.CID)에 기간이 있는 모임(시작 date ~ 끝 endDate) 여섯 개를 넣는다.

진행 중 · 다가오는 · 끝난 모임이 섞여 있다. 규칙상 끝난 모임에는 참여할 수 없으므로, 먼저 앞날로 만들어 참여자를 넣은 뒤
모임장이 실제 날짜로 고친다. 승인이 필요한 모임은 참여자를 넣은 뒤 승인 필요로 바꾸고 승인 대기 신청을 받는다.
문서 ID가 고정(seed-mt-...)이라 다시 돌리면 이미 있는 것은 건너뛴다. --clean이면 지운 표시로 정리한다.

    $env:PLC_PW = '...'; python tool/perm_matrix/seed_meetings.py [--clean]
"""
import sys
from datetime import datetime, timedelta

import fs
from seed_devotion import KST, create, get, ok, patch, ts

A = 'VIMoqM0rqVGtPXGXGyt7'  # plc1 · 3 · 4 · 5 · 7 · 9 · 10 · 14가 속한 소속
LEADER = 1


def at(y, m, d, hh=0, mm=0):
    return datetime(y, m, d, hh, mm, tzinfo=KST)


MEETINGS = [
    {
        'id': 'seed-mt-retreat', 'title': '겨울 수련회', 'place': '양평수양관',
        'date': at(2026, 12, 26, 15), 'end': at(2026, 12, 28, 13),
        'capacity': 40, 'fee': 80000, 'affs': [],
        'description': '2박 3일 겨울 수련회입니다. 개인 성경 · 필기도구 · 세면도구를 챙겨 주세요.',
        'members': [3, 4, 5, 7, 9, 10], 'likes': [3, 4, 9],
    },
    {
        'id': 'seed-mt-choir', 'title': '성탄 찬양 연습', 'place': '본당',
        'date': at(2026, 12, 1, 19, 30), 'end': at(2026, 12, 24, 21),
        'capacity': 20, 'fee': 0, 'affs': [A],
        'description': '성탄 전야 예배 특송 연습. 매주 화 · 목 저녁에 모입니다.',
        'members': [3, 4, 14], 'likes': [4],
    },
    {
        'id': 'seed-mt-dawn', 'title': '신년 특별새벽기도', 'place': '본당',
        'date': at(2027, 1, 4, 5, 30), 'end': at(2027, 1, 9, 6, 30),
        'capacity': 200, 'fee': 0, 'affs': [],
        'description': '새해 첫 주 새벽 5시 30분, 한 주간 함께 기도로 시작합니다.',
        'members': [5, 9, 10], 'likes': [5, 10],
    },
    {
        'id': 'seed-mt-vbs', 'title': '가을 성경학교', 'place': '교육관',
        'date': at(2026, 11, 10, 9), 'end': at(2026, 11, 14, 16),
        'capacity': 30, 'fee': 10000, 'affs': [A],
        'description': '어린이 가을 성경학교 교사 모임입니다.',
        'members': [3, 7, 14], 'likes': [7],
    },
    {
        'id': 'seed-mt-jeju', 'title': '제주 아웃리치', 'place': '제주',
        'date': at(2027, 2, 15, 8), 'end': at(2027, 2, 18, 20),
        'capacity': 15, 'fee': 350000, 'affs': [A], 'approval': True,
        'description': '3박 4일 제주 아웃리치. 모임장 승인 후 참여가 확정됩니다.',
        'members': [4], 'pending': [3, 7], 'likes': [3, 4, 7, 14],
    },
    {
        'id': 'seed-mt-kimjang', 'title': '김장 나눔 봉사', 'place': '교회마당',
        'date': at(2026, 12, 13, 9), 'end': at(2026, 12, 14, 15),
        'capacity': 25, 'fee': 0, 'affs': [],
        'description': '이웃에게 나눌 김장을 함께 담급니다. 앞치마와 고무장갑을 준비해 주세요.',
        'members': [5, 9, 10, 14], 'likes': [9],
    },
]


def main():
    if not fs.PW:
        sys.exit('PLC_PW 환경변수가 없습니다.')
    clean = '--clean' in sys.argv
    users = sorted({LEADER} | {n for m in MEETINGS for n in m['members'] + m.get('pending', []) + m['likes']})
    uid, tok, name = {}, {}, {}
    for n in users:
        uid[n], tok[n] = fs.login(n)
        name[n] = fs.fields(get(tok[n], 'members/' + uid[n])).get('name') or 'plc%d' % n
    lt = tok[LEADER]

    if clean:
        for m in MEETINGS:
            r = patch(lt, 'meetings/' + m['id'],
                      {'deleted': True, 'deletedAt': ts(datetime.now(KST)), 'deletedBy': uid[LEADER]})
            print('정리', m['title'], 'ok' if ok(r) else r)
        return

    now = datetime.now(KST)
    for m in MEETINGS:
        path = 'meetings/' + m['id']
        if ok(get(lt, path)):
            print('있음, 건너뜀:', m['title'])
            continue
        # 끝난 모임도 참여자를 넣을 수 있게 처음에는 앞날로 만든다.
        past = m['end'] <= now
        date, end = (now + timedelta(days=30), now + timedelta(days=31)) if past else (m['date'], m['end'])
        r = create(lt, 'meetings', {
            'title': m['title'], 'description': m['description'], 'place': m['place'],
            'date': ts(date), 'endDate': ts(end), 'capacity': m['capacity'], 'imageUrl': '',
            'leaderId': uid[LEADER], 'leaderName': name[LEADER], 'participantIds': [], 'pendingIds': [],
            'fee': m['fee'], 'needsApproval': False, 'likedBy': [], 'views': 0, 'deleted': False,
            'createdAt': ts(min(m['date'], now) - timedelta(days=10)), 'affiliationIds': m['affs'],
        }, m['id'])
        assert ok(r), (m['id'], r)
        joined = []
        for n in [LEADER] + m['members']:
            joined.append(uid[n])
            r = patch(tok[n], path, {'participantIds': list(joined)})
            assert ok(r), (m['id'], n, r)
        if m.get('approval'):
            r = patch(lt, path, {'needsApproval': True})
            assert ok(r), (m['id'], r)
            pending = []
            for n in m['pending']:
                pending.append(uid[n])
                r = patch(tok[n], path, {'pendingIds': list(pending)})
                assert ok(r), (m['id'], n, r)
        liked = []
        for n in m['likes']:
            r = patch(tok[n], path, {'likedBy': liked + [uid[n]]})
            if ok(r):
                liked.append(uid[n])
        if past:
            r = patch(lt, path, {'date': ts(m['date']), 'endDate': ts(m['end'])})
            assert ok(r), (m['id'], r)
        state = '끝남' if past else ('진행 중' if m['date'] <= now else '예정')
        print('넣음: %s (%s ~ %s, %s, 참여 %d명%s, 좋아요 %d)' % (
            m['title'], m['date'].strftime('%m.%d'), m['end'].strftime('%m.%d'), state, len(joined),
            ', 대기 %d명' % len(m.get('pending', [])) if m.get('approval') else '', len(liked)))


if __name__ == '__main__':
    main()
