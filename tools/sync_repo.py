"""Copie de travail git de SpotterEngineer, tenue hors du dossier de l'app (git y écrit à chaque commande : CSP rechargerait
l'app en jeu) : recopie le dossier de l'app dans la copie de travail, fichier par fichier, sans les fichiers ignorés
(.gitignore de l'app), et retire de la copie ce qui n'existe plus dans l'app. Rien n'est écrit dans le dossier de l'app.
Garde-fous (un autre dépôt passé par erreur serait vidé) :
- la cible doit être le dépôt de SpotterEngineer : son manifest.ini porte NAME=SpotterEngineer, ou elle est vide (rien
  d'autre que .git*, premier envoi) ; sinon rien n'est écrit ;
- jamais retirés : .git, tout ce dont le nom commence par .git à la racine (.gitattributes, .github/…) et les fichiers
  propres au dépôt, listés dans .syncrepo-keep à sa racine (un motif par ligne, comme .gitignore ; « dossier/ » garde
  tout un dossier) ;
- --dry-run : dit ce qui serait copié et retiré, sans rien écrire ;
- gardes écrites sans assert (python -O les retirerait).
Fichier renommé à la casse près dans l'app (Readme.md -> README.md) : renommé de même dans la copie avant la copie, jamais
effacé (sous Windows, insensible à la casse, les deux noms sont le même fichier). git avec core.ignorecase ne voit pas ce
renommage : le script dit les deux commandes à passer.
Usage : python tools/sync_repo.py <copie de travail> [--dry-run]
        (par exemple C:/Users/<vous>/Documents/GitHub/SpotterEngineer)
Ensuite, dans la copie : git status, git add -A, git commit, git push."""
from pathlib import Path
import fnmatch
import os
import shutil
import sys

APP = Path(__file__).resolve().parents[1]
NAME = 'SpotterEngineer'
# Ancien nom (jusqu'à Beta 2.0.0) : un dépôt pas encore synchronisé depuis le renommage reste reconnu.
OLD_NAMES = {'SpotterEnginer'}
KEEP_FILE = '.syncrepo-keep'


def patterns_of(path):
    if not path.is_file():
        return []
    lines = (line.strip() for line in path.read_text(encoding='utf-8').splitlines())
    return [line for line in lines if line and not line.startswith('#')]


def matches(rel, patterns):
    parts = rel.split('/')
    for pat in patterns:
        if pat.endswith('/'):
            if pat[:-1] in parts[:-1]:
                return True
        elif fnmatch.fnmatch(parts[-1], pat) or fnmatch.fnmatch(rel, pat):
            return True
    return False


def manifest_name(path):
    """NAME du manifeste (section [ABOUT]), ou None."""
    if not path.is_file():
        return None
    for line in path.read_text(encoding='utf-8', errors='replace').splitlines():
        key, sep, value = line.partition('=')
        if sep and key.strip() == 'NAME':
            return value.strip()
    return None


def git_owned(rel):
    """.git, .gitattributes, .github/… : à git et au dépôt, jamais à l'app (.gitignore, lui, vient de l'app)."""
    return rel.split('/')[0].startswith('.git') and rel != '.gitignore'


def fix_case(repo, rel, dry):
    """Segments de rel écrits avec une autre casse dans repo renommés à la casse voulue (en deux temps : un disque
    insensible à la casse refuse le renommage direct). Renvoie les renommages (ancien, nouveau), chemins relatifs."""
    done = []
    parent = repo
    parts = rel.split('/')
    for i, name in enumerate(parts):
        try:
            entries = os.listdir(parent)
        except OSError:
            break
        if name in entries:
            parent = parent / name
            continue
        twins = [e for e in entries if e.casefold() == name.casefold()]
        if not twins:
            break
        old = twins[0]
        done.append(('/'.join(parts[:i] + [old]), '/'.join(parts[:i + 1])))
        if dry:
            parent = parent / old
            continue
        step = parent / f'{name}.syncrepo-case'
        (parent / old).rename(step)
        step.rename(parent / name)
        parent = parent / name
    return done


def same_file(a, b):
    try:
        return os.path.samefile(a, b)
    except OSError:
        return False


def refuse(why):
    print(f'refusé : {why} ; rien n\'est écrit', file=sys.stderr)
    return 2


def main():
    args = [a for a in sys.argv[1:] if a != '--dry-run']
    dry = '--dry-run' in sys.argv[1:]
    if len(args) != 1:
        print(__doc__)
        return 2
    repo = Path(args[0]).resolve()
    if not (repo / '.git').is_dir():
        return refuse(f'pas une copie de travail git : {repo}')
    if APP in repo.parents or repo == APP:
        return refuse('la copie de travail doit être hors du dossier de l\'app')
    if repo in APP.parents:
        return refuse(f'le dossier de l\'app est dans cette copie de travail : {repo}')
    if manifest_name(APP / 'manifest.ini') != NAME:
        return refuse('manifest.ini de l\'app : NAME inattendu')
    found = manifest_name(repo / 'manifest.ini')
    blank = all(p.name.startswith('.git') for p in repo.iterdir())
    if not (found == NAME or found in OLD_NAMES or blank):
        return refuse(f'{repo} n\'est pas le dépôt de {NAME} (manifest.ini : NAME={found}) et n\'est pas vide')
    ignore = patterns_of(APP / '.gitignore')
    keep = patterns_of(repo / KEEP_FILE)
    wanted = {}
    for p in APP.rglob('*'):
        if p.is_file():
            rel = p.relative_to(APP).as_posix()
            if not matches(rel, ignore) and not git_owned(rel):
                wanted[rel] = p
    copied = removed = 0
    renamed = []
    for rel, src in sorted(wanted.items()):
        for old, new in fix_case(repo, rel, dry):
            if (old, new) not in renamed:
                renamed.append((old, new))
                print(f'  {"renommerait" if dry else "renommé"} à la casse près : {old} -> {new}')
        dst = repo / rel
        if not dst.exists() or dst.read_bytes() != src.read_bytes():
            if dry:
                print('  copierait', rel)
            else:
                dst.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(src, dst)
            copied += 1
    folded = {rel.casefold(): rel for rel in wanted}

    def wanted_twin(rel, p):
        """Même fichier qu'un fichier voulu écrit avec une autre casse (disque insensible à la casse, essai sans
        renommage) : jamais retiré. Sur un disque sensible à la casse, deux fichiers distincts : l'ancien est retiré."""
        twin = folded.get(rel.casefold())
        return twin is not None and same_file(repo / twin, p)

    for p in sorted(repo.rglob('*'), reverse=True):
        rel = p.relative_to(repo).as_posix()
        if git_owned(rel) or rel == KEEP_FILE or matches(rel, keep) or matches(rel + '/', keep):
            continue
        if p.is_file() and rel not in wanted and not matches(rel, ignore) and not wanted_twin(rel, p):
            if dry:
                print('  retirerait', rel)
            else:
                p.unlink()
            removed += 1
        elif p.is_dir() and not dry and not any(p.iterdir()):
            p.rmdir()
    # Un renommage dans un dossier déjà renommé est couvert par celui du dossier.
    for old, new in renamed:
        if not any(old.startswith(top + '/') for _, top in renamed):
            print(f'  git (core.ignorecase) : git rm -r --cached "{old}" puis git add "{new}"')
    print(f'{len(wanted)} fichiers suivis, {copied} {"à copier" if dry else "copiés"}, {removed} {"à retirer" if dry else "retirés"} -> {repo}'
          + (' (essai : rien d\'écrit)' if dry else ''))
    return 0


if __name__ == '__main__':
    sys.dont_write_bytecode = True
    sys.exit(main())
