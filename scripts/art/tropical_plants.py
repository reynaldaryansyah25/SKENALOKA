"""Author coconut and banana plants in metres. Each frond, torn blade and fruit has depth."""

import argparse
from pathlib import Path

import numpy as np
from build_budi import Asset
from PIL import Image


class Plant:
    def __init__(self, name):
        self.asset = Asset()
        self.name = name
        self.parts = {}
        self.seed = np.random.default_rng(72 if name == "kelapa" else 57)

    def sheet(self, positions, material, uv=None):
        rows, cols = positions.shape[:2]
        if uv is None:
            u, v = np.meshgrid(np.linspace(0, 1, cols), np.linspace(0, 1, rows))
            uv = np.stack((u, v), axis=-1)
        pos, tex, indices = self.parts.setdefault(material, ([], [], []))
        offset = len(pos)
        pos.extend(positions.reshape(-1, 3))
        tex.extend(uv.reshape(-1, 2))
        for j in range(rows - 1):
            for i in range(cols - 1):
                a = offset + j * cols + i
                indices.extend([(a, a + cols, a + 1), (a + 1, a + cols, a + cols + 1)])

    def stalk(self, path, radii, mat, sides=13):
        a = np.linspace(0, 2 * np.pi, sides + 1)
        tangent = np.gradient(path, axis=0)
        perp = np.cross(tangent, [0, 0, 1])
        perp /= np.maximum(np.linalg.norm(perp, axis=1, keepdims=True), 1e-8)
        across = np.cross(perp, tangent)
        across /= np.maximum(np.linalg.norm(across, axis=1, keepdims=True), 1e-8)
        rings = (
            perp[:, None, :] * np.cos(a)[None, :, None]
            + across[:, None, :] * np.sin(a)[None, :, None]
        )
        self.sheet(path[:, None, :] + rings * np.asarray(radii)[:, None, None], mat)

    def save(self, dst):
        prims = []
        for material, (points, uv, triangles) in self.parts.items():
            pos = np.array(points)
            tris = np.asarray(triangles)
            n = np.cross(pos[tris[:, 1]] - pos[tris[:, 0]], pos[tris[:, 2]] - pos[tris[:, 0]])
            norms = np.zeros_like(pos)
            for k in range(3):
                np.add.at(norms, tris[:, k], n)
            norms /= np.maximum(1e-8, np.linalg.norm(norms, axis=1, keepdims=True))
            prims.append(
                {
                    "material": material,
                    "attributes": {
                        "POSITION": self.asset.accessor(pos, "VEC3"),
                        "NORMAL": self.asset.accessor(norms, "VEC3"),
                        "TEXCOORD_0": self.asset.accessor(uv, "VEC2"),
                    },
                    "indices": self.asset.accessor(tris.ravel(), "SCALAR", "uint32"),
                }
            )
        self.asset.g["meshes"] = [{"name": self.name, "primitives": prims}]
        self.asset.g["nodes"] = [{"name": self.name, "mesh": 0}]
        self.asset.save(dst)


def texture(palm, dry=False):
    y, x = np.mgrid[:768, :384].astype(float)
    y /= 767.0
    x /= 383.0
    side = abs(x - 0.5) * 2
    veins = (
        0.5
        + 0.5
        * np.cos(
            2
            * np.pi
            * (y * (78 if palm else 48) + side * (1.1 if palm else 2.8) + 0.17 * np.sin(11 * y))
        )
    ) ** 9
    root = (1 - side) ** 18
    fade = (
        0.85
        + 0.21 * np.sin(x * np.pi)
        - 0.12 * y
        + np.random.default_rng(412).normal(0, 0.021, x.shape)
    )
    rgb = np.array([94, 86, 45] if dry else ([48, 82, 39] if palm else [49, 95, 48]))
    pigment = (fade + 0.14 * veins + 0.19 * root)[:, :, None] * rgb
    pigment += np.array([18, 18, 3]) * root[:, :, None]
    return Image.fromarray(np.uint8(pigment.clip(0, 255)))


def build(name, output, bark):
    palm = name == "kelapa"
    obj = Plant(name)
    a = obj.asset
    fresh = a.material("Anak daun kelapa" if palm else "Lamina pisang", texture(palm), 0.87)
    old = a.material("Pelepah tua", texture(palm, True), 0.97)
    fiber = a.material("Batang berserat", Image.open(bark).convert("RGB").resize((384, 768)), 0.96)
    rng = obj.seed
    up = np.array([0.0, 1.0, 0.0])
    for shoot, (bx, bz, height) in enumerate(
        [(0.0, 0.0, 6.3)] if palm else [(0.0, 0.0, 2.25), (0.47, 0.22, 1.70), (-0.43, 0.12, 1.54)]
    ):
        t = np.linspace(0, 1, 78)
        line = np.stack(
            (bx + (0.35 if palm else 0.12) * t * t, height * t, bz + 0.06 * np.sin(np.pi * t)),
            axis=1,
        )
        radius = (0.186 if palm else 0.132) * (1 - 0.47 * t) + (0.007 if palm else 0.004) * np.cos(
            t * 2 * np.pi * 24
        )
        obj.stalk(line, radius, fiber, 25)
        crown = line[-1]
        tiers = 26 if palm else 10
        for frond in range(tiers):
            yaw = frond * 2.399 + rng.uniform(-0.15, 0.15) + shoot
            out = np.array([np.cos(yaw), 0.0, np.sin(yaw)])
            side = np.cross(out, up)
            maturity = (frond + 0.5) / tiers
            length = (rng.uniform(2.15, 3.15) if palm else rng.uniform(1.05, 1.65)) * (
                0.78 + 0.28 * maturity
            )
            nodes = 54 if palm else 32
            v = np.linspace(0, 1, nodes)
            origin = crown - up * 0.25 * maturity
            rise = (1.05 if palm else 0.93) * (1.0 - 0.67 * maturity)
            droop = (1.13 if palm else 0.94) * maturity
            stem = origin + length * (
                v[:, None] * (0.34 + 0.66 * maturity + 0.20 * v)[:, None] * out
                + (rise * v - droop * v * v)[:, None] * up
            )
            stem += side[None, :] * (0.085 * np.sin(np.pi * v) * np.sin(yaw))[:, None]
            tone = old if frond >= tiers - 2 else fresh
            obj.stalk(stem, (0.026 if palm else 0.031) * (1.0 - 0.94 * v), tone, 7)
            for sign in [-1, 1]:
                if palm:
                    for j in range(4, nodes - 1):
                        u = v[j]
                        reach = (
                            length
                            * (0.033 + 0.207 * np.sin(np.pi * u) ** 0.62)
                            * (1.0 + rng.uniform(-0.13, 0.13))
                        )
                        start = stem[j]
                        q = np.linspace(0, 1, 7)
                        axis = (side * sign + 0.28 * out) * reach
                        rib = (
                            start
                            + q[:, None] * axis
                            + up[None, :] * (reach * (0.15 * q - 0.69 * q * q))[:, None]
                        )
                        width = length * 0.011 * np.sin(np.pi * (0.03 + 0.965 * q)) ** 0.68
                        obj.sheet(
                            np.stack(
                                (
                                    rib - out * width[:, None],
                                    rib + 0.19 * width[:, None] * up,
                                    rib + out * width[:, None],
                                ),
                                axis=1,
                            ),
                            tone,
                        )
                else:
                    splits = (
                        [3]
                        + sorted(rng.choice(np.arange(9, nodes - 4), 4, replace=False).tolist())
                        + [nodes - 1]
                    )
                    for left, right in zip(splits[:-1], splits[1:], strict=True):
                        j = np.arange(left, right + 1)
                        q = np.linspace(0.0, 1.0, 6)
                        width = (
                            length
                            * 0.177
                            * np.maximum(0, np.sin(np.pi * (v[j] - 0.07) / 0.93)) ** 0.65
                        )
                        torn = (0.011 + 0.019 * rng.random()) * q**2 * length
                        sheet = stem[j, None, :] + (width[:, None] * q[None, :])[:, :, None] * (
                            side * sign + 0.30 * out
                        )
                        sheet -= (
                            up[None, None, :]
                            * (width[:, None] * (0.11 * q + 0.30 * q * q)[None, :])[:, :, None]
                        )
                        sheet[0] += out * torn[:, None]
                        sheet[-1] -= out * torn[:, None]
                        uu, vv = np.meshgrid(0.5 + sign * 0.5 * q, v[j])
                        obj.sheet(sheet, tone, np.stack((uu, vv), axis=-1))
        # Distinct bunch under the crown. Every fruit is a closed, curved solid.
        for k in range(6 if palm else 32):
            az = k * 2.399
            axis = np.array([np.cos(az), 0, np.sin(az)])
            q = np.linspace(0.005, 0.995, 10)
            origin = (
                crown
                - up * (0.11 if palm else 0.30 + 0.051 * (k // 8))
                + axis * (0.10 if palm else 0.085)
            )
            shape = (
                origin
                + q[:, None] * axis * (0.11 if palm else 0.17)
                + up * ((-0.21 * q if palm else -0.19 * np.sin(q * np.pi * 0.86))[:, None])
            )
            obj.stalk(shape, np.sin(np.pi * q) ** 0.72 * (0.08 if palm else 0.030), fresh, 10)
    obj.save(output / (name + ".glb"))


if __name__ == "__main__":
    cli = argparse.ArgumentParser()
    cli.add_argument("output", type=Path)
    cli.add_argument("bark", type=Path)
    args = cli.parse_args()
    for plant in ("kelapa", "pisang"):
        build(plant, args.output, args.bark)
