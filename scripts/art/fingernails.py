"""Fit unpolished nail plates onto the dorsal skin triangles in hm08 bind space."""

import numpy as np
from PIL import Image


def add_nails(asset, body, faces, centers, bones, tone):
    y, x = np.mgrid[-1:1:96j, -1:1:96j]
    keratin = np.array(tone) * [1.09, 0.99, 0.97] + [12, 7, 7]
    rim = np.clip((y - 0.66 - 0.15 * x**2) * 5, 0, 1)
    bed = keratin + rim[..., None] * [24, 23, 19] + (1.2 * np.sin(x * 53))[..., None]
    material = asset.material(
        "Keratin alami", Image.fromarray(bed.clip(0, 255).astype("uint8")), 0.56
    )
    points, coords, triangles, weights = [], [], [], []
    skin = body[faces]
    centroids = skin.mean(axis=1)
    angle = np.arange(32) * (2 * np.pi / 32)
    for side, sign in [("L", 1), ("R", -1)]:
        for digit in range(1, 6):
            key = f"{side.lower()}-finger-{digit}-"
            start, end = centers[key + "3"], centers[key + "4"]
            axis = end - start
            length = np.linalg.norm(axis)
            axis /= length
            outward = np.array([sign, 0.50, 0.50]) if digit > 1 else np.array([0.0, 1.0, 0.48])
            normal = outward - axis * np.dot(outward, axis)
            normal /= np.linalg.norm(normal)
            across = np.cross(axis, normal)
            origin = start + axis * (0.63 * length)
            local = skin[np.linalg.norm(centroids - origin, axis=1) < 0.39] - origin
            frame = local @ np.stack((across, axis, normal), axis=1)
            a, b, c = frame.transpose(1, 0, 2)
            u, v = b[:, :2] - a[:, :2], c[:, :2] - a[:, :2]
            det = u[:, 0] * v[:, 1] - u[:, 1] * v[:, 0]
            valid = np.abs(det) > 1e-9
            det = np.where(valid, det, 1)
            base = len(points)
            weight = np.eye(len(bones))[bones.index(f"f{digit}3{side}")]
            width = (0.064, 0.055, 0.061, 0.056, 0.046)[digit - 1]
            for row in range(5):
                for j, theta in enumerate(angle):
                    s, t = row / 4 * np.cos(theta), row / 4 * np.sin(theta)
                    xy = np.array([s * width, t * length * 0.275])
                    d = xy - a[:, :2]
                    p = (d[:, 0] * v[:, 1] - d[:, 1] * v[:, 0]) / det
                    q = (u[:, 0] * d[:, 1] - u[:, 1] * d[:, 0]) / det
                    hit = valid & (p >= -1e-6) & (q >= -1e-6) & (p + q <= 1.00001)
                    distances = a[:, 2] + p * (b[:, 2] - a[:, 2]) + q * (c[:, 2] - a[:, 2])
                    # Ignore neighbouring digits on the same projection ray.
                    hit &= (distances > 0) & (distances < 0.16)
                    h = distances[hit].max() if hit.any() else 0.055
                    points.append(origin + across * xy[0] + axis * xy[1] + normal * (h + 0.004))
                    coords.append([0.5 + 0.5 * s, 0.5 + 0.5 * t])
                    weights.append(weight)
                    if row:
                        k = base + row * 32 + j
                        nxt = base + row * 32 + (j + 1) % 32
                        triangles.extend(((k - 32, k, nxt), (k - 32, nxt, nxt - 32)))
    indices = np.array(triangles)
    asset.mesh(
        "Kuku_tangan",
        np.array(points),
        np.array(coords),
        np.stack((indices, indices), -1),
        np.array(weights),
        material,
    )
