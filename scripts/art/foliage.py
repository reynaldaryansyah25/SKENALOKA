"""Build two leaf-density levels from the CC0 Island Tree 02 scan."""

import argparse
import json
from pathlib import Path

import numpy as np
from build_budi import Asset
from PIL import Image
from scipy.cluster.vq import kmeans2
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import ConvexHull


def build(folder, output):
    gltf = json.loads((folder / "island_tree_02.gltf").read_text())
    data = (folder / gltf["buffers"][0]["uri"]).read_bytes()

    def read(index, n):
        a = gltf["accessors"][index]
        v = gltf["bufferViews"][a["bufferView"]]
        dtype = {5126: "<f4", 5123: "<u2", 5125: "<u4"}[a["componentType"]]
        return np.frombuffer(
            data, dtype, a["count"] * n, v.get("byteOffset", 0) + a.get("byteOffset", 0)
        ).reshape(-1, n)

    mesh = gltf["meshes"][0]["primitives"][1]
    verts = read(mesh["attributes"]["POSITION"], 3)
    uv = read(mesh["attributes"]["TEXCOORD_0"], 2)
    norms = read(mesh["attributes"]["NORMAL"], 3)
    triangles = read(mesh["indices"], 1).reshape(-1, 3)
    matrix = coo_matrix(
        (
            np.ones(triangles.size, dtype=bool),
            (triangles.ravel(), np.roll(triangles, 1, axis=1).ravel()),
        ),
        shape=(len(verts), len(verts)),
    )
    count, groups = connected_components(matrix, directed=False)
    centers = np.zeros((count, 3))
    np.add.at(centers, groups, verts)
    centers /= np.bincount(groups)[:, None]
    # Merge leaf islands into small three-dimensional crowns for the distant wooded ridge.
    # Each cluster retains the silhouette of its scanned leaves in plant-local coordinates.
    active = centers[np.unique(groups[triangles[:, 0]])]
    _, labels = kmeans2(active, 22, iter=12, minit="++", seed=634)
    faces = []
    points = []
    colors = []
    normals = []
    for label in range(22):
        cloud = active[labels == label][::30]
        if len(cloud) < 5:
            continue
        centre = cloud.mean(0)
        hull = ConvexHull(cloud)
        for face, equation in zip(hull.simplices, hull.equations, strict=True):
            corners = cloud[face].copy()
            normal = equation[:3]
            if np.dot(np.cross(corners[1] - corners[0], corners[2] - corners[0]), normal) < 0:
                corners = corners[::-1]
            smooth = corners - centre
            smooth /= np.maximum(0.001, np.linalg.norm(smooth, axis=1, keepdims=True))
            tone = np.clip(0.73 + 0.16 * (corners[:, 1] - 2) + (0.07 * label % 0.13), 0.44, 0.99)
            faces.extend(range(len(points), len(points) + 3))
            points.extend(corners)
            normals.extend(smooth)
            colors.extend(tone[:, None] * np.array([0.21, 0.38, 0.25]))
    asset = Asset()
    mat = {
        "name": "Tajuk perbukitan",
        "pbrMetallicRoughness": {
            "baseColorFactor": [0.32, 0.47, 0.42, 1.0],
            "roughnessFactor": 1.0,
            "metallicFactor": 0.0,
        },
    }
    asset.g["materials"] = [mat]
    asset.g["meshes"] = [
        {
            "primitives": [
                {
                    "attributes": {
                        "POSITION": asset.accessor(points, "VEC3"),
                        "NORMAL": asset.accessor(normals, "VEC3"),
                        "COLOR_0": asset.accessor(colors, "VEC3"),
                    },
                    "material": 0,
                }
            ]
        }
    ]
    asset.g["nodes"] = [{"name": "Tajuk perbukitan", "mesh": 0}]
    asset.save(output / "tajuk.glb")
    leaf = Image.open(folder / "leaf.png").convert("RGBA")
    norm_map = Image.open(folder / "textures/island_tree_02_leaves_nor_gl_1k.jpg")
    rng = np.random.default_rng(451)
    coin = rng.random(count)
    for label, chance, scale in [("daun-dekat", 0.23, 2.1), ("daun-jauh", 0.049, 3.22)]:
        chosen = triangles[coin[groups[triangles[:, 0]]] < chance]
        idx, f = np.unique(chosen, return_inverse=True)
        pos = centers[groups[idx]] + scale * (verts[idx] - centers[groups[idx]])
        outer = pos - np.array([0.11, 1.88, 0.79])
        exposure = np.clip(np.linalg.norm(outer / np.array([1.8, 1.43, 1.95]), axis=1), 0.15, 1)
        norm = norms[idx].copy()
        radial = outer / np.maximum(0.01, np.linalg.norm(outer, axis=1, keepdims=True))
        sign = np.sign((radial * norm).sum(axis=1))
        norm = norm * 0.53 + radial * sign[:, None] * 0.47
        norm /= np.maximum(0.001, np.linalg.norm(norm, axis=1, keepdims=True))
        shade = (0.53 + 0.47 * exposure) * (0.92 + 0.08 * np.sin(groups[idx] * 17.3))
        color = np.stack((shade * 0.89, shade, shade * 0.86), axis=1)
        asset = Asset()
        mat = asset.material("Lamina dan urat daun", leaf, 0.93, alpha=True, normal=norm_map)
        asset.g["materials"][mat]["alphaCutoff"] = 0.38
        attrs = {
            "POSITION": asset.accessor(pos, "VEC3"),
            "NORMAL": asset.accessor(norm, "VEC3"),
            "TEXCOORD_0": asset.accessor(uv[idx], "VEC2"),
            "COLOR_0": asset.accessor(color, "VEC3"),
        }
        asset.g["meshes"] = [
            {
                "primitives": [
                    {
                        "attributes": attrs,
                        "indices": asset.accessor(f.ravel(), "SCALAR", "uint32"),
                        "material": mat,
                    }
                ]
            }
        ]
        asset.g["nodes"] = [{"name": label, "mesh": 0}]
        asset.save(output / (label + ".glb"))
        print(label, len(pos), len(chosen))


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("source", type=Path)
    p.add_argument("output", type=Path)
    a = p.parse_args()
    build(a.source, a.output)
