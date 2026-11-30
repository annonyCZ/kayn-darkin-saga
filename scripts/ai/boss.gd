class_name Boss
extends Enemy
## "Strážce brány" - the guardian of the valley gate. Phase 1: heavy club combos with a long telegraph.
## Phase 2 (below 50% health): faster, and every third attack is a ground slam with a visible red
## warning disc - leave the ring or jump to avoid it.

signal phase_changed(phase: int)

const SLAM_EVERY := 3
const SLAM_RADIUS := 6.0
const SLAM_DAMAGE := 34.0

var phase: int = 1
var engaged: bool = false
var attack_count: int = 0
var _slam_next: bool = false
var _base_windup: float = 0.9
var _base_recover: float = 1.1
var _disc: MeshInstance3D

func _ready() -> void:
	super._ready()
	add_to_group("boss")
	display_name = "Strážce brány"
	_base_windup = windup_time
	_base_recover = recover_time
	health.damaged.connect(_check_phase)
	state_changed.connect(func(s: State) -> void:
		if s == State.CHASE:
			engaged = true)

func _check_phase(_a: float, _src: Node) -> void:
	if phase == 1 and health.fraction() <= 0.5 and not health.dead:
		enter_phase_two()

func enter_phase_two() -> void:
	phase = 2
	move_speed *= 1.3
	_base_windup *= 0.7
	_base_recover *= 0.75
	attack_damage *= 1.25
	_mat.emission_enabled = true
	_mat.emission = Color(0.7, 0.1, 1.0)
	_mat.emission_energy_multiplier = 0.9
	Sfx.play("growl", global_position, 3.0, 0.6)
	Vfx.shockwave(global_position + Vector3.UP * 0.1, 7.0, Color(0.7, 0.2, 1.0))
	phase_changed.emit(2)

func _start_windup() -> void:
	_slam_next = phase == 2 and attack_count % SLAM_EVERY == SLAM_EVERY - 1
	attack_count += 1
	windup_time = 1.2 if _slam_next else _base_windup
	recover_time = _base_recover * (1.6 if _slam_next else 1.0)
	super._start_windup()
	if _slam_next:
		_show_disc()

func _strike() -> void:
	if not _slam_next:
		super._strike()
		return
	_set_state(State.ATTACK)
	_hide_disc()
	Sfx.play("slam", global_position, 4.0, 0.7)
	Vfx.shockwave(global_position + Vector3.UP * 0.1, SLAM_RADIUS, Color(1.0, 0.35, 0.15))
	Vfx.dust(global_position, 24, SLAM_RADIUS * 0.6)
	var p := _find_player()
	if p != null:
		var flat := p.global_position - global_position
		var airborne: bool = p.global_position.y - global_position.y > 1.1
		if Vector2(flat.x, flat.z).length() <= SLAM_RADIUS and not airborne:
			var ph := p.get_node_or_null("Health") as HealthComponent
			if ph != null:
				ph.take_damage(SLAM_DAMAGE, 40.0, self)
	_mat.emission_energy_multiplier = 0.9 if phase == 2 else 0.0

func _rest_weapon() -> void:
	super._rest_weapon()
	_hide_disc()
	if phase == 2:
		_mat.emission_enabled = true
		_mat.emission = Color(0.7, 0.1, 1.0)
		_mat.emission_energy_multiplier = 0.9

func _show_disc() -> void:
	_hide_disc()
	_disc = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = SLAM_RADIUS
	cyl.bottom_radius = SLAM_RADIUS
	cyl.height = 0.05
	_disc.mesh = cyl
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.1, 0.05, 0.0)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.15, 0.05)
	m.emission_energy_multiplier = 1.2
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_disc.material_override = m
	_disc.top_level = true
	add_child(_disc)
	_disc.global_position = global_position + Vector3.UP * 0.08
	var tw := create_tween()
	tw.tween_property(m, "albedo_color:a", 0.45, windup_time * 0.9).from(0.05)

func _hide_disc() -> void:
	if _disc != null and is_instance_valid(_disc):
		_disc.queue_free()
	_disc = null

func _on_died() -> void:
	_hide_disc()
	remove_from_group("boss")
	super._on_died()
