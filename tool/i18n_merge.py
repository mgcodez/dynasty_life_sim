"""Merge translated chunks into assets/i18n/{es,pt}.json.

Chunks: build/i18n/chunks/NN.json (English keys, in order) and
build/i18n/done/NN.tsv (lines "index<TAB>spanish<TAB>portuguese").
Rejects lines whose {placeholders} differ from the English key.
"""
import glob, json, os, re, sys

os.chdir(os.path.join(os.path.dirname(__file__), '..'))
PH = re.compile(r'\{(\w+)\}')
out = {'es': {}, 'pt': {}}
for lang in out:
    p = f'assets/i18n/{lang}.json'
    if os.path.exists(p):
        out[lang].update(json.load(open(p, encoding='utf-8')))
problems = 0
for tsv in sorted(glob.glob('build/i18n/done/*.tsv')):
    n = os.path.basename(tsv)[:-4]
    keys = json.load(open(f'build/i18n/chunks/{n}.json', encoding='utf-8'))
    seen = set()
    for ln, line in enumerate(open(tsv, encoding='utf-8'), 1):
        line = line.rstrip('\n')
        if not line.strip():
            continue
        parts = line.split('\t')
        if len(parts) != 3:
            print(f'{tsv}:{ln}: expected 3 tab-separated fields, got {len(parts)}'); problems += 1; continue
        i, es, pt = int(parts[0]), parts[1].strip(), parts[2].strip()
        if i >= len(keys):
            print(f'{tsv}:{ln}: index {i} out of range'); problems += 1; continue
        en = keys[i]; seen.add(i)
        for lang, t in (('es', es), ('pt', pt)):
            if set(PH.findall(t)) != set(PH.findall(en)):
                print(f'{tsv}:{ln} [{lang}] placeholder mismatch\n  EN: {en}\n  {lang.upper()}: {t}'); problems += 1; continue
            # Keep the English key's surrounding whitespace (e.g. 'Rank up · ').
            lead = en[:len(en) - len(en.lstrip())]
            trail = en[len(en.rstrip()):]
            out[lang][en] = lead + t + trail
    gap = [i for i in range(len(keys)) if i not in seen]
    if gap:
        print(f'{tsv}: {len(gap)} untranslated indices, e.g. {gap[:8]}'); problems += 1
for lang, table in out.items():
    json.dump(dict(sorted(table.items())), open(f'assets/i18n/{lang}.json', 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    print(lang, len(table), 'entries')
sys.exit(1 if problems else 0)
