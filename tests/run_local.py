"""Exécute les tests LuaJIT hors jeu (tests/regression_*.lua). Seuls les inventaires des voix sont lus sur disque.
Les voix de course expressives (sounds/race) ne sont pas livrées avec l'app : leur inventaire (tests/voice_files.lua)
n'est contrôlé que là où elles sont installées."""
from pathlib import Path
import shutil
import subprocess

APP = Path(__file__).resolve().parents[1]
TESTS = APP / "tests"


def main():
    lua = shutil.which("luajit")
    if not lua:
        raise SystemExit("LuaJIT doit être accessible dans le PATH.")
    for script in sorted(TESTS.glob("regression_*.lua")):
        subprocess.run([lua, str(script)], cwd=APP, check=True)
    inventory = TESTS / "voice_files.lua"
    if not (inventory.is_file() and (APP / "sounds" / "race").is_dir()):
        print("inventaire des voix expressives : non installées, non contrôlé")
        return
    names = (p.relative_to(APP).as_posix() for root in ("sounds/race", "vox")
             for p in (APP / root).rglob("*") if p.is_file())
    subprocess.run([lua, str(inventory)], cwd=APP, check=True,
                   input="\n".join(sorted(names)).encode("utf-8"))


if __name__ == "__main__":
    main()
