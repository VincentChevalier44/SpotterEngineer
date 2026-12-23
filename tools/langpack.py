"""Packs de langue de SpotterEngineer (Beta 2.3.0) : modèle, contrôle et construction.

  python tools/langpack.py template <out.txt>          modèle anglais complet pour une nouvelle traduction
  python tools/langpack.py check <pack.txt>            contrôle un pack face à l'anglais de l'app (clés, %s/%d, règles)
  python tools/langpack.py build <dossier pack> <out>  zip du pack (lang/<CODE>/pack.txt + vox/<CODE>/, avec la liste
                                                        vox/<CODE>/VOICE_CLIPS.md) et .sha256

Le format est décrit en tête de src/langpack.lua ; le pack est lu par ce module (lupa), jamais par une copie Python.
Les clips d'un pack sont générés par tools/generer_voix.py --pack <dossier>.
"""
import hashlib
import re
import sys
import zipfile
from pathlib import Path

from lupa import LuaRuntime

APP = Path(__file__).resolve().parent.parent
PREFIX = 'apps/lua/SpotterEngineer/'
# Date fixe des entrées du zip : un même pack donne toujours le même paquet (même empreinte).
ZIP_DATE = (2026, 1, 1, 0, 0, 0)

TEMPLATE_HEAD = [
    '# \\n in a value is a line break. Keep every %s / %d / %.1f placeholder, in the same order.',
    '# Number rules',
    '# decimal: decimal separator written on the radio overlay (, or .)',
    '# singular: one = singular only for 1 (English); lt2 = singular below 2 (French: 1,5 seconde)',
    '# second / seconds: unit after a duration (1 second, 2.5 seconds)',
    '# position: written text of the position clip; positionSpoken: what the voice reads (may be spelled phonetically)',
    '# hundred: how 100-999 are said. count = number clip + hundred clip (English: one hundred twenty);',
    '#   plain = hundred clip alone for 100-199 (French: cent vingt);',
    '#   words = own clips num/100..num/900 (exact hundreds, read from digits) and num/1xx..num/9xx (prefix before the rest),',
    '#   whose texts are num.1xx=... to num.9xx=... (Spanish: num.1xx=ciento, num.2xx=doscientos)',
    '# Optional: "one" agreed with a singular unit, said instead of the number 1 (Spanish: num.1.lapOne=una, num.1.secondOne=un).',
    '#   Units: lapOne, secondOne, placeGained, placeLost, overtakeOne. Without it, the number clip 1 is said.',
    '# Interface texts (ui.*): keep them about as short as the English, buttons and tabs are narrow.',
    '# Radio phrases (clip.*) are written on the overlay AND read by the voice.',
]


def runtime():
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.execute("local p=... ; package.path=p..'/?.lua;'..package.path", APP.as_posix())
    return lua


def module(lua, name):
    return lua.eval(f"(require('{name}'))")


def parse(lua, text):
    """src/langpack.lua M.parse : (pack ou None, raison)."""
    p, why = lua.eval("function(t) local p,w=(require('src/langpack')).parse(t); return p or false, w or '' end")(text)
    return (p if p else None), why


def english(lua):
    """Textes anglais de l'app : interface à plat, annonces (ordre du catalogue), notes, règles."""
    P, L, C = module(lua, 'src/langpack'), module(lua, 'src/lang'), module(lua, 'src/catalog')
    ui = {str(k): v for k, v in P.flatten(L.base).items()}
    clip = {str(cid): C.clips[cid].textEN for cid in C.order.values()}
    note = {str(k): v.EN for k, v in C.notes.items()}
    rule = {str(k): v for k, v in C.rules.EN.items() if isinstance(v, str)}
    return ui, clip, note, rule


def placeholders(text):
    return re.findall(r'%[-0-9.]*[sdf%]', text or '')


def check(path):
    lua = runtime()
    pack, why = parse(lua, Path(path).read_text(encoding='utf-8'))
    if pack is None:
        print('refusé :', why)
        return 1
    ui, clip, note, _ = english(lua)
    errors, missing = [], []
    for fam, ref in (('ui', ui), ('clip', clip), ('note', note)):
        got = {str(k): v for k, v in pack[fam].items()}
        for k, v in ref.items():
            if k not in got:
                missing.append(f'{fam}.{k}')
            elif placeholders(v) != placeholders(got[k]):
                errors.append(f'{fam}.{k} : {placeholders(got[k])} au lieu de {placeholders(v)}')
            elif v and not got[k].strip():
                errors.append(f'{fam}.{k} : vide')
        for k in got:
            if k not in ref:
                errors.append(f'{fam}.{k} : clé inconnue de l\'app')
    for k in ('decimal', 'singular', 'second', 'seconds', 'position', 'positionSpoken', 'hundred'):
        if pack.rule[k] is None:
            missing.append('rule.' + k)
    # Règles refusées par l'app (valeur hors choix, position sans un seul %d) : l'anglais serait pris à leur place.
    code = str(pack.meta.code)
    C = module(lua, 'src/catalog')
    if not C.install(code, pack):
        errors.append('pack refusé par le catalogue')
    else:
        for k in ('decimal', 'singular', 'position', 'positionSpoken', 'hundred'):
            if pack.rule[k] is not None and C.rules[code][k] is None:
                errors.append(f'rule.{k} : valeur refusée ({pack.rule[k]})')
    for k in ('voice', 'femaleVoice', 'name', 'version', 'catalog'):
        if pack.meta[k] is None:
            errors.append(f'meta.{k} absent')
    print(f'pack {code} {pack.meta.version} : {len(missing)} absents (anglais à la place), {len(errors)} erreurs')
    for e in errors[:40]:
        print('  ERREUR', e)
    for m in missing[:20]:
        print('  absent', m)
    return 1 if errors else 0


def template(out):
    lua = runtime()
    P, C = module(lua, 'src/langpack'), module(lua, 'src/catalog')
    ui, clip, note, rule = english(lua)
    esc = P.escape
    spot = set(C.spotterOnly.values())
    shared = set(C.shared.values())
    lines = ['# SpotterEngineer language pack (format: src/langpack.lua in the app). One entry per line: key=value.', *TEMPLATE_HEAD]
    meta = {'code': 'XX', 'name': 'Language name in that language', 'version': '1.0.0', 'catalog': str(int(C.catalogVersion)),
            'voice': 'edge-tts male voice (engineer)', 'femaleVoice': 'edge-tts female voice (spotter)'}
    lines += [f'meta.{k}={esc(v)}' for k, v in meta.items()]
    lines += [f'rule.{k}={esc(rule[k])}' for k in ('decimal', 'singular', 'second', 'seconds', 'position', 'positionSpoken', 'hundred')]
    lines.append('# Interface texts (settings window and overlays)')
    lines += [f'ui.{k}={esc(ui[k])}' for k in sorted(ui)]
    lines.append('# Written-only radio notes (never spoken)')
    lines += [f'note.{k}={esc(note[k])}' for k in sorted(note)]
    lines.append('# Radio phrases. [S] = spotter only (female voice), [E+S] = said by both.')
    for k, text in clip.items():
        tag = ' [S]' if k in spot else (' [E+S]' if k in shared else '')
        lines.append(f'# {k}{tag} tone={C.clips[k].tone}')
        lines.append(f'clip.{k}={esc(text)}')
    Path(out).write_text('\n'.join(lines) + '\n', encoding='utf-8', newline='\n')
    print('modèle :', out, len(lines), 'lignes')


def voice_list(lua, code):
    """vox/<CODE>/VOICE_CLIPS.md (anglais, comme les documents du dépôt) : chaque clip de la langue avec son fichier et son
    texte, et comment le remplacer par sa propre voix. lua : runtime où la langue est installée (catalogue, say)."""
    cat = module(lua, 'src/catalog')
    sec_text = lambda n: lua.eval('(require("src/say")).secondsText')(code, n / 10, 1 if n % 10 else 0)
    last_num, last_sec, last_pos = int(cat.maxNumber), int(cat.maxTenths), int(cat.maxPosition)
    name = 'English, built in' if code == 'EN' else f'{code} language pack'
    lines = [f'# Voice clips ({name})', '',
             'Engineer and spotter: original voices made with Qwen3-TTS (Apache 2.0, generated offline, no real person cloned)'
             + (', British accent' if code == 'EN' else '') + '. The spotter\'s own calls are in place;',
             'her copies of the shared calls, numbers, durations and positions are in `F/`. Radio effect, VBR MP3 24 kHz mono,',
             'named .wav: Assetto Corsa reads the content, not the extension.', '',
             '## Your own voices', '',
             f'Replace any file of `vox/{code}/` with your own recording under **exactly the same name** (keep the `.wav` name;',
             'WAV or MP3 content both play), the spotter\'s versions in `F/`. Close the game first, or the app reloads at each file.',
             'A missing clip blocks nothing: the call is then only written on the radio overlay.',
             'An update of ' + ('the app' if code == 'EN' else 'this language pack') + ' puts the original clips back: keep a copy of yours and copy them again after it.', '',
             f"{int(cat.fileCount(lua.table_from([code])))} files in all.", '',
             '## Calls', '', f'| No. | File (vox/{code}) | Text |', '|---|---|---|']
    order = cat.order
    for k in range(1, len(order) + 1):
        c = cat.clips[order[k]]
        lines.append(f'| {c.number} | `{c[code]}` | {c["text" + code] or c.textEN} |')
    number = (lambda n: cat.numberEN(n)) if code == 'EN' else str
    lines += ['', '## Numbers', '', f'Folder `num/`: `00.wav` to `{last_num:02d}.wav`, read from the digits.', '',
              '| File | Text |', '|---|---|']
    for n in range(last_num + 1):
        lines.append(f'| `num/{n:02d}.wav` | {number(n)} |')
    extra = []
    for h in range(1, 10):
        for exact in (True, False):
            f = str(cat.hundredFile(h, exact))
            if code != 'EN' and str(cat.rule(code, 'hundred')) == 'words':
                extra.append((f, f'{h}00' if exact else str(lua.eval('function(c,h) return (require("src/catalog")).rules[c].num[h] end')(code, h) or '')))
    for u in cat.oneUnits.values():
        w = cat.oneWord(code, u)
        if w:
            extra.append((str(cat.oneFile(u)), f'{w} ("one" before {u})'))
    for f, t in extra:
        lines.append(f'| `{f}` | {t} |')
    lines += ['', '## Durations', '', f'Folder `sec/`: `000.wav` (0 s) to `{last_sec:03d}.wav` ({sec_text(last_sec)}),',
              'number and unit in one clip, spoken 10 % faster (gaps read in one breath).', '',
              '| File | Text |', '|---|---|']
    for n in range(last_sec + 1):
        lines.append(f'| `sec/{n:03d}.wav` | {sec_text(n)} |')
    lines += ['', '## Positions', '', f'Folder `pos/`: `01.wav` to `{last_pos:02d}.wav`, spoken 10 % faster.', '',
              '| File | Text |', '|---|---|']
    for n in range(1, last_pos + 1):
        lines.append(f'| `pos/{n:02d}.wav` | {cat.positionSpoken(code, n)} |')
    return '\n'.join(lines) + '\n'


def build(folder, out):
    """Zip d'un pack : lang/<CODE>/pack.txt et vox/<CODE>/ (chemins de l'app), complet (chaque clip attendu présent,
    aucun en trop), puis son empreinte."""
    folder = Path(folder)
    lua = runtime()
    pack, why = parse(lua, (folder / 'pack.txt').read_text(encoding='utf-8'))
    if pack is None:
        sys.exit(f'pack refusé : {why}')
    code, version = str(pack.meta.code), str(pack.meta.version)
    if check(folder / 'pack.txt'):
        sys.exit('pack en erreur : corrigez-le avant de le construire')
    C = module(lua, 'src/catalog')
    assert C.install(code, pack)
    expected = []
    C.eachFile(lambda rel: expected.append(str(rel)[len(code) + 1:]), lua.table_from([code]))
    vox = folder / 'vox'
    have = sorted(p.relative_to(vox).as_posix() for p in vox.rglob('*') if p.is_file()) if vox.is_dir() else []
    lacking = sorted(set(expected) - set(have))
    extra = sorted(set(have) - set(expected))
    if lacking or extra:
        sys.exit(f'clips : {len(lacking)} absents {lacking[:5]}, {len(extra)} en trop {extra[:5]} (tools/generer_voix.py --pack)')
    out = Path(out)
    out.mkdir(parents=True, exist_ok=True)
    zpath = out / f'SpotterEngineer-{code}-{version}.zip'
    files = [(folder / 'pack.txt', f'lang/{code}/pack.txt')] + [(vox / rel, f'vox/{code}/{rel}') for rel in have]
    # Liste des clips de la langue (noms et textes, pour remplacer une voix), générée : jamais lue par l'app.
    listing = voice_list(lua, code).encode('utf-8')
    with zipfile.ZipFile(zpath, 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for src, rel in files + [(listing, f'vox/{code}/VOICE_CLIPS.md')]:
            info = zipfile.ZipInfo(PREFIX + rel, ZIP_DATE)
            info.compress_type = zipfile.ZIP_DEFLATED
            z.writestr(info, src if isinstance(src, bytes) else src.read_bytes())
    files.append((None, f'vox/{code}/VOICE_CLIPS.md'))
    digest = hashlib.sha256(zpath.read_bytes()).hexdigest()
    (out / f'SpotterEngineer-{code}-{version}.sha256').write_text(f'{digest}  {zpath.name}\n', encoding='ascii', newline='\n')
    print(f'{zpath.name}: {len(files)} fichiers, {zpath.stat().st_size} octets, SHA256 {digest}')


if __name__ == '__main__':
    cmd = sys.argv[1] if len(sys.argv) > 1 else ''
    if cmd == 'check':
        sys.exit(check(sys.argv[2]))
    elif cmd == 'template':
        template(sys.argv[2])
    elif cmd == 'build':
        build(sys.argv[2], sys.argv[3])
    else:
        print(__doc__)
