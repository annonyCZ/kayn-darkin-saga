class_name BossEncounter
extends Node3D
## Triggers the gate guardian fight: when the player comes within `trigger_radius` for the first time
## a short Czech dialogue plays, then the boss wakes. Defeating it is saved in GameState.boss_defeated.

signal boss_defeated

const INTRO: Array[String] = [
	"Z mlhy před branou se zvedá obrovská postava. Z jejích kloubů crčí tma.",
	"STRÁŽCE BRÁNY: „Dál... nikdo... nepůjde. Tak mi to bylo přikázáno... dávno.“",
	"Jeho oči se rozžhavily. Země se zachvěla.",
]
const OUTRO: Array[String] = [
	"Strážce se rozpadl na prach a popel. Brána do vesnice je volná.",
	"Z dálky zazněl Linův hlas: „Takže pověsti nelhaly... Vrať se za mnou, cizinče.“",
]

@export var trigger_radius: float = 26.0
@export var boss_scene: PackedScene

var boss: Boss
var started: bool = false
var finished: bool = false

func _ready() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null and bool(gs.boss_defeated):
		finished = true

func _process(_delta: float) -> void:
	if started or finished:
		return
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p != null and p.global_position.distance_to(global_position) < trigger_radius:
		start()

func start() -> Boss:
	if started or boss_scene == null:
		return null
	started = true
	boss = boss_scene.instantiate() as Boss
	boss.name = "GateGuardian"
	boss.aggressive = false
	get_parent().add_child(boss)
	boss.global_position = global_position
	boss.killed.connect(_on_killed)
	var box := DialogueBox.new("", INTRO)
	box.finished.connect(func() -> void:
		if is_instance_valid(boss) and boss.state != Enemy.State.DEAD:
			boss.aggressive = true)
	get_tree().root.add_child(box)
	return boss

func _on_killed(_e: Enemy) -> void:
	finished = true
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.boss_defeated = true
		gs.save_game()
	var pl := get_tree().get_first_node_in_group("player") as Player
	if pl != null:
		pl.refill_gourd()
	boss_defeated.emit()
	await get_tree().create_timer(2.0).timeout
	if is_inside_tree():
		get_tree().root.add_child(DialogueBox.new("", OUTRO))
