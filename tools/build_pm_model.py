#!/usr/bin/env python3
"""Генератор сцен ПМ. Запуск из корня проекта: python3 tools/build_pm_model.py
Реальный ПМ: длина 161.5, высота 126.75, ширина 30.5, ствол 93.5 мм.
Модель собрана с увеличением примерно 1.4x. Все размеры в метрах.
S масштабирует весь пистолет разом."""
import math, pathlib, re, shutil, sys

S = 1.0
ROOT = pathlib.Path(".")
TILT = "1, 0, 0, 0, 0.9781476, 0.2079117, 0, -0.2079117, 0.9781476"
TILT7 = "1, 0, 0, 0, 0.99255, 0.12187, 0, -0.12187, 0.99255"
FLAT = "1, 0, 0, 0, 1, 0, 0, 0, 1"
LAY = "1, 0, 0, 0, -4.371139e-08, -1, 0, 1, -4.371139e-08"
XAXIS = "0, -1, 0, 1, 0, 0, 0, 0, 1"
LEVER_TILT = "1, 0, 0, 0, 0.866, 0.5, 0, -0.5, 0.866"
CORNER_REAR = "1, 0, 0, 0, 0.7071, 0.7071, 0, -0.7071, 0.7071"
CORNER_FRONT = "1, 0, 0, 0, 0.7071, -0.7071, 0, 0.7071, 0.7071"

SLIDE_PROFILE = [(0.023538847, 0.006555035), (0.01995527, 0.01866716), (0.013333686, 0.027937379),
    (0.004682168, 0.032954384), (-0.004682168, 0.032954384), (-0.013333686, 0.027937379),
    (-0.01995527, 0.01866716), (-0.023538847, 0.006555035), (-0.023538847, -0.0063839993),
    (0.023538847, -0.006384)]
SLIDE_CAVITY = [(0.019615706, 0.0057746735), (0.016629392, 0.016444879), (0.011111405, 0.024611501),
    (0.0039018064, 0.029031245), (-0.0039018064, 0.029031245), (-0.011111405, 0.024611501),
    (-0.016629392, 0.016444879), (-0.019615706, 0.0057746735), (-0.019615706, -0.0057746735),
    (-0.018045802, -0.011384001), (0.018045802, -0.011384), (0.019615706, -0.0057746735)]
SLIDE_WIDTH_K = 0.8

DARK = (0.1, 0.1, 0.11)
SLIDE_STEEL = (0.18, 0.19, 0.21)
METAL = (0.3, 0.3, 0.32)
WOOD = (0.3, 0.11, 0.07)
STAR = (0.38, 0.14, 0.08)
DARK2 = (0.05, 0.05, 0.055)
LEVER = (0.22, 0.1, 0.06)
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

    def cyl_node(self, name, parent, pos, radius, height, color, basis=FLAT, segments=12):
        mesh = self.sub("CylinderMesh", "top_radius = %s\nbottom_radius = %s\nheight = %s\nradial_segments = %d\nrings = 1"
                        % (n(radius), n(radius), n(height), segments))
        self.node(name, "MeshInstance3D", parent, xf(basis, *pos), material_override=self.mat(color), mesh=mesh)

    def text(self, header=""):
        return "[gd_scene format=3]\n\n" + header + "".join(s + "\n" for s in self.subs) + "\n" + "\n".join(self.nodes)


FLANK_PTS = [(0.018831, -0.0085), (0.018831, 0.006555), (0.015964, 0.01867), (0.010667, 0.027937)]


def flank_normals(pts):
    segs = []
    for a, b in zip(pts, pts[1:]):
        dx, dy = b[0] - a[0], b[1] - a[1]
        ln = math.hypot(dx, dy)
        segs.append((dy / ln, -dx / ln))
    out = [segs[0]]
    for s1, s2 in zip(segs, segs[1:]):
        nx, ny = s1[0] + s2[0], s1[1] + s2[1]
        ln = math.hypot(nx, ny)
        out.append((nx / ln, ny / ln))
    out.append(segs[-1])
    return out


def groove_cuts(s, side, zs):
    name = "CutsR" if side > 0 else "CutsL"
    s.node(name, "CSGCombiner3D", "Body", operation="2")
    norms = flank_normals(FLANK_PTS)
    outer = [(x + nx * 0.001, y + ny * 0.001) for (x, y), (nx, ny) in zip(FLANK_PTS, norms)]
    inner = [(x - nx * 0.0012, y - ny * 0.0012) for (x, y), (nx, ny) in zip(FLANK_PTS, norms)]
    shape = outer + inner[::-1]
    if side < 0:
        shape = [(-x, y) for x, y in shape]
    for i, z in enumerate(zs):
        s.node("Groove%s%d" % (name[-1], i), "CSGPolygon3D", "Body/" + name, xf(FLAT, 0, 0, z - 0.105 + 0.001),
               polygon=poly(shape, 1.0), depth=n(0.002), material=s.mat(DARK2))


def build_slide():
    s = Scene()
    s.node("Slide", "Node3D")
    s.node("Body", "CSGPolygon3D", ".", xf(FLAT, 0, 0, 0.105), polygon=poly(SLIDE_PROFILE, SLIDE_WIDTH_K),
           depth=n(0.21), material=s.mat(SLIDE_STEEL))
    s.node("Cavity", "CSGPolygon3D", "Body", xf(FLAT, 0, 0, -0.007), operation="2",
           polygon=poly(SLIDE_CAVITY, SLIDE_WIDTH_K), depth=n(0.196), material=s.mat(DARK2))
    s.node("EjectionWindow", "CSGBox3D", "Body", xf(FLAT, 0.0178, 0.0265, -0.097), operation="2", size=vec(0.03, 0.012, 0.036), material=s.mat(DARK2))
    s.node("HammerSlot", "CSGBox3D", "Body", xf(FLAT, 0, 0.005, -0.005), operation="2", size=vec(0.012, 0.026, 0.026), material=s.mat(DARK2))
    s.mesh_node("FrontSight", ".", (0, 0.03625, -0.092), (0.007, 0.0105, 0.01), DARK)
    s.mesh_node("RearSightBase", ".", (0, 0.0285, 0.085), (0.024, 0.012, 0.008), DARK)
    s.mesh_node("RearSightLeft", ".", (-0.0085, 0.0315, 0.085), (0.008, 0.02, 0.008), DARK)
    s.mesh_node("RearSightRight", ".", (0.0085, 0.0315, 0.085), (0.008, 0.02, 0.008), DARK)
    s.mesh_node("Extractor", ".", (0.0085, 0.026, 0.028), (0.004, 0.01, 0.006), METAL)
    s.node("EjectionPort", "Marker3D", ".", xf(FLAT, 0.0195, 0.027, 0.012))
    groove_cuts(s, 1, [0.085 - 0.0045 * i for i in range(9)])
    groove_cuts(s, -1, [0.055 - 0.0045 * i for i in range(7)])
    side = round_closed([(-0.1049, -0.007), (0.1051, -0.007), (0.1051, 0.0335), (-0.1049, 0.0335)], [0.003, 0.0005, 0.0005, 0.010])
    s.node("NoseSide", "CSGPolygon3D", "Body", xf(GUARD_BASIS, -0.03, 0, -0.105), operation="1",
           polygon=poly(side, 1.0), depth=n(0.06), material=s.mat(SLIDE_STEEL))
    plan = round_closed([(-0.0192, -0.1049), (0.0192, -0.1049), (0.0192, 0.1051), (-0.0192, 0.1051)], [0.011, 0.011, 0.0005, 0.0005])
    s.node("NosePlan", "CSGPolygon3D", "Body", xf("1, 0, 0, 0, 0, -1, 0, 1, 0", 0, -0.012, -0.105), operation="1",
           polygon=poly(plan, 1.0), depth=n(0.06), material=s.mat(SLIDE_STEEL))
    s.mesh_node("SafetyLever", ".", (-0.02, 0.0074, 0.0715), (0.004, 0.014, 0.026), LEVER, LEVER_TILT)
    s.mesh_node("SafetyThumb", ".", (-0.0192, 0.0125, 0.0819), (0.006, 0.012, 0.012), LEVER, LEVER_TILT)
    return s.text()


GUARD_BASIS = "0, 0, -1, 0, 1, 0, 1, 0, 0"
MASK_LOCAL = "0, 1, 0, 0, 0, -1, -1, 0, 0"


def round_path(points, radius, steps=8):
    out = [points[0]]
    for i in range(1, len(points) - 1):
        a, b, c = points[i - 1], points[i], points[i + 1]
        la, lc = math.dist(a, b), math.dist(b, c)
        r1, r2 = min(radius, la / 2), min(radius, lc / 2)
        p1 = (b[0] + (a[0] - b[0]) * r1 / la, b[1] + (a[1] - b[1]) * r1 / la)
        p2 = (b[0] + (c[0] - b[0]) * r2 / lc, b[1] + (c[1] - b[1]) * r2 / lc)
        for k in range(steps + 1):
            u = k / steps
            out.append(((1 - u) ** 2 * p1[0] + 2 * (1 - u) * u * b[0] + u * u * p2[0],
                        (1 - u) ** 2 * p1[1] + 2 * (1 - u) * u * b[1] + u * u * p2[1]))
    out.append(points[-1])
    return out


def band(points, thickness):
    half = thickness / 2
    left, right = [], []
    for i, p in enumerate(points):
        a = points[max(i - 1, 0)]
        b = points[min(i + 1, len(points) - 1)]
        dx, dy = b[0] - a[0], b[1] - a[1]
        ln = math.hypot(dx, dy) or 1.0
        nx, ny = -dy / ln, dx / ln
        left.append((p[0] + nx * half, p[1] + ny * half))
        right.append((p[0] - nx * half, p[1] - ny * half))
    return left + right[::-1]


def round_path_r(points, radii, steps=8):
    out = [points[0]]
    for i in range(1, len(points) - 1):
        a, b, c = points[i - 1], points[i], points[i + 1]
        la, lc = math.dist(a, b), math.dist(b, c)
        r1, r2 = min(radii[i - 1], la / 2.2), min(radii[i - 1], lc / 2.2)
        p1 = (b[0] + (a[0] - b[0]) * r1 / la, b[1] + (a[1] - b[1]) * r1 / la)
        p2 = (b[0] + (c[0] - b[0]) * r2 / lc, b[1] + (c[1] - b[1]) * r2 / lc)
        for k in range(steps + 1):
            u = k / steps
            out.append(((1 - u) ** 2 * p1[0] + 2 * (1 - u) * u * b[0] + u * u * p2[0],
                        (1 - u) ** 2 * p1[1] + 2 * (1 - u) * u * b[1] + u * u * p2[1]))
    out.append(points[-1])
    return out


def round_closed(points, radii, steps=6):
    out = []
    cnt = len(points)
    for i in range(cnt):
        a, b, c = points[i - 1], points[i], points[(i + 1) % cnt]
        la, lc = math.dist(a, b), math.dist(b, c)
        r1, r2 = min(radii[i], la / 2.2), min(radii[i], lc / 2.2)
        p1 = (b[0] + (a[0] - b[0]) * r1 / la, b[1] + (a[1] - b[1]) * r1 / la)
        p2 = (b[0] + (c[0] - b[0]) * r2 / lc, b[1] + (c[1] - b[1]) * r2 / lc)
        for k in range(steps + 1):
            u = k / steps
            out.append(((1 - u) ** 2 * p1[0] + 2 * (1 - u) * u * b[0] + u * u * p2[0],
                        (1 - u) ** 2 * p1[1] + 2 * (1 - u) * u * b[1] + u * u * p2[1]))
    return out


def prism(s, name, shape, width, color):
    s.node(name, "CSGPolygon3D", ".", xf(GUARD_BASIS, -width / 2, 0, 0), polygon=poly(shape, 1.0),
           depth=n(width), material=s.mat(color))


GRIP_PANEL = [(0.0243, -0.0043), (0.0362, 0.0038), (0.0511, 0.0061), (0.0734, 0.0061), (0.0883, 0.0031),
              (0.1013, -0.0062), (0.1039, -0.0229), (0.1039, -0.0601), (0.1013, -0.0824), (0.0957, -0.0928),
              (0.0437, -0.1028), (0.0381, -0.1028), (0.0355, -0.0861), (0.0318, -0.0601), (0.0288, -0.0304),
              (0.0258, -0.0136)]
GRIP_PANEL_R = [0.004, 0.006, 0.008, 0.008, 0.008, 0.010, 0.006, 0.006, 0.008, 0.008, 0.004, 0.003, 0.004, 0.004, 0.004, 0.004]
GRIP_FRONT = [(0.0243, -0.0136), (0.0273, -0.0304), (0.0303, -0.0601), (0.034, -0.0861), (0.0366, -0.1028)]
GRIP_HEEL = [(0.0381, -0.1035), (0.0957, -0.0935)]
FRAME_FRONT = [(-0.062, 0.016), (0.035, 0.016), (0.035, 0.0065), (-0.036, 0.0075), (-0.062, 0.0135)]
FRAME_FRONT_R = [0.0005, 0.0005, 0.002, 0.003, 0.0005]
FRAME_REAR = [(0.0, 0.016), (0.105, 0.016), (0.1135, 0.0125), (0.115, 0.0045), (0.111, -0.0005), (0.097, 0.0), (0.088, 0.0058), (0.0, 0.0058)]
FRAME_REAR_R = [0.0005, 0.002, 0.003, 0.003, 0.002, 0.003, 0.003, 0.0005]
GUARD_PATH = [(-0.044, 0.007), (-0.044, -0.030), (0.024, -0.030), (0.024, -0.010)]
GUARD_R = [0.016, 0.010]
TRIGGER_PATH = [(-0.002, 0.006), (-0.004, -0.006), (-0.012, -0.0145), (-0.021, -0.0175)]
TRIGGER_R = [0.006, 0.006]


def build_grip():
    s = Scene()
    s.node("Grip", "Node3D")
    prism(s, "Frame", round_closed(FRAME_FRONT, FRAME_FRONT_R), 0.026, DARK)
    prism(s, "FrameRear", round_closed(FRAME_REAR, FRAME_REAR_R), 0.034, DARK)
    prism(s, "GripBody", round_closed(GRIP_PANEL, GRIP_PANEL_R), 0.043, WOOD)
    mask = round_closed([(-0.0215, 0.0), (0.0215, 0.0), (0.0215, 0.1045), (-0.0215, 0.1045)], [0.0005, 0.0005, 0.017, 0.017])
    s.node("RearRound", "CSGPolygon3D", "GripBody", xf(MASK_LOCAL, 0, -0.11, -0.0215), operation="1",
           polygon=poly(mask, 1.0), depth=n(0.13), material=s.mat(WOOD))
    prism(s, "FrontStrap", band(round_path(GRIP_FRONT, 0.006), 0.004), 0.03, DARK)
    prism(s, "HeelPlate", band(GRIP_HEEL, 0.003), 0.034, DARK)
    s.cyl_node("StarLeft", ".", (-0.0222, -0.0638, 0.0697), 0.0095, 0.0014, STAR, XAXIS, 16)
    s.cyl_node("StarRight", ".", (0.0222, -0.0638, 0.0697), 0.0095, 0.0014, STAR, XAXIS, 16)
    s.cyl_node("RearScrew", ".", (0, -0.0386, 0.1047), 0.0055, 0.0016, METAL, LAY, 12)
    s.mesh_node("RearScrewSlot", ".", (0, -0.0386, 0.1055), (0.009, 0.0012, 0.0006), DARK2)
    prism(s, "Guard", band(round_path_r(GUARD_PATH, GUARD_R), 0.006), 0.010, DARK)
    prism(s, "Trigger", band(round_path_r(TRIGGER_PATH, TRIGGER_R), 0.0045), 0.006, METAL)
    s.cyl_node("Hammer", ".", (0, 0.038, 0.108), 0.0075, 0.012, METAL, XAXIS, 12)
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
    s.mesh_node("Body", ".", (0, 0, 0), (0.028, 0.108, 0.04), MAG_STEEL)
    s.mesh_node("FloorPlate", ".", (0, -0.054, 0), (0.034, 0.012, 0.046), MAG_PLATE)
    return s.text()


def build_model(paths):
    order = ["slide.tscn", "barrel.tscn", "grip.tscn", "magazine.tscn"]
    head = "[gd_scene load_steps=5 format=3]\n\n"
    for i, name in enumerate(order, 1):
        head += '[ext_resource type="PackedScene" path="%s" id="%d_%s"]\n' % (paths[name], i, name[:-5])
    body = '\n[node name="PistolModel" type="Node3D"]\n\n'
    body += '[node name="Slide" parent="." instance=ExtResource("1_slide")]\ntransform = %s\n\n' % xf(FLAT, 0, 0.021384, 0)
    body += '[node name="Barrel" parent="." instance=ExtResource("2_barrel")]\n\n'
    body += '[node name="Grip" parent="." instance=ExtResource("3_grip")]\n\n'
    body += '[node name="Magazine" parent="." instance=ExtResource("4_magazine")]\ntransform = %s\n' % xf(TILT7, 0, -0.046, 0.062)
    return head + body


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
    for f in [model] + [found / k for k in parts]:
        bak = f.with_name(f.name + ".bak48")
        if not bak.exists():
            shutil.copy2(f, bak)
    for name, fn in parts.items():
        (found / name).write_text(fn(), encoding="utf-8")
    model.write_text(build_model({k: "res://" + (found / k).as_posix() for k in parts}), encoding="utf-8")
    print("Части:", found)
    print("Модель:", model)


main()
