extends Node
## Renders the main scene and saves a screenshot (needs a display/GL, e.g. xvfb).
func _ready() -> void:
	var main := (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	add_child(main)
	for i in 40: await get_tree().process_frame
	var p := get_tree().get_first_node_in_group("player") as Player
	var rig := get_tree().get_first_node_in_group("camera_rig") as CameraRig
	p.global_position = Vector3(float(OS.get_environment("SHOT_X") if OS.get_environment("SHOT_X") != "" else "0"), 0.1, float(OS.get_environment("SHOT_Z") if OS.get_environment("SHOT_Z") != "" else "10"))
	rig.yaw = float(OS.get_environment("SHOT_YAW") if OS.get_environment("SHOT_YAW") != "" else "0.3")
	if OS.get_environment("SHOT_COOLDOWN") != "":   # show the HUD with every ability cooling down
		var i := 0
		for k: String in p._cooldowns:
			p._cooldowns[k] = float(p._cd_max[k]) * (0.85 - 0.25 * i)
			i += 1
	if OS.get_environment("SHOT_ATTACK") != "":
		Input.action_press("light_attack")
	if OS.get_environment("SHOT_VFX") == "strip":     # still of the Blade's Reach strip (long life so it does not fade)
		Vfx.strip(p.global_position, p.global_position + Vector3(0, 0, -8), 3.0, Color(0.75, 0.35, 1.0), 6.0)
	if OS.get_environment("SHOT_ABILITY") != "":    # cast an ability (e.g. ability_2) and shoot SHOT_WAIT seconds later
		Input.action_press(OS.get_environment("SHOT_ABILITY"))
		await get_tree().create_timer(0.1).timeout
		Input.action_release(OS.get_environment("SHOT_ABILITY"))
	var wait := 0.5 if OS.get_environment("SHOT_ATTACK") == "" else 0.25
	if OS.get_environment("SHOT_WAIT") == "strip":   # wait until a Vfx.strip exists, then 3 frames
		for i in 400:
			await get_tree().process_frame
			if get_tree().root.get_children().any(func(c: Node) -> bool: return c is MeshInstance3D and (c as MeshInstance3D).mesh is BoxMesh):
				break
		for i in 3:
			await get_tree().process_frame
		wait = 0.0
	elif OS.get_environment("SHOT_WAIT") != "":
		wait = float(OS.get_environment("SHOT_WAIT"))
	await get_tree().create_timer(wait).timeout
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_PATH"))
	get_tree().quit()
