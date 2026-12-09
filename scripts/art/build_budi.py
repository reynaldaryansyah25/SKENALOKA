"""Bake Budi's rig, tailored workwear and portrait into a self-contained glTF.

Offline authoring only. Input is the CC0 MakeHuman hm08 obj, default weights and
system asset pack. Meshes share the original joint locations in decimetres.
"""

import argparse
import io
import json
import struct
from collections import defaultdict
from pathlib import Path

import numpy as np
from PIL import Image
from portrait_fit import PortraitFit
from scipy.spatial import cKDTree


def read_obj(path):
    points, uvs, groups = [], [], defaultdict(list)
    group = ""
    for line in path.read_text(encoding="utf-8-sig").splitlines():
        t = line.split()
        if not t:
            continue
        if t[0] == "v":
            points.append(list(map(float, t[1:4])))
        elif t[0] == "vt":
            uvs.append([float(t[1]), 1 - float(t[2])])
        elif t[0] == "g":
            group = t[1]
        elif t[0] == "f":
            face = [tuple(int(k) - 1 for k in s.split("/")[:2]) for s in t[1:]]
            for i in range(1, len(face) - 1):
                groups[group].append([face[0], face[i], face[i + 1]])
    return np.array(points), np.array(uvs), {k: np.array(v) for k, v in groups.items()}


def fit(name, base, cache):
    obj, uv, groups = read_obj(cache / (name + ".obj"))
    content = (cache / (name + ".mhclo")).read_text(encoding="utf-8-sig").splitlines()
    offset = next(i for i, s in enumerate(content) if s.startswith("verts ")) + 1
    scale = np.ones(3)
    for s in content[:offset]:
        t = s.split()
        if t and t[0] in ("x_scale", "y_scale", "z_scale"):
            j = "xyz".index(t[0][0])
            scale[j] = abs(base[int(t[1]), j] - base[int(t[2]), j]) / float(t[3])
    fitted = []
    for row in content[offset : offset + len(obj)]:
        a = row.split()
        if len(a) == 1:
            fitted.append(base[int(a[0])])
        else:
            ids = list(map(int, a[:3]))
            fitted.append(
                np.array(list(map(float, a[3:6]))) @ base[ids]
                + np.array(list(map(float, a[6:9]))) * scale
            )
    return np.array(fitted), uv, np.concatenate(list(groups.values()))


def short_sleeves(v, uv, tris, weights, cuff=3.90):
    # Cut every crossing edge on the upper-arm plane and interpolate skin weights and UVs.
    pv, pu, pw = v.tolist(), uv.tolist(), weights.tolist()
    result = []
    for face in tris:
        poly = list(map(tuple, face))
        center = v[face[:, 0]].mean(0)
        if abs(center[0]) > 1.90 and center[1] > 1.1:

            def distance(pair):
                pt = v[pair[0]]
                return pt[1] - cuff - 0.25 * (abs(pt[0]) - 2.5)

            clipped = []
            for j, cur in enumerate(poly):
                prev = poly[j - 1]
                d0, d1 = distance(prev), distance(cur)
                if (d0 < 0) != (d1 < 0):
                    f = d0 / (d0 - d1)
                    pv.append(v[prev[0]] * (1 - f) + v[cur[0]] * f)
                    pu.append(uv[prev[1]] * (1 - f) + uv[cur[1]] * f)
                    pw.append(weights[prev[0]] * (1 - f) + weights[cur[0]] * f)
                    clipped.append((len(pv) - 1, len(pu) - 1))
                if d1 >= 0:
                    clipped.append(cur)
            poly = clipped
        for j in range(1, len(poly) - 1):
            result.append((poly[0], poly[j], poly[j + 1]))
    return np.array(pv), np.array(pu), np.array(result), np.array(pw)


def cotton_atlas(vertices, uvs, faces, original, swatch):
    # Bake buttons, seams and pocket flaps from the reference onto the front panel.
    atlas = np.asarray(original.convert("RGB"), dtype=float).copy()
    size = atlas.shape[0]
    reference = np.asarray(swatch.convert("RGB").resize((400, 1344)))
    for tri in faces:
        xyz = vertices[tri[:, 0]]
        if xyz[:, 2].max() < 0.43 or xyz[:, 1].max() < 0.08:
            continue
        tex = uvs[tri[:, 1]] * (size - 1)
        lo = np.maximum(0, np.floor(tex.min(0)).astype(int) - 1)
        hi = np.minimum(size - 1, np.ceil(tex.max(0)).astype(int) + 1)
        ix, iy = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1))
        m = np.stack((tex[1] - tex[0], tex[2] - tex[0]), axis=1)
        if abs(np.linalg.det(m)) < 1e-6:
            continue
        b = (np.stack((ix, iy), -1) - tex[0]) @ np.linalg.inv(m).T
        weights = np.stack((1 - b.sum(-1), b[..., 0], b[..., 1]), -1)
        mask = weights.min(-1) >= -0.015
        x, y, z = (weights[mask] @ xyz).T
        # Vertical landmarks are the button placket, shoulder seam and hem.
        py = np.interp(
            y, [-0.4, 0.5, 2.9, 3.8, 4.4, 5.15, 5.85], [672, 623, 480, 411, 366, 313, 285]
        ).astype(int)
        px = (244 + x * np.where(x > 0, 39.0, 49.0) + (z - 1.35) * 13).clip(54, 323).astype(int)
        src = reference[py, px]
        amount = (
            np.clip((z - 0.50) / 0.68, 0, 1)
            * np.clip((1.85 - abs(x)) / 0.28, 0, 1)
            * np.clip((4.65 - y) / 0.48, 0, 1)
        )
        amount *= np.clip((y - 0.05) / 0.30, 0, 1)
        old = atlas[iy[mask], ix[mask]]
        atlas[iy[mask], ix[mask]] = old + (src - old) * amount[:, None] * 0.91
    return Image.fromarray(np.uint8(atlas.clip(0, 255)))


def pockets(asset, v, tri, mat, weights):
    # Sample the front panel at each pocket vertex, preserving the shirt's surface curvature.
    src = v[tri[:, :, 0]]
    uv = np.array([[0.05, 0.02], [0.95, 0.02], [0.95, 0.85], [0.50, 0.99], [0.05, 0.85]])
    for side in [-1, 1]:
        verts = []
        ws = []
        for y, zoff in [(3.10, 0.035), (3.70, 0.065)]:
            for x, dy in [(-0.38, 0.73), (0.38, 0.73), (0.38, 0.05), (0, -0.06), (-0.38, 0.05)]:
                xy = np.array([side * 0.79 + x, y + dy * (0.41 if y > 3.5 else 1)])
                best = -5
                row = None
                for ids, face in zip(tri, src, strict=True):
                    if (xy < face[:, :2].min(0)).any() or (xy > face[:, :2].max(0)).any():
                        continue
                    m = (face[1:, :2] - face[0, :2]).T
                    if abs(np.linalg.det(m)) < 1e-6:
                        continue
                    b = np.linalg.solve(m, xy - face[0, :2])
                    bary = np.array([1 - b.sum(), *b])
                    if bary.min() < -0.001:
                        continue
                    z = bary @ face[:, 2]
                    if z > best:
                        best = z
                        row = bary @ weights[ids[:, 0]]
                verts.append([*xy, best + zoff])
                ws.append(row)
        facets = np.array([[0, 3, 1], [1, 3, 2], [0, 4, 3], [5, 8, 6], [6, 8, 7], [5, 9, 8]])
        asset.mesh(
            "Saku_" + str(side),
            np.array(verts),
            np.vstack((uv, uv)),
            np.stack((facets, facets), -1),
            np.array(ws),
            mat,
        )


def cutaneous_normal(albedo):
    from scipy.ndimage import gaussian_filter

    luminance = np.asarray(albedo.convert("L"), dtype=np.float32) / 255.0
    # Isolate pores and fine creases. Large gradients from the portrait's
    # lighting or pigmentation must not turn into geometric relief.
    detail = (gaussian_filter(luminance, 0.62) - gaussian_filter(luminance, 2.6)).clip(
        -0.055, 0.055
    )
    dy, dx = np.gradient(detail * 3.2)
    normal = np.stack((-dx, dy, np.ones_like(dx)), axis=-1)
    normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
    return Image.fromarray(np.uint8((normal * 0.5 + 0.5) * 255))


def bake_face(base, uv, faces, original, photo, register):
    size = 1536
    resident = register.resident.lower().split()[0]
    skin = (
        np.array(original.convert("RGB").resize((size, size)), dtype=float)
        * {
            "budi": [0.76, 0.64, 0.56],
            "dewi": [0.83, 0.72, 0.63],
            "sari": [0.78, 0.66, 0.56],
            "joko": [0.72, 0.60, 0.51],
            "wati": [0.80, 0.68, 0.59],
            "agus": [0.75, 0.62, 0.54],
        }[resident]
    )
    portrait = np.array(photo.convert("RGB").resize((960, 960)))
    # Bake the identical projection on skin and cornea. Erasing a generic
    # eye-shaped region on the skin also erased this person's lower eyelid.
    depth = register.depth_map(base, faces[base[faces[:, :, 0], 1].max(axis=1) > 5.75, :, 0])
    # Rasterize into the skin's existing UV atlas. Rear/occluded surfaces keep their own UVs.
    for tri in faces:
        xyz = base[tri[:, 0]]
        if xyz[:, 1].max() < 5.9 or xyz[:, 2].max() < 0.62:
            continue
        tex = uv[tri[:, 1]] * (size - 1)
        lo = np.maximum(0, np.floor(tex.min(0)).astype(int) - 1)
        hi = np.minimum(size - 1, np.ceil(tex.max(0)).astype(int) + 1)
        ix, iy = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1))
        m = np.stack((tex[1] - tex[0], tex[2] - tex[0]), axis=1)
        if abs(np.linalg.det(m)) < 0.001:
            continue
        b = (np.stack((ix, iy), -1) - tex[0]) @ np.linalg.inv(m).T
        weights = np.stack((1 - b.sum(-1), b[..., 0], b[..., 1]), -1)
        mask = weights.min(-1) >= -0.045
        xyzp = weights[mask] @ xyz
        colour, coverage = register.sample_skin(xyzp, portrait, depth)
        orig = skin[iy[mask], ix[mask]]
        amount = (
            np.clip((xyzp[:, 2] - 0.63) / 0.38, 0, 1) * np.clip((xyzp[:, 1] - 5.94) / 0.27, 0, 1)
        )[:, None]
        amount *= coverage[:, None]
        painted = orig * (1 - amount) + colour * amount
        if xyz[:, 1].max() > 7.19 and register.resident.startswith("Budi"):
            # Short roots on the scalp continue behind the raised locks through the
            # temples, including the side hidden in the three-quarter photograph.
            source = xyzp.copy()
            source[:, 0] = np.where(source[:, 0] > 0.44, -source[:, 0], source[:, 0])
            px, py = register.project(source).T
            fringe_y = np.interp(
                px,
                [
                    158,
                    167,
                    180,
                    189,
                    194,
                    200,
                    211,
                    218,
                    225,
                    240,
                    260,
                    286,
                    302,
                    315,
                    327,
                    336,
                    344,
                    349,
                ],
                [147, 147, 148, 161, 160, 104, 90, 89, 78, 68, 62, 59, 61, 67, 84, 105, 137, 147],
            )
            fade = (
                np.clip((fringe_y - py - 1) / 5, 0, 1)
                * np.clip((px - 155) / 6, 0, 1)
                * np.clip((351 - px) / 6, 0, 1)
            )
            fade *= np.clip((source[:, 2] - 0.59) / 0.18, 0, 1) * np.clip(
                (source[:, 1] - 7.18) / 0.1, 0, 1
            )
            sample = portrait[(2 * py).astype(int).clip(0, 959), (2 * px).astype(int).clip(0, 959)]
            tone = np.clip(sample.mean(-1), 15, 61)
            roots = tone[:, None] * [1.02, 0.95, 0.91]
            painted += (roots - painted) * fade[:, None]
        skin[iy[mask], ix[mask]] = painted
    return Image.fromarray(np.uint8(skin.clip(0, 255)))


class Asset:
    def __init__(self):
        self.bin = bytearray()
        self.g = {
            "asset": {"version": "2.0", "generator": "Skenaloka character authoring"},
            "scenes": [{"nodes": [0]}],
            "scene": 0,
            "nodes": [{"name": "Budi", "children": []}],
            "accessors": [],
            "bufferViews": [],
            "images": [],
            "textures": [],
            "materials": [],
            "meshes": [],
        }

    def view(self, data):
        self.bin += bytes((-len(self.bin)) % 4)
        v = {"buffer": 0, "byteOffset": len(self.bin), "byteLength": len(data)}
        self.bin += data
        self.g["bufferViews"].append(v)
        return len(self.g["bufferViews"]) - 1

    def accessor(self, a, kind, dtype="float32"):
        a = np.array(a, dtype=dtype)
        val = {
            "type": kind,
            "componentType": {"float32": 5126, "uint16": 5123, "uint32": 5125}[dtype],
            "bufferView": self.view(a.tobytes()),
            "count": len(a),
        }
        if kind == "VEC3":
            val.update(min=a.min(0).tolist(), max=a.max(0).tolist())
        self.g["accessors"].append(val)
        return len(self.g["accessors"]) - 1

    def texture(self, img, alpha=False):
        buf = io.BytesIO()
        img.save(buf, "PNG" if alpha else "JPEG", quality=91)
        self.g["images"].append(
            {
                "bufferView": self.view(buf.getvalue()),
                "mimeType": "image/png" if alpha else "image/jpeg",
            }
        )
        self.g["textures"].append({"source": len(self.g["images"]) - 1})
        return {"index": len(self.g["textures"]) - 1}

    def material(self, name, img, rough=0.85, alpha=False, normal=None):
        pbr = {
            "baseColorTexture": self.texture(img, alpha),
            "roughnessFactor": rough,
            "metallicFactor": 0,
        }
        m = {"name": name, "pbrMetallicRoughness": pbr, "doubleSided": True}
        if alpha:
            m.update(alphaMode="MASK", alphaCutoff=0.32)
        if normal:
            m["normalTexture"] = {**self.texture(normal), "scale": 0.65}
        self.g["materials"].append(m)
        return len(self.g["materials"]) - 1

    def mesh(self, name, points, uv, faces, weights, material):
        pairs, indices = np.unique(faces.reshape(-1, 2), axis=0, return_inverse=True)
        pos = to_meters(points)
        p = pos[faces[:, :, 0]]
        face_n = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
        normals = np.zeros_like(points)
        for k in range(3):
            np.add.at(normals, faces[:, k, 0], face_n)
        normals /= np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-8)
        idx = pairs[:, 0]
        w = weights[idx]
        joints = np.argsort(-w, axis=1)[:, :4]
        influence = np.take_along_axis(w, joints, axis=1)
        influence /= np.maximum(influence.sum(1, keepdims=True), 1e-8)
        at = {
            "POSITION": self.accessor(pos[idx], "VEC3"),
            "NORMAL": self.accessor(normals[idx], "VEC3"),
            "TEXCOORD_0": self.accessor(uv[pairs[:, 1]], "VEC2"),
            "JOINTS_0": self.accessor(joints, "VEC4", "uint16"),
            "WEIGHTS_0": self.accessor(influence, "VEC4"),
        }
        item = {
            "attributes": at,
            "indices": self.accessor(indices.flatten(), "SCALAR", "uint32"),
            "material": material,
        }
        self.g["meshes"].append({"name": name, "primitives": [item]})
        self.g["nodes"][0]["children"].append(len(self.g["nodes"]))
        self.g["nodes"].append({"name": name, "skin": 0, "mesh": len(self.g["meshes"]) - 1})

    def save(self, path):
        self.bin += bytes((-len(self.bin)) % 4)
        self.g["buffers"] = [{"byteLength": len(self.bin)}]
        header = json.dumps(self.g, separators=(",", ":")).encode()
        header += b" " * ((-len(header)) % 4)
        path.write_bytes(
            struct.pack("<4sII", b"glTF", 2, 28 + len(header) + len(self.bin))
            + struct.pack("<I4s", len(header), b"JSON")
            + header
            + struct.pack("<I4s", len(self.bin), b"BIN\0")
            + self.bin
        )


def swept_hair(asset, register, groom, scalp, skin_faces, weights, photo):
    """Wrap a side-parted groom around a closed head, using the portrait for the hairline."""
    from scipy.ndimage import gaussian_filter1d, map_coordinates
    from scipy.spatial import ConvexHull

    centre = np.array([0, 7.50, 0.57])
    head = scalp[np.unique(skin_faces)]
    envelope = np.vstack((groom, head[head[:, 1] > 6.4]))
    planes = ConvexHull(envelope).equations
    inside = -(planes[:, :3] @ centre + planes[:, 3])

    def surface(azimuth, polar):
        dx, dy, dz = np.broadcast_arrays(
            np.sin(azimuth) * np.sin(polar), np.cos(polar), np.cos(azimuth) * np.sin(polar)
        )
        directions = np.stack((dx, dy, dz), -1)
        flat = directions.reshape(-1, 3)
        radius = np.empty(len(flat))
        for i in range(0, len(flat), 256):
            dot = flat[i : i + 256] @ planes[:, :3].T
            radius[i : i + 256] = np.min(inside / np.where(dot > 1e-6, dot, 1e-9), axis=1)
        return centre + directions * radius.reshape(polar.shape)[..., None], directions

    angles = np.linspace(-np.pi, np.pi, 181)
    polar = np.broadcast_to(np.linspace(0.01, 2.58, 165), (len(angles), 165))
    samples, _ = surface(angles[:, None], polar)
    proj = register.project(samples)
    px, py = proj[..., 0], proj[..., 1]
    line = np.interp(
        px,
        [158, 167, 180, 189, 194, 200, 211, 218, 225, 240, 260, 286, 302, 315, 327, 336, 344, 349],
        [147, 147, 148, 161, 160, 104, 90, 89, 78, 68, 62, 59, 61, 67, 84, 105, 137, 147],
    )
    outlines = {
        "sari": [
            (155, 171),
            (174, 163),
            (199, 130),
            (216, 110),
            (237, 89),
            (259, 80),
            (284, 78),
            (306, 94),
            (323, 123),
            (337, 154),
        ],
        "wati": [
            (129, 183),
            (152, 163),
            (174, 126),
            (191, 102),
            (214, 85),
            (237, 78),
            (263, 79),
            (284, 87),
            (308, 116),
            (319, 156),
        ],
        "dewi": [
            (143, 164),
            (163, 151),
            (178, 112),
            (204, 89),
            (226, 69),
            (243, 60),
            (256, 68),
            (279, 85),
            (300, 108),
            (322, 158),
        ],
        "agus": [
            (145, 169),
            (167, 153),
            (185, 99),
            (207, 82),
            (217, 79),
            (226, 62),
            (246, 58),
            (257, 76),
            (278, 80),
            (289, 72),
            (310, 93),
            (322, 153),
        ],
    }
    if register.resident in outlines:
        xx, yy = np.array(outlines[register.resident]).T
        line = np.interp(px, xx, yy)
    # Temples turn past the sideburn, above the ears, and down to the nape.
    side_y = np.interp(
        np.abs(angles),
        [0, 0.75, 0.99, 1.13, 1.24, 1.39, 1.59, 1.87, 2.12, 2.48, np.pi],
        [8.09, 7.95, 7.55, 7.12, 7.25, 7.52, 7.48, 7.32, 6.95, 6.68, 6.52],
    )
    photograph = np.clip((1.20 - np.abs(angles)) / 0.33, 0, 1)[:, None]
    error = (py - line) * photograph + (side_y[:, None] - samples[..., 1]) * 100 * (1 - photograph)
    if register.resident in outlines:
        # The far temple turns away from the reference camera. Bound the traced
        # edge by skull height so the inferred side cannot cover an eye.
        bound = side_y + 0.05 * np.cos(3 * angles)
        error = np.maximum(error, (bound[:, None] - samples[..., 1]) * 80.0)
    end = np.argmax(error > 0, axis=1)
    edge = gaussian_filter1d(polar[np.arange(len(angles)), np.maximum(1, end)], 1.4, mode="wrap")
    t = np.broadcast_to(np.linspace(0, 1, 64), (len(angles), 64))
    angle = angles[:, None]
    polar = t * edge[:, None]
    vertices, normals = surface(angle, polar)
    style = register.resident.lower().split()[0]
    sweep, part, volume = {
        "sari": (-0.37, -0.36, 0.68),
        "wati": (-0.48, -0.25, 0.81),
        "dewi": (0.30, 0.19, 0.63),
        "budi": (0.70, 0.57, 1.07),
        "agus": (-0.42, -0.21, 1.16),
    }[style]
    # Curved ridges change direction either side of the part. Individual fibres
    # follow these ridges without flat cards crossing one another at the temples.
    flow = (
        angle
        + sweep * np.sin(2.1 * polar - 0.64) * np.cos(angle)
        + 0.16 * np.sin(2 * angle + 4 * polar)
    )
    ridges = (0.5 + 0.5 * np.cos(20 * flow + 1.7 * np.sin(4 * flow + 4 * polar))) ** 2
    front = np.clip((np.cos(angle) + 0.35) / 1.35, 0, 1)
    envelope = np.sin(np.pi * t) ** 0.42
    height = 0.006 + envelope * (0.016 + front * (0.013 + 0.044 * ridges))
    height += 0.025 * front * np.exp(-(((t - 0.56) / 0.27) ** 2))
    height -= 0.026 * np.exp(-(((flow - part) / 0.085) ** 2)) * front
    height *= volume
    vertices += normals * height[..., None]
    vertices[..., 0] -= normals[..., 0] * np.abs(np.sin(angle)) ** 2 * 0.068
    # Tuck the last millimetres into the existing geometry to soften the hairline.
    vertices -= normals * (0.029 * t**16)[..., None]

    width, height = 1680, 640
    row, col = np.mgrid[:height, :width]
    a = (col / (width - 1) * 2 - 1) * np.pi
    v = row / (height - 1)
    uvx = col / (width - 1) * (len(angles) - 1)
    uvy = v * (t.shape[1] - 1)
    pos = np.stack([map_coordinates(vertices[..., j], (uvx, uvy), order=1) for j in range(3)], -1)
    xy = register.project(pos)
    ref = np.asarray(photo.convert("RGB").resize((960, 960))).astype(float)
    rgb = ref[(2 * xy[..., 1]).astype(int).clip(0, 959), (2 * xy[..., 0]).astype(int).clip(0, 959)]
    elevation = v * np.interp(a, angles, edge)
    direction = (
        a
        + sweep * np.sin(2.1 * elevation - 0.64) * np.cos(a)
        + 0.16 * np.sin(2 * a + 4 * elevation)
    )
    bundle = 20 * direction + 1.7 * np.sin(4 * direction + 4 * elevation)
    grain = np.random.default_rng(512).normal(0, 1.8, a.shape)
    fine = np.sin(263 * direction + 3 * np.sin(bundle) + 2.5 * np.sin(5 * elevation))
    # The reference's cropped sideburn provides the short overlapping shafts
    # on the unseen side. Mirror-repeat the swatch along the groom's direction.
    su = 1 - np.abs(((direction * 3.7 + np.sin(6 * elevation) * 0.19) % 2) - 1)
    sv = 1 - np.abs(((elevation * 3.6 + np.sin(3 * a) * 0.44) % 2) - 1)
    swatch = ref[(199 + sv * 64).astype(int), (342 + su * 30).astype(int)].mean(-1)
    value = (
        (30 if register.resident in outlines else 22)
        + 0.60 * (swatch - 20)
        + 2.5 * np.cos(bundle)
        + 4 * fine
        + grain
    )
    base = value[..., None] * [1.03, 0.97, 0.93]
    use = (
        np.clip((np.cos(a) - 0.15) / 0.66, 0, 1)
        * np.clip((90 - rgb.max(-1)) / 28, 0, 1)
        * np.clip((21 - np.ptp(rgb, axis=-1)) / 12, 0, 1)
    )
    color = base + (rgb - base) * use[..., None] * 0.92
    # Vellus roots pick up the underlying scalp colour at the very edge.
    root = np.clip((v - 0.89) / 0.095, 0, 1) ** 2 * np.clip((np.cos(a) + 0.25) / 0.7, 0, 1)
    color += (rgb.clip(18, 146) - color) * root[..., None] * 0.56
    tex = Image.fromarray(color.clip(0, 255).astype("uint8"))
    bumps = 0.32 * fine + 0.18 * np.sin(155 * direction + 0.65 * bundle) + color.mean(-1) * 0.028
    dv, du = np.gradient(bumps)
    normal = np.stack((-du, dv, np.ones_like(du)), -1)
    normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
    normal_map = Image.fromarray(((normal * 0.5 + 0.5) * 255).astype("uint8"))
    # Feather the shell where locks end over the temple.
    # Individual tapered roots bridge the border over a few millimetres. A broad
    # scalloped cutoff otherwise reads as a sawtooth at portrait distance.
    hairline = 0.968 + 0.005 * np.sin(31 * a + 1.3 * np.sin(3 * a))
    hairline += 0.014 * np.sin(311 * direction + 1.1 * np.sin(bundle)) ** 3
    alpha = (255 * np.clip((hairline - v) / 0.028, 0, 1)).astype("uint8")
    tex.putalpha(Image.fromarray(alpha))
    mat = asset.material("Rambut hitam bergelombang", tex, 0.73, alpha=True, normal=normal_map)
    faces = []
    for i in range(len(angles) - 1):
        for j in range(t.shape[1] - 1):
            k = i * t.shape[1] + j
            faces.extend([[k, k + t.shape[1], k + 1], [k + 1, k + t.shape[1], k + t.shape[1] + 1]])
    f = np.array(faces)[:, ::-1]
    xyz = vertices.reshape(-1, 3)
    uv = np.stack(np.broadcast_arrays((angle + np.pi) / (2 * np.pi), t), -1).reshape(-1, 2)
    w = np.tile(weights[0], (len(xyz), 1))
    tri = np.stack((f, f), -1)
    asset.mesh("Belahan_dan_ikal", xyz, uv, tri, w, mat)
    from hair_cards import add_locks

    add_locks(asset, vertices, w[0], register.resident)
    flyaways(asset, xyz, tri, w)


def flyaways(asset, v, tri, w):
    rng = np.random.default_rng(309)
    xyz = v[tri[:, :, 0]]
    normals = np.cross(xyz[:, 1] - xyz[:, 0], xyz[:, 2] - xyz[:, 0])
    areas = np.linalg.norm(normals, axis=1)
    normals /= np.maximum(areas[:, None], 1e-9)
    points = []
    uv = []
    faces = []
    influence = []
    for t in rng.choice(len(tri), 1400, p=areas / areas.sum()):
        root = xyz[t].mean(0)
        if root[1] < 7.82 and root[2] > 0.68:
            continue
        n = normals[t]
        if n @ (root - np.array([0, 7.8, 0.52])) < 0:
            n = -n
        flow = np.array([-0.55, 0.32 if root[2] > 1.0 else -0.54, -0.46])
        d = flow - n * (n @ flow)
        d /= max(np.linalg.norm(d), 0.001)
        across = np.cross(n, d)
        length = rng.uniform(0.045, 0.18)
        thick = rng.uniform(0.0018, 0.005)
        lift = rng.uniform(0.003, 0.015)
        tint = rng.uniform(0.01, 0.98)
        idx = len(points)
        for k in range(5):
            u = k / 4
            pos = root + d * length * u + n * (0.007 + np.sin(u * np.pi) * lift)
            for sign in [-1, 1]:
                points.append(pos + across * (1.01 - u) * thick * sign)
                uv.append([tint, 0.05 + 0.9 * u])
                influence.append(w[tri[t, 0, 0]])
            if k:
                q = idx + 2 * k
                faces.extend([[q - 2, q - 1, q], [q, q - 1, q + 1]])
    colors = np.zeros((24, 48, 3), dtype=np.uint8)
    for j in range(24):
        for i in range(48):
            colors[j, i] = (
                np.array([67, 57, 49])
                * (0.40 + 0.52 * i / 48)
                * (0.85 + 0.2 * np.sin(j * np.pi / 24))
            )
    mat = asset.material("Helai rambut", Image.fromarray(colors), 0.65)
    f = np.array(faces)
    asset.mesh(
        "Helai_rambut",
        np.array(points),
        np.array(uv),
        np.stack((f, f), -1),
        np.array(influence),
        mat,
    )


def to_meters(p):
    return (p + [0, 8.21, 0]) * [0.109, 0.105, 0.105]


def build(cache, portrait, swatch, out, resident="budi"):
    from resident_clothing import WARDROBE, headwear, tailor

    asset = Asset()
    asset.g["nodes"][0]["name"] = resident.title()
    wardrobe = WARDROBE[resident]
    base, uv, groups = read_obj(cache / "base.obj")
    centers = {
        k[6:]: base[np.unique(v[:, :, 0])].mean(0)
        for k, v in groups.items()
        if k.startswith("joint-")
    }
    spec = [
        ("hips", "pelvis", None),
        ("spine", "spine-3", "hips"),
        ("chest", "spine-2", "spine"),
        ("neck", "neck", "chest"),
        ("head", "head", "neck"),
    ]
    for side in "LR":
        tag = side.lower() + "-"
        for name, marker, parent in [
            ("upperarm", "shoulder", "chest"),
            ("forearm", "elbow", "upperarm"),
            ("hand", "hand", "forearm"),
            ("thigh", "upper-leg", "hips"),
            ("shin", "knee", "thigh"),
            ("foot", "ankle", "shin"),
        ]:
            spec.append(
                (
                    name + side,
                    tag + marker,
                    parent if parent in ("hips", "chest") else parent + side,
                )
            )
        for finger in range(1, 6):
            for n in range(1, 4):
                name = f"f{finger}{n}"
                spec.append(
                    (
                        name + side,
                        tag + f"finger-{finger}-{n}",
                        "hand" + side if n == 1 else f"f{finger}{n - 1}{side}",
                    )
                )
    names = [s[0] for s in spec]
    centers_m = to_meters(np.array([centers[s[1]] for s in spec]))
    inv = []
    for i, (name, _, parent) in enumerate(spec):
        pi = names.index(parent) + 1 if parent else 0
        asset.g["nodes"][pi].setdefault("children", []).append(i + 1)
        rel = centers_m[i] - (centers_m[pi - 1] if pi else 0)
        asset.g["nodes"].append({"name": name, "translation": rel.tolist()})
        mat = np.eye(4)
        mat[3, :3] = -centers_m[i]
        inv.append(mat)
    asset.g["skins"] = [
        {
            "skeleton": 1,
            "joints": list(range(1, len(spec) + 1)),
            "inverseBindMatrices": asset.accessor(inv, "MAT4"),
        }
    ]
    weights = np.zeros((len(base), len(names)))
    for k, entries in json.loads((cache / "weights.json").read_text())["weights"].items():
        side = k[-1] if k.endswith((".L", ".R")) else ""
        targets = {
            "upperarm": "upperarm",
            "lowerarm": "forearm",
            "wrist": "hand",
            "metacarpal": "hand",
            "upperleg": "thigh",
            "lowerleg": "shin",
            "foot": "foot",
            "toe": "foot",
        }
        bone = next((b + side for prefix, b in targets.items() if k.startswith(prefix)), None)
        if k.startswith("finger"):
            bone = "f" + k[6:-2].replace("-", "") + side
        if not bone:
            if k.startswith(("pelvis", "root")):
                bone = "hips"
            elif k.startswith(("shoulder", "clavicle", "breast", "spine01", "spine02")):
                bone = "chest"
            elif k.startswith("spine"):
                bone = "spine"
            elif k.startswith("neck"):
                bone = "neck"
            else:
                bone = "head"
        e = np.array(entries)
        np.add.at(weights[:, names.index(bone)], e[:, 0].astype(int), e[:, 1])
    body = groups["body"]
    # Keep the neck, forearms and hands. Hidden skin is omitted underneath the suit.
    c = base[body[:, :, 0]].mean(1)
    visible = (
        (c[:, 1] > 5.45)
        | ((c[:, 1] > 4.10) & (abs(c[:, 0]) < np.clip(0.12 + 0.53 * (c[:, 1] - 4.10), 0.12, 0.83)))
        | ((abs(c[:, 0]) > 2.07) & (c[:, 1] > 0.02))
    )
    sculpt = base.copy()
    jaw = np.exp(-(((base[:, 1] - 6.48) / 0.42) ** 2)) * np.clip((base[:, 2] + 0.1) / 0.8, 0, 1)
    sculpt[:, 0] *= 1 + 0.19 * jaw
    sculpt[:, 1] -= 0.12 * jaw
    near_eyes = np.exp(
        -(((abs(base[:, 0]) - 0.31) / 0.23) ** 4) - ((base[:, 1] - 7.284) / 0.14) ** 4
    ) * np.clip((base[:, 2] - 1.26) / 0.10, 0, 1)
    sculpt[:, 1] -= (base[:, 1] - 7.284) * 0.23 * near_eyes
    sculpt[:, 2] += 0.105 * jaw
    register = PortraitFit(
        Path(__file__).with_name("budi_fit.json")
        if resident == "budi"
        else Path(__file__).with_name("residents") / (resident + ".json")
    )
    sculpt = register.sculpt(sculpt)
    if resident in ("wati", "agus"):
        from resident_clothing import seat_knit

        knit, _, knit_faces = fit(
            "female_casualsuit01" if resident == "wati" else "male_casualsuit06", base, cache
        )
        seat_knit(sculpt, knit, knit_faces)
    img = bake_face(
        sculpt,
        uv,
        body,
        Image.open(cache / "young_lightskinned_male_diffuse3.png"),
        portrait,
        register,
    )
    asset.mesh(
        "Kulit",
        sculpt,
        uv,
        body[visible],
        weights,
        asset.material("Kulit " + resident.title(), img, 0.69, normal=cutaneous_normal(img)),
    )
    from fingernails import add_nails

    cheek = np.asarray(portrait.convert("RGB").resize((480, 480)))[182:200, 245:258]
    add_nails(asset, sculpt, body[:, :, 0], centers, names, np.median(cheek, axis=(0, 1)))
    # Use the matching hm08 ocular geometry so the cornea sits behind the lids.
    eyes, eye_uv, eye_faces = fit("high-poly", base, cache)
    w = np.zeros((len(eyes), len(names)))
    w[:, names.index("head")] = 1
    ocular = register.sculpt(eyes)
    # Clip the transparent corneal shell of hm08 before sampling the actual irises.
    opacity = np.array(Image.open(cache / "brown_eye.png").convert("RGBA").getchannel("A"))
    sample = eye_uv[eye_faces[:, :, 1]].mean(1)
    opaque = (
        opacity[
            (sample[:, 1] * (opacity.shape[0] - 1)).astype(int),
            (sample[:, 0] * (opacity.shape[1] - 1)).astype(int),
        ]
        > 140
    )
    eye_faces = eye_faces[opaque]
    coords = register.project(ocular)
    bounds = np.asarray(register.eyes)
    lo = np.floor([bounds[:, 0].min() - 22, bounds[:, 2].min() - 24]).astype(int)
    hi = np.ceil([bounds[:, 1].max() + 20, bounds[:, 2].max() + 25]).astype(int)
    eye_xy = (coords - lo) / (hi - lo)
    im = portrait.convert("RGB").resize((960, 960)).crop(tuple(np.r_[lo, hi] * 2))
    eye_mat = asset.material("Iris " + resident.title(), im, 0.34)
    eye_index = eye_faces[:, :, 0]
    asset.mesh("Mata", ocular, eye_xy, np.stack((eye_index, eye_index), -1), w, eye_mat)
    skin_ids = np.unique(body[:, :, 0])
    tree = cKDTree(base[skin_ids])
    for stem, label in [
        (
            {"wati": "female_casualsuit01", "agus": "male_casualsuit06"}.get(
                resident, "male_casualsuit03"
            ),
            "Seragam",
        ),
        ("shoes01", "Sepatu"),
        ("short02", "Rambut"),
    ]:
        v, uvc, tri = fit(stem, base, cache)
        dist, nearest = tree.query(v, k=5)
        blend = 1 / (dist + 0.01) ** 3
        w = (weights[skin_ids[nearest]] * blend[:, :, None]).sum(1) / blend.sum(1)[:, None]
        tee = label == "Seragam" and resident in ("wati", "agus")
        if tee:
            # The stretch knit uses this resident's own swatch, including on the back.
            # Yarn and denim retain continuous texture over the garment's existing UV seams.
            row, col = np.mgrid[:1024, :1024]
            threads = (
                0.5
                + 0.24 * np.sin(col * 1.41) * np.cos(row * 1.29)
                + 0.13 * np.sin((col + row) * 0.61)
            )
            gray = threads * 0.64 + 0.15
        else:
            img = Image.open(cache / (stem + "_diffuse.png")).convert("RGBA").resize((1024, 1024))
            gray = np.asarray(img.convert("L")) / 255
        if label == "Seragam":
            if wardrobe[1] is not None and resident not in ("wati", "agus"):
                v, uvc, tri, w = short_sleeves(v, uvc, tri, w, wardrobe[1])
            c = v[tri[:, :, 0]].mean(1)
            ao = (
                threads * 0.32 + 0.65
                if tee
                else (
                    np.asarray(
                        Image.open(cache / (stem + "_ao.png")).convert("L").resize((1024, 1024))
                    )
                    / 255
                )
            )
            rng = np.random.default_rng(142)
            cotton = (0.78 + 0.23 * ao + rng.normal(0, 0.034, ao.shape))[..., None] * wardrobe[0]
            if resident != "budi":
                # Same garment weave and local wrinkles as its portrait. Mirror
                # the shoulder swatch on repeat to avoid seams in the atlas.
                photo = np.asarray(portrait.convert("RGB").resize((480, 480)))
                px, py = {
                    "sari": (134, 374),
                    "joko": (98, 362),
                    "wati": (111, 385),
                    "dewi": (136, 368),
                    "agus": (44, 402),
                }[resident]
                yy, xx = np.mgrid[:1024, :1024]
                thread = photo[py + abs(yy % 84 - 42), px + abs(xx % 80 - 40)].mean(-1)
                cotton *= np.clip(0.55 + 0.45 * thread / max(np.mean(thread), 1), 0.76, 1.29)[
                    ..., None
                ]
            cotton = Image.fromarray(np.uint8(cotton.clip(0, 255)))
            jeans = asset.material(
                "Kanvas arang",
                Image.fromarray(np.uint8((0.50 + gray[..., None] * 0.84) * [69, 64, 60])),
                0.92,
            )
            # The shirt and jeans share a UV atlas but distinct connected components.
            from scipy.sparse import coo_matrix
            from scipy.sparse.csgraph import connected_components

            edge = tri[:, :, 0]
            matrix = coo_matrix(
                (np.ones(edge.size), (edge.ravel(), np.roll(edge, 1, axis=1).ravel())),
                shape=(len(v), len(v)),
            )
            _, component = connected_components(matrix, directed=False)
            fabric = np.array([v[component == k, 1].min() > -2 for k in np.unique(component)])[
                component[edge[:, 0]]
            ]
            if not tee:
                cotton = cotton_atlas(v, uvc, tri[fabric], cotton, swatch)
            if tee:
                dy, dx = np.gradient(threads)
                normal = np.stack((-0.18 * dx, 0.18 * dy, np.ones_like(dx)), axis=-1)
                normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
                bumps = Image.fromarray(np.uint8((normal * 0.5 + 0.5) * 255))
            else:
                bumps = (
                    Image.open(cache / (stem + "_normal.png")).convert("RGB").resize((1024, 1024))
                )
            shirt = asset.material("Katun kerja " + resident.title(), cotton, 0.91, normal=bumps)
            from resident_clothing import button_band, folds, refine_panels

            smooth, suv, panels, weights_panel = refine_panels(v, uvc, tri[fabric], w)
            folds(smooth, panels, resident)
            asset.mesh("Kaus" if tee else "Kemeja", smooth, suv, panels, weights_panel, shirt)
            if not tee:
                button_band(asset, smooth, panels, weights_panel, wardrobe[0])
            asset.mesh("Celana", v, uvc, tri[~fabric], w, jeans)
            if resident != "budi":
                tailor(asset, resident, smooth, suv, panels, weights_panel, names, swatch)
                continue
            pocket_mat = asset.material(
                "Flap dan jahitan",
                swatch.convert("RGB")
                .resize((190, 621))
                .crop((52, 204, 77, 226))
                .resize((128, 128)),
                0.9,
            )
            pockets(asset, smooth, panels, pocket_mat, weights_panel)
            continue
        if stem == "short02":
            w[:] = 0
            w[:, names.index("head")] = 1
            if resident != "budi":
                if resident in ("sari", "wati", "dewi", "agus"):
                    # A close-fitting groom follows forehead and temple measurements.
                    v[:, 1] -= 0.18 * np.clip((v[:, 1] - 7.35) / 0.8, 0, 1)
                    swept_hair(asset, register, v, sculpt, body[:, :, 0], w, portrait)
                headwear(asset, resident, portrait, register, names)
                continue
            crest = np.clip((v[:, 1] - 7.2) / 0.85, 0, 1) * np.clip((v[:, 2] - 0.45) / 0.65, 0, 1)
            fringe = np.exp(-(((v[:, 1] - 7.75) / 0.39) ** 2)) * crest
            v[:, 1] += (0.38 - 0.095 * v[:, 0]) * fringe - 0.072 * np.clip(
                (v[:, 1] - 8.25) / 0.25, 0, 1
            )
            v[:, 1] += 0.028 * crest * np.sin(11 * v[:, 0] + 8 * v[:, 2])
            v[:, 0] -= 0.12 * crest
            v[:, 2] -= 0.06 * crest
            v = register.hair(v)
            swept_hair(asset, register, v, sculpt, body[:, :, 0], w, portrait)
            continue
        asset.mesh(
            label,
            v,
            uvc,
            tri,
            w,
            asset.material(
                label,
                img.convert("RGB").point(lambda c: int(c * 0.59))
                if resident != "budi"
                else img.convert("RGB"),
                0.77,
            ),
        )
    asset.save(out)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("source", type=Path)
    parser.add_argument("portrait", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    build(
        args.source,
        Image.open(args.portrait),
        Image.open(args.portrait.with_name("siluet.webp")),
        args.output,
        args.portrait.parent.name.lower(),
    )
