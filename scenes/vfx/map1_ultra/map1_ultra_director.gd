extends Node2D
## Master runtime coordinator for Map 1 Textured & Prop-Anchored VFX Suite.
## Zero CollisionObject2D, zero random floating bubbles, zero raw vector lines.

const DEFAULT_STYLE := preload("res://assets/vfx/world/map1_ultra_style.tres")
const SCREEN_PULSE := preload("res://scenes/vfx/map1_ultra/screen_pulse_director.gd")
const ATMOS_PROPS := preload("res://scenes/vfx/map1_ultra/map1_atmosphere_and_props_fx.gd")
const COMBAT_ENTITIES := preload("res://scenes/vfx/map1_ultra/map1_combat_and_entities_fx.gd")

const SUPPORTED_ROOMS := [
	"Hanoi_R01",
	"Hanoi_R02",
	"Hanoi_R02_Secret",
	"Hanoi_R03",
	"Hanoi_R03_HTC",
	"Hanoi_R04",
	"Hanoi_R05",
	"Hanoi_R06",
	"Hanoi_MiniBoss1",
]

@export var style: Resource = DEFAULT_STYLE
@export var enabled := true:
	set(value):
		enabled = value
		_sync_visibility()

var _screen_fx: CanvasLayer
var _atmos_fx: Node2D
var _combat_fx: Node2D
var _bound_actor: Node2D


static func supports_room(room_id: String) -> bool:
	return room_id in SUPPORTED_ROOMS


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_sync_visibility()


func bind_room(room: Node2D, room_id: String, actor: Node2D) -> void:
	_dispose_children()
	if style == null:
		style = DEFAULT_STYLE
	_bound_actor = actor
	if is_instance_valid(actor) and actor.has_signal("respawned") and not actor.is_connected("respawned", _on_actor_respawned):
		actor.connect("respawned", _on_actor_respawned)

	_screen_fx = SCREEN_PULSE.new()
	_screen_fx.name = "ScreenPulseDirector"
	add_child(_screen_fx)

	_atmos_fx = ATMOS_PROPS.new()
	_atmos_fx.name = "Map1AtmosphereAndPropsFX"
	add_child(_atmos_fx)
	_atmos_fx.bind(room, room_id, actor, style, _screen_fx)

	_combat_fx = COMBAT_ENTITIES.new()
	_combat_fx.name = "Map1CombatAndEntitiesFX"
	add_child(_combat_fx)
	_combat_fx.bind(room, room_id, actor, style, _screen_fx)

	_sync_visibility()


func _on_actor_respawned() -> void:
	if is_instance_valid(_screen_fx) and _screen_fx.has_method("clear_all"):
		_screen_fx.call("clear_all")


func _process(_dt: float) -> void:
	if style == null:
		style = DEFAULT_STYLE
	_sync_visibility()


func _sync_visibility() -> void:
	var active := enabled and (style == null or bool(style.get("enabled")))
	visible = active
	if not active and is_instance_valid(_screen_fx) and _screen_fx.has_method("clear_all"):
		_screen_fx.call("clear_all")


func _dispose_children() -> void:
	for child in [_combat_fx, _atmos_fx, _screen_fx]:
		if is_instance_valid(child):
			if child.get_parent() != null:
				child.get_parent().remove_child(child)
			child.queue_free()
	_combat_fx = null
	_atmos_fx = null
	_screen_fx = null


func _exit_tree() -> void:
	if is_instance_valid(_bound_actor) and _bound_actor.has_signal("respawned") and _bound_actor.is_connected("respawned", _on_actor_respawned):
		_bound_actor.disconnect("respawned", _on_actor_respawned)
	_dispose_children()
