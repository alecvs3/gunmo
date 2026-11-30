class_name SupperAbility
extends BossAbility
## Foster lays a table (3.0 s), then eats the nearest living enemy and gains its trick for 20 s:
## Tank = 30% tougher, Bomber = Strikes drop bombs, Grunt/Swarmer = harmless, Empty = 3 s stun.

const PREP_SECONDS: float = 3.0
const BUFF_SECONDS: float = 20.0
const STARVE_STUN_SECONDS: float = 3.0

var dish_resolver: Callable = Callable()
var active_dish: StringName = &""
var buff_left: float = 0.0
var damage_taken_factor: float = 1.0
var strikes_drop_bombs: bool = false

var _elapsed: float = 0.0
var _active: bool = false


func _init() -> void:
	id = &"supper"
	wire_id = BossEvents.AbilityWire.SUPPER
	duration = PREP_SECONDS
	cooldown = 16.0
	roots_boss = true


func start(ctx: Dictionary) -> BossEvents.EventData:
	var boss: Node2D = ctx.get("boss") as Node2D
	_elapsed = 0.0
	_active = true
	var ev := BossEvents.EventData.new()
	ev.origin = boss.global_position if boss != null else Vector2.ZERO
	ev.duration = PREP_SECONDS
	return ev


func step(ctx: Dictionary, delta: float) -> bool:
	if buff_left > 0.0:
		buff_left = maxf(buff_left - delta, 0.0)
		if buff_left <= 0.0:
			_clear_buff()
	if not _active:
		return false
	_elapsed += delta
	if _elapsed < PREP_SECONDS:
		return true
	_active = false
	var dish: StringName = dish_resolver.call(ctx) if dish_resolver.is_valid() else &""
	apply_dish(dish, ctx.get("director") as BossDirector)
	return false


func apply_dish(dish: StringName, director: BossDirector) -> void:
	_clear_buff()
	active_dish = dish
	if dish.is_empty():
		if director != null:
			var scale: float = director.act_machine.consume_stun_scale(&"supper_starve")
			director.set_vulnerable(STARVE_STUN_SECONDS * scale)
		return
	buff_left = BUFF_SECONDS
	if dish == &"tank":
		damage_taken_factor = 0.70
	elif dish == &"bomber":
		strikes_drop_bombs = true


func cancel(_ctx: Dictionary) -> void:
	_active = false


func _clear_buff() -> void:
	active_dish = &""
	damage_taken_factor = 1.0
	strikes_drop_bombs = false
