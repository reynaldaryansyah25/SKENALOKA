import re
from pathlib import Path

from skenaloka_sim.domain.village import POINTS, ROADS, neighbors, route


def test_python_map_matches_authored_phase_one_markers_and_edges():
    village = Path(__file__).resolve().parents[2] / "apps/desktop/world/village"
    scene = (village / "village.tscn").read_text(encoding="utf-8")
    markers = re.findall(
        r'\[node name="(\w+)" type="Marker3D" parent="Roads"\]\s+position = Vector3\(([^)]+)\)',
        scene,
    )
    points = {name: tuple(map(float, position.split(", "))) for name, position in markers}
    assert points == {name: (x, 0, z) for name, (x, z) in POINTS.items()}
    source = (village / "roads.gd").read_text(encoding="utf-8")
    links = re.findall(r'\["(\w+)", "(\w+)", [\d.]+\]', source)
    assert {frozenset(link) for link in links} == {frozenset(link) for link in ROADS}
    for node in POINTS:
        path = route("gerbang", node)
        assert path[0] == "gerbang" and path[-1] == node
        assert all(b in neighbors(a) for a, b in zip(path, path[1:], strict=False))
