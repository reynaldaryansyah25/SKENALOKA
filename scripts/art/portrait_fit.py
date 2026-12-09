"""Offline portrait registration in hm08 coordinates (decimetres, +Z forward)."""

import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.interpolate import RBFInterpolator
from scipy.ndimage import gaussian_filter1d


class PortraitFit:
    def __init__(self, path: Path):
        fit = json.loads(path.read_text(encoding="utf-8"))
        self.resident = fit.get("source", "")
        self.eyes = fit.get("eyes", [(222, 263, 141.2, 4.9), (297, 332, 138.0, 4.8)])
        self.camera = np.array(fit["source_uv_transform"])
        self.origin = np.array(fit["origin"])
        outline = np.array(fit["portrait_outline"])
        outline[:, 1] -= np.maximum(115 - outline[:, 1], 0) * 0.8
        mask = Image.new("L", (480, 480))
        ImageDraw.Draw(mask).polygon([tuple(p) for p in outline], fill=255)
        self.region = (
            np.array(mask.filter(ImageFilter.MinFilter(7)).filter(ImageFilter.GaussianBlur(3)))
            / 255
        )
        marks = np.array(fit["controls"])
        src, dst = marks[:, 1:4], marks[:, 4:7]
        # Reliable near-side measurements constrain their contralateral neighbours.
        mirror = np.array([-1, 1, 1])
        src = np.vstack((src, src * mirror))
        dst = np.vstack((dst, dst * mirror))
        anchor = np.array(
            [[x, y, z] for x in [-0.9, 0, 0.9] for y in [5.65, 7.1, 8.5] for z in [-0.25, 0.12]]
        )
        self.offset = RBFInterpolator(
            np.vstack((src, anchor)),
            np.vstack((dst - src, anchor * 0)),
            kernel="thin_plate_spline",
            smoothing=0.008,
        )

    def project(self, xyz):
        points = (xyz - self.origin) @ self.camera
        return points[..., :2] * [1, -1]

    def depth_map(self, verts, faces):
        image = np.full((480, 480), -1e5)
        camera = (verts - self.origin) @ self.camera
        for ids in faces:
            tri = camera[ids]
            xy = tri[:, :2] * [1, -1]
            lo = np.maximum(0, np.floor(xy.min(0)).astype(int))
            hi = np.minimum(479, np.ceil(xy.max(0)).astype(int))
            if (hi < lo).any():
                continue
            ix, iy = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1))
            m = np.stack((xy[1] - xy[0], xy[2] - xy[0]), axis=1)
            if abs(np.linalg.det(m)) < 1e-5:
                continue
            bw = (np.stack((ix, iy), -1) - xy[0]) @ np.linalg.inv(m).T
            bary = np.stack((1 - bw.sum(-1), bw[..., 0], bw[..., 1]), -1)
            inside = bary.min(-1) >= -0.015
            xx, yy = ix[inside], iy[inside]
            image[yy, xx] = np.maximum(image[yy, xx], bary[inside] @ tri[:, 2])
        return image

    def sample_skin(self, points, photo, depth):
        result = np.zeros((len(points), 3))
        opacity = np.zeros(len(points))
        temple = np.clip((points[:, 0] - 0.36) / 0.29, 0, 1)
        for index, source in enumerate((points, points * [-1, 1, 1])):
            xyz = (source - self.origin) @ self.camera
            ix, iy = (xyz[:, :2] * [1, -1]).astype(int).clip(0, 479).T
            behind = depth[iy, ix] - xyz[:, 2]
            amount = self.region[iy, ix] * np.clip((4.0 - behind) / 3, 0, 1)
            weight = amount * (temple if index else 1 - temple)
            px, py = (xyz[:, :2] * [2, -2]).astype(int).clip(0, 959).T
            result += photo[py, px] * weight[:, None]
            opacity += weight
        return result / np.maximum(opacity[:, None], 1e-5), opacity

    def sculpt(self, points):
        result = points.copy()
        mask = (points[:, 1] > 5.77) & (points[:, 2] > 0.08)
        p = points[mask]
        delta = self.offset(p)
        strength = np.clip((p[:, 1] - 5.77) / 0.39, 0, 1) * np.clip((p[:, 2] - 0.08) / 0.48, 0, 1)
        result[mask] += np.clip(delta, -0.22, 0.22) * strength[:, None]
        return result

    def hair(self, v):
        # Measured upper silhouette and swept hairline on the 480 x 480 reference.
        px, py = self.project(v).T
        columns = np.array(
            [159, 167, 178, 190, 203, 216, 230, 245, 260, 277, 293, 308, 321, 332, 341, 348]
        )
        top = np.array([90, 72, 54, 40, 30, 24, 19, 16, 14, 15, 18, 24, 33, 46, 62, 85])
        fringe = np.array([151, 151, 153, 165, 112, 91, 81, 69, 65, 60, 59, 63, 72, 86, 107, 143])
        near = v[:, 2] > 0.60
        high = []
        low = []
        for x in columns:
            window = near & (abs(px - x) < 12)
            if window.sum() < 3:
                window = near & (abs(px - x) < 26)
            vals = py[window]
            high.append(np.percentile(vals, 2) if len(vals) else 25)
            low.append(np.percentile(vals, 96) if len(vals) else 110)
        upper = np.interp(px, columns, gaussian_filter1d(high, 1))
        lower = np.interp(px, columns, gaussian_filter1d(low, 0.7))
        t = np.clip((py - upper) / np.maximum(lower - upper, 8), 0, 1)
        height = (1 - t) * np.interp(px, columns, top) + t * np.interp(px, columns, fringe)
        influence = np.clip((v[:, 2] - 0.3) / 0.7, 0, 1)
        # Raise the fringe away from the brow, preserving the cropped nape.
        v[:, 1] += np.clip((py - height) / self.camera[1, 1], -0.30, 0.38) * influence
        v[:, 0] += 0.055 * influence * np.sin(t * np.pi)
        return v
