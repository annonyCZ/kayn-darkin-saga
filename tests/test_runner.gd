extends Node
## Headless integration tests. Run:
##   godot --headless --path . res://tests/test_runner.tscn
## Exits with code 0 on success, 1 on any failure.

var _fails := 0
var _checks := 0
var main: Node
var player: Player
var rig: CameraRig
var dummy: Enemy

func check(cond: bool, label: String) -> void:
	_checks += 1
	if cond:
		print("  PASS  ", label)
	else:
		_fails += 1
		print("  FAIL  ", label)

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func press(action: String, frames_held: int = 2) -> void:
	Input.action_press(action)
	await frames(frames_held)
	Input.action_release(action)

## Sends a real InputEventAction (reaches _unhandled_input, unlike Input.action_press).
func tap_event(action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	Input.parse_input_event(e)
	await frames(2)
	var r := InputEventAction.new()
	r.action = action
	r.pressed = false
	Input.parse_input_event(r)
	await frames(1)

func reset_player(pos: Vector3) -> void:
	player.global_position = pos
	player.velocity = Vector3.ZERO
	player.model.rotation = Vector3.ZERO     # facing -Z
	player.stamina = player.max_stamina
	player.health.health = player.health.max_health
	player.health.poise = player.health.max_poise
	player.health.dead = false
	player._set_state(Player.State.LOCOMOTION)

func _ready() -> void:
	await get_tree().process_frame
	get_node("/root/GameState").save_path = "user://test_save.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_save.cfg"))
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	add_child(main)
	await frames(30)
	player = get_tree().get_first_node_in_group("player") as Player
	rig = get_tree().get_first_node_in_group("camera_rig") as CameraRig

	print("== Scene integrity")
	check(player != null, "player exists")
	check(rig != null and rig.follow_target == player, "camera rig follows player")
	check(get_tree().get_nodes_in_group("enemy").size() == 4, "4 enemies spawned")
	check(player.is_on_floor(), "player rests on arena floor (collision works)")
	for n in get_tree().get_nodes_in_group("enemy"):
		(n as Enemy).aggressive = false
	dummy = main.get_node("Enemy0") as Enemy

	print("== World collision and navigation")
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(-22, 1.0, -14), Vector3(-4, 1.0, -14))
	q.collision_mask = PhysLayers.WORLD | PhysLayers.PROPS
	var rh: Dictionary = space.intersect_ray(q)
	check(not rh.is_empty() and rh.position.x < -8.0, "rock blocks a horizontal ray (rocks have collision)")
	var nav_map: RID = main.get_world_3d().navigation_map
	check(not NavigationServer3D.map_get_regions(nav_map).is_empty(), "navigation region baked at load")
	await frames(3)
	var path: PackedVector3Array = NavigationServer3D.map_get_path(nav_map, Vector3(6, 0, -10), Vector3(22, 0, -10), true)
	var plen := 0.0
	for i in range(1, path.size()):
		plen += path[i].distance_to(path[i - 1])
	check(path.size() >= 2 and plen > 16.5, "navmesh path detours around a rock (len %.1f > 16)" % plen)

	print("== Movement")
	var start := player.global_position
	rig.yaw = 0.0
	Input.action_press("move_forward")
	await frames(40)
	Input.action_release("move_forward")
	check(start.z - player.global_position.z > 3.0, "move_forward travels along camera forward (-Z)")
	rig.yaw = PI / 2.0
	reset_player(Vector3(0, 0.1, 10))
	Input.action_press("move_forward")
	await frames(30)
	Input.action_release("move_forward")
	check(player.global_position.x < -2.0, "movement is camera-relative (yaw 90deg -> -X)")
	rig.yaw = 0.0
	await frames(30)
	reset_player(Vector3(0, 0.1, 10))
	await frames(20)    # let the player settle on the floor
	await tap_event("jump")
	await frames(2)
	check(player.global_position.y > 0.5 or not player.is_on_floor(), "jump leaves the ground")
	await frames(60)

	print("== Dodge")
	reset_player(Vector3(0, 0.1, 10))
	await frames(5)
	var s0 := player.stamina
	var p0 := player.global_position
	Input.action_press("move_right")
	await frames(2)
	await press("dodge", 2)
	await frames(2)
	check(player.state == Player.State.DODGE, "dodge enters DODGE state")
	check(player.health.invulnerable, "i-frames active at dodge start")
	check(player.stamina < s0, "dodge costs stamina")
	await frames(30)
	Input.action_release("move_right")
	check(absf(player.global_position.x - p0.x) > 2.0, "dodge displaces player")
	check(player.state != Player.State.DODGE and not player.health.invulnerable, "dodge ends, i-frames expire")

	print("== Light attack hits dummy")
	await frames(20)
	reset_player(Vector3(dummy.global_position.x, 0.1, dummy.global_position.z + 2.2))
	var hp0 := dummy.health.health
	await press("light_attack", 2)
	await frames(2)
	check(player.state == Player.State.ATTACK, "light attack enters ATTACK state")
	await frames(30)
	check(dummy.health.health < hp0, "light attack damages the dummy")
	check(dummy.health.health == hp0 - Player.ATTACKS["light1"]["dmg"], "damage applied exactly once per swing")

	print("== Combo chain")
	dummy.health.health = dummy.health.max_health
	reset_player(Vector3(dummy.global_position.x, 0.1, dummy.global_position.z + 2.0))
	await frames(40)
	await press("light_attack", 2)
	await frames(6)
	await press("light_attack", 2)    # buffered during first attack
	await frames(30)
	check(player._combo_index >= 2 or player._attack_name != "light1", "second light press chains into next combo hit")

	print("== Heavy attack breaks poise")
	await frames(60)
	dummy.health.health = dummy.health.max_health
	dummy.health.poise = dummy.health.max_poise
	reset_player(Vector3(dummy.global_position.x, 0.1, dummy.global_position.z + 2.0))
	await frames(10)
	await press("heavy_attack", 2)
	await frames(60)
	check(dummy.health.max_health - dummy.health.health >= 34.0, "heavy attack deals heavy damage")
	check(dummy.state == Enemy.State.STAGGER or dummy.health.poise > 0.0, "poise break staggers (or poise reset after stagger)")

	print("== Lock-on")
	await frames(90)
	reset_player(Vector3(dummy.global_position.x, 0.1, dummy.global_position.z + 5.0))
	rig.yaw = 0.0
	await tap_event("lock_on")
	check(player.lock_target != null, "Tab locks onto nearest enemy")
	check(rig.lock_target == player.lock_target, "camera receives lock target")
	await tap_event("lock_on")
	check(player.lock_target == null, "Tab again releases lock")

	print("== Enemy AI telegraph and damage")
	var foe := main.get_node("Enemy1") as Enemy
	foe.aggressive = true
	foe.windup_time = 0.5
	foe.global_position = Vector3(30, 0.1, 30)
	reset_player(Vector3(30, 0.1, 33))
	var php := player.health.health
	var saw_windup := false
	for i in 240:
		await frames(1)
		if foe.state == Enemy.State.WINDUP:
			saw_windup = true
		if player.health.health < php:
			break
	check(saw_windup, "enemy telegraphs (WINDUP) before striking")
	check(player.health.health < php, "enemy strike damages player")
	foe.aggressive = false
	foe._set_state(Enemy.State.IDLE)

	print("== Block, parry, guard break")
	var foe2 := main.get_node("Enemy3") as Enemy
	foe2.global_position = Vector3(30, 0.1, 0)
	reset_player(Vector3(30, 0.1, 2.0))     # player faces -Z toward foe2
	await frames(20)
	player.blocking = true
	player._block_t = 1.0                    # held guard (not a parry)
	var hp_b := player.health.health
	foe2.hitbox.attacker = foe2
	player.health.take_damage(20.0, 10.0, foe2)
	check(is_equal_approx(hp_b - player.health.health, 3.0), "held block reduces damage to 15%")
	player.stamina = 5.0
	player.health.poise = player.health.max_poise
	player.health.take_damage(10.0, 30.0, foe2)
	check(player.stamina == 0.0 and player.state == Player.State.STAGGER, "insufficient stamina -> guard break stagger")
	reset_player(Vector3(30, 0.1, 2.0))
	await frames(20)
	player.blocking = true
	player._block_t = 0.05                   # fresh block = parry window
	var hp_p := player.health.health
	foe2.health.poise = foe2.health.max_poise
	var staggers := [0]
	foe2.health.staggered.connect(func() -> void: staggers[0] += 1)
	player.health.take_damage(20.0, 10.0, foe2)
	check(player.health.health == hp_p, "parry negates damage")
	check(staggers[0] == 1, "parry staggers the attacker")
	player.blocking = false
	reset_player(Vector3(30, 0.1, 2.0))
	await frames(20)
	player.blocking = true
	player._block_t = 1.0
	hp_p = player.health.health
	player.model.rotation.y = PI               # facing away: guard doesn't cover
	player.health.take_damage(20.0, 0.0, foe2)
	check(hp_p - player.health.health == 20.0, "block does not cover hits from behind")
	player.blocking = false

	print("== Abilities and cooldowns")
	reset_player(Vector3(0, 0.1, 10))
	await frames(20)
	var p_ab := player.global_position
	await tap_event("ability_1")
	await frames(2)
	check(player.state == Player.State.ATTACK and player.cooldown_left("dashslash") > 5.0, "Shadow Step starts and goes on cooldown")
	await frames(40)
	check(p_ab.z - player.global_position.z > 2.5, "Shadow Step dashes forward")
	player.stamina = 100.0
	await tap_event("ability_1")
	check(player.state != Player.State.ATTACK, "ability refused while on cooldown")
	var targets: Array = [main.get_node("Enemy0"), main.get_node("Enemy1")]
	for t: Enemy in targets:
		t.health.health = t.health.max_health
		t.global_position = Vector3(-29, 0.1, 27.0 - targets.find(t) * 3.0)   # one 3 m, one 6 m ahead
	reset_player(Vector3(-29, 0.1, 30))
	await frames(10)
	player.stamina = 100.0
	await tap_event("ability_2")
	await frames(50)
	check(targets.all(func(t: Enemy) -> bool: return t.health.health < t.health.max_health), "Blade's Reach (E) hits every enemy in the line")

	print("== Dodge i-frames avoid damage")
	reset_player(Vector3(0, 0.1, 10))
	player.health.invulnerable = true
	var before := player.health.health
	player.health.take_damage(50.0, 0.0, null)
	check(player.health.health == before, "invulnerable ignores damage")
	player.health.invulnerable = false

	print("== Death and respawn")
	player.respawn_time = 0.3
	player.spawn_point = Vector3(0, 0.1, 10)
	reset_player(Vector3(5, 0.1, 5))
	player.health.take_damage(9999.0, 0.0, null)
	await frames(3)
	check(player.state == Player.State.DEAD, "lethal damage -> DEAD")
	await frames(40)
	check(player.state == Player.State.LOCOMOTION and player.health.health == player.health.max_health, "respawns with full health")
	check(player.global_position.distance_to(Vector3(0, 0.1, 10)) < 1.5, "respawns at spawn point")

	print("== Enemy death")
	var victim := main.get_node("Enemy2") as Enemy
	victim.health.take_damage(9999.0, 0.0, null)
	await frames(2)
	check(victim.state == Enemy.State.DEAD and not victim.is_in_group("enemy"), "enemy dies and leaves targeting group")

	print("== Settings / rebinding")
	var st := get_node("/root/Settings")
	st.rebind("jump", _key(KEY_J))
	var evs := InputMap.action_get_events("jump")
	check(evs.size() == 1 and (evs[0] as InputEventKey).physical_keycode == KEY_J, "rebind replaces jump binding")
	st.reset_bindings()
	check(InputMap.action_get_events("jump").size() >= 2, "reset restores defaults")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://settings.cfg"))

	print("== Kayn path permanence and effects")
	var gs := get_node("/root/GameState")
	gs.reset_campaign()
	player.apply_path(KaynPaths.Path.HUMAN)
	var base_hp := player.health.max_health
	check(gs.choose_path(KaynPaths.Path.RHAAST), "can choose a path once")
	check(not gs.choose_path(KaynPaths.Path.SHADOW_ASSASSIN), "second choice rejected (permanent)")
	check(not gs.choose_path(KaynPaths.Path.HUMAN), "cannot 'choose' human form")
	check(player.path == KaynPaths.Path.RHAAST, "player receives path via GameState signal")
	check(is_equal_approx(player.health.max_health, base_hp * 1.3), "Rhaast: +30% max health")
	var sc: Dictionary = player._scaled_attack("light1")
	check(is_equal_approx(sc["dmg"], 12.0 * 1.35) and is_equal_approx(sc["recover"], 0.26 * 1.15), "Rhaast: stronger, slower attacks")
	check(is_equal_approx(player._cd_max["reach"], 6.0), "Rhaast: Blade's Reach cooldown -40%")
	player.health.health = 50.0
	player._on_hit_landed(dummy, 20.0)
	check(is_equal_approx(player.health.health, 53.0), "Rhaast: heals 15% of damage dealt")
	check(FileAccess.file_exists("user://test_save.cfg"), "choice autosaved")
	gs.reset_campaign()
	check(gs.load_game() and gs.path_locked and gs.kayn_path == KaynPaths.Path.RHAAST, "save/load restores locked path")
	player.apply_path(KaynPaths.Path.SHADOW_ASSASSIN)
	check(is_equal_approx(player._cd_max["dashslash"], 3.6) and player.profile["speed_mult"] == 1.2, "Shadow Assassin: faster, Shadow Step cooldown -40%")
	var sa: Dictionary = player._scaled_attack("light1")
	check(is_equal_approx(sa["recover"], 0.26 * 0.8), "Shadow Assassin: faster attacks")

	print("== Path choice UI and altar")
	gs.reset_campaign()
	player.apply_path(KaynPaths.Path.HUMAN)
	var altar := main.get_node("PathAltar") as PathAltar
	player.global_position = altar.global_position
	await frames(10)
	check(altar.try_open(), "altar opens choice screen when player is near")
	var ui: PathChoice = null
	for c in get_tree().root.get_children():
		if c is PathChoice:
			ui = c
	check(ui != null and get_tree().paused, "choice UI is up and game paused")
	ui.select(KaynPaths.Path.SHADOW_ASSASSIN)
	check(ui._confirm.visible and not ui._cards.visible, "confirmation prompt shown before committing")
	ui.cancel()
	check(not gs.path_locked, "backing out does not commit")
	ui.select(KaynPaths.Path.SHADOW_ASSASSIN)
	ui.confirm()
	await frames(2)
	check(gs.path_locked and gs.kayn_path == KaynPaths.Path.SHADOW_ASSASSIN and not get_tree().paused, "confirm commits, unpauses")
	check(not altar.try_open(), "altar cannot be reused after choice")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_save.cfg"))
	gs.reset_campaign()

	print("== Audio and VFX")
	for sn in ["swing", "hit", "parry", "block", "slam", "growl", "death", "dodge", "wind", "drone", "ui_move", "ui_click"]:
		var w := Sfx.get_stream(sn)
		check(w != null and w.data.size() > 1000, "synthesized sound '%s' has audio data" % sn)
	var before_fx := get_tree().root.get_child_count()
	Vfx.spark(Vector3(0, 1, 0))
	Vfx.shockwave(Vector3.ZERO, 4.0)
	Vfx.damage_number(Vector3(0, 2, 0), 12.0)
	check(get_tree().root.get_child_count() == before_fx + 3, "VFX helpers spawn effect nodes")
	var hud_fx := main.get_node("Hud")._fx as ColorRect
	check(hud_fx != null and hud_fx.material is ShaderMaterial, "HUD has the screen FX overlay")

	print("== Pause menu")
	var pm := main.get_node("PauseMenu") as PauseMenu
	pm.toggle()
	check(pm.is_open() and get_tree().paused, "pause menu opens and pauses the tree")
	pm.toggle()
	check(not pm.is_open() and not get_tree().paused, "pause menu closes and resumes")

	await _ability_tests()
	await _ability_effect_tests()
	await _village_tests()
	await _boss_tests()
	await _scale_tests()
	await _menu_tests()

	print("\n%d checks, %d failed" % [_checks, _fails])
	get_tree().quit(1 if _fails > 0 else 0)

## Height of all meshes under a (not yet in-tree) character scene, in metres, honouring the Model scale.
func _mesh_height(n: Node3D, xf: Transform3D = Transform3D.IDENTITY) -> Vector2:
	var t := xf * n.transform
	var r := Vector2(INF, -INF)
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null and String(n.name) != "Trail":
		var a := t * (n as MeshInstance3D).get_aabb()
		r = Vector2(a.position.y, a.end.y)
	for c in n.get_children():
		if c is Node3D:
			var cr := _mesh_height(c as Node3D, t)
			r = Vector2(minf(r.x, cr.x), maxf(r.y, cr.y))
	return r

func _scale_tests() -> void:
	print("== Character scale (blockout proportions)")
	var specs := [
		["player", "res://scenes/characters/player.tscn", 1.6, 2.0],
		["husk", "res://scenes/enemies/enemy.tscn", 1.6, 2.1],
		["boss", "res://scenes/enemies/boss.tscn", 3.2, 4.2],
	]
	for sp: Array in specs:
		var n := (load(sp[1]) as PackedScene).instantiate() as Node3D
		var model := n.get_node("Model") as Node3D
		var h := _mesh_height(model)
		var height := h.y - maxf(h.x, -0.2)
		check(height >= float(sp[2]) and height <= float(sp[3]), "%s is %.2f m tall (expected %.1f-%.1f)" % [sp[0], height, sp[2], sp[3]])
		n.free()

func _ability_tests() -> void:
	print("== Abilities Q/E/C/X (Kayn kit)")
	for a: String in ["ability_1", "ability_2", "ability_3", "ultimate"]:
		check(InputMap.has_action(a), "input action %s exists" % a)
	var keys := {}
	for a: String in ["ability_1", "ability_2", "ability_3", "ultimate"]:
		for e in InputMap.action_get_events(a):
			if e is InputEventKey:
				keys[a] = (e as InputEventKey).physical_keycode
	check(keys.get("ability_1") == KEY_Q and keys.get("ability_2") == KEY_E and keys.get("ability_3") == KEY_C and keys.get("ultimate") == KEY_X, "keys are Q / E / C / X")
	for k: String in player._cooldowns:
		player._cooldowns[k] = 0.0
	# the earlier line test used to kill both enemies by hitting them ~20 times (swing bug); now they survive, so park them
	for en in get_tree().get_nodes_in_group("enemy"):
		(en as Enemy).global_position = Vector3(30, 0.1, -30)
	# X without a target in range does nothing and costs no cooldown
	reset_player(Vector3(-25, 0.1, 25))
	await frames(20)
	await tap_event("ultimate")
	check(player.state == Player.State.LOCOMOTION and player.cooldown_left("trespass") == 0.0, "Umbral Trespass needs a target (no cooldown spent)")
	var foe := (load("res://scenes/enemies/enemy.tscn") as PackedScene).instantiate() as Enemy
	foe.aggressive = false
	main.add_child(foe)
	foe.health.max_health = 600.0
	foe.health.health = 600.0
	# Q: the closing spin adds bonus damage based on the target's max health
	foe.global_position = Vector3(-25, 0.1, 27.0)
	await frames(3)
	player._apply_aoe(5.0, 10.0, 0.0, Player.ATTACKS["dashslash"]["end_pct"])
	check(is_equal_approx(600.0 - foe.health.health, 10.0 + 600.0 * 0.04), "Reaping Slash spin adds %% max-health damage (%.1f)" % (600.0 - foe.health.health))
	# E: slow on hit
	foe.health.health = 600.0
	foe.global_position = Vector3(-25, 0.1, 21.0)
	await frames(3)
	reset_player(Vector3(-25, 0.1, 25))
	player.stamina = 100.0
	await tap_event("ability_2")
	check(player.cooldown_left("reach") > 5.0 and player.cooldown_fraction("reach") > 0.9, "Blade's Reach (E) goes on cooldown when cast")
	await frames(50)
	check(foe.health.health < 600.0 and foe._speed_now() < foe.move_speed, "Blade's Reach damages and slows")
	# C: Shadow Step
	reset_player(Vector3(-25, 0.1, 25))
	player.stamina = 100.0
	await frames(5)
	await tap_event("ability_3")
	check(player.umbra_t > 2.5 and (player.collision_mask & 4) == 0, "Shadow Step (C): buff on, passes through enemies")
	check(player.cooldown_left("umbra") > 5.0 and player.stamina < 90.0, "Shadow Step costs stamina and goes on cooldown")
	player.umbra_t = 0.03
	await frames(6)
	check((player.collision_mask & 4) != 0 and player.umbra_t == 0.0, "Shadow Step ends and enemy collision returns")
	# X: Umbral Trespass
	reset_player(Vector3(-25, 0.1, 25))
	foe.health.health = 600.0
	foe.global_position = Vector3(-25, 0.1, 19.0)
	await frames(5)
	var hp1 := foe.health.health
	await tap_event("ultimate")
	await frames(2)
	check(player.state == Player.State.TRESPASS and player.health.invulnerable and not player.model.visible, "Umbral Trespass: hides inside the target, untargetable")
	check(player.cooldown_left("trespass") > 30.0, "Umbral Trespass goes on a long cooldown")
	await frames(40)
	await tap_event("ultimate")
	await frames(2)
	check(player.state == Player.State.LOCOMOTION and not player.health.invulnerable and player.model.visible, "recasting X surfaces early")
	check(hp1 - foe.health.health >= 150.0, "Umbral Trespass bursts out for heavy damage (%.0f)" % (hp1 - foe.health.health))
	check(player.global_position.distance_to(foe.global_position) < 4.0, "player re-emerges next to the target")
	foe.queue_free()
	player.global_position = Vector3(0, 0.1, 10)

	print("== Shadow Step (C) phases through solid props, not through terrain or map edge")
	var arena := main.find_child("TestArena", true, false)
	var terrain := arena.find_child("Terrain", true, false) as StaticBody3D
	var edge := arena.find_child("Wall0", true, false) as StaticBody3D
	check((terrain.collision_layer & PhysLayers.GHOST_MASK) != 0, "terrain stays on the world layer (solid during Shadow Step)")
	check((edge.collision_layer & PhysLayers.GHOST_MASK) != 0, "map-edge wall stays on the world layer (solid during Shadow Step)")
	var prop_bodies := 0
	for b in arena.find_children("*", "StaticBody3D", true, false):
		if String(b.name).ends_with("Colliders") or String(b.name).begins_with("Rock"):
			prop_bodies += 1
			check((b as StaticBody3D).collision_layer == PhysLayers.PROPS, "%s is a solid prop (phase-through)" % b.name)
	check(prop_bodies >= 8, "found the forest and rock prop colliders (%d)" % prop_bodies)
	check((player.collision_mask & PhysLayers.PROPS) != 0, "player collides with props normally")
	for en in get_tree().get_nodes_in_group("enemy"):
		(en as Enemy).global_position = Vector3(30, 0.1, -30)   # keep everybody away from the test wall
	var wall := StaticBody3D.new()
	wall.collision_layer = PhysLayers.PROPS
	var wshape := CollisionShape3D.new()
	var wbox := BoxShape3D.new()
	wbox.size = Vector3(8, 4, 1.5)
	wshape.shape = wbox
	wall.add_child(wshape)
	main.add_child(wall)
	wall.global_position = Vector3(-25, 2, 15)
	for k: String in player._cooldowns:
		player._cooldowns[k] = 0.0
	# control: a normal run into the wall is blocked
	reset_player(Vector3(-25, 0.1, 19))
	await frames(10)
	Input.action_press("move_forward")
	await frames(80)
	Input.action_release("move_forward")
	check(player.global_position.z > 15.6, "without Shadow Step a solid prop blocks you (z=%.1f)" % player.global_position.z)
	# with Shadow Step the same run goes straight through
	reset_player(Vector3(-25, 0.1, 19))
	await frames(10)
	await tap_event("ability_3")
	check(player.umbra_t > 2.5 and (player.collision_mask & PhysLayers.PROPS) == 0, "Shadow Step switches prop collision off")
	Input.action_press("move_forward")
	await frames(60)
	Input.action_release("move_forward")
	check(player.global_position.z < 14.2, "Shadow Step walks through the wall (z=%.1f)" % player.global_position.z)
	# time runs out inside the wall: phase stays on until you are clear
	player.global_position = Vector3(-25, 0.1, 15)
	player.velocity = Vector3.ZERO
	player.umbra_t = 0.03
	await frames(10)
	check(player._umbra_on and (player.collision_mask & PhysLayers.PROPS) == 0, "Shadow Step does not end while you stand inside a wall")
	player.global_position = Vector3(-25, 0.1, 19)
	await frames(6)
	check(not player._umbra_on and (player.collision_mask & PhysLayers.PROPS) != 0, "Shadow Step ends once you are clear of the wall")
	# never stuck: after the grace time you are put back on the last clear spot
	player._cooldowns["umbra"] = 0.0
	player.stamina = 100.0
	reset_player(Vector3(-25, 0.1, 19))
	await frames(10)
	await tap_event("ability_3")
	await frames(5)
	player.global_position = Vector3(-25, 0.1, 15)
	player.umbra_t = 0.03
	player._umbra_grace_t = Player.UMBRA_GRACE - 0.02
	await frames(8)
	check(not player._umbra_on and player.global_position.z > 17.5, "after the grace time you are moved out of the wall (z=%.1f)" % player.global_position.z)
	check(not player._inside_props() and (player.collision_mask & PhysLayers.PROPS) != 0, "never left stuck inside a prop")
	wall.queue_free()
	player.global_position = Vector3(0, 0.1, 10)

	print("== Every ability has a cooldown")
	var hud_slots: Dictionary = main.get_node("Hud")._slots
	for k: String in Player.ABILITIES.values():
		check(float(Player.COOLDOWNS[k]) > 0.0 and float(player._cd_max[k]) > 0.0, "%s has a positive cooldown (%.1f s)" % [k, player._cd_max[k]])
		# counts down to zero on its own
		player._cooldowns[k] = 0.2
		await frames(25)
		check(player.cooldown_left(k) == 0.0, "%s cooldown runs out" % k)
		# the HUD slot mirrors the remaining time
		player._cooldowns[k] = float(player._cd_max[k]) * 0.5
		await frames(3)
		var slot := hud_slots[k] as AbilitySlot
		check(slot != null and slot.cooldown > 0.3 and slot.cooldown_secs > 0.0, "%s HUD slot shows the cooldown (%.1f s)" % [k, slot.cooldown_secs])
		player._cooldowns[k] = 0.0
	await frames(3)

## Root-level glowing strips (Vfx.strip) currently alive, as [length, width] pairs.
func _strips() -> Array:
	var out: Array = []
	for c in get_tree().root.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh is BoxMesh:
			var sz := ((c as MeshInstance3D).mesh as BoxMesh).size
			out.append([sz.z, sz.x])
	return out

func _particles_in_root() -> int:
	var n := 0
	for c in get_tree().root.get_children():
		if c is CPUParticles3D:
			n += 1
	return n

func _ability_effect_tests() -> void:
	print("== Ability effects (VFX nodes appear)")
	for k: String in player._cooldowns:
		player._cooldowns[k] = 0.0
	player.stamina = 100.0
	reset_player(Vector3(-25, 0.1, 25))
	await frames(10)
	# E: one strip as long as the line appears when the blade strikes, and it hits exactly once
	var foe0 := (load("res://scenes/enemies/enemy.tscn") as PackedScene).instantiate() as Enemy
	foe0.aggressive = false
	main.add_child(foe0)
	foe0.health.max_health = 6000.0
	foe0.health.health = 6000.0
	foe0.global_position = Vector3(-25, 0.1, 21.5)
	await frames(5)
	var lp: Vector2 = player._line_params(Player.ATTACKS["reach"])
	await tap_event("ability_2")
	var seen_e := 0
	var max_e := 0
	for i in 260:
		await frames(1)
		var n := _strips().filter(func(a: Array) -> bool: return absf(a[0] - lp.x) < 0.1 and absf(a[1] - lp.y * 2.0) < 0.1).size()
		seen_e = maxi(seen_e, n)
		max_e = maxi(max_e, n)
		if i > 40 and player.state == Player.State.LOCOMOTION:
			break
	check(seen_e >= 1, "Blade's Reach (E) draws a strip as long and wide as the hit line (%.1f x %.1f m)" % [lp.x, lp.y * 2.0])
	check(max_e == 1, "Blade's Reach strikes once, not every frame (strips at the same time: %d)" % max_e)
	var dmg_e := 6000.0 - foe0.health.health
	var one_e := float(player._scaled_attack("reach")["dmg"])
	check(is_equal_approx(dmg_e, one_e), "Blade's Reach damages a target exactly once (%.1f of %.1f)" % [dmg_e, one_e])
	foe0.queue_free()
	await frames(80)
	# Q: streak along the dash path, drawn once
	player.stamina = 100.0
	reset_player(Vector3(-25, 0.1, 25))
	await frames(10)
	await tap_event("ability_1")
	var max_q := 0
	for i in 260:
		await frames(1)
		max_q = maxi(max_q, _strips().filter(func(a: Array) -> bool: return a[0] > 2.0 and absf(a[1] - 0.9) < 0.05).size())
		if i > 40 and player.state == Player.State.LOCOMOTION:
			break
	check(max_q == 1, "Reaping Slash (Q) draws one streak along the dash and its closing spin runs once (%d)" % max_q)
	await frames(60)
	# C: shadow puffs while moving
	player.stamina = 100.0
	reset_player(Vector3(-25, 0.1, 25))
	await frames(10)
	var before := _particles_in_root()
	await tap_event("ability_3")
	Input.action_press("move_forward")
	var peak := before
	for i in 30:
		await frames(1)
		peak = maxi(peak, _particles_in_root())
	Input.action_release("move_forward")
	check(peak > before, "Shadow Step (C) leaves a smoke trail while moving (%d -> %d particle nodes)" % [before, peak])
	player.umbra_t = 0.03
	await frames(8)
	# X: aura on the target while inside, gone after surfacing
	player.stamina = 100.0
	reset_player(Vector3(-25, 0.1, 25))
	var foe := (load("res://scenes/enemies/enemy.tscn") as PackedScene).instantiate() as Enemy
	foe.aggressive = false
	main.add_child(foe)
	foe.health.max_health = 600.0
	foe.health.health = 600.0
	foe.global_position = Vector3(-25, 0.1, 19)
	await frames(5)
	await tap_event("ultimate")
	await frames(4)
	check(player.state == Player.State.TRESPASS and foe.get_node_or_null("TrespassAura") != null, "Umbral Trespass (X) shows violet wisps on the target while you are inside")
	await frames(40)
	await tap_event("ultimate")
	await frames(6)
	check(foe.get_node_or_null("TrespassAura") == null, "the aura disappears when you surface")
	foe.queue_free()
	player.global_position = Vector3(0, 0.1, 10)

func _boss_tests() -> void:
	print("== Gate guardian boss")
	var gs := get_node("/root/GameState")
	gs.boss_defeated = false
	var enc := main.get_node_or_null("BossEncounter") as BossEncounter
	check(enc != null and enc.boss_scene != null, "boss encounter exists with a boss scene")
	if enc == null:
		return
	var foes_before := get_tree().get_nodes_in_group("enemy").size()
	var b := enc.start()
	check(b != null and get_tree().get_nodes_in_group("enemy").size() == foes_before + 1, "boss spawns on trigger")
	await frames(2)
	var dlg := get_tree().root.get_children().filter(func(n: Node) -> bool: return n is DialogueBox)
	check(dlg.size() == 1, "boss intro dialogue plays")
	check(not b.aggressive, "boss stays dormant during the intro")
	for i in BossEncounter.INTRO.size():
		(dlg[0] as DialogueBox).advance()
	check(b.aggressive, "boss wakes after the intro")
	check(b.health.max_health >= 400.0 and b.phase == 1, "boss is tough and starts in phase 1")
	# phase 2 at 50% health
	var phases: Array[int] = []
	b.phase_changed.connect(func(p: int) -> void: phases.append(p))
	b.health.take_damage(b.health.max_health * 0.55, 0.0, player)
	check(b.phase == 2 and phases == [2], "boss enters phase 2 below 50%% health")
	var speed_before := b.move_speed
	check(b._base_windup < 0.9, "phase 2 attacks wind up faster")
	# slam: player standing in the ring is hit, a jumping player is not
	player.global_position = b.global_position + Vector3(0, 0, -3.0)
	player.health.health = player.health.max_health
	player.health.invulnerable = false
	b._slam_next = true
	b._strike()
	check(player.health.health < player.health.max_health, "ground slam hits a player inside the ring")
	player.health.health = player.health.max_health
	player.global_position = b.global_position + Vector3(0, 2.0, -3.0)
	b._slam_next = true
	b._strike()
	check(player.health.health == player.health.max_health, "jumping over the slam avoids it")
	player.global_position = Vector3(0, 0.1, 10)
	b.state = Enemy.State.IDLE
	# defeat is saved
	b.health.take_damage(99999.0, 0.0, player)
	await frames(3)
	check(b.state == Enemy.State.DEAD and gs.boss_defeated, "boss death marks the campaign progress")
	gs.boss_defeated = false
	for n in get_tree().root.get_children():
		if n is DialogueBox:
			n.queue_free()
	player.health.health = player.health.max_health

func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	return e

# ------------------------------------------------------------------ main menu
func _new_menu() -> MainMenu:
	var m := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	m.dry_run = true
	m.fade_time = 0.05
	add_child(m)
	return m

func _menu_tests() -> void:
	print("== Main menu")
	var gs := get_node("/root/GameState")
	var st := get_node("/root/Settings")
	var old_prefix: String = gs.save_prefix
	var old_path: String = gs.save_path
	gs.save_prefix = "user://test_menu_"
	var wipe := func() -> void:
		for i in range(1, 4):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(gs.slot_path(i)))
	wipe.call()
	gs.reset_campaign()
	check(ProjectSettings.get_setting("application/run/main_scene") == "res://scenes/ui/main_menu.tscn", "project starts on the main menu scene")
	check(ResourceLoader.exists(MainMenu.GAME_SCENE), "game scene targeted by the menu exists")

	var m := _new_menu()
	await frames(5)
	check(m.items.size() == 7, "menu has 7 entries")
	var labels: Array = []
	for id: String in m.items:
		labels.append((m.items[id] as MenuItem).label_text)
	check(labels == ["Pokračovat", "Nová hra", "Načíst hru", "Nastavení", "Galerie", "Autoři", "Ukončit hru"], "menu entries are Czech and in order")
	check((m.items["continue"] as MenuItem).disabled and (m.items["load"] as MenuItem).disabled, "Continue/Load disabled without saves")
	check(m._art.texture != null and m._art.texture.get_width() > 1000, "key art texture loaded")

	# --- New game
	var got: Array = []
	m.game_requested.connect(func(slot: int, new_game: bool) -> void: got.append([slot, new_game]))
	m.activate("new")
	check(got == [[1, true]], "New game requests slot 1 as a fresh campaign")
	check(FileAccess.file_exists(gs.slot_path(1)) and gs.slot == 1 and not gs.path_locked, "New game creates a fresh save in slot 1")
	m.queue_free()
	await frames(2)

	# --- Continue / Load with several slots
	gs.set_slot(2)
	gs.kayn_path = KaynPaths.Path.RHAAST
	gs.path_locked = true
	gs.save_game()
	gs.reset_campaign()
	m = _new_menu()
	await frames(3)
	check(not (m.items["continue"] as MenuItem).disabled and not (m.items["load"] as MenuItem).disabled, "Continue/Load enabled once saves exist")
	check(gs.latest_slot() in [1, 2], "latest_slot finds a save")
	got.clear()
	m.game_requested.connect(func(slot: int, new_game: bool) -> void: got.append([slot, new_game]))
	m.activate("load")
	await frames(3)
	check(m.panel is LoadPanel, "Load opens the slot list")
	var lp := m.panel as LoadPanel
	check(not lp.cards[0].disabled and not lp.cards[1].disabled and lp.cards[2].disabled, "occupied slots enabled, empty slot disabled")
	check("Rhaast" in LoadPanel.describe(gs.slot_info(2)), "slot card describes the chosen path")
	lp.cards[1].pressed.emit()
	check(got == [[2, false]] and gs.slot == 2 and gs.kayn_path == KaynPaths.Path.RHAAST and gs.path_locked, "loading slot 2 restores Rhaast path")
	m.queue_free()
	await frames(2)

	# --- New game with all slots full asks before overwriting
	gs.set_slot(3)
	gs.reset_campaign()
	gs.save_game()
	gs.reset_campaign()
	m = _new_menu()
	await frames(3)
	got.clear()
	m.game_requested.connect(func(slot: int, new_game: bool) -> void: got.append([slot, new_game]))
	m.activate("new")
	check(m.confirm_open and got.is_empty(), "New game with full slots asks for confirmation")
	(m._confirm_host.find_child("No", true, false) as Button).pressed.emit()
	await frames(2)
	check(not m.confirm_open and got.is_empty() and FileAccess.file_exists(gs.slot_path(2)), "cancelling keeps all saves untouched")
	m.activate("new")
	(m._confirm_host.find_child("Yes", true, false) as Button).pressed.emit()
	check(got.size() == 1 and got[0][1] == true and not gs.path_locked, "confirming overwrites the oldest slot with a new campaign")
	m.queue_free()
	await frames(2)
	wipe.call()

	# --- Quit confirmation
	m = _new_menu()
	await frames(3)
	var quits: Array = []
	m.quit_requested.connect(func() -> void: quits.append(1))
	m.activate("quit")
	check(m.confirm_open and quits.is_empty(), "Quit asks for confirmation first")
	await tap_event("ui_cancel")
	check(not m.confirm_open and quits.is_empty(), "Esc dismisses the quit dialog")
	m.activate("quit")
	(m._confirm_host.find_child("No", true, false) as Button).pressed.emit()
	check(quits.is_empty(), "'Stay' does not quit")
	m.activate("quit")
	(m._confirm_host.find_child("Yes", true, false) as Button).pressed.emit()
	check(quits.size() == 1, "'Quit' confirms and requests quit")
	m.queue_free()
	await frames(2)

	# --- Gallery, credits
	m = _new_menu()
	await frames(3)
	m.activate("gallery")
	await frames(3)
	var gp := m.panel as GalleryPanel
	check(gp != null and GalleryPanel.ITEMS.all(func(it: Dictionary) -> bool: return load(it["path"]) is Texture2D), "gallery opens and all images load")
	gp.show_index(1, true)
	check(gp.index == 1, "gallery moves to next image")
	await frames(6)
	await tap_event("ui_cancel")
	await frames(2)
	check(m.panel == null, "Esc closes the gallery")
	m.activate("credits")
	await frames(6)
	check(m.panel is CreditsPanel and "annonyCZ" in CreditsPanel.TEXT and "Riot" in CreditsPanel.TEXT, "credits show author and fan-project notice")
	m.close_panel()
	await frames(2)

	# --- Settings are real
	m.activate("settings")
	await frames(3)
	var sp := m.panel as SettingsPanel
	check(sp != null, "Settings panel opens")
	var rows: Array = sp._content.get_children().filter(func(n: Node) -> bool: return n is ChoiceRow)
	check(rows.size() == 6, "graphics tab has 6 options")
	var msaa_row := rows[3] as ChoiceRow
	msaa_row.set_index(0)
	msaa_row.step(2)
	check(st.msaa == 2 and get_tree().root.msaa_3d == Viewport.MSAA_4X, "MSAA option changes the viewport")
	var scale_row := rows[4] as ChoiceRow
	scale_row.set_index(5)
	scale_row.step(-2)
	check(is_equal_approx(st.render_scale, 0.8) and is_equal_approx(get_tree().root.scaling_3d_scale, 0.8), "3D scale option changes the viewport")
	var fps_row := rows[5] as ChoiceRow
	fps_row.set_index(0)
	fps_row.step(2)
	check(st.fps_cap == 60 and Engine.max_fps == 60, "FPS cap option applies")
	var vs_row := rows[2] as ChoiceRow
	vs_row.step(1)
	check(st.vsync == false, "V-Sync option stored")
	sp._set_tab(1)
	await frames(2)
	var sliders: Array = sp._content.get_children().filter(func(n: Node) -> bool: return n is SliderRow)
	check(sliders.size() == 3, "audio tab has 3 volume sliders")
	(sliders[0] as SliderRow).slider.value = 0.5
	check(is_equal_approx(st.vol_master, 0.5) and is_equal_approx(AudioServer.get_bus_volume_db(0), linear_to_db(0.5)), "master volume slider drives the Master bus")
	(sliders[1] as SliderRow).slider.value = 0.25
	var sfx_bus := AudioServer.get_bus_index("SFX")
	check(sfx_bus != -1 and is_equal_approx(AudioServer.get_bus_volume_db(sfx_bus), linear_to_db(0.25)), "effects slider drives the SFX bus")
	(sliders[2] as SliderRow).slider.value = 0.0
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Ambience")), "ambience slider at 0 mutes the Ambience bus")
	var cfg := ConfigFile.new()
	check(cfg.load("user://settings.cfg") == OK and is_equal_approx(float(cfg.get_value("audio", "master", -1.0)), 0.5)
		and int(cfg.get_value("graphics", "msaa", -1)) == 2, "settings persisted to disk")
	sp._set_tab(2)
	await frames(2)
	var sens := (sp._content.get_children().filter(func(n: Node) -> bool: return n is SliderRow)[0] as SliderRow)
	sens.slider.value = 1.75
	check(is_equal_approx(st.mouse_sensitivity, 1.75), "mouse sensitivity slider applies")
	# Rebinding keeps the gamepad binding and swaps conflicts.
	var jump_old: InputEventKey = null
	for e in InputMap.action_get_events("jump"):
		if e is InputEventKey:
			jump_old = e
	sp.begin_capture("jump")
	var swapped: String = sp.apply_capture(_key(KEY_J))
	var has_pad := InputMap.action_get_events("jump").any(func(e: InputEvent) -> bool: return e is InputEventJoypadButton)
	var has_j := InputMap.action_get_events("jump").any(func(e: InputEvent) -> bool: return e is InputEventKey and e.physical_keycode == KEY_J)
	check(swapped == "" and has_j and has_pad, "rebinding jump to J keeps the gamepad button")
	check(st.binding_text("jump") == "J", "binding label shows the new key")
	var dodge_old: String = st.binding_text("dodge")
	sp.begin_capture("dodge")
	swapped = sp.apply_capture(_key(KEY_J))
	check(swapped == "jump" and st.binding_text("dodge") == "J" and st.binding_text("jump") == dodge_old, "conflicting key is swapped between actions")
	sp.reset_defaults()
	check(st.vol_master == 0.8 and st.msaa == 0 and st.fps_cap == 0 and Engine.max_fps == 0 and st.binding_text("jump") == jump_old.as_text_physical_keycode(), "reset restores defaults")
	m.queue_free()
	await frames(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://settings.cfg"))
	get_tree().root.msaa_3d = Viewport.MSAA_DISABLED
	get_tree().root.scaling_3d_scale = 1.0
	wipe.call()
	gs.save_prefix = old_prefix
	gs.save_path = old_path
	gs.reset_campaign()

# ------------------------------------------------------------------ village
func _village_tests() -> void:
	print("== Village (supplied Japanese pack + Chinese pavilion)")
	var v := main.get_node_or_null("TestArena/Village") as Village
	check(v != null, "village is part of the arena")
	if v == null:
		return
	check(v.prop_count >= 50, "village placed %d props" % v.prop_count)
	check(v.collider_count >= 20, "village props have colliders (%d)" % v.collider_count)
	check(v.pavilion != null and v.pavilion.unmatched_parts.is_empty(), "pavilion parts all got a material")
	check(v.pavilion.find_children("*", "MeshInstance3D", true, false).size() > 50, "pavilion model loaded")
	var missing := 0
	for g: Array in Village.GOODS:
		if not ResourceLoader.exists(Village.MODELS + g[1] + ".gltf"):
			missing += 1
	check(missing == 0, "every market-goods model exists")
	check(v.get_node_or_null("shop_tea") != null and v.get_node_or_null("stone_lion") != null, "tea house and gate lions from the town pack are placed")
	var forest := main.get_node_or_null("TestArena/Forest")
	check(forest != null and forest.get_node_or_null("Pines") != null and forest.get_node_or_null("Basalt") != null, "forest uses pack pines and basalt formations")
	check(v.elder != null, "village elder exists")
	if v.elder != null:
		v.elder._player_inside = true
		check(v.elder.talk(), "elder starts a dialogue")
		var box := get_tree().root.get_children().filter(func(n: Node) -> bool: return n is DialogueBox)
		check(box.size() == 1, "dialogue box is open")
		for i in VillageElder.LINES.size():
			(box[0] as DialogueBox).advance()
		await frames(2)
		check(not is_instance_valid(box[0]) or (box[0] as Node).is_queued_for_deletion(), "dialogue closes after the last line")
		v.elder._player_inside = false
	check(v.house_count >= 6, "village has %d houses" % v.house_count)
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	# A ray from the side hits the house (solid), a ray through the gate opening does not.
	var house_pos: Vector3 = Village.CENTER + Vector3(-13.0, 1.5, 8.0)
	var q := PhysicsRayQueryParameters3D.create(house_pos + Vector3(-6, 0, 0), house_pos + Vector3(6, 0, 0))
	q.collision_mask = PhysLayers.WORLD | PhysLayers.PROPS
	check(not space.intersect_ray(q).is_empty(), "village house blocks a ray (has collision)")
	var gate_z: float = Village.CENTER.z + Village.GATE_Z
	var q2 := PhysicsRayQueryParameters3D.create(Vector3(0, 1.2, gate_z + 4.0), Vector3(0, 1.2, gate_z - 4.0))
	q2.collision_mask = PhysLayers.WORLD | PhysLayers.PROPS
	check(space.intersect_ray(q2).is_empty(), "tori gate opening is walkable")
	var nav_map: RID = main.get_world_3d().navigation_map
	var p := NavigationServer3D.map_get_path(nav_map, Village.CENTER + Vector3(0, 0, Village.GATE_Z + 8.0), Village.CENTER + Vector3(0, 0, 0), true)
	check(p.size() >= 2, "navmesh connects the arena to the village street")
	var closest := NavigationServer3D.map_get_closest_point(nav_map, house_pos)
	check(Vector2(closest.x - house_pos.x, closest.z - house_pos.z).length() > 2.0, "navmesh is carved around houses")
	# valley: basin is flat, rim is higher
	var hb := TerrainGen.height_at(0.0, -68.0)
	check(absf(hb) < 0.5, "valley floor is flat (%.2f)" % hb)
	check(TerrainGen.height_at(0.0, -68.0 + 110.0) > hb + 2.0 or TerrainGen.height_at(100.0, -68.0) > hb + 2.0, "valley is ringed by higher ground")
	# enterable hall
	var h := v.hall
	check(h != null and h.wall_colliders >= 4, "hall has wall colliders")
	check(h != null and h.interior_light != null, "hall has an interior light")
	if h != null:
		var door_in: Vector3 = h.global_transform * Vector3(0.0, 1.2, VillageHall.D * 0.5 + 2.0)
		var inside: Vector3 = h.global_transform * Vector3(0.0, 1.2, 0.0)
		var q3 := PhysicsRayQueryParameters3D.create(door_in, inside)
		q3.collision_mask = PhysLayers.WORLD | PhysLayers.PROPS
		var r3 := space.intersect_ray(q3)
		check(r3.is_empty(), "hall door opening is walkable")
		var q4 := PhysicsRayQueryParameters3D.create(h.global_transform * Vector3(-VillageHall.W * 0.5 - 2.0, 1.2, 0.0), inside)
		q4.collision_mask = PhysLayers.WORLD | PhysLayers.PROPS
		check(not space.intersect_ray(q4).is_empty(), "hall side wall is solid")
	check(Village.contains_xz(Village.CENTER.x, Village.CENTER.z) and not Village.contains_xz(0.0, 0.0), "forest clearing covers the village only")
