"""Assemble a Windows desktop kit from an installed Godot 4.5.1 Standard binary."""

import argparse
import re
import shutil
import subprocess
import tempfile
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--godot", type=Path, required=True, help="Godot Standard GUI .exe (x86_64)"
    )
    parser.add_argument("--output", type=Path, help="Lokasi ZIP untuk build pratinjau")
    args = parser.parse_args()
    exe = args.godot.resolve(strict=True)
    if "console" in exe.stem.lower():
        parser.error("Pilih executable GUI Godot, bukan wrapper console.")
    desktop = ROOT / "apps/desktop"
    command = [str(exe), "--headless", "--path", str(desktop)]
    with tempfile.TemporaryDirectory() as tmp:
        kit = Path(tmp) / "Skenaloka"
        kit.mkdir()
        (kit / "engine").mkdir()
        (kit / "scripts").mkdir()

        subprocess.run([*command, "--import"], check=True)
        subprocess.run(
            [*command, "--export-pack", "Windows Desktop", str(kit / "Skenaloka.pck")],
            check=True,
        )
        subprocess.run(
            [
                *command,
                "--script",
                str(ROOT / "scripts/engine_notices.gd"),
                "--",
                str(kit / "engine/NOTICES.txt"),
            ],
            check=True,
        )
        shutil.copy2(exe, kit / "engine/Godot.exe")
        shutil.copytree(
            ROOT / "backend/src/skenaloka_sim",
            kit / "backend/skenaloka_sim",
            ignore=shutil.ignore_patterns("__pycache__", "*.pyc"),
        )
        shutil.copytree(ROOT / "scenarios/village_food", kit / "scenarios/village_food")
        shutil.copy2(ROOT / "scripts/demo.py", kit / "scripts/demo.py")
        for script in ("launch.py", "smoke_release.gd"):
            shutil.copy2(
                ROOT / "scripts" / script,
                kit / ("scripts" if script.endswith(".gd") else "") / script,
            )
        docs = ROOT / "docs"
        shutil.copytree(docs / "panduan", kit / "docs/panduan")
        (kit / "docs/teknis").mkdir()
        shutil.copy2(docs / "teknis/aset.md", kit / "docs/teknis/aset.md")
        shutil.copytree(
            docs / "evidence/detail-warga-desa", kit / "docs/evidence/detail-warga-desa"
        )
        shutil.copytree(ROOT / "contracts/v1", kit / "contracts/v1")
        (kit / "README.md").write_text(
            "# SKENALOKA Genesis 3D\n\n"
            "Jalankan **Mulai Skenaloka.cmd**, pilih proyek di Project Studio, "
            "lalu tekan **Masuk ke dunia 3D**. Untuk tur bengkel, buka **Lihat Budi.cmd**.\n\n"
            "- [Instalasi dan data lokal](docs/panduan/windows.md)\n"
            "- [Menjelajahi Desa Lembah](docs/panduan/desa.md)\n"
            "- [Studio dan Analytics](docs/panduan/studio-analytics.md)\n"
            "- [Eksperimen dan replay](docs/panduan/eksperimen.md)\n"
            "- [Asal dan lisensi aset](docs/teknis/aset.md)\n",
            encoding="utf-8",
        )
        (kit / "Mulai Skenaloka.cmd").write_text(
            '@echo off\nsetlocal\ncd /d "%~dp0"\n'
            "where py.exe >nul 2>&1\n"
            "if not errorlevel 1 (\n  py -3 launch.py %*\n  goto done\n)\n"
            'python -c "import sys; sys.exit(sys.version_info < (3, 11))" >nul 2>&1\n'
            "if not errorlevel 1 (\n  python launch.py %*\n  goto done\n)\n"
            'for /d %%D in ("%LOCALAPPDATA%\\Programs\\Python\\Python3*") do (\n'
            '  if exist "%%~fD\\python.exe" (\n'
            '    "%%~fD\\python.exe" -c "import sys; sys.exit(sys.version_info < (3, 11))"'
            " >nul 2>&1\n"
            "    if not errorlevel 1 (\n"
            '      set "runtime=%%~fD\\python.exe"\n      goto installed\n    )\n  )\n)\n'
            "echo Skenaloka memerlukan Python 3.11 atau lebih baru.\npause\nexit /b 1\n"
            ':installed\n"%runtime%" launch.py %*\n:done\n'
            'set "status=%errorlevel%"\nif not "%status%"=="0" pause\nexit /b %status%\n'
        )
        (kit / "Lihat Budi.cmd").write_text(
            '@echo off\ncall "%~dp0Mulai Skenaloka.cmd" --lihat-budi\n'
        )
        (kit / "BACA-SAYA.txt").write_text(
            "Windows x64, Python 3.11+ tersedia melalui py atau python.\n"
            "Klik Mulai Skenaloka.cmd untuk Project Studio. Lihat docs/panduan/windows.md.\n"
            "Klik Lihat Budi.cmd untuk tur bengkel. Tekan P untuk mode potret.\n"
        )
        version = re.search(
            r'^config/version="([0-9A-Za-z.-]+)"$',
            (desktop / "project.godot").read_text(),
            re.MULTILINE,
        )
        if version is None:
            raise ValueError("Versi aplikasi di project.godot tidak valid.")
        dest = args.output or ROOT / "dist" / f"Skenaloka-Genesis-3D-{version[1]}-win64.zip"
        dest.parent.mkdir(exist_ok=True)
        with zipfile.ZipFile(dest, "w", zipfile.ZIP_DEFLATED, compresslevel=5) as archive:
            for p in sorted(kit.rglob("*")):
                if p.is_file():
                    archive.write(p, p.relative_to(kit.parent))
        print(dest)


if __name__ == "__main__":
    main()
