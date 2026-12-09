"""Tapered locks following the fitted skull, including the temple silhouette."""

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import map_coordinates

# Seed, part direction, curl, lift, fraction of silver strands.
GROOM = {
    "sari": (531, -0.19, 0.09, 0.023, 0.12),
    "joko": (144, 0.11, 0.08, 0.014, 0.23),
    "wati": (793, -0.30, 0.14, 0.037, 0.08),
    "budi": (269, 0.43, 0.21, 0.052, 0.012),
    "dewi": (415, 0.20, 0.065, 0.020, 0.015),
    "agus": (347, -0.21, 0.36, 0.061, 0.14),
}


def strand_sheet(seed, silver):
    rng = np.random.default_rng(seed)
    sheet = Image.new("RGBA", (512, 512))
    draw = ImageDraw.Draw(sheet)
    for section in range(4):
        for _ in range(86):
            x = rng.uniform(0.06, 0.94)
            length = rng.uniform(0.73, 1.0)
            curl = rng.uniform(-0.08, 0.08)
            taper = rng.uniform(-0.10, 0.10)
            tone = rng.uniform(20, 55) + (rng.uniform(25, 52) if rng.random() < silver else 0)
            for k in range(20):
                u = np.linspace(k / 20, (k + 1) / 20, 3)
                s = x + 0.07 * np.sin(u * 4.8 + x * 2.4) + curl * u * u + taper * u**3
                xy = list(
                    zip(
                        (section + np.clip(s, 0.003, 0.997)) * 128,
                        2 + u * length * 505,
                        strict=True,
                    )
                )
                shine = 0.73 + 0.34 * np.exp(-(((k / 20 - 0.45) / 0.19) ** 2))
                rgb = tuple(int(i * tone * shine) for i in (1.03, 0.98, 0.95))
                draw.line(xy, fill=(*rgb, 245), width=2 if k < 15 else 1)
    return sheet


def add_locks(asset, cap, head_weight, name):
    seed, sweep, curl, loft, silver = GROOM[name.lower().split()[0]]
    rng = np.random.default_rng(seed)
    count = len(cap) - 1
    points = []
    uv = []
    faces = []

    def sample(a, t):
        a = (a + np.pi) % (2 * np.pi)
        coords = np.stack((a * count / (2 * np.pi), np.clip(t, 0, 1) * (cap.shape[1] - 1)))
        return np.stack([map_coordinates(cap[:, :, k], coords, order=1) for k in range(3)], axis=1)

    for i in range(840):
        az = rng.uniform(-np.pi, np.pi)
        start = rng.uniform(0.05, 0.89)
        span = rng.uniform(0.16, 0.39)
        if i < 140:
            start = rng.uniform(0.65, 0.83)
            span = 1.0 - start + rng.uniform(0.005, 0.024)
        u = np.linspace(0, 1, 11)
        twist = curl * np.cos(az + 0.35) * np.sin(u * np.pi)
        a = az + sweep * u + twist + curl * 0.24 * np.sin(6 * u + az) * u
        t = start + span * u
        mid = sample(a, t)
        n = mid - np.array([0, 7.52, 0.53])
        n /= np.maximum(0.01, np.linalg.norm(n, axis=1, keepdims=True))
        ends = t > 1
        if ends.any():
            mid[ends] += (
                ((t[ends] - 1) * 1.32)[:, None]
                * (mid[-2] - mid[-5])
                / max(0.01, np.linalg.norm(mid[-2] - mid[-5]))
            )
        lift = (0.008 + rng.uniform(0.006, loft) * np.sin(np.pi * u) + 0.009 * u) * n.T
        mid += lift.T
        tangent = np.gradient(mid, axis=0)
        width = np.cross(n, tangent)
        width /= np.maximum(0.0001, np.linalg.norm(width, axis=1, keepdims=True))
        width *= (rng.uniform(0.010, 0.029) * (0.65 + 0.6 * np.sin(u * np.pi)) * (1 - 0.68 * u**4))[
            :, None
        ]
        base = len(points)
        strip = rng.integers(0, 4)
        for j in range(len(u)):
            for side in [-1, 1]:
                points.append(mid[j] + width[j] * side)
                uv.append([(strip + (0.005 if side < 0 else 0.995)) / 4, u[j]])
            if j:
                k = base + 2 * j
                faces.extend(((k - 2, k - 1, k), (k, k - 1, k + 1)))
    f = np.array(faces)
    mat = asset.material("Lapisan helai " + name, strand_sheet(seed, silver), 0.68, alpha=True)
    asset.mesh(
        "Ikal_" + name,
        np.array(points),
        np.array(uv),
        np.stack((f, f), -1),
        np.tile(head_weight, (len(points), 1)),
        mat,
    )
