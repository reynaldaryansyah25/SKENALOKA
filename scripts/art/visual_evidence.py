"""Susun bukti berdampingan dari viewport dan acuan proyek, tanpa retouch."""

import argparse
import shutil
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont, ImageOps

cli = argparse.ArgumentParser(description=__doc__)
cli.add_argument("stills", type=Path)
cli.add_argument("ui", type=Path)
cli.add_argument("output", type=Path)
args = cli.parse_args()
root = Path(__file__).resolve().parents[2]
stills = args.stills
output = args.output
output.mkdir(parents=True, exist_ok=True)
raw = output / "viewport"
raw.mkdir(exist_ok=True)
names = ["sari", "joko", "wati", "budi", "dewi", "agus"]
states = ["pagi", "siang", "sore", "malam"]


def font(size):
    return ImageFont.truetype("C:/Windows/Fonts/segoeui.ttf", size)


def paste(canvas, path, size, xy, square=False):
    im = Image.open(path).convert("RGB")
    if square:
        im = ImageOps.fit(im, size)
    else:
        im.thumbnail(size)
        xy = (xy[0] + (size[0] - im.width) // 2, xy[1] + (size[1] - im.height) // 2)
    canvas.paste(im, xy)


def label(canvas, xy, s, size=19):
    ImageDraw.Draw(canvas).text(xy, s, fill="#efe8d4", font=font(size))


def compare(
    filename, rows, halfwidth, height, headings=("Acuan proyek", "Godot · viewport aplikasi")
):
    w = halfwidth
    line = height + 38
    canvas = Image.new("RGB", (w * 2 + 24, len(rows) * line + 45), "#10251e")
    label(canvas, (10, 6), headings[0])
    label(canvas, (w + 18, 6), headings[1])
    for i, (title, ref, shot) in enumerate(rows):
        y = 40 + i * line
        paste(canvas, ref, (w, height), (8, y))
        paste(canvas, shot, (w, height), (w + 16, y))
        label(canvas, (12, y + height + 3), title, 17)
    canvas.save(output / filename, quality=91, optimize=True)


def face_path(kind, name):
    daytime = stills / f"{kind}-pembanding-{name}.png"
    return daytime if daytime.exists() else stills / f"{kind}-{name}.png"


canvas = Image.new("RGB", (1188, 2 * 257 + 42), "#10251e")
label(canvas, (12, 5), "Potret acuan (kiri)   /   Karakter di Godot (kanan)")
for i, n in enumerate(names):
    x = i % 3 * 396
    y = 38 + i // 3 * 257
    paste(canvas, root / "assets/karakter" / n / "potret.webp", (186, 215), (x + 5, y), True)
    paste(canvas, face_path("wajah", n), (192, 215), (x + 196, y), True)
    label(canvas, (x + 7, y + 216), n.title())
canvas.save(output / "enam-wajah.jpg", quality=93)
scene = root / "assets/suasana"
compare(
    "ruas-warung.jpg",
    [
        ("Ketinggian atap · t36 / 09.30", scene / "serong.webp", stills / "atap-pembanding.png"),
        ("Setinggi mata · t36 / 09.30", scene / "jalan.webp", stills / "jalan-pembanding.png"),
    ],
    680,
    370,
)
compare(
    "empat-waktu.jpg",
    [
        (n.title() + " · " + h, scene / (n + ".webp"), stills / (n + ".png"))
        for n, h in zip(states, ["06.30", "12.00", "17.15", "19.30"], strict=True)
    ],
    560,
    309,
)
dashboard = sorted((root / "assets/dashboard").glob("*.png"))
compare(
    "dashboard.jpg",
    [
        (label_, ref, shot)
        for label_, ref, shot in zip(
            ["Project Studio", "Simulation Analytics · cabang A dan B", "Panel Dunia 3D · Budi"],
            dashboard,
            [
                args.ui / "studio-1280.png"
                if (args.ui / "studio-1280.png").exists()
                else stills / "studio.png",
                args.ui / "perbandingan-1280.png",
                stills / "inspektor.png",
            ],
            strict=True,
        )
    ],
    620,
    348,
)
canvas = Image.new("RGB", (1260, 532), "#10251e")
for i, (n, job) in enumerate(
    zip(
        names,
        [
            "Mengangkat bibit",
            "Memeriksa daun",
            "Mengambil kemasan",
            "Menyetel roda",
            "Mencatat persediaan",
            "Memindahkan peti",
        ],
        strict=True,
    )
):
    x = i % 3 * 420
    y = i // 3 * 266
    paste(canvas, stills / ("kerja-" + n + ".png"), (418, 235), (x, y))
    label(canvas, (x + 7, y + 237), n.title() + " · " + job, 18)
canvas.save(output / "enam-pekerjaan.jpg", quality=93)
for f in stills.glob("*.png"):
    shutil.copyfile(f, raw / f.name)
shutil.copyfile(args.ui / "perbandingan-1280.png", raw / "eksperimen.png")
shutil.copyfile(args.ui / "studio-1280.png", raw / "studio.png")

compare(
    "profil-warga.jpg",
    [(n.title(), face_path("wajah", n), face_path("profil", n)) for n in names],
    480,
    248,
    ("Godot · wajah", "Godot · profil"),
)
