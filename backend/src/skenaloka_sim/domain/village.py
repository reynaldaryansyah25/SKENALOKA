"""Peta publik Desa Lembah. Satu aksi move menempuh satu ruas."""

from collections import deque
from functools import cache

# Koordinat X/Z dalam meter dari tata ruang Phase 1. Sumbu Y permukaan selalu nol.
POINTS = {
    "gerbang": (0, 24),
    "selatan": (0, 9),
    "simpang": (0, 0),
    "utara": (0, -11),
    "ujung": (0, -24),
    "barat": (-10, 0),
    "timur": (11, 0),
    "kios": (4.6, 9),
    "ladang": (-10, 4.6),
    "gudang": (11, -4.6),
    "bengkel": (-4.6, -11),
}
ROADS = (
    ("gerbang", "selatan"),
    ("selatan", "simpang"),
    ("simpang", "utara"),
    ("utara", "ujung"),
    ("simpang", "barat"),
    ("simpang", "timur"),
    ("selatan", "kios"),
    ("barat", "ladang"),
    ("timur", "gudang"),
    ("utara", "bengkel"),
)
WORKPLACE = {
    "petani": "ladang",
    "pedagang": "kios",
    "mekanik": "bengkel",
    "penjaga gudang": "gudang",
    "pengangkut": "gudang",
}
GATHER_SITES = ("ladang", "gudang")
SHOP = "kios"


def neighbors(node: str) -> tuple[str, ...]:
    return tuple(sorted(b if a == node else a for a, b in ROADS if node in (a, b)))


@cache
def route(start: str, end: str) -> tuple[str, ...]:
    """Shortest route in ticks, with lexicographic ties. Includes both endpoints."""
    queue = deque([(start,)])
    visited = {start}
    while queue:
        path = queue.popleft()
        if path[-1] == end:
            return path
        for neighbor in neighbors(path[-1]):
            if neighbor not in visited:
                visited.add(neighbor)
                queue.append((*path, neighbor))
    raise ValueError(f"No road from {start} to {end}")
