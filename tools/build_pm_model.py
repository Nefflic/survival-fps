#!/usr/bin/env python3
"""Генератор сцен ПМ. Запуск из корня проекта: python3 tools/build_pm_model.py
Реальный ПМ: длина 161.5, высота 126.75, ширина 30.5, ствол 93.5 мм.
Модель собрана с увеличением примерно 1.4x. Все размеры в метрах.
S масштабирует весь пистолет разом."""
import pathlib, re, shutil, sys

S = 1.0
ROOT = pathlib.Path(".")
TILT = "1, 0, 0, 0, 0.9781476, 0.2079117, 0, -0.2079117, 0.9781476"
FLAT = "1, 0, 0, 0, 1, 0, 0, 0, 1"
LAY = "1, 0, 0, 0, -4.371139e-08, -1, 0, 1, -4.371139e-08"

SLIDE_PROFILE = [(0.023538847, 0.006555035), (0.01995527, 0.01866716), (0.013333686, 0.027937379),
    (0.004682168, 0.032954384), (-0.004682168, 0.032954384), (-0.013333686, 0.027937379),
    (-0.01995527, 0.01866716), (-0.023538847, 0.006555035), (-0.023538847, -0.0063839993),
    (0.023538847, -0.006384)]
SLIDE_CAVITY = [(0.019615706, 0.0057746735), (0.016629392, 0.016444879), (0.011111405, 0.024611501),
    (0.0039018064, 0.029031245), (-0.0039018064, 0.029031245), (-0.011111405, 0.024611501),
    (-0.016629392, 0.016444879), (-0.019615706, 0.0057746735), (-0.019615706, -0.0057746735),
    (-0.018045802, -0.011384001), (0.018045802, -0.011384), (0.019615706, -0.0057746735)]
SLIDE_WIDTH_K = 0.72

DARK = (0.1, 0.1, 0.11)
SLIDE_STEEL = (0.18, 0.19, 0.21)
METAL = (0.3, 0.3, 0.32)
WOOD = (0.25, 0.17, 0.1)
BARREL_STEEL = (0.08, 0.08, 0.09)
MAG_STEEL = (0.12, 0.12, 0.13)
MAG_PLATE = (0.2, 0.2, 0.22)


def n(v):
    return format(round(v * S, 6), "g")


def vec(x, y, z):
    return "Vector3(%s, %s, %s)" % (n(x), n(y), n(z))


def xf(basis, x, y, z):
    return "Transform3D(%s, %s, %s, %s)" % (basis, n(x), n(y), n(z))


def poly(points, kx):
    return "PackedVector2Array(%s)" % ", ".join("%s, %s" % (n(x * kx), n(y)) for x, y in points)


class Scene:
    def __init__(self):
        self.subs, self.nodes, self.cache = [], [], {}

    def sub(self, kind, body):
        key = (kind, body)
        if key not in self.cache:
            sid = "%s_%d" % (kind, len(self.subs) + 1)
            self.subs.append('[sub_resource type="%s" id="%s"]\n%s\n' % (kind, sid, body))
            self.cache[key] = sid
        return 'SubResource("%s")' % self.cache[key]

    def mat(self, c):
        return self.sub("StandardMaterial3D", "albedo_color = Color(%s, %s, %s, 1)" % c)

    def node(self, name, kind, parent=None, transform=None, **props):
        head = '[node name="%s" type="%s"' % (name, kind)
        if parent:
            head += ' parent="%s"' % parent
        lines = [head + "]"]
        if transform:
            lines.append("transform = " + transform)
        lines += ["%s = %s" % (k, v) for k, v in props.items()]
        self.nodes.append("\n".join(lines) + "\n")

    def mesh_node(self, name, parent, pos, size, color, basis=FLAT):
        mesh = self.sub("BoxMesh", "size = " + vec(*size))
        self.node(name, "MeshInstance3D", parent, xf(basis, *pos), material_override=self.mat(color), mesh=mesh)

    def text(self, header=""):
        return "[gd_scene format=3]\n\n" + header + "".join(s + "\n" for s in self.subs) + "\n" + "\n".join(self.nodes)


def build_slide():
    s = Scene()
    s.node("Slide", "Node3D")
    s.node("Body", "CSGPolygon3D", ".", xf(FLAT, 0, 0, 0.105), polygon=poly(SLIDE_PROFILE, SLIDE_WIDTH_K),
           depth=n(0.21), material=s.mat(SLIDE_STEEL))
    s.node("Cavity", "CSGPolygon3D", "Body", xf(FLAT, 0, 0, -0.007), operation="2",
           polygon=poly(SLIDE_CAVITY, SLIDE_WIDTH_K), depth=n(0.196))
    s.node("EjectionWindow", "CSGBox3D", "Body", xf(FLAT, 0.016, 0.012, -0.1), operation="2", size=vec(0.03, 0.016, 0.058))
    s.node("HammerSlot", "CSGBox3D", "Body", xf(FLAT, 0, 0.005, -0.005), operation="2", size=vec(0.012, 0.026, 0.026))
    s.mesh_node("FrontSight", ".", (0, 0.030454, -0.082), (0.006, 0.015, 0.012), DARK)
    s.mesh_node("RearSightBase", ".", (0, 0.028954, 0.08), (0.022, 0.012, 0.014), DARK)
    s.mesh_node("RearSightLeft", ".", (-0.0072, 0.031954, 0.08), (0.007, 0.018, 0.014), DARK)
    s.mesh_node("RearSightRight", ".", (0.0072, 0.031954, 0.08), (0.007, 0.018, 0.014), DARK)
    s.mesh_node("Extractor", ".", (0.0178, 0.008, -0.032), (0.004, 0.012, 0.014), METAL)
    s.node("EjectionPort", "Marker3D", ".", xf(FLAT, 0.0175, 0.012, 0.005))
    return s.text()


def build_grip():
    s = Scene()
    s.node("Grip", "Node3D")
    s.mesh_node("Frame", ".", (0, 0.005, 0), (0.028, 0.04, 0.2), DARK)
    s.mesh_node("GripBody", ".", (0, -0.065, 0.068), (0.043, 0.10, 0.058), WOOD, TILT)
    s.mesh_node("TriggerGuard", ".", (0, -0.035, -0.008), (0.008, 0.006, 0.06), DARK)
    s.mesh_node("Trigger", ".", (0, -0.026, 0.002), (0.008, 0.022, 0.01), METAL)
    s.mesh_node("Hammer", ".", (0, 0.03, 0.108), (0.01, 0.014, 0.018), METAL)
    return s.text()


def build_barrel():
    s = Scene()
    s.node("Barrel", "Node3D")
    cyl = s.sub("CylinderMesh", "top_radius = %s\nbottom_radius = %s\nheight = %s\nradial_segments = 6\nrings = 1"
                % (n(0.0085), n(0.0085), n(0.04)))
    s.node("Tube", "MeshInstance3D", ".", xf(LAY, 0, 0.03, -0.092), material_override=s.mat(BARREL_STEEL), mesh=cyl)
    s.node("Muzzle", "Marker3D", ".", xf(FLAT, 0, 0.03, -0.116))
    return s.text()


def build_magazine():
    s = Scene()
    s.node("Magazine", "Node3D")
    s.mesh_node("Body", ".", (0, 0, 0), (0.028, 0.108, 0.046), MAG_STEEL)
    s.mesh_node("FloorPlate", ".", (0, -0.054, 0), (0.034, 0.012, 0.052), MAG_PLATE)
    return s.text()


def build_model(ext_lines, ids):
    s = Scene()
    s.node("PistolModel", "Node3D")
    s.node("Slide", "Node3D", ".", xf(FLAT, 0, 0.021384, 0))
    s.nodes[-1] = s.nodes[-1].replace('type="Node3D"', 'instance=ExtResource("%s")' % ids["slide.tscn"]).replace(' type=', ' type=') if False else s.nodes[-1]
    out = ["[gd_scene format=3]\n\n" + "".join(l + "\n" for l in ext_lines) + "\n",
           '[node name="PistolModel" type="Node3D"]\n\n',
           '[node name="Slide" parent="." instance=ExtResource("%s")]\ntransform = %s\n\n' % (ids["slide.tscn"], xf(FLAT, 0, 0.021384, 0)),
           '[node name="Barrel" parent="." instance=ExtResource("%s")]\n\n' % ids["barrel.tscn"],
           '[node name="Grip" parent="." instance=ExtResource("%s")]\n\n' % ids["grip.tscn"],
           '[node name="Magazine" parent="." instance=ExtResource("%s")]\ntransform = %s\n' % (ids["magazine.tscn"], xf(TILT, 0, -0.065, 0.068))]
    return "".join(out)


def main():
    parts = {"slide.tscn": build_slide, "grip.tscn": build_grip, "barrel.tscn": build_barrel, "magazine.tscn": build_magazine}
    found = None
    for p in ROOT.rglob("slide.tscn"):
        if ".godot" in p.parts or "addons" in p.parts:
            continue
        if all((p.parent / name).exists() for name in parts):
            found = p.parent
            break
    if not found:
        sys.exit("Не нашёл папку с slide/grip/barrel/magazine.tscn")
    model = None
    for p in ROOT.rglob("*.tscn"):
        if ".godot" in p.parts or p.parent == found and p.name in parts:
            continue
        t = p.read_text(encoding="utf-8")
        if all(("/" + name) in t for name in parts):
            model = p
            break
    if not model:
        sys.exit("Не нашёл сцену модели, которая подключает все четыре части")
    text = model.read_text(encoding="utf-8")
    ext_lines = [l for l in text.splitlines() if l.startswith("[ext_resource")]
    ids = {}
    for l in ext_lines:
        path = re.search(r'path="([^"]+)"', l).group(1)
        ids[path.rsplit("/", 1)[-1]] = re.search(r'id="([^"]+)"', l).group(1)
    for f in [model] + [found / k for k in parts]:
        bak = f.with_name(f.name + ".bak48")
        if not bak.exists():
            shutil.copy2(f, bak)
    for name, fn in parts.items():
        (found / name).write_text(fn(), encoding="utf-8")
    model.write_text(build_model(ext_lines, ids), encoding="utf-8")
    print("Части:", found)
    print("Модель:", model)


main()
