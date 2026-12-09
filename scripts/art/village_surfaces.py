"""Sample individual materials from project photography in a rectified UV patch."""

from pathlib import Path

import numpy as np
from PIL import Image, ImageOps
from scipy.ndimage import gaussian_filter, map_coordinates

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "apps/desktop/world/village/materials"


def sample(source, corners, size, width=960):
    image = Image.open(ROOT / source).convert("RGB")
    coords = np.array(corners) * image.width / width
    u, v = np.meshgrid(np.linspace(0, 1, size[0]), np.linspace(0, 1, size[1]))
    # Ruled interpolation retains the foreshortening of the two parallel edges.
    hi = coords[0] * (1 - u[..., None]) + coords[1] * u[..., None]
    lo = coords[3] * (1 - u[..., None]) + coords[2] * u[..., None]
    xy = hi * (1 - v[..., None]) + lo * v[..., None]
    img = np.asarray(image, dtype=float)
    return np.stack(
        [
            map_coordinates(channel, (xy[:, :, 1], xy[:, :, 0]), order=1)
            for channel in img.transpose(2, 0, 1)
        ],
        -1,
    )


def repeat(patch, name, tint, contrast):
    lum = patch.mean(axis=2)
    low = gaussian_filter(lum, max(4.0, min(lum.shape) / 9))
    # Remove broad baked shadows; the sun in Godot supplies the directional light.
    result = (np.array(tint) * (patch / np.maximum(8, patch.mean((0, 1)))) ** 0.68) * (
        1 + contrast * (lum - low)[..., None] / 110
    )
    im = Image.fromarray(result.clip(0, 255).astype("uint8"))
    out = Image.new("RGB", (im.width * 2, im.height * 2))
    for j in range(2):
        for i in range(2):
            tile = ImageOps.mirror(im) if i else im
            out.paste(ImageOps.flip(tile) if j else tile, (i * im.width, j * im.height))
    out.save(OUT / (name + ".webp"), quality=94, method=6)


def main():
    canopy = sample(
        "assets/suasana/serong.webp", [(275, 37), (320, 40), (321, 75), (280, 72)], (180, 180)
    )
    repeat(canopy, "tajuk-bukit", [77, 96, 79], 0.80)
    road = sample(
        "assets/suasana/serong.webp", [(426, 352), (504, 352), (559, 531), (358, 531)], (340, 500)
    )
    repeat(road, "kerikil-jalan", [144, 115, 93], 0.64)
    plaster = sample(
        "assets/suasana/serong.webp", [(796, 250), (834, 248), (832, 306), (791, 310)], (150, 240)
    )
    repeat(plaster, "kapur-terkelupas", [205, 197, 178], 0.93)
    counter = sample(
        "assets/suasana/jalan.webp", [(850, 318), (958, 330), (958, 378), (850, 345)], (420, 140)
    )
    repeat(counter, "papan-warung", [72, 122, 113], 0.88)
    zinc = sample(
        "assets/suasana/serong.webp", [(651, 208), (721, 220), (701, 239), (628, 223)], (280, 152)
    )
    repeat(zinc, "seng-warung", [133, 109, 94], 0.40)
    pose = "assets/karakter/wati/gerak-01.webp"
    for label, c in [
        ("kerupuk", [(452, 127), (475, 125), (475, 166), (451, 167)]),
        ("kacang", [(484, 118), (508, 116), (509, 164), (483, 165)]),
        ("emping", [(463, 43), (487, 41), (488, 87), (459, 88)]),
        ("toples", [(450, 216), (468, 215), (471, 267), (451, 267)]),
        ("anyaman", [(343, 232), (386, 229), (385, 258), (348, 258)]),
    ]:
        a = sample(pose, c, (128, 192), 553)
        Image.fromarray(a.astype("uint8")).save(OUT / (label + "-warung.webp"), quality=95)


if __name__ == "__main__":
    main()
