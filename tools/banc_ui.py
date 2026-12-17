"""Banc de l'interface (Beta 2.3.2, fenêtres responsive et nettes) : chaque page de la fenêtre de réglages et les trois
overlays sont dessinés par le vrai code de l'app (hôte CSP factice, course simulée de tests/integration_spec.lua) à
plusieurs largeurs, hauteurs, langues et échelles d'overlay ; les textes sont mesurés avec les polices livrées (PIL).
Défauts relevés :
- taille de police fractionnaire (flou de DWrite) ;
- position de texte entre deux pixels ;
- texte hors de la fenêtre, ou coupé par sa découpe sur le côté (colonne perdue) ;
- deux textes qui se chevauchent ;
- identifiants des commandes (##spe_…) différents d'une largeur à l'autre (contrôle de non-régression) ;
- échelle de la fenêtre différente de la formule v5 (recalculée ici, scale_v5).
Rien n'est écrit dans le dossier de l'app.
Matrice de la méthode commune v5 (AdvancedIA_garde/specs/METHODE_RESPONSIVE.md) : largeurs 430 à 1920, hauteurs 390 à
1000, taille du texte 0,5 / 0,85 / 1 / 1,25 / 1,5 ; plus petite taille réelle de police relevée.
Usage : python tools/banc_ui.py [dossier de sortie] [--png] [--langues FR,EN,DE] [--largeurs 640,760,900] [--textes 1,1.5]
Renvoie 1 s'il reste des défauts (utilisé par tests/run.py, sans --png)."""
from pathlib import Path
import os
import sys
import tempfile

APP = Path(__file__).resolve().parents[1]
sys.dont_write_bytecode = True
sys.path.insert(0, str(APP / 'tests'))
sys.path.insert(0, str(APP / 'tools'))
import run  # noqa: E402
import apercu_ui as ap  # noqa: E402

# Méthode commune v5 (fenêtre = zoom net) : fenêtre minimale 480 × 390 (MIN_SIZE), taille du texte 0,5 à 1,5 (défaut
# 0,85), overlays jusqu'à 0,35 (borne du réglage, défaut 0,85). 430 : mise en page complète à 0,5 (860 × 0,5) ; 731 :
# taille par défaut de la fenêtre (manifest.ini, SIZE = 860 × 0,85).
DESIGN_W = 860
WIDTHS = [430, 480, 640, 731, 760, 860, 900, 1100, 1400, 1920]
HEIGHTS = [390, 520, 1000]
TEXT_SCALES = [0.5, 0.85, 1, 1.25, 1.5]
OVERLAY_SCALES = [0.35, 0.5, 0.65, 0.85, 1.0, 1.15, 1.37, 1.6]
# Plus petite taille réelle de police dessinée (px), par sorte de page : relevé du banc (méthode v5, point 5).
smallest = {}


def scale_v5(w, ts):
    """Échelle de la fenêtre (méthode v5), recalculée ici indépendamment de src/kit.lua."""
    import math
    return max(0.5, min(ts, math.floor(w / DESIGN_W * 20 + 1e-6) / 20))


def arg(name, default):
    if name in sys.argv:
        return sys.argv[sys.argv.index(name) + 1]
    return default


def visible_box(op):
    """Boîte du texte (mesurée), puis sa partie visible (fenêtre et découpe)."""
    w = ap.measure(op.font or 'Barlow', op.str, op.size)
    box = [op.x, op.y, op.x + w, op.y + op.size * 1.2]
    lim = [op.win[1], op.win[2], op.win[3], op.win[4]]
    if op.clip:
        lim = [max(lim[0], op.clip[1]), max(lim[1], op.clip[2]), min(lim[2], op.clip[3]), min(lim[3], op.clip[4])]
    vis = [max(box[0], lim[0]), max(box[1], lim[1]), min(box[2], lim[2]), min(box[3], lim[3])]
    return box, vis, lim


def frac(v):
    return abs(v - round(v)) > 1e-3


cuts = []


def defects(ops, tag):
    out = []
    texts = []
    for k in range(1, len(ops) + 1):
        op = ops[k]
        if op.kind != 'text' or op.str.strip() == '':
            continue
        box, vis, lim = visible_box(op)
        if vis[2] - vis[0] <= 0.5 or vis[3] - vis[1] <= 0.5:
            continue  # caché (défilement) : rien à voir
        s = op.str if len(op.str) < 40 else op.str[:37] + '…'
        if frac(op.size):
            out.append(f'{tag}: taille {op.size:.2f} « {s} »')
        elif frac(op.x) or frac(op.y):
            out.append(f'{tag}: position {op.x:.2f},{op.y:.2f} « {s} »')
        # Coupé sur le côté (la découpe verticale d'une zone qui défile est normale) ; 1 px de tolérance.
        if box[0] < lim[0] - 1 or box[2] > lim[2] + 1:
            out.append(f'{tag}: coupé sur le côté ({box[0]:.0f}–{box[2]:.0f} pour {lim[0]:.0f}–{lim[2]:.0f}) « {s} »')
        if op.str.endswith('…'):
            cuts.append(f'{tag}: coupé… « {s} »')
        texts.append((vis, s, op.size))
        kind = 'overlay' if ' overlays ' in tag or ' édition ' in tag else 'fenêtre'
        if kind not in smallest or op.size < smallest[kind][0]:
            smallest[kind] = (op.size, tag, s)
    # Chevauchements : boîtes resserrées (hauteur des lettres, pas l'interligne), au moins 2 px de large en commun.
    tight = []
    for vis, s, size in texts:
        tight.append(([vis[0] + 0.5, vis[1] + size * 0.25, vis[2] - 0.5, vis[3] - size * 0.25], s))
    tight.sort(key=lambda t: t[0][1])
    for i in range(len(tight)):
        a, sa = tight[i]
        for j in range(i + 1, len(tight)):
            b, sb = tight[j]
            if b[1] >= a[3]:
                break
            if min(a[2], b[2]) - max(a[0], b[0]) > 2 and min(a[3], b[3]) - max(a[1], b[1]) > 1:
                out.append(f'{tag}: chevauchement « {sa} » / « {sb} »')
    return out


def layout(ops, tag, w, ts):
    """Disposition de l'Accueil (piège relevé par AdvancedIA : des « … » cachent une page restée en deux colonnes) :
    carte WHK Racing à droite à partir de 760 px virtuels, sous les réglages en dessous."""
    card = voice = None
    for k in range(1, len(ops) + 1):
        op = ops[k]
        if op.kind == 'text' and op.str == 'WHK RACING' and card is None:
            card = (op.x, op.y)
        if op.kind == 'text' and op.str.isupper() and voice is None and op.y > 300 and op.x < 40 * ts:
            voice = (op.x, op.y)
    s = scale_v5(w, ts)
    virtual = max(640, w / s)
    two = virtual >= 760
    if card is None:
        return [f'{tag}: carte WHK Racing absente']
    if two and card[0] < w * 0.5:
        return [f'{tag}: Accueil en une colonne à {virtual:.0f} px virtuels (deux attendues)']
    if not two and card[0] > 100 * s:
        return [f'{tag}: Accueil en deux colonnes à {virtual:.0f} px virtuels (une attendue)']
    return []


def bench(langs_wanted=None, widths=WIDTHS, heights=HEIGHTS, scales=TEXT_SCALES, png=False, out_dir=None, overlays=True):
    """Toutes les pages de la matrice ; renvoie (défauts, textes coupés par « … »)."""
    cuts.clear()
    if png:
        out_dir.mkdir(parents=True, exist_ok=True)
    lua = run.runtime(host=True)
    g = lua.globals()
    host = g.HOST
    host.measure = ap.measure
    host.realIcon = str(APP / 'icon_v2.png')
    tests = lua.execute((APP / 'tests' / 'integration_spec.lua').read_text(encoding='utf-8'))
    lua.execute("HOST.recordOn=false")
    tests.full_race_with_bridge()
    app = g.SPE_TEST.app
    app.fontDir = 'fonts'
    app.whkLogo = str(APP / 'whk_logo.png')
    lua.execute("script.SPE__MAIN()")
    app.view.fonts = False
    lua.execute("HOST.recordOn=true")
    langs = ['FR', 'EN']
    for code, text in g.PACK_TEXTS.items():
        lua.execute("""local code,text=...; local p=assert(require('src/langpack').parse(text))
          require('src/lang').install(code,p); require('src/catalog').install(code,p)""", code, text)
        langs.append(str(code))
    if langs_wanted:
        langs = [c for c in langs if c in langs_wanted]
    found = []
    ids_by_page = {}
    cfgmod = lua.eval("(require('src/config'))")
    for lang in langs:
        app.set('language', lang)
        has = {'superhud': app.has.superhud, 'setuplab': app.has.setuplab}
        app.has.superhud = True
        app.has.setuplab = True
        tabs = cfgmod.tabs
        for k in range(1, len(tabs) + 1):
            tab = tabs[k]
            secs = cfgmod.sectionsOf[tab]
            ids = [secs[i].id for i in range(1, len(secs) + 1)] if secs else [None]
            for sid in ids:
                for ts in scales:
                  app.set('windowScale', ts)
                  for w in widths:
                    for h in heights:
                        app.view.tab = tab
                        if sid:
                            app.view.section[tab] = sid
                        lua.execute(f"HOST.ops={{}}; HOST.hitIds={{}}; HOST.space=vec2({w},{h}); HOST.texts={{}}")
                        lua.execute("script.SPE__MAIN()")
                        page = f'{tab}' + (f'/{sid}' if sid else '')
                        tag = f'{lang} {page} {w}×{h}×{ts}'
                        found += defects(host.ops, tag)
                        s_app = lua.eval("(require('src/kit')).frame().s")
                        if abs(s_app - scale_v5(w, ts)) > 1e-9:
                            found.append(f'{tag}: échelle {s_app} (v5 : {scale_v5(w, ts)})')
                        if tab == 'home':
                            found += layout(host.ops, tag, w, ts)
                        # Rails de défilement exclus : ils n'existent que quand le contenu dépasse.
                        hit = sorted(str(x) for x in host.hitIds.keys() if '##spe_scroll_' not in str(x))
                        # Commandes dessinées (hors défilement : la hauteur change ce qui est visible) : comparées à
                        # la plus grande hauteur, largeur par largeur.
                        if h == max(heights):
                            ids_by_page.setdefault((lang, page), {})[(w, ts)] = set(hit)
                        if png and (lang in ('FR', 'DE')) and h == min(heights):
                            ap.render(host.ops, w, h, out_dir / f"{lang}_{page.replace('/', '_')}_{w}_{ts}.png")
        app.set('windowScale', 0.85)
        app.has.superhud = has['superhud']
        app.has.setuplab = has['setuplab']
        # Overlays à plusieurs échelles, voiture du joueur puis caméra sur une IA.
        for cam in ((None, 2) if overlays else ()):
            if cam is not None:
                lua.execute(f"HOST.sim.focusedCar={cam}; HOST.clock=HOST.clock+1/30; script.update(1/30)")
            for s in OVERLAY_SCALES:
                for o in ('spotter', 'engineer', 'strategy'):
                    app.set(o + 'Scale', s)
                lua.execute("HOST.ops={}; HOST.windowIds={}; HOST.space=vec2(1920,1080); script.SPE__HUD()")
                lua.execute("HOST.ops={}; HOST.windowIds={}; HOST.space=vec2(1920,1080); script.SPE__HUD()")
                tag = f'{lang} overlays ×{s}' + (' caméra' if cam is not None else '')
                found += defects(host.ops, tag)
                if png and lang in ('FR', 'DE') and s in (0.8, 1.37):
                    ap.render(host.ops, 1920, 1080, out_dir / f"{lang}_overlays_{s}{'_cam' if cam is not None else ''}.png", bg=(70, 80, 70, 255))
            if cam is not None:
                lua.execute("HOST.sim.focusedCar=nil; HOST.clock=HOST.clock+1/30; script.update(1/30)")
        # Mode édition en jeu : bouton et panneau d'édition (fenêtres spe_edit, spe_editp) au-dessus des overlays.
        if overlays:
            app.toggleEditor()
            for s_ in (0.8, 1.0, 1.37):
                for o in ('spotter', 'engineer', 'strategy'):
                    app.set(o + 'Scale', s_)
                lua.execute("HOST.ops={}; HOST.windowIds={}; HOST.space=vec2(1920,1080); script.SPE__HUD()")
                lua.execute("HOST.ops={}; HOST.windowIds={}; HOST.space=vec2(1920,1080); script.SPE__HUD()")
                found += defects(host.ops, f'{lang} édition ×{s_}')
                if png and lang in ('FR', 'DE') and s_ == 1.0:
                    ap.render(host.ops, 1920, 1080, out_dir / f"{lang}_edition.png", bg=(70, 80, 70, 255))
            app.toggleEditor()
        for o in ('spotter', 'engineer', 'strategy'):
            app.set(o + 'Scale', 0.85)
    # Commandes : même ensemble à toutes les largeurs (une commande perdue en fenêtre étroite est un défaut).
    for (lang, page), by_w in ids_by_page.items():
        for (w, ts), ids in by_w.items():
            ref = by_w[max(k for k in by_w if k[1] == ts)]
            lost = ref - ids
            if lost:
                found.append(f'{lang} {page} {w}×{ts}: commandes absentes {sorted(lost)[:4]}')
    seen = set()
    uniq = [d for d in found if not (d in seen or seen.add(d))]
    return uniq, list(dict.fromkeys(cuts))


def main():
    out_dir = Path(sys.argv[1]) if len(sys.argv) > 1 and not sys.argv[1].startswith('--') else Path(tempfile.gettempdir()) / 'SpotterEngineer_banc'
    png = '--png' in sys.argv
    widths = [int(v) for v in arg('--largeurs', ','.join(map(str, WIDTHS))).split(',')]
    heights = [int(v) for v in arg('--hauteurs', ','.join(map(str, HEIGHTS))).split(',')]
    scales = [float(v) for v in arg('--textes', ','.join(map(str, TEXT_SCALES))).split(',')]
    wanted = arg('--langues', '')
    uniq, cut_list = bench(wanted.split(',') if wanted else None, widths, heights, scales, png, out_dir)
    for d in uniq[:int(arg('--max', '400'))]:
        print(d)
    if '--coupes' in sys.argv:
        for d in cut_list:
            print(d)
    print(f'{len(cut_list)} texte(s) coupé(s) par « … » (compté, pas un défaut)')
    for kind, (size, tag, s) in sorted(smallest.items()):
        print(f'plus petite police ({kind}) : {size:g} px, {tag} « {s} »')
    print(f'{len(uniq)} défaut(s)' + (f', images dans {out_dir}' if png else ''))
    return 1 if uniq else 0


if __name__ == '__main__':
    sys.exit(main())
