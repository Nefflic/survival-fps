extends RefCounted

const MODULE_WIDTH: float = 3.0
const FLOOR_HEIGHT: float = 3.0
const PLINTH_H: float = 0.8
const PLINTH_OUT: float = 0.12
const CORNICE_H: float = 0.35
const CORNICE_OUT: float = 0.3
const WIN_W: float = 1.1
const WIN_H: float = 1.5
const DOOR_W: float = 1.4
const DOOR_H: float = 2.4
const STEP_OUT: float = 0.4
const MIN_FACE: float = 1.4
const EXTRA_DOOR_CHANCE: float = 0.2
const SHUTTER_CHANCE: float = 0.08
const SHUTTERS := [Color(0.20, 0.34, 0.24), Color(0.32, 0.21, 0.13), Color(0.24, 0.32, 0.40)]

var box_xf: Array[Transform3D] = []
var box_col: Array[Color] = []
var quad_xf: Array[Transform3D] = []
var quad_col: Array[Color] = []
var door_of: Dictionary = {}


func add_box(origin: Vector3, n: Vector3, along: float, yc: float, size: Vector3, color: Color) -> void:
    var t := Vector3(n.z, 0.0, -n.x)
    var basis := Basis(t * size.x, Vector3.UP * size.y, n * size.z)
    box_xf.append(Transform3D(basis, origin + t * along + Vector3.UP * yc + n * (size.z * 0.5 - 0.02)))
    box_col.append(color)


func add_quad(origin: Vector3, n: Vector3, along: float, yc: float, w: float, h: float, out: float, color: Color) -> void:
    var t := Vector3(n.z, 0.0, -n.x)
    var basis := Basis(t * w, Vector3.UP * h, n)
    quad_xf.append(Transform3D(basis, origin + t * along + Vector3.UP * yc + n * out))
    quad_col.append(color)


func add_face(origin: Vector3, n: Vector3, width: float, height: float, building_id: int, base: Color) -> void:
    if width < MIN_FACE or height < PLINTH_H + CORNICE_H + 1.5:
        return
    var rng := RandomNumberGenerator.new()
    rng.seed = hash([roundi(origin.x * 4.0), roundi(origin.z * 4.0), roundi(n.x), roundi(n.z)])
    var trim: Color = base.lightened(0.18)
    var dark: Color = base.darkened(0.35)
    var frame: Color = base.lightened(0.38)
    var wood := Color(0.26, 0.17, 0.10)
    var shutter: Color = SHUTTERS[maxi(building_id, 0) % SHUTTERS.size()]

    add_box(origin, n, 0.0, PLINTH_H * 0.5, Vector3(width, PLINTH_H, PLINTH_OUT), dark)
    add_box(origin, n, 0.0, height - CORNICE_H * 0.5 + 0.05, Vector3(width, CORNICE_H, CORNICE_OUT), trim)

    var usable: float = height - PLINTH_H - CORNICE_H
    var floors: int = maxi(1, roundi(usable / FLOOR_HEIGHT))
    var floor_h: float = usable / float(floors)
    var modules: int = maxi(1, roundi(width / MODULE_WIDTH))
    var mw: float = width / float(modules)

    var door_idx: int = -1
    if building_id >= 0 and mw >= DOOR_W + 0.8:
        if not door_of.has(building_id) or rng.randf() < EXTRA_DOOR_CHANCE:
            door_idx = rng.randi_range(0, modules - 1)
            door_of[building_id] = true

    for i in range(modules):
        var a: float = -width * 0.5 + mw * (float(i) + 0.5)
        if i == door_idx:
            add_quad(origin, n, a, (DOOR_H + 0.2) * 0.5, DOOR_W + 0.3, DOOR_H + 0.2, 0.08, trim)
            add_quad(origin, n, a, DOOR_H * 0.5, DOOR_W, DOOR_H, 0.12, wood)
            add_box(origin, n, a, 0.08, Vector3(DOOR_W + 0.8, 0.16, STEP_OUT), dark.lightened(0.1))
        if mw < WIN_W + 0.6:
            continue
        for f in range(floors):
            if f == 0 and i == door_idx:
                continue
            if rng.randf() < SHUTTER_CHANCE:
                continue
            var yc: float = PLINTH_H + floor_h * (float(f) + 0.5)
            var tone: float = rng.randf_range(0.85, 1.25)
            add_quad(origin, n, a, yc, WIN_W + 0.3, WIN_H + 0.3, 0.08, frame)
            add_quad(origin, n, a, yc, WIN_W, WIN_H, 0.12, Color(0.10, 0.13, 0.17) * tone)
            if mw >= WIN_W + 1.5:
                add_quad(origin, n, a - (WIN_W * 0.5 + 0.43), yc, 0.5, WIN_H + 0.1, 0.10, shutter)
                add_quad(origin, n, a + (WIN_W * 0.5 + 0.43), yc, 0.5, WIN_H + 0.1, 0.10, shutter)


func flush(parent: Node) -> void:
    if not box_xf.is_empty():
        var mesh := BoxMesh.new()
        mesh.size = Vector3.ONE
        make_instance(parent, mesh, box_xf, box_col)
    if not quad_xf.is_empty():
        var qm := QuadMesh.new()
        qm.size = Vector2.ONE
        make_instance(parent, qm, quad_xf, quad_col)


func make_instance(parent: Node, mesh: Mesh, xforms: Array[Transform3D], cols: Array[Color]) -> void:
    var mm := MultiMesh.new()
    mm.transform_format = MultiMesh.TRANSFORM_3D
    mm.use_colors = true
    mm.mesh = mesh
    mm.instance_count = xforms.size()
    for i in range(xforms.size()):
        mm.set_instance_transform(i, xforms[i])
        mm.set_instance_color(i, cols[i])
    var inst := MultiMeshInstance3D.new()
    inst.multimesh = mm
    var mat := StandardMaterial3D.new()
    mat.vertex_color_use_as_albedo = true
    inst.material_override = mat
    inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(inst)
