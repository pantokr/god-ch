"""말씀묵상 시험 데이터: 테스트 교회(fs.CID)에 묵상 모임 넷과 그 모임들의 묵상 글 · 진척을 넣는다.

- 날짜별 "신약 90일 통독" (2주 전 시작, 하루 3장)
- 주차별 "시편 주간 묵상" (3주 전 시작, 한 주 15편)
- 성경별 "사복음서 깊이 읽기" (날짜 없이 단락 차례)
- 구성 전 "새벽 묵상 나눔" (커리큘럼 없음, 칸 없는 글 day=-1)

글쓴이는 plc 계정들이고 각자 자기 토큰으로 쓴다 (실제 firestore.rules를 그대로 통과해야 한다).
문서 ID가 고정(seed-...)이라 다시 돌리면 이미 있는 것은 건너뛴다. --clean이면 넣은 것을 지운 표시로 정리한다.

    $env:PLC_PW = '...'; python tool/perm_matrix/seed_devotion.py [--clean]
"""
import csv
import os
import random
import re
import sys
import urllib.parse
from datetime import datetime, timedelta, timezone

import fs

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, '..', '..'))
BASE = fs.BASE + 'churches/%s/' % fs.CID
A = 'VIMoqM0rqVGtPXGXGyt7'  # plc1 · 3 · 4 · 5 · 7 · 9 · 10 · 14가 속한 소속
KST = timezone(timedelta(hours=9))
CREATOR = 1


class T(str):
    pass


def enc(v):
    if isinstance(v, T):
        return {'timestampValue': str(v)}
    if v is None:
        return {'nullValue': None}
    if isinstance(v, bool):
        return {'booleanValue': v}
    if isinstance(v, int):
        return {'integerValue': str(v)}
    if isinstance(v, str):
        return {'stringValue': v}
    if isinstance(v, list):
        return {'arrayValue': {'values': [enc(i) for i in v]}}
    if isinstance(v, dict):
        return {'mapValue': {'fields': {k: enc(x) for k, x in v.items()}}}
    raise TypeError(v)


def ts(d):
    return T(d.astimezone(timezone.utc).strftime('%Y-%m-%dT%H:%M:%S.000Z'))


def midnight(days_from_today):
    t = datetime.now(KST)
    return datetime(t.year, t.month, t.day, tzinfo=KST) + timedelta(days=days_from_today)


def ok(r):
    return isinstance(r, dict) and 'error' not in r


def create(tok, parent, data, doc_id):
    url = BASE + parent + '?documentId=' + doc_id
    return fs.call(url, {'fields': {k: enc(v) for k, v in data.items()}}, tok)


def patch(tok, path, data):
    mask = '&'.join('updateMask.fieldPaths=' + urllib.parse.quote(k) for k in data)
    return fs.call(BASE + path + '?' + mask, {'fields': {k: enc(v) for k, v in data.items()}}, tok, 'PATCH')


def get(tok, path):
    return fs.call(BASE + path, token=tok)


# ---- 성경 (lib/data/bible_books.dart · assets/bible/bible_verses.csv) ----
def load_books():
    src = open(os.path.join(ROOT, 'lib', 'data', 'bible_books.dart'), encoding='utf-8').read()

    def const_list(name):
        body = re.search(r'const %s = \[(.*?)\];' % name, src, re.S).group(1)
        return body

    names = re.findall(r"'([^']+)'", const_list('bibleBooks'))
    counts = [int(x) for x in re.findall(r'\d+', const_list('bibleChapterCounts'))]
    assert len(names) == 66 and len(counts) == 66 and sum(counts) == 1189
    return names, counts


BOOKS, COUNTS = load_books()
VERSES = {}  # (책, 장) → [(절, 본문)], 모두 1부터
with open(os.path.join(ROOT, 'assets', 'bible', 'bible_verses.csv'), encoding='utf-8') as f:
    for row in csv.DictReader(f):
        key = (int(row['book']), int(row['chapter']) + 1)
        VERSES.setdefault(key, []).append((int(row['verse']) + 1, row['gae'].strip()))


def build_readings(start_book, end_book, per):
    """DevotionPlan.buildReadings와 같다: 권 범위를 한 칸 [per]장씩, 같은 책의 이어진 장은 한 덩어리."""
    chapters = [(b, c) for b in range(start_book, end_book + 1) for c in range(1, COUNTS[b] + 1)]
    out = []
    for i in range(0, len(chapters), per):
        ranges = []
        for b, c in chapters[i:i + per]:
            if ranges and ranges[-1][0] == b and ranges[-1][2] == c - 1:
                ranges[-1][2] = c
            else:
                ranges.append([b, c, c])
        out.append(','.join('%d:%d-%d' % tuple(r) for r in ranges))
    return out


def passage(code, rnd):
    """칸의 첫 덩어리 안에서 고른 한 장의 몇 절: (제목 "책 장:절-절", 본문 "절 말씀" 줄들)."""
    b, rng = code.split(',')[0].split(':')
    b = int(b)
    lo, hi = [int(x) for x in rng.split('-')]
    ch = rnd.randint(lo, hi)
    verses = VERSES[(b, ch)]
    n = min(len(verses), rnd.randint(2, 5))
    s = rnd.randint(0, len(verses) - n)
    chosen = verses[s:s + n]
    first, last = chosen[0][0], chosen[-1][0]
    title = '%s %d:%s' % (BOOKS[b], ch, first if first == last else '%d-%d' % (first, last))
    return title, '\n'.join('%d %s' % v for v in chosen)


MEDITATIONS = [
    '오늘 말씀을 읽으며 하나님이 먼저 찾아오시는 분이라는 것을 다시 생각했습니다. 바쁜 하루 중에도 이 말씀을 붙들겠습니다.',
    '내가 붙잡고 있던 걱정을 내려놓으라는 말씀으로 들렸습니다. 오늘은 염려 대신 감사를 먼저 고백하고 싶습니다.',
    '말씀 속 인물의 순종이 마음에 남습니다. 이해되지 않아도 한 걸음 내딛는 믿음을 구합니다.',
    '이웃을 대하는 내 태도를 돌아보게 됩니다. 이번 주에 먼저 연락하지 못했던 사람에게 안부를 전하려고 합니다.',
    '짧은 구절이지만 하나님의 신실하심이 크게 다가왔습니다. 지난 시간 지켜 주신 일을 하나씩 적어 보았습니다.',
    '가족을 위해 기도하며 읽었습니다. 말보다 행동으로 사랑을 보여 주는 하루가 되기를 원합니다.',
    '말씀 앞에서 내 고집이 드러났습니다. 내 뜻보다 주님의 뜻을 먼저 묻는 연습을 하겠습니다.',
    '위로가 필요했던 날인데 꼭 맞는 말씀을 주셨습니다. 같은 마음으로 힘든 지체들도 이 위로를 누리길 기도합니다.',
    '감사할 이유를 찾아보라는 도전을 받았습니다. 오늘 하루 감사 세 가지를 나누고 싶습니다: 건강, 가족, 교회 공동체.',
    '말씀대로 살지 못한 부분이 떠올라 회개했습니다. 다시 시작할 수 있게 하시는 은혜에 감사합니다.',
    '기도 응답을 기다리며 조급했던 마음을 내려놓습니다. 하나님의 때가 가장 좋은 때임을 믿습니다.',
    '오늘 읽은 장에서 반복되는 단어를 따라가 보았습니다. 주님이 강조하시는 것을 내 삶에서도 붙들고 싶습니다.',
]


# ---- 모임 ----
PLANS = [
    {
        'id': 'seed-nt90', 'title': '신약 90일 통독', 'unit': 'day', 'start': -14,
        'description': '하루 세 장씩 신약 전체를 함께 읽어요.',
        'readings': build_readings(39, 65, 3),
        'members': {1: 0.95, 3: 0.8, 4: 0.6, 5: 0.4, 7: 0.25},
    },
    {
        'id': 'seed-psalm-week', 'title': '시편 주간 묵상', 'unit': 'week', 'start': -21,
        'description': '한 주에 시편 15편, 마음에 남는 구절을 나눠요.',
        'readings': ['18:%d-%d' % (i, i + 14) for i in range(1, 151, 15)],
        'members': {1: 1.0, 4: 0.75, 9: 0.5},
    },
    {
        'id': 'seed-gospels', 'title': '사복음서 깊이 읽기', 'unit': 'book', 'start': 0,
        'description': '날짜에 매이지 않고 단락마다 천천히 묵상해요.',
        'readings': ['39:1-4', '39:5-7', '39:8-12', '39:13-18', '39:19-25', '39:26-28',
                     '40:1-5', '40:6-10', '40:11-16', '41:1-4', '41:5-10', '41:11-16',
                     '41:17-24', '42:1-6', '42:7-12', '42:13-17', '42:18-21'],
        'members': {1: 0.35, 3: 0.5, 10: 0.3, 14: 0.2},
    },
    {
        'id': 'seed-dawn', 'title': '새벽 묵상 나눔', 'unit': 'day', 'start': 0,
        'description': '커리큘럼 준비 중. 그동안 자유롭게 나눠요.',
        'readings': [],
        'members': {1: 2, 5: 1},  # 구성 전: 칸 없는 글 개수
    },
]


def current_item(p):
    """오늘의 칸 (성경별은 전부 열려 있다)."""
    days = -p['start']
    if p['unit'] == 'book':
        return len(p['readings']) - 1
    idx = days // 7 if p['unit'] == 'week' else days
    return min(idx, len(p['readings']) - 1)


def item_date(p, i):
    start = midnight(p['start'])
    if p['unit'] == 'week':
        return start + timedelta(days=7 * i + 3)
    if p['unit'] == 'book':
        return midnight(-random.randint(0, 20))
    return start + timedelta(days=i)


def main():
    if not fs.PW:
        sys.exit('PLC_PW 환경변수가 없습니다.')
    clean = '--clean' in sys.argv
    users = sorted({n for p in PLANS for n in p['members']} | {CREATOR})
    uid, tok, who = {}, {}, {}
    for n in users:
        uid[n], tok[n] = fs.login(n)
        m = fs.fields(get(tok[n], 'members/' + uid[n]))
        who[n] = (m.get('name') or 'plc%d' % n, m.get('photoUrl') or '')
    print('로그인:', ', '.join('plc%d(%s)' % (n, who[n][0]) for n in users))

    if clean:
        for p in PLANS:
            r = patch(tok[CREATOR], 'devotionPlans/' + p['id'],
                      {'deleted': True, 'deletedAt': ts(datetime.now(KST)), 'deletedBy': uid[CREATOR]})
            print('모임 정리', p['id'], 'ok' if ok(r) else r)
        print('글은 모임과 함께 보이지 않게 된다 (글 문서는 남는다).')
        return

    rnd = random.Random(20261211)
    for p in PLANS:
        path = 'devotionPlans/' + p['id']
        if ok(get(tok[CREATOR], path)):
            print('있음, 건너뜀:', p['title'])
            continue
        creator_name = who[CREATOR][0]
        r = create(tok[CREATOR], 'devotionPlans', {
            'title': p['title'], 'description': p['description'], 'affiliationIds': [A],
            'unit': p['unit'], 'startDate': ts(midnight(p['start'])), 'readings': p['readings'],
            'participantIds': [uid[CREATOR]], 'createdBy': uid[CREATOR], 'creatorName': creator_name,
            'deleted': False, 'createdAt': ts(midnight(p['start'] - 3)),
        }, p['id'])
        assert ok(r), r
        joined = [uid[CREATOR]]
        for n in p['members']:
            if n == CREATOR:
                continue
            joined.append(uid[n])
            r = patch(tok[n], path, {'participantIds': list(joined)})
            assert ok(r), (n, r)

        posts = 0
        for n, rate in p['members'].items():
            if not p['readings']:
                items = [-1] * rate
            else:
                last = current_item(p)
                items = [i for i in range(last + 1) if rnd.random() < rate]
            done = []
            for k, i in enumerate(items):
                code = p['readings'][i] if i >= 0 else rnd.choice(build_readings(18, 19, 1))
                title, body = passage(code, rnd)
                when = (item_date(p, i) if i >= 0 else midnight(-k)) + timedelta(
                    hours=rnd.randint(5, 22), minutes=rnd.randint(0, 59))
                when = min(when, datetime.now(KST) - timedelta(minutes=5))
                doc = 'seed-%s-%d-%s' % (p['id'][5:], n, i if i >= 0 else 'f%d' % k)
                r = create(tok[n], 'devotions', {
                    'title': title, 'body': body, 'meditation': rnd.choice(MEDITATIONS), 'extras': [],
                    'date': ts(when), 'views': 0, 'likedBy': [], 'createdBy': uid[n],
                    'authorName': who[n][0], 'authorPhotoUrl': who[n][1], 'planId': p['id'], 'day': i,
                    'visibility': 'public', 'createdAt': ts(when), 'authorHidden': False,
                }, doc)
                assert ok(r), (doc, r)
                posts += 1
                if i >= 0:
                    done.append(i)
            if done:
                r = create(tok[n], 'devotionPlans/%s/progress' % p['id'], {
                    'name': who[n][0], 'photoUrl': who[n][1], 'done': done,
                    'updatedAt': ts(datetime.now(KST)),
                }, uid[n])
                assert ok(r), (n, r)
        print('넣음: %s (%s, %d칸, 참여 %d명, 글 %d편)' % (
            p['title'], p['unit'], len(p['readings']), len(joined), posts))


if __name__ == '__main__':
    main()
