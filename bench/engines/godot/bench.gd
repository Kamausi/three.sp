# The eight kinds of work of bench/, for Godot, in its own script language: nodes (WAY 0), or a MultiMesh whose places are worked out in the
# script (WAY 1: what its handbook says about many things).
#   godot --headless --path . --script bench.gd -- THINGS FRAMES KIND WAY
# A frame is from one call of _process to the next: the script, and everything the engine does after it. Without a screen it leaves out finding
# what's in view and handing it to the graphics card. With one (RENDER=1), the time that takes comes from the engine's own clock.
extends SceneTree

var n := 50000
var frames := 200
var kind := ""
var way := 0
var things: Array[Node3D] = []
var cam: Camera3D
var time := 0.0
var last := 0
var ms := PackedFloat64Array()
var draws := PackedFloat64Array()
var many: MultiMesh
var top: Node3D
var answer := 0.0
var space: PhysicsDirectSpaceState3D
var shown := false

func at(i: int) -> Vector3: return Vector3(i % 100 * 2.0 - 100.0, i / 100 % 50 * 2.0 - 50.0, -(i / 5000) * 2.0)

func box(x: float, y: float, z: float) -> Mesh:
	var m := BoxMesh.new(); m.size = Vector3(x, y, z); return m
func ball(r: float, a: int, b: int) -> Mesh:
	var m := SphereMesh.new(); m.radius = r; m.height = 2.0 * r; m.radial_segments = a; m.rings = b - 1; return m

# a torus knot, as three.js makes it (Godot has none)
func knot(radius: float, tube: float, along: int, around: int, p: float, q: float) -> ArrayMesh:
	var point := func(u: float) -> Vector3: return Vector3(radius * (2.0 + cos(q / p * u)) * 0.5 * cos(u), radius * (2.0 + cos(q / p * u)) * sin(u) * 0.5, radius * sin(q / p * u) * 0.5)
	var pos := PackedVector3Array(); var nor := PackedVector3Array(); var ind := PackedInt32Array()
	for i in along + 1:
		var u := i / float(along) * p * TAU; var p1: Vector3 = point.call(u); var p2: Vector3 = point.call(u + 0.01); var t := p2 - p1; var b := t.cross(p2 + p1).normalized(); var nn := b.cross(t).normalized()
		for j in around + 1:
			var v := j / float(around) * TAU; var x := p1 - tube * cos(v) * nn + tube * sin(v) * b; pos.push_back(x); nor.push_back((x - p1).normalized())
	for j in range(1, along + 1):
		for i in range(1, around + 1):
			var a := (around + 1) * (j - 1) + (i - 1); var bb := (around + 1) * j + (i - 1); var c := (around + 1) * j + i; var d := (around + 1) * (j - 1) + i
			ind.append_array([a, d, bb, bb, d, c])   # (seen from the front, Godot goes round a triangle the other way)
	var l := []; l.resize(Mesh.ARRAY_MAX); l[Mesh.ARRAY_VERTEX] = pos; l[Mesh.ARRAY_NORMAL] = nor; l[Mesh.ARRAY_INDEX] = ind
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, l); return m

func add(m: Mesh, p: Vector3, into: Node) -> MeshInstance3D:
	var o := MeshInstance3D.new(); o.mesh = m; o.position = p; into.add_child(o); things.push_back(o); return o

func rows(solid: bool) -> void:
	top = Node3D.new(); var b := box(1, 1, 1); var paint := StandardMaterial3D.new()
	if not solid: paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; paint.albedo_color.a = 0.5
	b.material = paint
	if way == 1:
		many = MultiMesh.new(); many.transform_format = MultiMesh.TRANSFORM_3D; many.mesh = b; many.instance_count = n
		var o := MultiMeshInstance3D.new(); o.multimesh = many; for i in n: many.set_instance_transform(i, Transform3D(Basis(), at(i)))
		top.add_child(o)
	else: for i in n: add(b, at(i), top)
	root.add_child(top)

func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); n = int(a[0]); frames = int(a[1]); kind = a[2]; way = int(a[3])
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true); shown = DisplayServer.get_name() != "headless"
	cam = Camera3D.new(); cam.fov = 50.0; cam.near = 0.1; cam.far = 1000.0; root.add_child(cam); cam.position = Vector3(0, 0, 120)
	match kind:
		"turn", "look": rows(true)
		"glass": rows(false)
		"wave":
			top = Node3D.new(); var shapes := [box(1, 1, 1), ball(0.5, 16, 8), box(0.5, 2, 0.5), ball(0.7, 8, 6)]
			for i in n: add(shapes[i % 4], Vector3(), top)
			root.add_child(top); cam.look_at_from_position(Vector3(0, 40, 90), Vector3())
		"groups":
			top = Node3D.new(); var b := box(1, 1, 1); var g: Node3D
			for i in n:
				if i % 50 == 0: g = Node3D.new(); g.position = at(i); top.add_child(g); things.push_back(g)
				else: var o := MeshInstance3D.new(); o.mesh = b; o.position = Vector3(i % 7 - 3, i % 5 - 2, i % 3 - 1); g.add_child(o)
			root.add_child(top)
		"pick":
			frames = mini(frames, frames / 5 + 1); top = Node3D.new(); var k := knot(0.6, 0.2, 64, 8, 2.0, 3.0); var s := k.create_trimesh_shape()
			for i in 1000:
				var o := add(k, Vector3(i % 10 * 2 - 9, i / 10 % 10 * 2 - 9, -(i / 100 * 2)), top); o.rotation_order = EULER_ORDER_XYZ; o.rotation = Vector3(i, i * 0.5, 0)
				var body := StaticBody3D.new(); var c := CollisionShape3D.new(); c.shape = s; body.add_child(c); body.set_meta("id", i); o.add_child(body)
			root.add_child(top); cam.position = Vector3(0, 0, 25)
		"make", "shapes": frames = mini(frames, frames / 5 + 1)

func _process(_delta: float) -> bool:
	var t := Time.get_ticks_usec()
	if last > 0 and kind != "shapes" and kind != "pick":
		ms.push_back((t - last) / 1000.0)
		if shown: draws.push_back(RenderingServer.get_frame_setup_time_cpu() + RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()))
	if ms.size() > frames + 3:
		var from := ms.slice(3); from.sort(); draws.sort(); var s := 0.0
		if way == 0: for o in things: s += o.global_transform.basis.x.x + o.global_transform.basis.y.z * 2.0 + o.global_transform.origin.y * 3.0
		print(kind, " ", from[0], " ", from[from.size() / 2], " ", s if kind != "pick" and kind != "shapes" else answer, " ", draws[draws.size() / 2] if shown and draws.size() else -1.0); return true
	time += 0.016
	if kind == "make" and top: top.free(); things.clear()
	last = Time.get_ticks_usec()
	match kind:
		"turn":
			if way == 1: for i in n: many.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(time + i, time * 0.5, 0.0)), at(i)))
			else: for i in n: things[i].rotation = Vector3(time + i, time * 0.5, 0.0)
		"wave":
			for i in n:
				var x := i % 250 - 124.5; var z := i / 250 - 99.5
				things[i].position = Vector3(x, sin(sqrt(x * x + z * z) * 0.35 - time * 2.0) * 1.6, z)
		"groups": for g in n / 50: things[g].rotation = Vector3(time + 50 * g, time * 0.5, 0.0)
		"look", "glass": cam.look_at_from_position(Vector3(sin(time) * 120.0, 20.0, cos(time) * 120.0), Vector3())
		"make": rows(true)
		"shapes":
			var k := knot(1.0, 0.3, 1024, 64, 2.0, 3.0); var b := ball(1.0, 256, 128); var l := b.surface_get_arrays(0); answer = k.surface_get_array_len(0) + l[0].size(); ms.push_back((Time.get_ticks_usec() - last) / 1000.0)
		"pick":
			space = root.world_3d.direct_space_state; var half := tan(deg_to_rad(25.0)); answer = 0.0
			for i in 100:
				var d := Vector3((i % 10 - 4.5) * 0.12 * half * 1.5, (i / 10 - 4.5) * 0.15 * half, -1.0).normalized(); var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(0, 0, 25), Vector3(0, 0, 25) + d * 1000.0))
				if not h.is_empty(): answer += h.collider.get_meta("id") + h.position.distance_to(Vector3(0, 0, 25))
			ms.push_back((Time.get_ticks_usec() - last) / 1000.0)
	return false
