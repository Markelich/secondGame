extends StatePlayer

const DASH_HORIZONTAL_BRAKING: float = 3000.0

const HOMING_RANGE: float = 150.0
const HOMING_SPEED: float = 950.0
const HOMING_TIME: float = 0.22
const HOMING_BOUNCE_SPEED: float = -485.0
const HOMING_TARGET_GROUP: StringName = &"homing_attack_targets"

var _target: CharacterBody2D
var _time_left: float = 0.0
var _launch_direction: float = 0.0


func enter(_msg: Dictionary = {}) -> void:
	$"../../debugdata/VBox/Label3".text = name

	var direction := Input.get_axis("ui_left", "ui_right")
	if is_zero_approx(direction):
		direction = -1.0 if player.animation.flip_h else 1.0

	_launch_direction = signf(direction)
	player.air_dash_used = true
	_target = _find_target()
	_time_left = player.AIR_DASH_TIME
	player.velocity = Vector2(player.AIR_DASH_SPEED * direction, 0.0)
	if is_instance_valid(_target):
		_time_left = HOMING_TIME
		player.velocity = player.global_position.direction_to(_target.global_position) * HOMING_SPEED

	player.animation.play("jump")
	player.update_facing()


func inner_physics_process(delta: float) -> void:
	_time_left -= delta

	var has_target := is_instance_valid(_target)
	if has_target:
		player.velocity = player.global_position.direction_to(_target.global_position) * HOMING_SPEED
	elif Input.get_axis("ui_left", "ui_right") * _launch_direction < 0.0:
		player.velocity = player.velocity.move_toward(Vector2.ZERO, DASH_HORIZONTAL_BRAKING * delta)
	player.update_facing()
	player.move_and_slide()

	if has_target:
		for index in range(player.get_slide_collision_count()):
			if player.get_slide_collision(index).get_collider() == _target:
				_target.call("receive_homing_attack", player.global_position)
				player.velocity = Vector2(0.0, HOMING_BOUNCE_SPEED)
				state_machine.change_to("Air", {no_coyote = true})
				return

	if player.is_on_floor():
		if absf(player.velocity.x) < 1.0:
			state_machine.change_to("Idle")
		else:
			state_machine.change_to("Run")
		return

	if player.is_on_wall() or player.is_on_ceiling():
		player.velocity.x = 0.0
		state_machine.change_to("Air", {no_coyote = true})
		return

	if _time_left <= 0.0:
		state_machine.change_to("Air", {no_coyote = true})


func exit() -> void:
	_target = null


func _find_target() -> CharacterBody2D:
	var nearest: CharacterBody2D
	var nearest_distance_squared := HOMING_RANGE * HOMING_RANGE
	var space := player.get_world_2d().direct_space_state
	for node in player.get_tree().get_nodes_in_group(HOMING_TARGET_GROUP):
		var candidate := node as CharacterBody2D
		if candidate == null or candidate == player or candidate.is_queued_for_deletion():
			continue
		if not candidate.has_method("receive_homing_attack") or not (candidate.collision_layer & player.collision_mask):
			continue
		var distance_squared := player.global_position.distance_squared_to(candidate.global_position)
		if distance_squared > nearest_distance_squared:
			continue
		var ray := PhysicsRayQueryParameters2D.create(
			player.global_position, candidate.global_position, player.collision_mask, [player.get_rid()]
		)
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or hit.get("collider") == candidate:
			nearest = candidate
			nearest_distance_squared = distance_squared
	return nearest
