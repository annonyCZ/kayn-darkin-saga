extends SceneTree
## Generates the project's .tscn scenes. Run:
##   godot --headless --path . --script res://tools/build_scenes.gd
## Scenes are real files committed to the project; edit them freely in the editor
## afterwards (re-running this overwrites them).

func _own(node: Node, root: Node) -> void:
	for c in node.get_children():
		c.owner = root
		if c.scene_file_path == "":
			_own(c, root)

func _save(root: Node, path: String) -> void:
	_own(root, root)
	var ps := PackedScene.new()
	var err := ps.pack(root)
	assert(err == OK)
	err = ResourceSaver.save(ps, path)
	print("saved ", path, " -> ", error_string(err))
	root.free()

func _mat(color: Color, rough: float = 0.8, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	return m

func _mesh(shape: Mesh, mat: Material, pos: Vector3 = Vector3.ZERO, name := "Mesh") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = shape
	mi.material_override = null
	shape.surface_set_material(0, mat) if shape.get_surface_count() > 0 else null
	mi.position = pos
	return mi

func _capsule(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	return c

func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b

func _node3d(name: String, pos: Vector3 = Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.name = name
	n.position = pos
	return n

func _sphere(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	return m

func _cone_mesh(r: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.0
	c.bottom_radius = r
	c.height = h
	return c

## Flat crescent blade lying in the XZ plane. Centre line is an arc of radius R from angle 0 to -sweep,
## tapering to a point. Used for the scythe.
func _crescent(center: Vector3, R: float, sweep_deg: float, half_w: float, thick: float, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 14
	var outer: Array[Vector3] = []
	var inner: Array[Vector3] = []
	for k in n + 1:
		var t := float(k) / n
		var a := deg_to_rad(-sweep_deg) * t
		var hw := half_w * (1.0 - t * t)
		outer.append(center + Vector3(cos(a), 0, sin(a)) * (R + hw))
		inner.append(center + Vector3(cos(a), 0, sin(a)) * (R - hw))
	var up := Vector3(0, thick, 0)
	for k in n:
		for face: Array in [[outer[k] + up, outer[k + 1] + up, inner[k] + up], [outer[k + 1] + up, inner[k + 1] + up, inner[k] + up],
				[outer[k] - up, inner[k] - up, outer[k + 1] - up], [outer[k + 1] - up, inner[k] - up, inner[k + 1] - up]]:
			for p: Vector3 in face:
				st.add_vertex(p)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Blade"
	mi.mesh = st.commit()
	mi.material_override = mat
	return mi

func _hitbox(mask: int, size: Vector3, pos: Vector3) -> Hitbox:
	var hb := Hitbox.new()
	hb.name = "Hitbox"
	hb.collision_layer = 0
	hb.collision_mask = mask
	hb.position = pos
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	hb.add_child(cs)
	return hb

func _init() -> void:
	_build_player()
	_build_enemy()
	_build_enemy(true)
	_build_camera_rig()
	_build_hud()
	_build_pause_menu()
	_build_main_menu()
	_build_altar()
	_build_arena()
	_build_main()
	quit()

func _cyl(top: float, bottom: float, h: float, seg: int = 10) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c

func _part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE, nm := "Part") -> MeshInstance3D:
	var mi := _mesh(mesh, mat, pos, nm)
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	parent.add_child(mi)
	return mi

## Row of hanging strips with a ragged hem (torn cloth). Origin at the top edge, hangs along -Y.
func _tattered(parent: Node3D, width: float, len_min: float, len_max: float, n: int, mat: Material, seed_v: int, pos: Vector3, nm: String) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var root := _node3d(nm, pos)
	for i in n:
		var w := width / n
		var l := rng.randf_range(len_min, len_max)
		var strip := _mesh(_box(Vector3(w * 1.04, l, 0.025)), mat, Vector3(-width * 0.5 + w * (i + 0.5), -l * 0.5, rng.randf_range(-0.012, 0.012)), "Strip%d" % i)
		strip.rotation_degrees = Vector3(0, 0, rng.randf_range(-3.0, 3.0))
		root.add_child(strip)
	parent.add_child(root)
	return root

func _node3D_head(skin: Material, hair: Material, red: Material, maskm: Material) -> Node3D:
	var head := _node3d("Head", Vector3(0, 1.82, 0))
	head.add_child(_mesh(_sphere(0.15), skin, Vector3.ZERO, "Skull"))
	# black face mask over nose and mouth, red eyes above it, hard brow
	_part(head, _sphere(0.158), maskm, Vector3(0, -0.085, -0.012), Vector3.ZERO, Vector3(1.0, 0.52, 0.98), "Mask")
	for sx in [-1.0, 1.0]:
		_part(head, _box(Vector3(0.062, 0.016, 0.02)), red, Vector3(sx * 0.055, 0.025, -0.14), Vector3(0, 0, sx * -10.0), Vector3.ONE, "Eye")
		_part(head, _box(Vector3(0.075, 0.016, 0.03)), hair, Vector3(sx * 0.055, 0.06, -0.14), Vector3(0, 0, sx * 14.0), Vector3.ONE, "Brow")
	# swept, layered silver hair: fringe + crown + back spikes
	var spikes := [
		[-0.09, 0.12, -0.05, -50, 0, 38], [-0.03, 0.14, -0.09, -60, 0, 12], [0.04, 0.14, -0.09, -58, 0, -12], [0.1, 0.11, -0.05, -48, 0, -40],
		[-0.12, 0.08, 0.02, -15, 0, 60], [0.12, 0.08, 0.02, -15, 0, -60], [-0.06, 0.15, 0.03, 10, 0, 22], [0.05, 0.16, 0.03, 12, 0, -20],
		[0.0, 0.14, 0.08, 40, 0, 0], [-0.09, 0.1, 0.08, 38, 0, 28], [0.09, 0.1, 0.08, 38, 0, -28], [0.0, 0.17, -0.02, -8, 0, 0],
	]
	for sp: Array in spikes:
		_part(head, _cone_mesh(0.04, 0.22), hair, Vector3(sp[0], sp[1], sp[2]), Vector3(sp[3] - 18.0, sp[4], sp[5]), Vector3(1.25, 1.0, 0.5), "Hair")
	return head

## Characters are plain blockouts (capsules, spheres, boxes) at true scale: player 1.8 m, Husk 1.85 m,
## Brute ~2.2 m, boss ~3.8 m. Set false to get the detailed procedural dress-up back (kept for later).
const SIMPLE_MODELS := true

## Strips a built character down to its rig nodes and a few primitives; node names and the rig stay intact.
func _simplify_player(model: Node3D) -> void:
	var keep := ["Body", "Head", "LegL", "LegR", "ArmL", "Cape", "SwordPivot"]
	for c in model.get_children():
		if not keep.has(String(c.name)):
			model.remove_child(c)
			c.free()
	var coat := _mat(Color(0.12, 0.1, 0.12), 0.7)
	var skin := _mat(Color(0.8, 0.78, 0.76), 0.8)
	var purple := _mat(Color(0.35, 0.12, 0.6), 0.6)
	var red := _mat(Color(0.5, 0.06, 0.08), 0.7)
	var body := model.get_node("Body") as MeshInstance3D
	for c in body.get_children():
		body.remove_child(c)
		c.free()
	body.mesh = _capsule(0.27, 1.05)
	body.mesh.surface_set_material(0, coat)
	body.position = Vector3(0, 1.2, 0)
	body.scale = Vector3.ONE
	body.rotation = Vector3.ZERO
	var head := model.get_node("Head") as Node3D
	for c in head.get_children():
		head.remove_child(c)
		c.free()
	head.position = Vector3(0, 1.66, 0)
	head.add_child(_mesh(_sphere(0.17), skin, Vector3.ZERO, "Skull"))
	head.add_child(_mesh(_box(Vector3(0.22, 0.04, 0.04)), red, Vector3(0, 0.02, -0.15), "Visor"))   # shows facing
	for side in ["LegL", "LegR"]:
		var leg := model.get_node(side) as Node3D
		for c in leg.get_children():
			leg.remove_child(c)
			c.free()
		leg.add_child(_mesh(_capsule(0.12, 0.95), coat, Vector3(0, -0.46, 0), "Mesh"))
	var arm := model.get_node("ArmL") as Node3D
	for c in arm.get_children():
		arm.remove_child(c)
		c.free()
	arm.add_child(_mesh(_capsule(0.09, 0.78), purple, Vector3(0, -0.36, 0), "Mesh"))
	var cape := model.get_node("Cape") as Node3D
	for c in cape.get_children():
		cape.remove_child(c)
		c.free()
	cape.add_child(_mesh(_box(Vector3(0.5, 0.95, 0.03)), red, Vector3(0, -0.5, 0.02), "Cloth"))
	var pivot := model.get_node("SwordPivot") as Node3D
	for c in pivot.get_children():
		if not (c is MeshInstance3D and ((c as MeshInstance3D).mesh is ArrayMesh or String(c.name) == "Shaft")):
			pivot.remove_child(c)
			c.free()
	pivot.add_child(_mesh(_capsule(0.09, 0.6), coat, Vector3(0, -0.12, -0.05), "Arm"))

func _build_player() -> void:
	var p := Player.new()
	p.name = "Player"
	p.collision_layer = 2
	p.collision_mask = PhysLayers.PLAYER_MASK
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	p.add_child(cs)
	var h := HealthComponent.new()
	h.name = "Health"
	h.max_health = 120.0
	h.max_poise = 45.0
	p.add_child(h)
	var model := Node3D.new()
	model.name = "Model"
	p.add_child(model)
	var cloth := _mat(Color(0.18, 0.12, 0.28), 0.7)
	var dark := _mat(Color(0.08, 0.07, 0.1), 0.6)
	var metal := _mat(Color(0.55, 0.55, 0.62), 0.3, 0.85)
	var skin := _mat(Color(0.72, 0.62, 0.58), 0.7)
	var hair := _mat(Color(0.92, 0.92, 0.95), 0.8)
	var red := _mat(Color(0.9, 0.12, 0.2), 0.3)
	red.emission_enabled = true
	red.emission = Color(1.0, 0.1, 0.2)
	red.emission_energy_multiplier = 1.5
	var coat := _mat(Color(0.11, 0.095, 0.105), 0.5)
	var trim := _mat(Color(0.32, 0.035, 0.07), 0.6)
	var steel := _mat(Color(0.38, 0.38, 0.43), 0.38, 0.85)
	var leather := _mat(Color(0.14, 0.1, 0.08), 0.5)
	var maskm := _mat(Color(0.03, 0.03, 0.04), 0.9)
	var capem := _mat(Color(0.36, 0.04, 0.08), 0.85)
	capem.cull_mode = BaseMaterial3D.CULL_DISABLED
	var capeb := _mat(Color(0.16, 0.02, 0.05), 0.9)
	capeb.cull_mode = BaseMaterial3D.CULL_DISABLED
	var purple := _mat(Color(0.16, 0.05, 0.3), 0.5)
	purple.emission_enabled = true
	purple.emission = Color(0.45, 0.12, 0.85)
	purple.emission_energy_multiplier = 0.55
	# torso: tapered chest in a black coat with red trim, straps and a studded belt
	var torso := _part(model, _cyl(0.27, 0.2, 0.74), coat, Vector3(0, 1.3, 0), Vector3.ZERO, Vector3(1.0, 1.0, 0.72), "Body")
	_part(torso, _box(Vector3(0.1, 0.62, 0.03)), trim, Vector3(-0.1, 0.0, -0.19), Vector3(0, 0, 5), Vector3.ONE, "LapelL")
	_part(torso, _box(Vector3(0.1, 0.62, 0.03)), trim, Vector3(0.1, 0.0, -0.19), Vector3(0, 0, -5), Vector3.ONE, "LapelR")
	_part(torso, _box(Vector3(0.09, 0.72, 0.035)), leather, Vector3(0, 0.02, -0.2), Vector3(0, 0, 38), Vector3.ONE, "StrapX1")
	_part(torso, _box(Vector3(0.09, 0.72, 0.035)), leather, Vector3(0, 0.02, -0.2), Vector3(0, 0, -38), Vector3.ONE, "StrapX2")
	_part(torso, _box(Vector3(0.07, 0.07, 0.04)), steel, Vector3(0, 0.05, -0.215), Vector3.ZERO, Vector3.ONE, "StrapBuckle")
	_part(model, _cyl(0.235, 0.235, 0.13, 12), leather, Vector3(0, 0.95, 0), Vector3.ZERO, Vector3(1.0, 1.0, 0.75), "Belt")
	_part(model, _box(Vector3(0.12, 0.1, 0.04)), steel, Vector3(0, 0.95, -0.185), Vector3.ZERO, Vector3.ONE, "BeltBuckle")
	for i in 4:
		_part(model, _box(Vector3(0.018, 0.05, 0.012)), steel, Vector3(0.17, 0.9 - i * 0.045, -0.15 - i * 0.012), Vector3(0, 0, 8), Vector3.ONE, "Chain")
	_part(model, _cone_mesh(0.04, 0.14), steel, Vector3(0.17, 0.68, -0.21), Vector3(180, 0, 0), Vector3.ONE, "Pendant")
	# high red-lined collar
	for sx in [-1.0, 1.0]:
		_part(model, _box(Vector3(0.03, 0.26, 0.2)), trim, Vector3(sx * 0.17, 1.72, 0.02), Vector3(0, 0, sx * -14.0), Vector3.ONE, "Collar")
		_part(model, _box(Vector3(0.026, 0.26, 0.2)), coat, Vector3(sx * 0.185, 1.72, 0.02), Vector3(0, 0, sx * -14.0), Vector3.ONE, "CollarOuter")
	_part(model, _cyl(0.12, 0.14, 0.12, 10), maskm, Vector3(0, 1.7, 0), Vector3.ZERO, Vector3.ONE, "Neck")
	# coat skirts, split front, ragged hem
	for sx in [-1.0, 1.0]:
		var sk := _tattered(model, 0.22, 0.45, 0.78, 5, coat, 11 + int(sx), Vector3(sx * 0.17, 0.95, -0.2), "SkirtFront")
		sk.rotation_degrees = Vector3(-6, 0, sx * -4.0)
		var edge := _tattered(model, 0.05, 0.4, 0.7, 1, trim, 5, Vector3(sx * 0.07, 0.95, -0.215), "SkirtTrim")
		edge.rotation_degrees = Vector3(-6, 0, 0)
	# right pauldron: layered steel plates with spikes (weapon side)
	_part(model, _sphere(0.15), steel, Vector3(0.36, 1.64, 0), Vector3.ZERO, Vector3(1.15, 0.6, 1.0), "PauldronR")
	for i in 4:
		_part(model, _cone_mesh(0.045, 0.2), steel, Vector3(0.42 + i * 0.015, 1.68 - i * 0.04, 0.0 + (i - 1.5) * 0.06), Vector3(0, 0, -70 + i * 6), Vector3.ONE, "Spike")
	_part(model, _sphere(0.11), steel, Vector3(-0.36, 1.63, 0), Vector3.ZERO, Vector3(1.1, 0.55, 1.0), "PauldronL")
	var head := _node3D_head(skin, hair, red, maskm)
	model.add_child(head)
	# legs: black trousers, laced boots with buckles, thigh straps
	for side in [-1, 1]:
		var leg := _node3d("LegL" if side < 0 else "LegR", Vector3(0.14 * side, 0.92, 0))
		_part(leg, _cyl(0.125, 0.095, 0.5), coat, Vector3(0, -0.25, 0), Vector3.ZERO, Vector3.ONE, "Thigh")
		_part(leg, _cyl(0.1, 0.11, 0.5), coat, Vector3(0, -0.52, 0), Vector3.ZERO, Vector3.ONE, "Boot")
		_part(leg, _cyl(0.125, 0.105, 0.14), leather, Vector3(0, -0.34, 0), Vector3.ZERO, Vector3.ONE, "BootCuff")
		for k in 3:
			_part(leg, _cyl(0.113, 0.113, 0.03), leather, Vector3(0, -0.5 - k * 0.1, 0), Vector3.ZERO, Vector3.ONE, "BootStrap")
		_part(leg, _box(Vector3(0.2, 0.1, 0.34)), coat, Vector3(0, -0.86, -0.06), Vector3.ZERO, Vector3.ONE, "Foot")
		_part(leg, _box(Vector3(0.2, 0.025, 0.1)), steel, Vector3(0, -0.8, -0.2), Vector3.ZERO, Vector3.ONE, "Toecap")
		_part(leg, _cyl(0.1, 0.1, 0.03), leather, Vector3(0, -0.12, 0), Vector3.ZERO, Vector3.ONE, "ThighStrap")
		model.add_child(leg)
	# free arm: the purple, demonic one, glowing and wrapped in dark bands
	var arm_l := _node3d("ArmL", Vector3(-0.38, 1.55, 0))
	_part(arm_l, _cyl(0.085, 0.07, 0.6), purple, Vector3(0, -0.3, 0), Vector3.ZERO, Vector3.ONE, "Mesh")
	for k in 3:
		_part(arm_l, _cyl(0.092, 0.092, 0.04), leather, Vector3(0, -0.14 - k * 0.15, 0), Vector3.ZERO, Vector3.ONE, "Wrap")
	_part(arm_l, _sphere(0.075), maskm, Vector3(0, -0.64, 0), Vector3.ZERO, Vector3(1, 1.15, 0.8), "Glove")
	for k in 3:
		_part(arm_l, _cone_mesh(0.012, 0.1), purple, Vector3((k - 1) * 0.03, -0.74, -0.01), Vector3(180, 0, 0), Vector3.ONE, "Claw")
	var arm_light := OmniLight3D.new()
	arm_light.name = "ArmGlow"
	arm_light.light_color = Color(0.6, 0.2, 1.0)
	arm_light.light_energy = 0.9
	arm_light.omni_range = 3.5
	arm_light.position = Vector3(0, -0.4, -0.1)
	arm_l.add_child(arm_light)
	model.add_child(arm_l)
	# cape: long tattered red-black cloak behind him
	var cape := _node3d("Cape", Vector3(0, 1.64, 0.18))
	_tattered(cape, 0.82, 0.85, 1.65, 15, capem, 77, Vector3(0, 0, 0), "CloakOuter")
	_tattered(cape, 0.76, 0.8, 1.5, 14, capeb, 78, Vector3(0, -0.02, 0.03), "CloakInner")
	_part(cape, _box(Vector3(0.7, 0.1, 0.12)), coat, Vector3(0, 0.02, -0.01), Vector3.ZERO, Vector3.ONE, "Mantle")
	model.add_child(cape)
	# Scythe: right arm + shaft + crescent blade, all under the swing pivot
	var pivot := Node3D.new()
	pivot.name = "SwordPivot"
	pivot.position = Vector3(0.42, 1.4, -0.1)
	model.add_child(pivot)
	_part(pivot, _cyl(0.085, 0.07, 0.55), coat, Vector3(0, -0.12, -0.05), Vector3.ZERO, Vector3.ONE, "Arm")
	_part(pivot, _cyl(0.095, 0.095, 0.1), leather, Vector3(0, -0.28, -0.05), Vector3.ZERO, Vector3.ONE, "Bracer")
	_part(pivot, _sphere(0.07), maskm, Vector3(0, -0.4, -0.05), Vector3.ZERO, Vector3(1, 1.1, 0.8), "Glove")
	pivot.add_child(_mesh(_box(Vector3(0.055, 0.055, 2.0)), _mat(Color(0.2, 0.13, 0.09), 0.6), Vector3(0, 0, -0.65), "Shaft"))
	var bladem := _mat(Color(0.8, 0.82, 0.9), 0.2, 0.95)
	bladem.emission_enabled = true
	bladem.emission = Color(0.4, 0.15, 0.7)
	bladem.emission_energy_multiplier = 0.6
	bladem.cull_mode = BaseMaterial3D.CULL_DISABLED
	pivot.add_child(_crescent(Vector3(-0.6, 0, -1.65), 0.6, 150.0, 0.11, 0.012, bladem))
	if SIMPLE_MODELS:
		_simplify_player(model)
	var trail := WeaponTrail.new()
	trail.name = "Trail"
	trail.tracked_path = NodePath("../SwordPivot")
	model.add_child(trail)
	var anim := CharacterAnim.new()
	anim.name = "Anim"
	anim.body_path = NodePath("../..")
	anim.leg_l_path = NodePath("../LegL")
	anim.leg_r_path = NodePath("../LegR")
	anim.arm_l_path = NodePath("../ArmL")
	anim.cape_path = NodePath("../Cape")
	anim.head_path = NodePath("../Head")
	anim.torso_path = NodePath("../Body")
	model.add_child(anim)
	model.add_child(_hitbox(4, Vector3(2.4, 1.6, 2.4), Vector3(0, 1.0, -1.2)))
	_save(p, "res://scenes/characters/player.tscn")

func _build_enemy(boss: bool = false) -> void:
	var e: Enemy = Boss.new() if boss else Enemy.new()
	e.name = "Boss" if boss else "Enemy"
	e.collision_layer = 4
	e.collision_mask = PhysLayers.ENEMY_MASK
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45
	cap.height = 1.9
	cs.shape = cap
	cs.position.y = 0.95
	e.add_child(cs)
	var h := HealthComponent.new()
	h.name = "Health"
	h.max_health = 70.0
	h.max_poise = 30.0
	e.add_child(h)
	var agent := NavigationAgent3D.new()
	agent.name = "Agent"
	agent.radius = 0.5
	agent.path_desired_distance = 0.6
	agent.target_desired_distance = 0.5
	e.add_child(agent)
	var model := Node3D.new()
	model.name = "Model"
	e.add_child(model)
	var flesh := _mat(Color(0.30, 0.27, 0.30), 0.9)
	var rag := _mat(Color(0.2, 0.17, 0.14), 0.95)
	var bone := _mat(Color(0.75, 0.72, 0.62), 0.8)
	var glow := _mat(Color(1.0, 0.6, 0.1), 0.3)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.45, 0.05)
	glow.emission_energy_multiplier = 2.5
	model.add_child(_mesh(_capsule(0.32, 1.0), flesh, Vector3(0, 1.2, 0), "Body"))
	model.add_child(_mesh(_box(Vector3(0.7, 0.5, 0.4)), rag, Vector3(0, 0.95, 0), "Loincloth"))
	var ehead := _node3d("Head", Vector3(0, 1.8, -0.1))
	ehead.add_child(_mesh(_sphere(0.19), bone, Vector3.ZERO, "Skull"))
	ehead.add_child(_mesh(_box(Vector3(0.3, 0.05, 0.05)), glow, Vector3(0, 0.03, -0.17), "Eyes"))
	for side in [-1, 1]:
		var horn := _mesh(_cone_mesh(0.05, 0.3), bone, Vector3(0.16 * side, 0.2, 0.0), "Horn")
		horn.rotation_degrees = Vector3(0, 0, -25 * side)
		ehead.add_child(horn)
	model.add_child(ehead)
	for side in [-1, 1]:
		var leg := _node3d("LegL" if side < 0 else "LegR", Vector3(0.18 * side, 0.92, 0))
		leg.add_child(_mesh(_capsule(0.13, 0.95), flesh, Vector3(0, -0.45, 0), "Mesh"))
		model.add_child(leg)
	var earm := _node3d("ArmL", Vector3(-0.45, 1.6, 0))
	earm.add_child(_mesh(_capsule(0.1, 0.9), flesh, Vector3(0, -0.4, 0), "Mesh"))
	model.add_child(earm)
	var pivot := Node3D.new()
	pivot.name = "WeaponPivot"
	pivot.position = Vector3(0.5, 1.45, -0.1)
	model.add_child(pivot)
	pivot.add_child(_mesh(_capsule(0.1, 0.9), flesh, Vector3(0, -0.2, -0.05), "Arm"))
	pivot.add_child(_mesh(_box(Vector3(0.16, 0.16, 1.2)), _mat(Color(0.25, 0.2, 0.15), 0.9), Vector3(0, 0, -0.7), "Club"))
	pivot.add_child(_mesh(_box(Vector3(0.28, 0.28, 0.45)), _mat(Color(0.35, 0.3, 0.28), 0.8, 0.4), Vector3(0, 0, -1.25), "ClubHead"))
	var eanim := CharacterAnim.new()
	eanim.name = "Anim"
	eanim.body_path = NodePath("../..")
	eanim.leg_l_path = NodePath("../LegL")
	eanim.leg_r_path = NodePath("../LegR")
	eanim.arm_l_path = NodePath("../ArmL")
	eanim.head_path = NodePath("../Head")
	eanim.torso_path = NodePath("../Body")
	eanim.hunch = 0.25
	model.add_child(eanim)
	model.add_child(_hitbox(2, Vector3(2.2, 1.6, 2.2), Vector3(0, 1.0, -1.2)))
	if not boss and SIMPLE_MODELS:
		e.get_node("Model").scale = Vector3.ONE * 0.8   # Husk soldier ~1.9 m (horns included)
	if boss:
		if not SIMPLE_MODELS:
			_dress_boss(e.get_node("Model") as Node3D, flesh, rag, bone)
		var bscale := 1.9 if not SIMPLE_MODELS else 1.6
		e.get_node("Model").scale = Vector3.ONE * bscale
		(e.get_node("CollisionShape3D") as CollisionShape3D).scale = Vector3.ONE * bscale
		var bh := e.get_node("Health") as HealthComponent
		bh.max_health = 480.0
		bh.max_poise = 220.0
		e.attack_damage = 28.0
		e.attack_poise_damage = 45.0
		e.windup_time = 0.9
		e.recover_time = 1.1
		e.move_speed = 2.8
		e.attack_range = 3.6
		e.detect_range = 40.0
		(e.get_node("Agent") as NavigationAgent3D).radius = 1.0
		_save(e, "res://scenes/enemies/boss.tscn")
		return
	_save(e, "res://scenes/enemies/enemy.tscn")

## Turns the base Husk into the armoured gate guardian: iron plates, spiked pauldrons, ember cracks,
## long horns, tattered war banner cloth and a spiked slab club.
func _dress_boss(model: Node3D, flesh: StandardMaterial3D, rag: StandardMaterial3D, bone: StandardMaterial3D) -> void:
	var iron := _mat(Color(0.2, 0.19, 0.22), 0.6, 0.3)
	var rust := _mat(Color(0.28, 0.12, 0.07), 0.7, 0.5)
	var ember := _mat(Color(1.0, 0.3, 0.05), 0.4)
	ember.emission_enabled = true
	ember.emission = Color(1.0, 0.28, 0.04)
	ember.emission_energy_multiplier = 2.2
	var cloth := _mat(Color(0.3, 0.04, 0.06), 0.9)
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	(model.get_node("Body") as MeshInstance3D).material_override = null
	# chest plate and gorget over the flesh
	_part(model, _cyl(0.4, 0.3, 0.7), iron, Vector3(0, 1.35, -0.04), Vector3.ZERO, Vector3(1.0, 1.0, 0.8), "ChestPlate")
	_part(model, _cyl(0.28, 0.28, 0.12), iron, Vector3(0, 1.72, 0), Vector3.ZERO, Vector3.ONE, "Gorget")
	for i in 3:
		_part(model, _box(Vector3(0.52 - i * 0.08, 0.03, 0.04)), ember, Vector3(0, 1.28 + i * 0.12, -0.34), Vector3(0, 0, (i - 1) * 9.0), Vector3.ONE, "EmberCrack")
	_part(model, _cyl(0.33, 0.37, 0.14), rust, Vector3(0, 0.98, 0), Vector3.ZERO, Vector3(1.0, 1.0, 0.85), "Belt")
	# pauldrons with spikes
	for sx in [-1.0, 1.0]:
		_part(model, _sphere(0.26), iron, Vector3(sx * 0.5, 1.7, 0), Vector3.ZERO, Vector3(1.2, 0.65, 1.1), "Pauldron")
		for k in 3:
			_part(model, _cone_mesh(0.07, 0.34), iron, Vector3(sx * (0.62 + k * 0.03), 1.84 - k * 0.07, (k - 1) * 0.15), Vector3(0, 0, -sx * (62.0 + k * 8.0)), Vector3.ONE, "Spike")
	# helm: long curved horns and a cracked, glowing mouth
	var head := model.get_node("Head") as Node3D
	for sx in [-1.0, 1.0]:
		_part(head, _cone_mesh(0.07, 0.55), bone, Vector3(sx * 0.2, 0.3, 0.02), Vector3(0, 0, -sx * 35.0), Vector3.ONE, "LongHorn")
	_part(head, _box(Vector3(0.22, 0.03, 0.04)), ember, Vector3(0, -0.1, -0.18), Vector3.ZERO, Vector3.ONE, "Maw")
	_part(head, _box(Vector3(0.4, 0.28, 0.06)), iron, Vector3(0, 0.12, -0.14), Vector3(-10, 0, 0), Vector3.ONE, "Brow")
	# tattered banner cloth from the waist
	_tattered(model, 0.55, 0.5, 0.95, 7, cloth, 91, Vector3(0, 0.98, -0.3), "Tassets")
	_tattered(model, 0.5, 0.7, 1.2, 7, cloth, 92, Vector3(0, 1.7, 0.3), "BackCloth")
	# spiked slab club
	var pivot := model.get_node("WeaponPivot") as Node3D
	var club := pivot.get_node("Club") as MeshInstance3D
	club.material_override = iron
	var head_m := pivot.get_node("ClubHead") as MeshInstance3D
	head_m.material_override = rust
	head_m.scale = Vector3(1.2, 1.2, 1.2)
	for k in 6:
		var a := TAU * k / 6.0
		_part(pivot, _cone_mesh(0.07, 0.3), iron, Vector3(sin(a) * 0.28, cos(a) * 0.28, -1.25), Vector3(0, 0, -rad_to_deg(a)), Vector3.ONE, "ClubSpike")

func _build_camera_rig() -> void:
	var r := CameraRig.new()
	r.name = "CameraRig"
	var yaw := Node3D.new(); yaw.name = "Yaw"; r.add_child(yaw)
	var pitch := Node3D.new(); pitch.name = "Pitch"; yaw.add_child(pitch)
	var arm := SpringArm3D.new(); arm.name = "SpringArm3D"
	arm.spring_length = 4.6
	arm.margin = 0.3
	arm.collision_mask = PhysLayers.CAMERA_MASK
	var sph := SphereShape3D.new(); sph.radius = 0.25
	arm.shape = sph
	arm.position = Vector3(0.7, 0.2, 0)   # over-the-shoulder offset
	pitch.add_child(arm)
	var cam := Camera3D.new(); cam.name = "Camera3D"
	cam.fov = 70.0
	cam.current = true
	arm.add_child(cam)
	_save(r, "res://scenes/characters/camera_rig.tscn")

func _build_altar() -> void:
	var a := PathAltar.new()
	a.name = "PathAltar"
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 2.8
	sh.height = 3.0
	cs.shape = sh
	cs.position.y = 1.5
	a.add_child(cs)
	var pillar := _mesh(_box(Vector3(0.9, 1.4, 0.9)), _mat(Color(0.2, 0.2, 0.25), 0.5), Vector3(0, 0.7, 0), "Pillar")
	a.add_child(pillar)
	var orb_mat := _mat(Color(0.6, 0.1, 0.9), 0.2)
	orb_mat.emission_enabled = true
	orb_mat.emission = Color(0.6, 0.15, 0.95)
	orb_mat.emission_energy_multiplier = 2.0
	var sph := SphereMesh.new(); sph.radius = 0.25; sph.height = 0.5
	a.add_child(_mesh(sph, orb_mat, Vector3(0, 1.7, 0), "Orb"))
	var lbl := Label3D.new()
	lbl.name = "Prompt"
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0, 2.6, 0)
	lbl.font_size = 36
	lbl.outline_size = 12
	lbl.visible = false
	a.add_child(lbl)
	var lt := OmniLight3D.new(); lt.name = "Glow"; lt.light_color = Color(0.6, 0.2, 1.0)
	lt.position = Vector3(0, 1.7, 0); lt.omni_range = 7.0
	a.add_child(lt)
	_save(a, "res://scenes/interactables/path_altar.tscn")

func _build_pause_menu() -> void:
	var pm := PauseMenu.new()
	pm.name = "PauseMenu"
	_save(pm, "res://scenes/ui/pause_menu.tscn")

func _build_main_menu() -> void:
	var mm := MainMenu.new()
	mm.name = "MainMenu"
	mm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_save(mm, "res://scenes/ui/main_menu.tscn")

func _build_hud() -> void:
	var h := Hud.new()
	h.name = "Hud"
	_save(h, "res://scenes/ui/hud.tscn")

func _build_arena() -> void:
	var a := ArenaNav.new()
	a.name = "TestArena"
	# Procedural terrain (flat arena plateau + hills), generated at load by TerrainGen
	var terrain := TerrainGen.new(); terrain.name = "Terrain"
	a.add_child(terrain)
	# Invisible boundary walls well outside the rim cliffs
	for i in 4:
		var w := StaticBody3D.new(); w.name = "Wall%d" % i; w.collision_layer = 1
		var ws := CollisionShape3D.new(); var wb := BoxShape3D.new(); wb.size = Vector3(230, 80, 1); ws.shape = wb
		w.add_child(ws)
		w.position = Vector3(0, 40, -108).rotated(Vector3.UP, i * PI / 2.0)
		w.rotation.y = i * PI / 2.0
		a.add_child(w)
	var forest := Forest.new(); forest.name = "Forest"
	a.add_child(forest)
	# Village (Japanese pack + Chinese pavilion) at the north edge of the plateau
	var village := Village.new(); village.name = "Village"
	a.add_child(village)
	# Real rock assets (CC0 Terrain3D demo models) as landmarks / cover
	var rocks := ["RockA", "RockB", "RockC"]
	var spots := [Vector3(-12, 0, -14), Vector3(14, 0, -10), Vector3(-18, 0, 8), Vector3(20, 0, 14), Vector3(-18, 0, -25), Vector3(-26, 0, -4), Vector3(27, 0, -3)]
	for i in spots.size():
		var ps: PackedScene = load("res://assets/environments/terrain3d_demo/models/%s.tscn" % rocks[i % 3])
		if ps:
			# The demo rock scenes carry a collision *shape* but no body, so wrap them in a StaticBody3D.
			var inst := ps.instantiate() as Node3D
			var body := StaticBody3D.new()
			body.name = "Rock%d" % i
			body.collision_layer = PhysLayers.PROPS
			body.position = Vector3(spots[i].x, TerrainGen.height_at(spots[i].x, spots[i].z), spots[i].z)
			body.rotation.y = i * 1.3
			body.scale = Vector3.ONE * 1.4
			body.add_child(inst)
			var src := inst.get_node_or_null("CollisionShape3D") as CollisionShape3D
			if src:
				var cs2 := CollisionShape3D.new()
				cs2.name = "CollisionShape3D"
				cs2.shape = src.shape
				body.add_child(cs2)
			a.add_child(body)
	# Light + environment: low golden sun, filmic grade, bloom, AO, fog
	var sun := DirectionalLight3D.new(); sun.name = "Sun"
	sun.rotation_degrees = Vector3(-26, -35, 0)
	sun.light_color = Color(1.0, 0.82, 0.68)
	sun.light_energy = 1.7
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.6
	sun.directional_shadow_max_distance = 95.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_split_1 = 0.06
	sun.directional_shadow_split_2 = 0.18
	sun.directional_shadow_split_3 = 0.45
	sun.directional_shadow_blend_splits = true
	sun.shadow_blur = 0.7
	a.add_child(sun)
	var env := WorldEnvironment.new(); env.name = "WorldEnvironment"
	var e := Environment.new()
	var sky := Sky.new(); var psm := ProceduralSkyMaterial.new()
	psm.sky_top_color = Color(0.13, 0.15, 0.21)
	psm.sky_horizon_color = Color(0.58, 0.45, 0.4)
	psm.sky_curve = 0.14
	psm.ground_horizon_color = Color(0.22, 0.16, 0.2)
	psm.ground_bottom_color = Color(0.05, 0.04, 0.05)
	psm.sun_angle_max = 25.0
	psm.sun_curve = 0.1
	sky.sky_material = psm
	e.sky = sky
	e.background_mode = Environment.BG_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 1.0
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 1.0
	e.glow_enabled = true
	e.glow_intensity = 0.9
	e.glow_bloom = 0.08
	e.glow_hdr_threshold = 1.0
	e.ssao_enabled = true
	e.ssao_radius = 1.6
	e.ssao_intensity = 2.6
	e.ssil_enabled = false
	e.fog_enabled = true
	e.fog_light_color = Color(0.36, 0.35, 0.39)
	e.fog_light_energy = 1.0
	e.fog_sun_scatter = 0.5
	e.fog_density = 0.0048
	e.fog_aerial_perspective = 0.5
	e.volumetric_fog_enabled = true
	e.volumetric_fog_density = 0.012
	e.volumetric_fog_albedo = Color(0.5, 0.5, 0.62)
	e.volumetric_fog_length = 90.0
	e.adjustment_enabled = true
	e.adjustment_contrast = 1.18
	e.adjustment_saturation = 0.78
	env.environment = e
	a.add_child(env)
	# Markers
	var sp := Marker3D.new(); sp.name = "PlayerSpawn"; sp.position = Vector3(0, 0.1, 10); a.add_child(sp)
	_save(a, "res://scenes/levels/test_arena.tscn")

func _build_main() -> void:
	var m := Node3D.new()
	m.name = "Main"
	var arena: Node3D = load("res://scenes/levels/test_arena.tscn").instantiate()
	m.add_child(arena)
	var pl: Player = load("res://scenes/characters/player.tscn").instantiate()
	pl.position = Vector3(0, 0.1, 10)
	m.add_child(pl)
	var rig: CameraRig = load("res://scenes/characters/camera_rig.tscn").instantiate()
	m.add_child(rig)
	var altar: Node3D = load("res://scenes/interactables/path_altar.tscn").instantiate()
	altar.position = Vector3(7, 0, 8)
	m.add_child(altar)
	var enemy_ps: PackedScene = load("res://scenes/enemies/enemy.tscn")
	var defs := [
		["Training Dummy", false, Vector3(-4, 0.1, 2)],
		["Husk Soldier", true, Vector3(8, 0.1, -8)],
		["Husk Soldier", true, Vector3(-9, 0.1, -10)],
		["Husk Brute", true, Vector3(0, 0.1, -18)],
	]
	for i in defs.size():
		var en: Enemy = enemy_ps.instantiate()
		en.name = "Enemy%d" % i
		en.display_name = defs[i][0]
		en.aggressive = defs[i][1]
		en.position = defs[i][2]
		if defs[i][0] == "Husk Brute":
			en.get_node("Model").scale = Vector3.ONE * 1.02
			(en.get_node("Health") as HealthComponent).max_health = 160.0
			(en.get_node("Health") as HealthComponent).max_poise = 70.0
			en.attack_damage = 24.0
			en.windup_time = 0.85
			en.move_speed = 2.9
		m.add_child(en)
	var enc := BossEncounter.new()
	enc.name = "BossEncounter"
	enc.position = Vector3(0, 0.1, -31)
	enc.boss_scene = load("res://scenes/enemies/boss.tscn")
	m.add_child(enc)
	m.add_child(load("res://scenes/ui/pause_menu.tscn").instantiate())
	var hud: Hud = load("res://scenes/ui/hud.tscn").instantiate()
	m.add_child(hud)
	# Wire camera to player at runtime
	var boot := Node.new(); boot.name = "Boot"
	boot.set_script(load("res://scripts/core/main_boot.gd"))
	m.add_child(boot)
	_save(m, "res://scenes/main/main.tscn")
