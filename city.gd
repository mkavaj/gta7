extends Node3D

const STEP := 42.0
const EDGE := 105.0
const PICKUP := Vector3(42, 0, 0)
const DROPOFF := Vector3(-42, 0, -84)

var rng := RandomNumberGenerator.new()
var materials: Dictionary = {}
var player: CharacterBody3D
var car: CharacterBody3D
var camera: Camera3D
var beacon: Node3D
var status: Label
var prompt: Label
var distance_label: Label
var map: Control
var driving := false
var speed := 0.0
var mission := 0
var map_marker: ColorRect
var map_destination: ColorRect
var window_transforms: Array[Transform3D] = []
var dark_window_transforms: Array[Transform3D] = []

func _ready() -> void:
	rng.seed = 42392
	setup_input()
	build_atmosphere()
	build_city()
	build_actors()
	build_hud()

func setup_input() -> void:
	var bindings := {
		"north": [KEY_W, KEY_UP], "south": [KEY_S, KEY_DOWN],
		"west": [KEY_A, KEY_LEFT], "east": [KEY_D, KEY_RIGHT],
		"vehicle": [KEY_E], "brake": [KEY_SPACE], "reset": [KEY_R]
	}
	for action in bindings:
		InputMap.add_action(action)
		for key in bindings[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)

func mat(hex: String, glow: float = 0.0) -> StandardMaterial3D:
	if materials.has(hex):
		return materials[hex]
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(hex)
	if glow > 0.0:
		material.emission_enabled = true
		material.emission = Color(hex)
		material.emission_energy_multiplier = glow
	materials[hex] = material
	return material

func box(parent: Node3D, p: Vector3, dimensions: Vector3, color: String, solid := false) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	instance.mesh = mesh
	instance.material_override = mat(color)
	parent.add_child(instance)
	instance.position = p
	if solid:
		var body := StaticBody3D.new()
		instance.add_child(body)
		add_shape(body, dimensions, Vector3.ZERO)
	return instance

func add_shape(body: CollisionObject3D, dimensions: Vector3, offset: Vector3) -> void:
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = dimensions
	collision.shape = shape
	body.add_child(collision)
	collision.position = offset

func setup_exit_position(side: float) -> Vector3:
	return car.position + car.basis.x * side * 2.5

func build_atmosphere() -> void:
	mat("ffd492", 0.65)
	mat("6effdf", 0.6)
	mat("ffbf45", 0.7)
	mat("ff354c", 0.4)
	mat("e0ecff", 0.6)
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("181e36")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("aebcff")
	environment.ambient_light_energy = 0.68
	environment.fog_enabled = true
	environment.fog_light_color = Color("484d6c")
	environment.fog_density = 0.003
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -35, 0)
	sun.light_color = Color("ffcbad")
	sun.light_energy = 1.05
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 135
	add_child(sun)

func build_city() -> void:
	box(self, Vector3(0, -0.65, 0), Vector3(2 * EDGE, 1, 2 * EDGE), "272d3e", true)
	box(self, Vector3(168, -0.7, 0), Vector3(126, 1, 270), "24465f")
	box(self, Vector3(-153, -0.6, 0), Vector3(96, 1, 270), "30394c")
	for i in range(-2, 3):
		var road := i * STEP
		for segment in range(-2, 2):
			for lane_dash in range(1, 7):
				var along := segment * STEP + lane_dash * 6.0
				box(self, Vector3(road, -0.13, along), Vector3(0.17, 0.035, 2.6), "c4a265")
				box(self, Vector3(along, -0.13, road), Vector3(2.6, 0.035, 0.17), "c4a265")
		for j in range(-2, 3):
			for stripe in range(-3, 4):
				box(self, Vector3(road + stripe * 1.15, -0.12, j * STEP + 5.7), Vector3(0.58, 0.04, 1.65), "8b93a2")
	for x in range(-2, 2):
		for z in range(-2, 2):
			var center := Vector3((x + 0.5) * STEP, 0, (z + 0.5) * STEP)
			box(self, center + Vector3(0, -0.16, 0), Vector3(29, 0.48, 29), "656779")
			if x == 0 and z == -1:
				build_park(center)
			else:
				for offset in [Vector3(-7, 0, -7), Vector3(7, 0, -7), Vector3(-7, 0, 7), Vector3(7, 0, 7)]:
					build_tower(center + offset, rng.randf_range(7, 27))
			for corner in [Vector3(-13, 0, -13), Vector3(13, 0, 13)]:
				box(self, center + corner + Vector3.UP * 1.7, Vector3(0.18, 3.4, 0.18), "34394d")
				box(self, center + corner + Vector3.UP * 3.4, Vector3(0.8, 0.16, 0.55), "ffd492")
	for i in range(18):
		var height := rng.randf_range(8, 45)
		box(self, Vector3(rng.randf_range(-185, -111), height / 2, rng.randf_range(-120, 120)), Vector3(9, height, 10), "374057")
	build_bridge()
	street_sign("CENTRAL GARDENS", Vector3(9, 0, -8))
	street_sign("EAST RIVER", Vector3(79, 0, -3))
	street_sign("HUDSON EXCHANGE", Vector3(-36, 0, -89))
	batch_windows(window_transforms, "ffd492")
	batch_windows(dark_window_transforms, "232c43")

func street_sign(title: String, p: Vector3) -> void:
	box(self, p + Vector3.UP * 1.4, Vector3(0.14, 2.8, 0.14), "34394d")
	box(self, p + Vector3.UP * 2.55, Vector3(3.85, 0.6, 0.14), "27565a")
	var sign := Label3D.new()
	sign.text = title
	sign.font_size = 48
	sign.pixel_size = 0.009
	sign.modulate = Color("edf8ee")
	sign.shaded = false
	add_child(sign)
	sign.position = p + Vector3(0, 2.55, 0.08)

func build_tower(p: Vector3, height: float) -> void:
	var width := rng.randf_range(9, 12)
	var palette := ["49546c", "615062", "665665", "465264", "625d70"]
	box(self, p + Vector3.UP * height / 2, Vector3(width, height, width), palette[rng.randi_range(0, palette.size() - 1)], true)
	box(self, p + Vector3.UP * height, Vector3(width + 0.5, 0.34, width + 0.5), "353c51")
	box(self, p + Vector3.UP * (height + 0.7), Vector3(3, 1.4, 3), "444d64")
	for floor in range(1, int(height / 2.5)):
		for column in range(-2, 3):
			for side in range(4):
				var local := Vector3(column * 1.75, floor * 2.5, width / 2 + 0.027)
				var rotation := Basis(Vector3.UP, side * PI / 2.0)
				var transform_window := Transform3D(rotation, p + rotation * local)
				if rng.randf() < 0.30:
					window_transforms.append(transform_window)
				else:
					dark_window_transforms.append(transform_window)

func batch_windows(transforms: Array[Transform3D], color: String) -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.75, 1.05, 0.04)
	mesh.material = mat(color)
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = transforms.size()
	for i in transforms.size():
		batch.set_instance_transform(i, transforms[i])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = batch
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)

func build_park(center: Vector3) -> void:
	box(self, center + Vector3.UP * 0.1, Vector3(26, 0.14, 26), "334f4d")
	box(self, center + Vector3.UP * 0.18, Vector3(26, 0.03, 3), "a09387")
	box(self, center + Vector3.UP * 0.18, Vector3(3, 0.03, 26), "a09387")
	for x in [-9, -5, 5, 9]:
		for z in [-9, 9]:
			var p := center + Vector3(x, 0, z)
			box(self, p + Vector3.UP * 1.0, Vector3(0.55, 2, 0.55), "5c4949", true)
			var crown := MeshInstance3D.new()
			var mesh := SphereMesh.new()
			mesh.radius = 1.8
			mesh.height = 3.9
			mesh.radial_segments = 8
			mesh.rings = 5
			crown.mesh = mesh
			crown.material_override = mat("42685a")
			add_child(crown)
			crown.position = p + Vector3.UP * 3.1

func build_bridge() -> void:
	box(self, Vector3(166, 1, -47), Vector3(122, 0.8, 10), "494b60")
	for x in [125, 165, 205]:
		for z in [-52, -42]:
			box(self, Vector3(x, 8, z), Vector3(1.3, 16, 1.2), "77788c")
		box(self, Vector3(x, 14, -47), Vector3(1.2, 1.2, 10), "77788c")
	for z in [-52, -42]:
		for x in range(109, 222, 4):
			var height := 4 + 10 * pow(absf(fposmod(x - 125, 40.0) - 20.0) / 20.0, 2.0)
			box(self, Vector3(x, height / 2, z), Vector3(0.17, height, 0.17), "9299ab")
			box(self, Vector3(x, 2.1, z), Vector3(0.28, 0.22, 0.28), "ffd492")

func build_actors() -> void:
	player = CharacterBody3D.new()
	player.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	add_child(player)
	add_shape(player, Vector3(0.65, 1.7, 0.65), Vector3.UP * 0.85)
	box(player, Vector3(0, 0.92, 0), Vector3(0.66, 0.65, 0.43), "6effdf")
	box(player, Vector3(0, 1.43, 0), Vector3(0.36, 0.37, 0.35), "e0a689")
	for side in [-1, 1]:
		box(player, Vector3(side * 0.18, 0.36, 0), Vector3(0.24, 0.58, 0.31), "34394d")
	car = CharacterBody3D.new()
	car.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	add_child(car)
	add_shape(car, Vector3(1.84, 1.4, 3.62), Vector3.UP * 0.75)
	box(car, Vector3(0, 0.59, 0), Vector3(1.84, 0.65, 3.62), "e1ad38")
	box(car, Vector3(0, 1.02, 0.23), Vector3(1.6, 0.47, 1.7), "223c57")
	box(car, Vector3(0, 1.29, 0.25), Vector3(1.49, 0.13, 1.29), "e1ad38")
	for side in [-1, 1]:
		box(car, Vector3(side * 0.57, 0.62, -1.82), Vector3(0.42, 0.18, 0.08), "e0ecff")
		box(car, Vector3(side * 0.57, 0.62, 1.82), Vector3(0.42, 0.18, 0.08), "ff354c")
		for axle in [-1.1, 1.1]:
			var wheel := MeshInstance3D.new()
			var mesh := CylinderMesh.new()
			mesh.top_radius = 0.34
			mesh.bottom_radius = 0.34
			mesh.height = 0.28
			mesh.radial_segments = 12
			wheel.mesh = mesh
			wheel.material_override = mat("161b29")
			car.add_child(wheel)
			wheel.rotation.z = PI / 2
			wheel.position = Vector3(side * 0.9, 0.2, axle)
	beacon = Node3D.new()
	add_child(beacon)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 2.35
	torus.outer_radius = 2.65
	ring.mesh = torus
	ring.material_override = mat("6effdf")
	beacon.add_child(ring)
	ring.position.y = 0.13
	box(beacon, Vector3.UP * 1.5, Vector3(0.22, 3, 0.22), "6effdf")
	camera = Camera3D.new()
	add_child(camera)
	camera.current = true
	camera.fov = 59
	reset_run()
	camera.position = player.position + Vector3(0, 16, 17)
	camera.look_at(player.position)

func build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	layer.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card := PanelContainer.new()
	card.position = Vector2(26, 26)
	card.custom_minimum_size.x = 360
	card.add_theme_stylebox_override("panel", panel_style())
	root.add_child(card)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 5)
	card.add_child(stack)
	hud_label(stack, "MIDNIGHT BOROUGH", 28, "fff3e4")
	hud_label(stack, "NEW YORK   /   NIGHT DISPATCH", 13, "ffbf45")
	status = hud_label(stack, "", 19, "e4ebff")
	distance_label = hud_label(stack, "", 15, "6effdf")

	var radar := Panel.new()
	root.add_child(radar)
	radar.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	radar.offset_top = 26
	radar.offset_left = -182
	radar.offset_right = -26
	radar.offset_bottom = 182
	radar.add_theme_stylebox_override("panel", panel_style())
	map = Control.new()
	radar.add_child(map)
	map.position = Vector2(8, 8)
	map.size = Vector2(140, 140)
	for i in range(1, 10, 2):
		map_rect(Vector2(i * 14, 0), Vector2(3, 140), "45516d")
		map_rect(Vector2(0, i * 14), Vector2(140, 3), "45516d")
	map_destination = map_rect(Vector2.ZERO, Vector2(8, 8), "6effdf")
	map_marker = map_rect(Vector2.ZERO, Vector2(6, 6), "ffbf45")

	var controls := PanelContainer.new()
	root.add_child(controls)
	controls.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	controls.offset_left = 26
	controls.offset_right = -26
	controls.offset_top = -92
	controls.offset_bottom = -26
	controls.add_theme_stylebox_override("panel", panel_style())
	var footer := VBoxContainer.new()
	controls.add_child(footer)
	prompt = hud_label(footer, "", 17, "fff3e4")
	hud_label(footer, "WASD / ARROWS   Move or drive      E   Enter or exit cab      SPACE   Brake      R   Restart", 14, "aebcda")

func panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("101629ed")
	style.border_color = Color("3a4860")
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style

func hud_label(parent: Container, label_text: String, font_size: int, color: String) -> Label:
	var label := Label.new()
	label.text = label_text
	label.add_theme_color_override("font_color", Color(color))
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label

func map_rect(p: Vector2, dimensions: Vector2, color: String) -> ColorRect:
	var rect := ColorRect.new()
	rect.color = Color(color)
	map.add_child(rect)
	rect.position = p
	rect.size = dimensions
	return rect

func _physics_process(delta: float) -> void:
	if Input.is_action_just_pressed("reset"):
		reset_run()
	if Input.is_action_just_pressed("vehicle"):
		toggle_vehicle()
	if driving:
		drive(delta)
	else:
		var direction := Input.get_vector("west", "east", "north", "south")
		player.velocity = Vector3(direction.x, 0, direction.y) * 7.0
		if direction.length_squared() > 0.01:
			player.rotation.y = atan2(-direction.x, -direction.y)
		player.move_and_slide()
		bound_to_city(player)

	var focus := car.position if driving else player.position
	var target := PICKUP if mission == 1 else DROPOFF
	if driving and mission in [1, 2] and focus.distance_to(target) < 5.0:
		mission += 1
	beacon.visible = mission in [1, 2]
	beacon.position = PICKUP if mission == 1 else DROPOFF
	var wanted := Vector3(0, 21, 23) if driving else Vector3(0, 15, 16)
	var look_point := focus + Vector3.UP * 0.85
	var query := PhysicsRayQueryParameters3D.create(look_point, focus + wanted)
	query.exclude = [player.get_rid(), car.get_rid()]
	if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		wanted = Vector3(0, 19, 2)
	var next_position := camera.position.lerp(focus + wanted, 1.0 - exp(-6.5 * delta))
	query.to = next_position
	if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		next_position = focus + Vector3(0, 19, 2)
	camera.position = next_position
	camera.look_at(look_point)
	update_hud(focus)

func drive(delta: float) -> void:
	var throttle := Input.get_axis("south", "north")
	var steer := Input.get_axis("east", "west")
	var acceleration := 15.0 if throttle != 0.0 else 7.0
	var target_speed := throttle * (29.0 if throttle >= 0.0 else 10.0)
	if Input.is_action_pressed("brake"):
		target_speed = 0.0
		acceleration = 36.0
	speed = move_toward(speed, target_speed, acceleration * delta)
	car.rotation.y += steer * 1.9 * clampf(speed / 8.0, -1, 1) * delta
	var car_motion := -car.basis.z * speed
	var collision := car.move_and_collide(car_motion * delta)
	if collision:
		var slide := car_motion.slide(collision.get_normal()) * delta
		car.move_and_collide(slide * 0.6)
		speed *= 0.55
	bound_to_city(car)

func bound_to_city(actor: CharacterBody3D) -> void:
	actor.position.x = clampf(actor.position.x, -EDGE + 2, EDGE - 2)
	actor.position.z = clampf(actor.position.z, -EDGE + 2, EDGE - 2)

func toggle_vehicle() -> void:
	if driving:
		if absf(speed) > 1.5:
			return
		for side in [-1.0, 1.0]:
			var exit_position := setup_exit_position(side)
			if absf(exit_position.x) > EDGE - 2 or absf(exit_position.z) > EDGE - 2:
				continue
			var query := PhysicsShapeQueryParameters3D.new()
			var player_shape := player.get_child(0) as CollisionShape3D
			query.shape = player_shape.shape
			query.transform = Transform3D(Basis.IDENTITY, exit_position + player_shape.position)
			query.exclude = [player.get_rid()]
			if get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
				player.position = exit_position
				player.process_mode = Node.PROCESS_MODE_INHERIT
				player.show()
				driving = false
				speed = 0.0
				return
	elif player.position.distance_to(car.position) < 4.0:
		driving = true
		player.hide()
		player.process_mode = Node.PROCESS_MODE_DISABLED
		if mission == 0:
			mission = 1

func reset_run() -> void:
	mission = 0
	driving = false
	speed = 0.0
	player.position = Vector3(2.6, 0, 10)
	player.rotation.y = 0.0
	player.velocity = Vector3.ZERO
	player.process_mode = Node.PROCESS_MODE_INHERIT
	player.show()
	car.position = Vector3(0, 0, 10)
	car.rotation.y = 0.0

func map_position(p: Vector3) -> Vector2:
	return Vector2(p.x + EDGE, p.z + EDGE) / (2.0 * EDGE) * 140.0

func update_hud(focus: Vector3) -> void:
	var titles := ["Get in the cab", "Collect the parcel", "Deliver to Hudson Exchange", "Delivery complete"]
	status.text = titles[mission]
	var objective := car.position if mission == 0 else beacon.position
	distance_label.text = "%d m to destination" % roundi(focus.distance_to(objective)) if mission < 3 else "Dispatch closed"
	map_marker.position = map_position(focus) - map_marker.size / 2.0
	map_destination.position = map_position(objective) - map_destination.size / 2.0
	map_destination.visible = mission < 3
	if driving:
		prompt.text = "CAB   %02d km/h" % roundi(absf(speed) * 3.6)
		if mission == 3:
			prompt.text += "   ·   Free drive or press R to replay"
	elif focus.distance_to(car.position) < 4.0:
		prompt.text = "ON FOOT   ·   Press E to enter the cab"
	else:
		prompt.text = "ON FOOT   ·   Follow the map to the cab"
