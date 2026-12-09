"""Tailoring meshes in the same bind space and units as the hm08 rig."""

import numpy as np
from PIL import Image

WARDROBE = {
    "sari": ([102, 100, 71], None),
    "joko": ([115, 85, 67], 2.75),
    "wati": ([113, 64, 82], 2.9),
    "budi": ([59, 64, 79], 3.90),
    "dewi": ([120, 110, 79], 2.60),
    "agus": ([99, 70, 89], 3.92),
}


def cloth(rgb, weave=1.0, seed=9):
    y, x = np.mgrid[:256, :512]
    grain = np.random.default_rng(seed).normal(0, 0.026, x.shape)
    value = (
        1
        + grain
        + 0.055 * weave * np.sin(x * 2) * np.cos(y * 1.55)
        + 0.023 * np.sin(x * 0.11 + y * 0.07)
    )
    return Image.fromarray((value[..., None] * rgb).clip(0, 255).astype("uint8"))


def surface(asset, name, points, joints, material):
    rows, cols = points.shape[:2]
    u, v = np.meshgrid(np.linspace(0, 1, cols), np.linspace(0, 1, rows))
    coords = np.stack((u, v), -1).reshape(-1, 2)
    k = np.arange((rows - 1) * cols).reshape(rows - 1, cols)[:, :-1].ravel()
    f = np.vstack(
        [np.stack((k, k + 1, k + cols), -1), np.stack((k + cols, k + 1, k + cols + 1), -1)]
    )
    flat = points.reshape(-1, 3)
    if joints.ndim == 1:
        joints = np.tile(joints, (len(flat), 1))
    asset.mesh(name, flat, coords, np.stack((f, f), -1), joints, material)


def rings(profile, steps=128):
    a = np.linspace(-np.pi, np.pi, steps)
    return np.array(
        [
            np.stack((x + rx * np.sin(a), np.full_like(a, y), z + rz * np.cos(a)), -1)
            for y, rx, rz, x, z in profile
        ]
    )


def headwear(asset, name, portrait, register, bones):
    joint = np.eye(len(bones))[bones.index("head")]
    a, p = np.meshgrid(np.linspace(-np.pi, np.pi, 145), np.linspace(0, 1, 58))
    female = name in ("sari", "wati", "dewi")
    # Hairline recedes at the temples, rises back above the ear, then falls to the nape.
    edge = np.interp(
        np.abs(a),
        [0, 0.45, 0.79, 1.02, 1.17, 1.37, 1.62, 1.96, 2.43, np.pi],
        [1.03, 1.08, 1.17, 1.33, 1.75, 1.56, 1.57, 1.82, 2.11, 2.28],
    )
    phi = p * edge
    flow = a + (0.07 if female else 0.23) * np.sin(3 * phi + a) + 0.11 * phi
    coil = np.sin(flow * (35 if female else 19) + np.sin(4 * flow + phi * 4)) * np.sin(p * np.pi)
    rad = (0.016 if female else 0.041) * coil
    x = (0.86 + rad) * np.sin(phi) * np.sin(a)
    y = 7.47 + (1.23 + rad) * np.cos(phi)
    z = 0.58 + (1.10 + rad) * np.sin(phi) * np.cos(a)
    if not female:
        y += 0.05 * np.maximum(0, np.cos(phi))
    xyz = np.stack((x, y, z), -1)
    # Put swept, individually shaded fibres around the entire crown.
    iy, ix = np.mgrid[:384, :960]
    az = ix / 959 * 2 * np.pi - np.pi
    t = iy / 383
    line = az + (0.12 if female else 0.35) * np.sin(3 * t + az) + 0.22 * t
    fleck = np.random.default_rng(22).normal(0, 2.2, az.shape)
    value = (
        (28 if female else 35)
        + 4 * np.sin(line * 37 + 2 * np.sin(t * 7))
        + 5 * np.sin(196 * line + t * 16)
        + fleck
    )
    if name in ("joko", "sari", "agus"):
        value += 11 * (np.sin(line * 181 + 2.4 * t) > 0.96)
    texture = Image.fromarray((value[..., None] * [1.05, 1, 0.91]).clip(0, 255).astype("uint8"))
    hair = asset.material("Rambut " + name, texture, 0.77)
    if name == "joko":
        surface(asset, "Rambut", xyz, joint, hair)
        from hair_cards import add_locks

        add_locks(asset, xyz.transpose(1, 0, 2), joint, name)
    if female:
        profile = []
        for t in np.linspace(0, np.pi, 27):
            profile.append(
                (
                    7.12 + 0.38 * np.cos(t),
                    max(0.014, 0.41 * np.sin(t)),
                    max(0.014, 0.36 * np.sin(t)),
                    0,
                    -0.36,
                )
            )
        bun = rings(profile, 84)
        angle = np.linspace(-np.pi, np.pi, 84)[None, :]
        height = np.linspace(0, np.pi, len(bun))[:, None]
        wrap = np.sin(9 * angle + 4.4 * height + 0.8 * np.sin(3 * angle))
        width, drop, offset = {
            "sari": (0.87, -0.16, -0.08),
            "wati": (1.19, -0.03, 0.05),
            "dewi": (1.01, 0.08, -0.02),
        }[name]
        bun[..., 0] *= width * (1 + 0.065 * wrap)
        bun[..., 0] += offset
        bun[..., 1] += drop + 0.031 * wrap * np.sin(height)
        bun[..., 2] -= 0.11 + 0.022 * wrap
        surface(asset, "Sanggul", bun, joint, hair)
    if name == "sari":
        y, x = np.mgrid[:512, :1024]
        plait = np.sin(0.68 * x + 0.93 * y) * np.sin(0.68 * x - 0.93 * y)
        shade = (
            1
            + 0.16 * plait
            + 0.079 * np.cos(y * 0.46)
            + np.random.default_rng(43).normal(0, 0.046, x.shape)
        )
        # Sample straw colours and the fine diagonal fibres from the lit brim.
        # Fold the swatch edges before repeating it around the radial weave.
        ref = np.asarray(portrait.convert("RGB").resize((480, 480)), dtype=float)
        straw = ref[46 + abs(y % 14 - 7), 193 + abs(x % 38 - 19)]
        # The upper and lower faces use the same straw. The underside exposes
        # darker ribs, while the top has faded in the sun.
        straw_tone = np.median(straw, axis=(0, 1)) * [0.91, 0.89, 0.85]
        underside = np.clip((y / 511 - 0.58) * 8, 0, 1)
        shade *= 1 - 0.22 * underside
        straw_detail = (straw.mean(-1) / max(1, straw.mean())).clip(0.72, 1.28)
        mat = asset.material(
            "Anyaman bambu",
            Image.fromarray(
                (shade[..., None] * straw_tone * straw_detail[..., None])
                .clip(0, 255)
                .astype("uint8")
            ),
            0.93,
        )
        profile = [
            (8.99, 0.04, 0.04, 0, 0.51),
            (8.90, 0.43, 0.43, 0, 0.52),
            (8.65, 1.18, 1.18, 0, 0.53),
            (8.24, 2.06, 2.02, 0, 0.54),
            (8.19, 2.18, 2.14, 0, 0.54),
            (8.15, 2.18, 2.14, 0, 0.54),
            (8.19, 2.04, 2.02, 0, 0.54),
            (8.67, 0.85, 0.85, 0, 0.54),
        ]
        hat = rings(profile)
        hat[..., 1] += 0.17 * hat[..., 0] + 0.11 * (hat[..., 2] - 0.53) - 0.37
        rad = np.hypot(hat[..., 0], hat[..., 2] - 0.53)
        hat[..., 1] += 0.48 * np.exp(-(rad**2) * 0.78) + 0.12 * (rad / 2.18) ** 4
        hat[..., 1] += (
            0.036 * (rad / 2.18) ** 3 * np.sin(3 * np.linspace(-np.pi, np.pi, hat.shape[1]))
        )
        from scipy.interpolate import PchipInterpolator

        spun = PchipInterpolator(np.arange(len(hat)), hat, axis=0)(np.linspace(0, len(hat) - 1, 29))
        surface(asset, "Caping anyaman", spun, joint, mat)
        # The stiff woven hoop and radial bamboo battens are visible from below.
        rim = hat[4]
        y0 = np.array([0.0, 1.0, 0.0])
        for rib_i in range(20):
            k = rib_i * (len(rim) - 1) // 20
            tip = rim[k]
            start = hat[-1, k]
            u = np.linspace(0, 1, 10)
            line = start + (tip - start) * u[:, None] - 0.014 * y0
            across = np.cross(tip - start, y0)
            across *= 0.015 / np.linalg.norm(across)
            surface(
                asset,
                "Rusuk caping",
                np.stack((line - across, line - 0.014 * y0, line + across), axis=1),
                joint,
                mat,
            )
    if name == "joko":
        # Sew a soft crown onto a separate curved bill. Seams create small dips in
        # the actual silhouette, with the faded twill sampled from Joko's own cap.
        photo = np.asarray(portrait.convert("RGB").resize((480, 480)))
        yy, xx = np.mgrid[:480, :960]
        patch = photo[35 + abs(yy % 22 - 11), 223 + abs(xx % 76 - 38)].astype(float)
        mean = patch.mean((0, 1))
        twill = (patch / np.maximum(1, mean)) ** 0.72 * np.array([93, 77, 70])
        tu = xx / 959.0
        tv = yy / 479.0
        seam = np.exp(-((np.sin(6 * np.pi * tu) / 0.081) ** 2))
        stitch = np.exp(-(((tv - 0.81) / 0.010) ** 2)) * (0.35 + 0.65 * (np.cos(xx * 0.31) > 0.0))
        twill *= (1 - 0.12 * seam + 0.20 * stitch)[:, :, None]
        fabric = asset.material(
            "Twill usang Joko", Image.fromarray(twill.clip(0, 255).astype("uint8")), 0.95
        )
        az, t = np.meshgrid(np.linspace(-np.pi, np.pi, 153), np.linspace(0.01, 1, 46))
        width = np.sin(t * 1.48) ** 0.71 * (1 + 0.055 * np.sin(np.pi * t))
        seam_depth = 0.028 * np.exp(-((np.sin(3 * az) / 0.091) ** 2)) * np.sin(np.pi * t)
        wave = 0.018 * np.sin(17 * az + 11 * t) * t**2
        crown = np.stack(
            (
                (1.01 * width - seam_depth + wave) * np.sin(az) - 0.062 * (1.0 - t),
                8.76 - 0.87 * t**1.44 - 0.055 * np.sin(az) * t,
                0.52 + (1.16 * width - seam_depth + wave) * np.cos(az),
            ),
            axis=-1,
        )
        surface(asset, "Mahkota pet enam panel", crown, joint, fabric)
        a, t = np.meshgrid(np.linspace(-1.38, 1.38, 91), np.linspace(0, 1, 15))
        xyz = np.stack(
            (
                (0.94 + 0.235 * t) * np.sin(a),
                7.91 - 0.205 * t + 0.10 * np.sin(a) ** 2 - 0.055 * np.sin(a),
                0.57 + (1.15 + 0.56 * t * np.cos(a)) * np.cos(a),
            ),
            axis=-1,
        )
        surface(asset, "Klep topi berlapis", xyz, joint, fabric)
        surface(
            asset,
            "Tepi klep",
            np.stack((xyz[-1], xyz[-1] - np.array([0, 0.036, 0]))),
            joint,
            fabric,
        )


def tailor(asset, name, v, uv, tri, weights, bones, swatch):
    if name == "agus":
        outer = v.copy()
        outer[:, 1] += 0.21 * np.clip((v[:, 1] - 3.32) / 1.22, 0, 1)
        radial = outer[:, [0, 2]] - np.array([0, 0.20])
        radial /= np.maximum(np.linalg.norm(radial, axis=1, keepdims=True), 0.01)
        outer[:, 0] += radial[:, 0] * 0.115
        outer[:, 2] += radial[:, 1] * 0.12
        material = asset.material("Rompi kanvas", cloth([157, 129, 95], 1.4), 0.92)
        pp = []
        tt = []
        ww = []
        ff = []
        for face in tri:
            poly = [(outer[vi], uv[ti], weights[vi]) for vi, ti in face]

            # The armhole sweeps across the shoulder, the two front edges taper to a V.
            def keep_arm(q):
                x, y, z = q[0]
                return 1.75 - 0.37 * np.exp(-(((y - 3.85) / 0.85) ** 2)) - abs(x)

            def keep_front(q):
                x, y, z = q[0]
                return max(abs(x) - (0.26 + 0.12 * np.clip(y, 0, 5)), 0.29 - z)

            for field in (keep_arm, keep_front):
                out = []
                for j, a in enumerate(poly):
                    b = poly[(j + 1) % len(poly)]
                    fa, fb = field(a), field(b)
                    if fa >= 0:
                        out.append(a)
                    if (fa >= 0) != (fb >= 0):
                        t = fa / (fa - fb)
                        out.append(tuple(v1 + (v2 - v1) * t for v1, v2 in zip(a, b, strict=True)))
                poly = out
            base = len(pp)
            for pos, tc, skin in poly:
                pp.append(pos)
                tt.append(tc)
                ww.append(skin)
            for k in range(1, len(poly) - 1):
                ff.append((base, base + k, base + k + 1))
        # Clipping emits independent corners. Weld shared positions before
        # computing normals, keeping UV seams independent.
        vertices, anchors, remap = np.unique(
            np.round(pp, 6), axis=0, return_index=True, return_inverse=True
        )
        faces = np.array(ff)
        asset.mesh(
            "Rompi",
            vertices,
            np.array(tt),
            np.stack((remap[faces], faces), -1),
            np.array(ww)[anchors],
            material,
        )
    if name == "wati":
        profile = [
            (1.58, 1.44, 0.99, 0, 0.18),
            (1.39, 1.51, 1.01, 0, 0.18),
            (0.35, 1.66, 1.05, 0, 0.20),
            (-0.79, 1.69, 1.06, 0, 0.18),
            (-1.78, 1.71, 1.05, 0, 0.17),
            (-2.34, 1.72, 1.07, 0, 0.17),
        ]
        apron = rings(profile, 84)
        a = np.linspace(-np.pi, np.pi, 84)
        apron[..., 2] += 0.055 * np.sin(13 * a)
        mat = asset.material("Celemek plum", cloth([102, 56, 64], 2), 0.93)
        surface(asset, "Celemek kerja", apron, np.eye(len(bones))[bones.index("hips")], mat)
    if name == "joko":
        mat = asset.material("Karet sepatu ladang", cloth([64, 63, 50], 0.25), 0.59)
        for side, sign in [("L", 1), ("R", -1)]:
            x = sign * 2.06
            boot = rings(
                [
                    (-4.67, 0.57, 0.61, x, 0.08),
                    (-4.76, 0.58, 0.62, x, 0.08),
                    (-5.25, 0.55, 0.59, x, 0.06),
                    (-6.08, 0.49, 0.53, x, 0.02),
                    (-7.33, 0.43, 0.46, x, 0.06),
                    (-7.68, 0.44, 0.57, x, 0.20),
                ],
                56,
            )
            boot[..., 0] += sign * (-0.19 * (boot[..., 1] + 6.05))
            surface(
                asset,
                "Laras sepatu " + side,
                boot,
                np.eye(len(bones))[bones.index("shin" + side)],
                mat,
            )


def folds(vertices, triangles, resident):
    """Give hanging shirts small directional folds at elbows, waist and placket."""
    ids = np.unique(triangles[:, :, 0])
    x, y, z = vertices[ids].T
    front = np.clip((z - 0.49) / 0.56, 0, 1)
    waist = np.exp(-(((y - 1.20) / 1.29) ** 2))
    tension, phase = {
        "sari": (0.84, 0.6),
        "dewi": (0.73, 1.7),
        "joko": (1.07, 2.9),
        "wati": (0.67, -0.5),
        "budi": (0.94, 2.2),
        "agus": (1.12, 0.1),
    }[resident]
    gather = np.sin(y * 7.3 * tension + x * 2.5 + phase + 0.9 * np.sin(x * 4.1))
    pleat = np.exp(-(((abs(x) - 0.78) / 0.65) ** 2)) * np.sin(8.5 * x + 0.28 * y)
    sleeve = np.clip((abs(x) - 1.48) / 0.60, 0, 1) * np.exp(-(((y - 3.6) / 1.42) ** 2))
    wrinkling = waist * 0.058 * gather + 0.025 * pleat + 0.058 * sleeve * np.cos(9 * y + 2 * x)
    vertices[ids, 2] += front * wrinkling
    vertices[ids, 0] += np.sign(x) * sleeve * (0.027 * np.sin(y * 8.2 - x))
    # Compression radiates diagonally from the armpit and the tucked side seam.
    line = y - (4.43 - 0.92 * (1.74 - abs(x))) + 0.09 * np.sin(x * 2 + phase)
    folds = 0.067 * np.exp(-((line / 0.16) ** 2)) - 0.035 * np.exp(-(((line - 0.20) / 0.14) ** 2))
    folds *= np.exp(-(((abs(x) - 1.19) / 0.58) ** 2))
    back = np.clip((0.16 - z) / 0.54, 0, 1)
    vertices[ids, 2] += folds * (front - back) - 0.063 * back * waist * gather


def button_band(asset, vertices, faces, weights, color):
    """Follow the actual shirt front; retain interpolated skin weights along the placket."""
    index = faces[:, :, 0]
    tri = vertices[index]
    a, b, c = tri.transpose(1, 0, 2)
    u, v = b[:, :2] - a[:, :2], c[:, :2] - a[:, :2]
    det = u[:, 0] * v[:, 1] - u[:, 1] * v[:, 0]
    valid = np.abs(det) > 1.0e-8
    det = np.where(valid, det, 1)

    def front(x, y, offset):
        d = np.array([x, y]) - a[:, :2]
        p = (d[:, 0] * v[:, 1] - d[:, 1] * v[:, 0]) / det
        q = (u[:, 0] * d[:, 1] - u[:, 1] * d[:, 0]) / det
        z = a[:, 2] + p * (b[:, 2] - a[:, 2]) + q * (c[:, 2] - a[:, 2])
        hit = valid & (p >= -1e-5) & (q >= -1e-5) & (p + q <= 1.00001)
        # The band terminates at the open collar.
        if not hit.any():
            return None
        k = np.argmax(np.where(hit, z, -np.inf))
        return [x, y, z[k] + offset], np.array([1 - p[k] - q[k], p[k], q[k]]) @ weights[index[k]]

    fabric = np.asarray(cloth(np.array(color) * 0.94), dtype=float)
    fabric[:, [22, 24, -24, -22]] *= 1.27
    mat = asset.material(
        "Jahitan belahan", Image.fromarray(fabric.clip(0, 255).astype("uint8")), 0.91
    )
    band, skin = [], []
    for y in np.linspace(0.16, 4.48, 35):
        row = [
            front(x, y, lift)
            for x, lift in [(-0.096, 0.017), (-0.069, 0.028), (0.061, 0.033), (0.084, 0.018)]
        ]
        if all(row):
            band.append([v[0] for v in row])
            skin.extend(v[1] for v in row)
    if len(band) > 1:
        surface(asset, "Belahan_kancing", np.array(band), np.array(skin), mat)
    yy, xx = np.mgrid[-1:1:96j, -1:1:96j]
    holes = sum(
        np.exp(-(((xx - x) / 0.09) ** 2 + ((yy - y) / 0.12) ** 2))
        for x in [-0.19, 0.19]
        for y in [-0.22, 0.22]
    )
    thread = np.exp(-((xx / 0.075) ** 2)) * np.exp(-((yy / 0.32) ** 4))
    tone = 1 - 0.70 * holes + 0.22 * thread
    mat = asset.material(
        "Kancing",
        Image.fromarray(
            (tone[..., None] * (np.array(color) * 0.66 + 14)).clip(0, 255).astype("uint8")
        ),
        0.65,
    )
    for y in np.linspace(0.49, 4.27, 6):
        sample = front(0, y, 0.036)
        if sample is None:
            continue
        at, w = sample
        angles = np.linspace(0, 2 * np.pi, 21)
        disk = np.array(
            [
                at + np.stack((r * np.cos(angles), r * np.sin(angles), np.full_like(angles, z)), -1)
                for r, z in [(0.052, 0), (0.052, 0.012), (0.044, 0.021), (0.002, 0.020)]
            ]
        )
        surface(asset, "Kancing_kemeja", disk, w, mat)


def refine_panels(position, uv, triangles, influence):
    """Split cloth triangles while preserving sewn seams, independent UVs and skin weights."""
    pos_faces = triangles[:, :, 0]
    uv_faces = triangles[:, :, 1]

    def topology(faces):
        pairs = np.stack((faces, np.roll(faces, -1, axis=1)), axis=-1).reshape(-1, 2)
        edges, inverse, count = np.unique(
            np.sort(pairs, axis=1), axis=0, return_inverse=True, return_counts=True
        )
        return edges, inverse.reshape(-1, 3), count

    pe, mid, count = topology(pos_faces)
    te, tm, _ = topology(uv_faces)
    # Two thirds of an edge midpoint plus its adjacent face centroids forms a
    # slight rounding. Leave the outline of a pocket, cuff or collar unchanged.
    centres = position[pos_faces].mean(axis=1)
    adjacent = np.zeros((len(pe), 3))
    np.add.at(adjacent, mid.ravel(), np.repeat(centres, 3, axis=0))
    # Move interior control vertices as well as edge midpoints. Without this
    # step the original low-resolution shoulder shows through every subdivision.
    valence = np.bincount(pe.ravel(), minlength=len(position))
    adjacent_pos = np.zeros_like(position)
    np.add.at(adjacent_pos, pe[:, 0], position[pe[:, 1]])
    np.add.at(adjacent_pos, pe[:, 1], position[pe[:, 0]])
    interior = valence > 2
    interior[pe[count == 1].ravel()] = False
    rounded = position.copy()
    rounded[interior] = (
        0.64 * position[interior] + 0.36 * adjacent_pos[interior] / valence[interior, None]
    )
    middle = position[pe].mean(axis=1)
    both = count == 2
    middle[both] = middle[both] * 0.70 + adjacent[both] * 0.15

    def split(faces, mids, base):
        a, b, c = faces.T
        e, f, g = (mids + base).T
        return np.concatenate(
            [np.stack(triple, axis=1) for triple in [(a, e, g), (e, b, f), (g, f, c), (e, f, g)]]
        )

    return (
        np.vstack((rounded, middle)),
        np.vstack((uv, uv[te].mean(axis=1))),
        np.stack((split(pos_faces, mid, len(position)), split(uv_faces, tm, len(uv))), axis=-1),
        np.vstack((influence, influence[pe].mean(axis=1))),
    )


def seat_knit(body, garment, faces):
    """Fit the garment over the body at its neckline without erasing exposed neck skin."""
    from scipy.spatial import cKDTree

    tris = garment[faces[:, :, 0]]
    centres = tris.mean(axis=1)
    lookup = cKDTree(centres[:, :2])
    ids = np.flatnonzero((body[:, 1] > 3.75) & (body[:, 1] < 6.05) & (np.abs(body[:, 0]) < 2.05))
    for idx in ids:
        x, y, z = body[idx]
        direction = 1.0 if z > 0.28 else -1.0
        candidates = lookup.query_ball_point((x, y), 0.63)
        cover = []
        for j in candidates:
            v = tris[j]
            if (v[:, 2].mean() - 0.28) * direction <= 0.0:
                continue
            A = (v[1:, :2] - v[0, :2]).T
            if abs(np.linalg.det(A)) < 1.0e-6:
                continue
            uv = np.linalg.solve(A, [x - v[0, 0], y - v[0, 1]])
            w = np.array([1.0 - uv.sum(), *uv])
            if w.min() < -0.025:
                continue
            cloth = w @ v[:, 2]
            if abs(cloth - z) < 0.80:
                cover.append(direction * cloth)
        if cover:
            body[idx, 2] = direction * min(direction * z, max(cover) - 0.115)
