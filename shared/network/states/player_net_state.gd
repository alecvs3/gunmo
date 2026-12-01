class_name PlayerNetState
extends NetState
## What clients need about a player: where it is and how it is moving (also everything the
## owner's prediction rewinds to), weapon timers, health, the last command the host ran, its
## loadout and credits, its team and its score.

const FLAG_ALIVE: int = 1
const FLAG_PROTECTED: int = 2
## 3 vectors (24) + f64 aim + u16 health + u16 ammo + 2 x f64 timers + u8 flags + u8 teleports
## + u32 last command + u8 weapon index + u32 credits + 16 upgrade levels + i32 team
## + 2 x u16 kills/deaths + 2 x u8 tier/tier kills + u16 max health + u16 shield
## + 2 x u8 downed + 3 x u8 pet (pet, tier, branch) + 2 x u16 buffs + u8 aura_flags
## + 16 B Path owned mask + u8 Cores + u8 Path steps used
## + 3 x u8 slot weapons + u8 active slot + 3 x u16 holstered ammo + u32 owned guns.
const SIZE: int = 135
## The public form, for everyone but the player's owner: f32 position + u16 aim (NetCodec
## angle) + u16 health + u16 max health + u16 shield + u8 flags (bits 2-5: which Path piece)
## + u8 teleports + u8 weapon + i32 team + 2 x u16 + 2 x u8 score + 2 x u8 downed + 3 x u8 pet
## + 1 B of the Path owned mask (one piece of PathMask.PIECES per tick: it only changes in
## breaks).
const PUBLIC_SIZE: int = 35
## Where the flags byte keeps the public form's Path piece index.
const PIECE_SHIFT: int = 2

var position: Vector2 = Vector2.ZERO
var move_velocity: Vector2 = Vector2.ZERO
var knockback: Vector2 = Vector2.ZERO
var aim: float = 0.0
var health: int = 0
## Max health with upgrades (others can't work it out: they don't get the upgrade levels).
var max_health: int = 0
## Aegis Shield absorbed before health (everyone sees it on bars / HUD).
var shield: int = 0
var ammo: int = 0
var cooldown_left: float = 0.0
var reload_left: float = 0.0
var alive: bool = true
## Spawn protection: can't be damaged.
var protected: bool = false
## Bumped on every teleport (respawn) so receivers snap instead of sliding across the map.
var teleport_count: int = 0
## Sequence of the last input command the host simulated (-1 = none yet).
var last_command: int = -1
## Index into the ShopCatalog's weapons: the gun in hand.
var weapon_index: int = 0
## Owner only (prediction rewinds to them): the gun in each slot (WeaponSlots.EMPTY = none),
## the slot in hand and the holstered guns' ammo (WeaponSlots.FULL = a full magazine).
var slot_weapons := PackedByteArray()
var active_slot: int = 0
var slot_ammo := PackedInt32Array()
## Owner only: the guns bought this run, one bit per catalog index (PlayerArsenal.owned).
var owned_weapons: int = 0
var credits: int = 0
## One byte per catalog upgrade (ShopCatalog.MAX_UPGRADES).
var upgrade_levels := PackedByteArray()
## 0 = the co-op team; otherwise a team of its own (HitboxComponent.team_for).
var team_id: int = 0
var kills: int = 0
var deaths: int = 0
var tier: int = 0
var tier_kills: int = 0
## Co-op downed: bleed-out time left as a share (1..255; 0 = not downed), and how full a
## teammate's revive is (0..255).
var down_left: int = 0
var revive_progress: int = 0
## Waves: the pet (PetCatalog index + 1, 0 = none), its tier, and Tier 3 fork (0 = A, 1 = B).
var pet: int = 0
var pet_tier: int = 0
var pet_branch: int = 0
## Pet buffs in percent (fire rate, move speed; u16 so >255% never clamps) and HUD aura bitmask.
var buff_fire: int = 0
var buff_move: int = 0
var aura_flags: int = 0
## Waves: the 128-bit Path owned mask (16 B; everyone sees your route), and (owner only)
## the Cores left (0..255) and steps taken during the current break (0..255).
var path_owned: PackedByteArray = PathMask.empty()
## Public form only: which piece of path_owned it carries (PathMask.piece; the host turns
## through them, one per tick, and PlayerNetSync puts them together). -1 = path_owned is whole.
var path_piece: int = -1
var cores: int = 0
var path_steps_used: int = 0


func _init() -> void:
	upgrade_levels.resize(ShopCatalog.MAX_UPGRADES)
	slot_weapons.resize(WeaponSlots.COUNT)
	slot_ammo.resize(WeaponSlots.COUNT)


func encode(buffer: StreamPeerBuffer) -> void:
	NetCodec.put_vector2(buffer, position)
	NetCodec.put_vector2(buffer, move_velocity)
	NetCodec.put_vector2(buffer, knockback)
	buffer.put_double(aim)
	buffer.put_u16(clampi(health, 0, 65535))
	buffer.put_u16(clampi(ammo, 0, 65535))
	buffer.put_double(cooldown_left)
	buffer.put_double(reload_left)
	buffer.put_u8((FLAG_ALIVE if alive else 0) | (FLAG_PROTECTED if protected else 0))
	buffer.put_u8(teleport_count & 0xFF)
	buffer.put_u32(last_command + 1)
	buffer.put_u8(clampi(weapon_index, 0, 255))
	buffer.put_u32(maxi(credits, 0))
	var fixed: PackedByteArray = upgrade_levels.duplicate()
	fixed.resize(ShopCatalog.MAX_UPGRADES)
	buffer.put_data(fixed)
	buffer.put_32(team_id)
	buffer.put_u16(clampi(kills, 0, 65535))
	buffer.put_u16(clampi(deaths, 0, 65535))
	buffer.put_u8(clampi(tier, 0, 255))
	buffer.put_u8(clampi(tier_kills, 0, 255))
	buffer.put_u16(clampi(max_health, 0, 65535))
	buffer.put_u16(clampi(shield, 0, 65535))
	buffer.put_u8(clampi(down_left, 0, 255))
	buffer.put_u8(clampi(revive_progress, 0, 255))
	buffer.put_u8(clampi(pet, 0, 255))
	buffer.put_u8(clampi(pet_tier, 0, 255))
	buffer.put_u8(clampi(pet_branch, 0, 255))
	buffer.put_u16(clampi(buff_fire, 0, 65535))
	buffer.put_u16(clampi(buff_move, 0, 65535))
	buffer.put_u8(clampi(aura_flags, 0, 255))
	buffer.put_data(PathMask.normalized(path_owned))
	buffer.put_u8(clampi(cores, 0, 255))
	buffer.put_u8(clampi(path_steps_used, 0, 255))
	_encode_slots(buffer)


func decode(buffer: StreamPeerBuffer) -> void:
	position = NetCodec.get_vector2(buffer)
	move_velocity = NetCodec.get_vector2(buffer)
	knockback = NetCodec.get_vector2(buffer)
	aim = buffer.get_double()
	health = buffer.get_u16()
	ammo = buffer.get_u16()
	cooldown_left = buffer.get_double()
	reload_left = buffer.get_double()
	var flags: int = buffer.get_u8()
	alive = flags & FLAG_ALIVE != 0
	protected = flags & FLAG_PROTECTED != 0
	teleport_count = buffer.get_u8()
	last_command = buffer.get_u32() - 1
	weapon_index = buffer.get_u8()
	credits = buffer.get_u32()
	upgrade_levels = buffer.get_data(ShopCatalog.MAX_UPGRADES)[1]
	team_id = buffer.get_32()
	kills = buffer.get_u16()
	deaths = buffer.get_u16()
	tier = buffer.get_u8()
	tier_kills = buffer.get_u8()
	max_health = buffer.get_u16()
	shield = buffer.get_u16()
	down_left = buffer.get_u8()
	revive_progress = buffer.get_u8()
	pet = buffer.get_u8()
	pet_tier = buffer.get_u8()
	pet_branch = buffer.get_u8()
	buff_fire = buffer.get_u16()
	buff_move = buffer.get_u16()
	aura_flags = buffer.get_u8()
	path_owned = buffer.get_data(PathMask.BYTE_COUNT)[1]
	cores = buffer.get_u8()
	path_steps_used = buffer.get_u8()
	_decode_slots(buffer)


func _encode_slots(buffer: StreamPeerBuffer) -> void:
	for slot in WeaponSlots.COUNT:
		buffer.put_u8(slot_weapons[slot] if slot < slot_weapons.size() else WeaponSlots.EMPTY)
	buffer.put_u8(clampi(active_slot, 0, 255))
	for slot in WeaponSlots.COUNT:
		var left: int = slot_ammo[slot] if slot < slot_ammo.size() else WeaponSlots.FULL
		buffer.put_u16(clampi(left, 0, WeaponSlots.FULL))
	buffer.put_u32(owned_weapons & 0xFFFFFFFF)


func _decode_slots(buffer: StreamPeerBuffer) -> void:
	for slot in WeaponSlots.COUNT:
		slot_weapons[slot] = buffer.get_u8()
	active_slot = buffer.get_u8()
	for slot in WeaponSlots.COUNT:
		slot_ammo[slot] = buffer.get_u16()
	owned_weapons = buffer.get_u32()


func byte_size() -> int:
	return SIZE


func encode_public(buffer: StreamPeerBuffer) -> void:
	NetCodec.put_vector2(buffer, position)
	NetCodec.put_angle(buffer, aim)
	buffer.put_u16(clampi(health, 0, 65535))
	buffer.put_u16(clampi(max_health, 0, 65535))
	buffer.put_u16(clampi(shield, 0, 65535))
	var flags: int = (FLAG_ALIVE if alive else 0) | (FLAG_PROTECTED if protected else 0)
	buffer.put_u8(flags | posmod(path_piece, PathMask.PIECES) << PIECE_SHIFT)
	buffer.put_u8(teleport_count & 0xFF)
	buffer.put_u8(clampi(weapon_index, 0, 255))
	buffer.put_32(team_id)
	buffer.put_u16(clampi(kills, 0, 65535))
	buffer.put_u16(clampi(deaths, 0, 65535))
	buffer.put_u8(clampi(tier, 0, 255))
	buffer.put_u8(clampi(tier_kills, 0, 255))
	buffer.put_u8(clampi(down_left, 0, 255))
	buffer.put_u8(clampi(revive_progress, 0, 255))
	buffer.put_u8(clampi(pet, 0, 255))
	buffer.put_u8(clampi(pet_tier, 0, 255))
	buffer.put_u8(clampi(pet_branch, 0, 255))
	buffer.put_data(PathMask.piece(path_owned, path_piece))


func decode_public(buffer: StreamPeerBuffer) -> void:
	position = NetCodec.get_vector2(buffer)
	aim = NetCodec.get_angle(buffer)
	health = buffer.get_u16()
	max_health = buffer.get_u16()
	shield = buffer.get_u16()
	var flags: int = buffer.get_u8()
	alive = flags & FLAG_ALIVE != 0
	protected = flags & FLAG_PROTECTED != 0
	path_piece = (flags >> PIECE_SHIFT) % PathMask.PIECES
	teleport_count = buffer.get_u8()
	weapon_index = buffer.get_u8()
	team_id = buffer.get_32()
	kills = buffer.get_u16()
	deaths = buffer.get_u16()
	tier = buffer.get_u8()
	tier_kills = buffer.get_u8()
	down_left = buffer.get_u8()
	revive_progress = buffer.get_u8()
	pet = buffer.get_u8()
	pet_tier = buffer.get_u8()
	pet_branch = buffer.get_u8()
	path_owned = PathMask.empty()
	PathMask.write_piece(path_owned, path_piece, buffer.get_data(PathMask.PIECE_BYTES)[1])


func public_byte_size() -> int:
	return PUBLIC_SIZE


## Position and aim blend; everything else comes from the nearer state. Across a teleport
## nothing blends, so the player jumps instead of sliding.
func interpolated(to: NetState, weight: float) -> NetState:
	var other := to as PlayerNetState
	if other == null or other.teleport_count != teleport_count:
		return super(to, weight)
	var blended: PlayerNetState = (self if weight < 0.5 else other).copy()
	blended.position = position.lerp(other.position, weight)
	blended.aim = lerp_angle(aim, other.aim, weight)
	return blended


func copy() -> PlayerNetState:
	var duplicate := PlayerNetState.new()
	duplicate.position = position
	duplicate.move_velocity = move_velocity
	duplicate.knockback = knockback
	duplicate.aim = aim
	duplicate.health = health
	duplicate.max_health = max_health
	duplicate.shield = shield
	duplicate.ammo = ammo
	duplicate.cooldown_left = cooldown_left
	duplicate.reload_left = reload_left
	duplicate.alive = alive
	duplicate.protected = protected
	duplicate.teleport_count = teleport_count
	duplicate.last_command = last_command
	duplicate.weapon_index = weapon_index
	_copy_slots_to(duplicate)
	duplicate.credits = credits
	duplicate.upgrade_levels = upgrade_levels.duplicate()
	duplicate.team_id = team_id
	duplicate.kills = kills
	duplicate.deaths = deaths
	duplicate.tier = tier
	duplicate.tier_kills = tier_kills
	duplicate.down_left = down_left
	duplicate.revive_progress = revive_progress
	duplicate.pet = pet
	duplicate.pet_tier = pet_tier
	duplicate.pet_branch = pet_branch
	duplicate.buff_fire = buff_fire
	duplicate.buff_move = buff_move
	duplicate.aura_flags = aura_flags
	duplicate.path_owned = path_owned.duplicate()
	duplicate.path_piece = path_piece
	duplicate.cores = cores
	duplicate.path_steps_used = path_steps_used
	return duplicate


func _copy_slots_to(duplicate: PlayerNetState) -> void:
	duplicate.slot_weapons = slot_weapons.duplicate()
	duplicate.active_slot = active_slot
	duplicate.slot_ammo = slot_ammo.duplicate()
	duplicate.owned_weapons = owned_weapons
