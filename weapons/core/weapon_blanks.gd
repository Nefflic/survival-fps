extends RefCounted

const DEFAULT_SPEC := {"len": 0.5, "stock": 0.2, "mag": "box"}

const METAL := Color(0.14, 0.15, 0.17)
const POLYMER := Color(0.09, 0.09, 0.1)
const WOOD := Color(0.38, 0.24, 0.12)

const SPECS := {
	"revolver": {"len": 0.22, "stock": 0.0, "mag": "cyl", "wood": true},
	"glock": {"len": 0.2, "stock": 0.0, "mag": "none"},
	"beretta": {"len": 0.21, "stock": 0.0, "mag": "none"},
	"deagle": {"len": 0.27, "stock": 0.0, "mag": "none", "thick": 1.4},
	"saiga": {"len": 0.7, "stock": 0.25, "mag": "curve"},
	"mossberg": {"len": 0.75, "stock": 0.24, "mag": "none", "fore": true},
	"auto_shotgun": {"len": 0.65, "stock": 0.22, "mag": "none", "fore": true},
	"ump": {"len": 0.42, "stock": 0.22, "mag": "box"},
	"bizon": {"len": 0.45, "stock": 0.2, "mag": "long"},
	"kriss": {"len": 0.38, "stock": 0.15, "mag": "none", "thick": 1.2},
	"uzi": {"len": 0.33, "stock": 0.16, "mag": "none"},
	"veresk": {"len": 0.36, "stock": 0.12, "mag": "box"},
	"kiparis": {"len": 0.32, "stock": 0.14, "mag": "box"},
	"mp5": {"len": 0.45, "stock": 0.2, "mag": "curve"},
	"mosin": {"len": 0.95, "stock": 0.3, "mag": "none", "wood": true},
	"winchester": {"len": 0.8, "stock": 0.26, "mag": "none", "wood": true},
	"remington": {"len": 0.85, "stock": 0.3, "mag": "none", "wood": true, "scope": true},
	"sks": {"len": 0.85, "stock": 0.28, "mag": "none", "wood": true},
	"ak74": {"len": 0.75, "stock": 0.26, "mag": "curve", "wood": true},
	"m4a1": {"len": 0.72, "stock": 0.25, "mag": "box"},
	"galil": {"len": 0.72, "stock": 0.22, "mag": "curve"},
	"aug": {"len": 0.55, "stock": 0.15, "mag": "box", "scope": true},
	"vikhr": {"len": 0.45, "stock": 0.16, "mag": "curve", "sup": true},
	"svd": {"len": 0.95, "stock": 0.3, "mag": "box", "wood": true, "scope": true},
	"awm": {"len": 1.0, "stock": 0.3, "mag": "box", "scope": true},
	"vyhlop": {"len": 0.6, "stock": 0.1, "mag": "none", "scope": true, "sup": true},
	"vintorez": {"len": 0.7, "stock": 0.26, "mag": "box", "wood": true, "scope": true, "sup": true},
	"vs8": {"len": 1.0, "stock": 0.25, "mag": "box", "scope": true},
	"pecheneg": {"len": 0.9, "stock": 0.3, "mag": "belt", "bipod": true},
	"rpd": {"len": 0.9, "stock": 0.25, "mag": "drum", "wood": true, "bipod": true},
	"pkm": {"len": 0.95, "stock": 0.3, "mag": "belt", "bipod": true},
	"m249": {"len": 0.85, "stock": 0.25, "mag": "belt", "bipod": true},
}


static func make_part(parent: Node3D, mesh: Mesh, at: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.rotation_degrees = rot_deg
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.7
	node.material_override = material
	parent.add_child(node)
	return node


static func box(parent: Node3D, size: Vector3, at: Vector3, color: Color, tilt: float = 0.0) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return make_part(parent, mesh, at, color, Vector3(tilt, 0.0, 0.0))


static func tube(parent: Node3D, radius: float, length: float, at: Vector3, color: Color, along_x: bool = false) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 8
	mesh.rings = 1
	var rot := Vector3(0.0, 0.0, 90.0) if along_x else Vector3(90.0, 0.0, 0.0)
	return make_part(parent, mesh, at, color, rot)


static func build(id: String) -> Node3D:
	var spec: Dictionary = SPECS.get(id, DEFAULT_SPEC)
	var length: float = float(spec.get("len", 0.5))
	var stock_len: float = float(spec.get("stock", 0.2))
	var wood: bool = bool(spec.get("wood", false))
	var thick: float = float(spec.get("thick", 1.0))
	var furniture: Color = WOOD if wood else POLYMER
	var root := Node3D.new()
	root.name = "Blank_" + id
	var front: float = -length * 0.45
	var back: float = 0.14

	box(root, Vector3(0.05 * thick, 0.065, back - front), Vector3(0.0, 0.03, (front + back) * 0.5), METAL)
	tube(root, 0.011 * thick, length + front, Vector3(0.0, 0.045, (front - length) * 0.5), METAL)
	box(root, Vector3(0.04, 0.11, 0.05), Vector3(0.0, -0.045, 0.1), furniture, -12.0)

	match String(spec.get("mag", "box")):
		"box":
			box(root, Vector3(0.035, 0.12, 0.05), Vector3(0.0, -0.07, front * 0.35), POLYMER)
		"curve":
			box(root, Vector3(0.035, 0.15, 0.05), Vector3(0.0, -0.08, front * 0.35 - 0.03), POLYMER, 14.0)
		"long":
			box(root, Vector3(0.035, 0.2, 0.05), Vector3(0.0, -0.1, front * 0.35), POLYMER)
		"drum":
			tube(root, 0.065, 0.06, Vector3(0.0, -0.08, front * 0.3), POLYMER, true)
		"belt":
			box(root, Vector3(0.07, 0.1, 0.12), Vector3(0.0, -0.075, front * 0.3), METAL)
		"cyl":
			tube(root, 0.03, 0.07, Vector3(0.0, 0.035, front * 0.5), METAL)

	if stock_len > 0.0:
		box(root, Vector3(0.04, 0.08, stock_len), Vector3(0.0, 0.01, back + stock_len * 0.5), furniture)
		box(root, Vector3(0.042, 0.1, 0.02), Vector3(0.0, 0.0, back + stock_len), METAL)

	if bool(spec.get("fore", false)) or (wood and length > 0.6):
		box(root, Vector3(0.055, 0.045, 0.2), Vector3(0.0, 0.025, front - 0.1), furniture)

	if bool(spec.get("scope", false)):
		tube(root, 0.02, 0.22, Vector3(0.0, 0.1, -0.02), METAL)
		box(root, Vector3(0.02, 0.03, 0.04), Vector3(0.0, 0.075, 0.0), METAL)

	if bool(spec.get("bipod", false)):
		for side in [-1.0, 1.0]:
			box(root, Vector3(0.015, 0.1, 0.015), Vector3(side * 0.035, -0.02, front - 0.08), METAL, 25.0)

	var tip: float = -length
	if bool(spec.get("sup", false)):
		tube(root, 0.02, 0.18, Vector3(0.0, 0.045, tip - 0.09), POLYMER)
		tip -= 0.18

	var muzzle := Marker3D.new()
	muzzle.name = "Muzzle"
	muzzle.position = Vector3(0.0, 0.045, tip - 0.01)
	root.add_child(muzzle)
	return root
