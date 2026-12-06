"""Builds assets/sira/sira_catalog.json, the bundled content of the
"السيرة والصحابة" section (Prophetic battles and Companions).

Usage:
  python -I -X utf8 tool/build_sira_content.py

Inputs (authored, reviewed by people):
  tool/sira/references.json        the books cited
  tool/sira/battles.source.json    battles, with hadith ids and verse ranges
  tool/sira/companions.source.json companions, with hadith ids

Religious text is never typed into the sources. This script copies it:
  - hadith text, grade, attribution and reference from
    assets/hadeath/hadeethenc_library.json (HadeethEnc, as bundled), by id;
  - verse text from assets/quran_master.json, by surah and ayah.

The build fails on: an unknown reference, battle or companion id; a hadith
that is missing or not graded صحيح; a "narrated" hadith whose opening words do
not name its companion; a verse range outside the surah; an empty required
field; a duplicate id.

Derived, so they cannot drift apart:
  - a companion's battles come from the battles' figure lists;
  - the "women" category comes from gender, "badr" from the Badr figures.
"""
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, 'tool', 'sira')
OUT = os.path.join(ROOT, 'assets', 'sira', 'sira_catalog.json')

STATUSES = ('established', 'reported', 'disputed')
KINDS = ('ghazwa', 'sariyya')
ROLES = ('narrated', 'about')
MOTIFS = ('wells', 'mountain', 'trench', 'fortress', 'water', 'banner',
          'kaaba', 'valley', 'walls', 'route')
CATEGORIES = ('ten_promised', 'caliphs', 'mothers', 'senior', 'scholars',
              'leaders', 'women', 'badr')
DERIVED_CATEGORIES = ('women', 'badr')
STAT_KINDS = ('army', 'horses', 'camels', 'martyrs', 'killed', 'captives')
STAT_SIDES = ('muslims', 'enemy')
STAT_QUALIFIERS = (None, 'about', 'over')

# How each companion is named at the opening of a hadith they narrate
# ("عن <name>"), after removing diacritics. Checked for role "narrated".
NARRATOR = {
    'abu_bakr': 'ابي بكر', 'umar': 'عمر بن الخطاب', 'uthman': 'عثمان بن عفان',
    'ali': 'علي بن ابي طالب', 'talha': 'طلحه بن عبيد الله',
    'zubayr': 'الزبير بن العوام', 'abdurrahman': 'عبد الرحمن بن عوف',
    'saad': 'سعد بن ابي وقاص', 'said_zayd': 'سعيد بن زيد',
    'khalid': 'خالد بن الوليد', 'salman': 'سلمان', 'abu_hurayra': 'ابي هريره',
    'ibn_masud': 'مسعود', 'muadh': 'معاذ', 'anas': 'انس بن مالك',
    'aisha': 'عائشه', 'asma': 'اسماء', 'umm_salama': 'ام سلمه',
    'hafsa': 'حفصه',
}

_MARKS = re.compile('[ؐ-ًؚ-ٰٟۖ-ۭـ]')


def norm(text: str) -> str:
    text = _MARKS.sub('', text)
    text = re.sub('[إأآٱ]', 'ا', text)
    return text.replace('ى', 'ي').replace('ة', 'ه')


def fail(message: str) -> None:
    raise SystemExit('sira build failed: ' + message)


def load(path: str):
    with open(path, encoding='utf-8') as handle:
        return json.load(handle)


def text(value, where: str) -> str:
    if not isinstance(value, str) or not value.strip():
        fail(f'{where}: expected non-empty text')
    return value.strip()


def opt_text(value, where: str):
    if value is None:
        return None
    return text(value, where)


def texts(value, where: str) -> list:
    if value is None:
        return []
    if not isinstance(value, list):
        fail(f'{where}: expected a list')
    return [text(v, f'{where}[{i}]') for i, v in enumerate(value)]


class Builder:
    def __init__(self) -> None:
        refs = load(os.path.join(SRC, 'references.json'))
        self.references = []
        self.ref_ids = set()
        for r in refs:
            rid = text(r.get('id'), 'reference.id')
            if rid in self.ref_ids:
                fail(f'duplicate reference {rid}')
            self.ref_ids.add(rid)
            self.references.append({
                'id': rid,
                'title': text(r.get('title'), f'reference {rid}'),
                'author': opt_text(r.get('author'), f'reference {rid}'),
            })
        library = load(os.path.join(ROOT, 'assets', 'hadeath',
                                    'hadeethenc_library.json'))
        self.hadith = {int(i['id']): i for i in library['items']}
        quran = load(os.path.join(ROOT, 'assets', 'quran_master.json'))
        self.quran = {s['number']: s for s in quran}
        self.used_refs = set()

    # --- shared pieces ---------------------------------------------------

    def cite(self, value, where: str) -> dict:
        raw = text(value, where)
        rid, _, at = raw.partition(':')
        rid = rid.strip()
        if rid not in self.ref_ids:
            fail(f'{where}: unknown reference "{rid}"')
        self.used_refs.add(rid)
        out = {'ref': rid}
        if at.strip():
            out['at'] = at.strip()
        return out

    def cites(self, value, where: str) -> list:
        if value is None:
            return []
        if not isinstance(value, list):
            fail(f'{where}: refs must be a list')
        return [self.cite(v, f'{where}.refs[{i}]') for i, v in enumerate(value)]

    def paragraph(self, value, where: str) -> dict:
        if not isinstance(value, dict):
            fail(f'{where}: expected an object')
        extra = set(value) - {'text', 'refs', 'status'}
        if extra:
            fail(f'{where}: unexpected keys {sorted(extra)}')
        status = value.get('status', 'established')
        if status not in STATUSES:
            fail(f'{where}: unknown status {status}')
        return {
            'text': text(value.get('text'), where),
            'status': status,
            'refs': self.cites(value.get('refs'), where),
        }

    def paragraphs(self, value, where: str, required: bool = True) -> list:
        if value is None or value == []:
            if required:
                fail(f'{where}: must not be empty')
            return []
        return [self.paragraph(p, f'{where}[{i}]') for i, p in enumerate(value)]

    def event(self, value, where: str) -> dict:
        body = {k: v for k, v in value.items() if k != 'title'}
        out = self.paragraph(body, where)
        out['title'] = text(value.get('title'), f'{where}.title')
        return out

    def verses(self, value, where: str) -> list:
        out = []
        for i, q in enumerate(value or []):
            w = f'{where}.quran[{i}]'
            surah = self.quran.get(q.get('surah'))
            start, end = q.get('from'), q.get('to')
            if surah is None or not isinstance(start, int) or \
                    not isinstance(end, int) or start < 1 or end < start:
                fail(f'{w}: invalid range {q}')
            ayahs = {a['numberInSurah']: a for a in surah['ayahs']}
            if end > len(ayahs):
                fail(f'{w}: ayah {end} is past the end of surah {q["surah"]}')
            out.append({
                'surah': q['surah'],
                'from': start,
                'to': end,
                'surahName': surah['name'],
                'verses': [ayahs[n]['text'].replace('﻿', '').strip()
                           for n in range(start, end + 1)],
                'note': opt_text(q.get('note'), f'{w}.note'),
            })
        return out

    def hadith_list(self, value, where: str, narrator: str = None) -> list:
        out = []
        seen = set()
        for i, h in enumerate(value or []):
            w = f'{where}.hadith[{i}]'
            hid = h.get('id')
            item = self.hadith.get(hid)
            if item is None:
                fail(f'{w}: hadith {hid} is not in the bundled library')
            if hid in seen:
                fail(f'{w}: hadith {hid} listed twice')
            seen.add(hid)
            if item['grade'].strip() != 'صحيح':
                fail(f'{w}: hadith {hid} is graded "{item["grade"]}", not صحيح')
            role = h.get('role')
            if role not in ROLES:
                fail(f'{w}: unknown role {role}')
            if role == 'narrated':
                if narrator is None:
                    fail(f'{w}: no narrator name known for this companion')
                if narrator not in norm(item['hadeeth'])[:90]:
                    fail(f'{w}: hadith {hid} does not open with "{narrator}"')
            self.used_refs.add('hadeethenc')
            out.append({
                'id': hid,
                'role': role,
                'note': opt_text(h.get('note'), f'{w}.note'),
                'title': item['title'],
                'text': item['hadeeth'],
                'grade': item['grade'],
                'attribution': item.get('attribution', ''),
                'reference': item.get('reference', ''),
            })
        return out

    # --- battles ---------------------------------------------------------

    def battle(self, b: dict, companion_ids: set) -> dict:
        bid = text(b.get('id'), 'battle.id')
        w = f'battle {bid}'
        if b.get('kind') not in KINDS:
            fail(f'{w}: unknown kind')
        if b.get('motif') not in MOTIFS:
            fail(f'{w}: unknown motif {b.get("motif")}')
        hijri = b.get('hijri') or {}
        if not isinstance(hijri.get('year'), int) or \
                not isinstance(hijri.get('month'), int) or \
                not 1 <= hijri['month'] <= 12:
            fail(f'{w}: hijri year and month required')
        location = b.get('location') or {}
        figures = []
        for i, f in enumerate(b.get('figures') or []):
            fw = f'{w}.figures[{i}]'
            cid = f.get('companion')
            if cid is not None and cid not in companion_ids:
                fail(f'{fw}: unknown companion {cid}')
            if cid is None:
                text(f.get('name'), f'{fw}.name')
            figures.append({
                'companion': cid,
                'name': opt_text(f.get('name'), f'{fw}.name'),
                'role': text(f.get('role'), f'{fw}.role'),
            })
        if not figures:
            fail(f'{w}: figures must not be empty')
        listed = [f['companion'] for f in figures if f['companion']]
        if len(listed) != len(set(listed)):
            fail(f'{w}: a companion appears twice in figures')
        forces = b.get('forces')
        outcome = self.paragraphs(b.get('outcome'), f'{w}.outcome')
        stats = self.stats(b.get('stats'), forces, outcome, w)
        return {
            'id': bid,
            'kind': b['kind'],
            'name': text(b.get('name'), f'{w}.name'),
            'altNames': texts(b.get('altNames'), f'{w}.altNames'),
            'hijri': {'year': hijri['year'], 'month': hijri['month'],
                      'label': text(hijri.get('label'), f'{w}.hijri.label')},
            'gregorian': opt_text(b.get('gregorian'), f'{w}.gregorian'),
            'location': {'name': text(location.get('name'), f'{w}.location'),
                         'note': opt_text(location.get('note'), f'{w}.location')},
            'period': text(b.get('period'), f'{w}.period'),
            'enemy': opt_text(b.get('enemy'), f'{w}.enemy'),
            'motif': b['motif'],
            'summary': text(b.get('summary'), f'{w}.summary'),
            'forces': None if forces is None else {
                'muslims': opt_text(forces.get('muslims'), f'{w}.forces'),
                'enemy': opt_text(forces.get('enemy'), f'{w}.forces'),
            },
            'background': self.paragraphs(b.get('background'), f'{w}.background'),
            'events': [self.event(e, f'{w}.events[{i}]')
                       for i, e in enumerate(b.get('events') or [])],
            'figures': figures,
            'stats': stats,
            'outcome': outcome,
            'lessons': texts(b.get('lessons'), f'{w}.lessons'),
            'disputes': self.paragraphs(b.get('disputes'), f'{w}.disputes',
                                        required=False),
            'quran': self.verses(b.get('quran'), w),
            'hadith': self.hadith_list(b.get('hadith'), w),
            'sources': [self.cite(s, f'{w}.sources[{i}]')
                        for i, s in enumerate(b.get('sources') or [])],
        }

    def stats(self, value, forces, outcome, w: str) -> list:
        """Figures shown as numbers. Each one quotes the words it was read
        from; the quote (and any detail) must appear in the battle's own
        forces line for that side or in its outcome, so no number stands
        without its text."""
        out = []
        for i, st in enumerate(value or []):
            sw = f'{w}.stats[{i}]'
            if st.get('kind') not in STAT_KINDS:
                fail(f'{sw}: unknown kind {st.get("kind")}')
            side = st.get('side')
            if side not in STAT_SIDES:
                fail(f'{sw}: unknown side {side}')
            number = st.get('value')
            if not isinstance(number, int) or number <= 0:
                fail(f'{sw}: value must be a positive integer')
            if st.get('qualifier') not in STAT_QUALIFIERS:
                fail(f'{sw}: unknown qualifier {st.get("qualifier")}')
            status = st.get('status', 'established')
            if status not in STATUSES:
                fail(f'{sw}: unknown status {status}')
            sources = [p['text'] for p in outcome]
            if forces and forces.get(side):
                sources.append(forces[side])
            quote = text(st.get('quote'), f'{sw}.quote')
            detail = opt_text(st.get('detail'), f'{sw}.detail')
            for words in (quote, detail):
                if words is not None and not any(words in s for s in sources):
                    fail(f'{sw}: "{words}" is not in the text of the battle')
            out.append({'kind': st['kind'], 'side': side, 'value': number,
                        'qualifier': st.get('qualifier'), 'status': status,
                        'quote': quote, 'detail': detail})
        seen = [(s['kind'], s['side']) for s in out]
        if len(seen) != len(set(seen)):
            fail(f'{w}: a figure is given twice')
        return out

    # --- companions ------------------------------------------------------

    def companion(self, c: dict, participation: dict) -> dict:
        cid = text(c.get('id'), 'companion.id')
        w = f'companion {cid}'
        gender = c.get('gender')
        if gender not in ('m', 'f'):
            fail(f'{w}: gender must be m or f')
        categories = list(c.get('categories') or [])
        for cat in categories:
            if cat not in CATEGORIES or cat in DERIVED_CATEGORIES:
                fail(f'{w}: category {cat} is unknown or derived')
        if gender == 'f':
            categories.append('women')
        battles = participation.get(cid, [])
        if any(p['battle'] == 'badr' for p in battles):
            categories.append('badr')
        biography = []
        for i, section in enumerate(c.get('biography') or []):
            sw = f'{w}.biography[{i}]'
            biography.append({
                'title': text(section.get('title'), f'{sw}.title'),
                'paragraphs': self.paragraphs(section.get('paragraphs'), sw),
            })
        if not biography:
            fail(f'{w}: biography must not be empty')
        birth, death = c.get('birth'), c.get('death')
        return {
            'id': cid,
            'name': text(c.get('name'), f'{w}.name'),
            'fullName': text(c.get('fullName'), f'{w}.fullName'),
            'gender': gender,
            'kunya': opt_text(c.get('kunya'), f'{w}.kunya'),
            'titles': texts(c.get('titles'), f'{w}.titles'),
            'lineage': opt_text(c.get('lineage'), f'{w}.lineage'),
            'birth': None if birth is None else self.paragraph(birth, f'{w}.birth'),
            'death': None if death is None else self.paragraph(death, f'{w}.death'),
            'categories': categories,
            'featured': bool(c.get('featured')),
            'summary': text(c.get('summary'), f'{w}.summary'),
            'narratorMatch': NARRATOR.get(cid),
            'biography': biography,
            'achievements': texts(c.get('achievements'), f'{w}.achievements'),
            'battles': battles,
            'stories': [self.event(s, f'{w}.stories[{i}]')
                        for i, s in enumerate(c.get('stories') or [])],
            'hadith': self.hadith_list(c.get('hadith'), w, NARRATOR.get(cid)),
            'lessons': texts(c.get('lessons'), f'{w}.lessons'),
            'disputes': self.paragraphs(c.get('disputes'), f'{w}.disputes',
                                        required=False),
            'sources': [self.cite(s, f'{w}.sources[{i}]')
                        for i, s in enumerate(c.get('sources') or [])],
        }

    def build(self) -> dict:
        battles_src = load(os.path.join(SRC, 'battles.source.json'))
        companions_src = load(os.path.join(SRC, 'companions.source.json'))
        companion_ids = [c.get('id') for c in companions_src['companions']]
        if len(companion_ids) != len(set(companion_ids)):
            fail('duplicate companion id')
        battles = [self.battle(b, set(companion_ids))
                   for b in battles_src['battles']]
        ids = [b['id'] for b in battles]
        if len(ids) != len(set(ids)):
            fail('duplicate battle id')
        order = {bid: i for i, bid in enumerate(ids)}
        battles.sort(key=lambda b: (b['hijri']['year'], b['hijri']['month'],
                                    order[b['id']]))
        participation = {}
        for b in battles:
            for f in b['figures']:
                if f['companion']:
                    participation.setdefault(f['companion'], []).append(
                        {'battle': b['id'], 'role': f['role']})
        companions = [self.companion(c, participation)
                      for c in companions_src['companions']]
        categories = []
        for cat in companions_src['categories']:
            if cat.get('id') not in CATEGORIES:
                fail(f'unknown category {cat.get("id")}')
            categories.append({
                'id': cat['id'],
                'title': text(cat.get('title'), 'category.title'),
                'note': text(cat.get('note'), 'category.note'),
                'refs': self.cites(cat.get('refs'), f'category {cat["id"]}'),
            })
        if [c['id'] for c in categories] != list(CATEGORIES):
            fail('categories must be listed once each, in the known order')
        return {
            'schemaVersion': 1,
            'references': [r for r in self.references
                           if r['id'] in self.used_refs],
            'battlesIntro': self.paragraphs(battles_src.get('intro'),
                                            'battles.intro'),
            'companionsIntro': self.paragraphs(companions_src.get('intro'),
                                               'companions.intro'),
            'categories': categories,
            'battles': battles,
            'companions': companions,
        }


def main() -> None:
    catalog = Builder().build()
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, 'w', encoding='utf-8', newline='\n') as handle:
        json.dump(catalog, handle, ensure_ascii=False, indent=1)
        handle.write('\n')
    print(f"Wrote {os.path.relpath(OUT, ROOT)}: "
          f"{len(catalog['battles'])} battles, "
          f"{len(catalog['companions'])} companions, "
          f"{sum(len(b['hadith']) for b in catalog['battles']) + sum(len(c['hadith']) for c in catalog['companions'])} hadith copies.")


if __name__ == '__main__':
    sys.exit(main())
