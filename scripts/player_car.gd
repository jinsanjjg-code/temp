extends CharacterBody3D
class_name PlayerCar

const MASS := 1450.0
const MAX_SPEED := 82.0
const WHEELBASE := 2.62
const FRONT_AXLE := 1.10
const REAR_AXLE := WHEELBASE - FRONT_AXLE
const YAW_INERTIA := 2360.0

var speed_mps := 0.0
var lateral_speed := 0.0
var heading := 0.0
var yaw_rate := 0.0
var engine_rpm := 900.0
var fuel := 32.0
var damage := 0.0
var gear := 1
var steering_angle := 0.0
var skidding := false
var automatic := true
var handbrake := false
var throttle_input := 0.0
var brake_input := 0.0
var steer_input := 0.0
var grip_multiplier := 1.0
var chase_view := false

var cockpit_camera: Camera3D
var chase_camera: Camera3D
var model_root: Node3D
var bonnet: MeshInstance3D
var steering_wheel: MeshInstance3D
var wheel_nodes: Array[MeshInstance3D] = []

func _ready() -> void:
    name = "PlayerCar"
    _build_collision()
    _build_car_model()
    _build_cameras()
    set_chase_view(false)

func _build_collision() -> void:
    var shape_node := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = Vector3(1.85, 1.05, 4.2)
    shape_node.shape = shape
    shape_node.position.y = 0.58
    add_child(shape_node)

func _material(color: Color, metallic: float = 0.0, roughness: float = 0.48) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.metallic = metallic
    material.roughness = roughness
    return material

func _add_box(parent: Node3D, label: String, size: Vector3, pos: Vector3, color: Color, metallic: float = 0.0) -> MeshInstance3D:
    var mesh := BoxMesh.new()
    mesh.size = size
    var instance := MeshInstance3D.new()
    instance.name = label
    instance.mesh = mesh
    instance.material_override = _material(color, metallic)
    instance.position = pos
    parent.add_child(instance)
    return instance

func _build_car_model() -> void:
    model_root = Node3D.new()
    model_root.name = "FerriteGT_Body"
    add_child(model_root)
    var red := Color("#bd2028")
    var dark := Color("#171b20")
    var glass := Color("#263e50")
    var chrome := Color("#aeb6b9")
    _add_box(model_root, "LowerChassis", Vector3(1.9, 0.42, 4.25), Vector3(0, 0.58, 0), red)
    _add_box(model_root, "FrontHood", Vector3(1.72, 0.20, 1.40), Vector3(0, 0.83, -1.35), red)
    _add_box(model_root, "RearDeck", Vector3(1.78, 0.22, 0.72), Vector3(0, 0.83, 1.55), red)
    _add_box(model_root, "CabinGlass", Vector3(1.43, 0.46, 1.55), Vector3(0, 1.08, 0.08), glass)
    _add_box(model_root, "Roof", Vector3(1.48, 0.10, 1.12), Vector3(0, 1.36, 0.10), red)
    _add_box(model_root, "FrontBumper", Vector3(1.88, 0.20, 0.16), Vector3(0, 0.42, -2.18), chrome, 0.55)
    _add_box(model_root, "RearBumper", Vector3(1.88, 0.20, 0.16), Vector3(0, 0.42, 2.18), chrome, 0.55)
    _add_box(model_root, "FrontGrille", Vector3(0.66, 0.16, 0.035), Vector3(0, 0.61, -2.27), dark)
    _add_box(model_root, "Spoiler", Vector3(1.25, 0.08, 0.20), Vector3(0, 1.22, 1.92), dark)
    for side in [-1.0, 1.0]:
        _add_box(model_root, "Headlight", Vector3(0.34, 0.15, 0.06), Vector3(side * 0.64, 0.80, -2.22), Color("#fff0be"), 0.1)
        _add_box(model_root, "TailLight", Vector3(0.34, 0.15, 0.06), Vector3(side * 0.64, 0.78, 2.22), Color("#a90f15"), 0.1)
        _add_box(model_root, "SideWindow", Vector3(0.035, 0.30, 0.88), Vector3(side * 0.73, 1.09, 0.10), glass)
        _add_box(model_root, "Mirror", Vector3(0.18, 0.12, 0.18), Vector3(side * 0.98, 1.02, -0.63), red)
        for axle_z in [-1.40, 1.40]:
            var tire := MeshInstance3D.new()
            var tire_mesh := CylinderMesh.new()
            tire_mesh.top_radius = 0.36
            tire_mesh.bottom_radius = 0.36
            tire_mesh.height = 0.25
            tire.mesh = tire_mesh
            tire.material_override = _material(dark)
            tire.position = Vector3(side * 0.99, 0.38, axle_z)
            tire.rotation_degrees.z = 90
            model_root.add_child(tire)
            wheel_nodes.append(tire)
            var hub := MeshInstance3D.new()
            var hub_mesh := CylinderMesh.new()
            hub_mesh.top_radius = 0.18
            hub_mesh.bottom_radius = 0.18
            hub_mesh.height = 0.27
            hub.mesh = hub_mesh
            hub.material_override = _material(chrome, 0.75, 0.24)
            hub.position = tire.position
            hub.rotation_degrees.z = 90
            model_root.add_child(hub)
    bonnet = _add_box(self, "CockpitBonnet", Vector3(1.64, 0.13, 1.25), Vector3(0, 0.66, -2.2), red)
    _add_box(self, "CockpitDash", Vector3(1.78, 0.22, 0.42), Vector3(0, 0.91, 0.32), dark)
    _add_box(self, "DashTop", Vector3(1.74, 0.08, 0.46), Vector3(0, 1.06, 0.29), Color("#30363d"))
    var wheel := MeshInstance3D.new()
    var torus := TorusMesh.new()
    torus.inner_radius = 0.215
    torus.outer_radius = 0.255
    wheel.mesh = torus
    wheel.material_override = _material(dark)
    wheel.position = Vector3(0.0, 1.06, 0.18)
    wheel.rotation_degrees.x = 90
    add_child(wheel)
    steering_wheel = wheel
    var wheel_hub := MeshInstance3D.new()
    var hub_mesh := CylinderMesh.new()
    hub_mesh.top_radius = 0.055
    hub_mesh.bottom_radius = 0.055
    hub_mesh.height = 0.07
    wheel_hub.mesh = hub_mesh
    wheel_hub.material_override = _material(Color("#858d91"), 0.65, 0.28)
    wheel_hub.position = wheel.position
    wheel_hub.rotation_degrees.x = 90
    add_child(wheel_hub)
    for spoke_angle in [0.0, 120.0, 240.0]:
        var spoke_radians: float = deg_to_rad(spoke_angle)
        var spoke := _add_box(self, "SteeringWheelSpoke", Vector3(0.035, 0.21, 0.035), wheel.position, dark)
        spoke.position = wheel.position + Vector3(-sin(spoke_radians) * 0.095, cos(spoke_radians) * 0.095, 0.0)
        spoke.rotation_degrees.z = spoke_angle
    for side in [-1.0, 1.0]:
        _add_box(self, "A_Pillar", Vector3(0.09, 0.95, 0.10), Vector3(side * 0.94, 1.82, 0.78), dark)

func _build_cameras() -> void:
    cockpit_camera = Camera3D.new()
    cockpit_camera.name = "CockpitCamera"
    cockpit_camera.position = Vector3(0.0, 1.46, 1.22)
    cockpit_camera.rotation_degrees = Vector3(-7.0, 0.0, 0.0)
    cockpit_camera.fov = 76.0
    cockpit_camera.near = 0.08
    add_child(cockpit_camera)
    chase_camera = Camera3D.new()
    chase_camera.name = "ChaseCamera"
    chase_camera.position = Vector3(0.0, 3.8, 8.8)
    chase_camera.rotation_degrees = Vector3(-22.0, 0.0, 0.0)
    chase_camera.fov = 62.0
    add_child(chase_camera)

func set_chase_view(enabled: bool) -> void:
    chase_view = enabled
    cockpit_camera.current = not enabled
    chase_camera.current = enabled
    model_root.visible = enabled

func _physics_process(delta: float) -> void:
    _read_input()
    var surface: float = grip_multiplier * (0.55 if absf(global_position.x) > 5.7 else 1.0)
    var speed_ratio: float = clampf(speed_mps / 65.0, 0.0, 1.0)
    var ratios: Array[float] = [0.0, 3.25, 2.18, 1.52, 1.16, 0.88]
    var wheel_rpm: float = speed_mps / 0.335 * ratios[gear] * 3.78 * 60.0 / TAU
    var clutch_rpm: float = 900.0 + throttle_input * 3200.0 * clampf(1.0 - speed_mps / 7.0, 0.0, 1.0)
    engine_rpm = clamp(max(900.0, max(wheel_rpm, clutch_rpm)), 900.0, 7600.0)
    if automatic:
        if gear < 5 and engine_rpm > 6650.0:
            shift_gear(gear + 1)
        elif gear > 1 and engine_rpm < 2350.0 and speed_mps > 7.0:
            shift_gear(gear - 1)
    var torque: float = clampf(248.0 - 0.0000052 * pow(engine_rpm - 3900.0, 2.0), 105.0, 250.0)
    torque *= 1.0 - damage * 0.0042
    var drive_force: float = torque * throttle_input * ratios[gear] * 3.78 * 0.88 / 0.335
    if speed_mps > 1.0 and throttle_input < 0.02:
        drive_force -= 42.0
    var drag: float = 0.72 * speed_mps * speed_mps
    var rolling: float = 1450.0 * 9.80665 * 0.014 if speed_mps > 0.12 else 0.0
    if abs(global_position.x) > 5.7:
        rolling += 620.0 + 90.0 * speed_mps
    var brake_force: float = brake_input * 18500.0
    if handbrake:
        brake_force = max(brake_force, 14500.0)
    var acceleration: float = (drive_force - brake_force - drag - rolling) / MASS
    speed_mps = clamp(speed_mps + acceleration * delta, 0.0, MAX_SPEED * (1.0 - damage * 0.0018))

    var steer_limit: float = 0.52 / (1.0 + speed_mps * 0.016)
    steering_angle = steer_input * steer_limit * (1.0 - damage * 0.002)
    var desired_lateral: float = steering_angle * speed_mps * 1.45
    var cornering: float = 7.5 * surface * (0.58 if handbrake else 1.0)
    lateral_speed = move_toward(lateral_speed, desired_lateral, cornering * delta)
    lateral_speed *= exp(-0.22 * delta if handbrake else -0.12 * delta)
    lateral_speed = clamp(lateral_speed, -17.0, 17.0)
    velocity = Vector3(lateral_speed, 0.0, -speed_mps)
    move_and_slide()
    heading = lerp_angle(heading, -steer_input * min(0.28, speed_ratio * 0.25), delta * 2.7)
    rotation.y = lerp_angle(rotation.y, heading, delta * 4.0)
    steering_wheel.rotation.z = -steer_input * 0.55
    for tire in wheel_nodes:
        tire.rotate_x(speed_mps * delta / 0.36)
    fuel = max(0.0, fuel - delta * (0.008 + throttle_input * (0.040 + speed_mps * 0.0012)))
    skidding = speed_mps > 8.0 and (abs(lateral_speed) > 3.2 or handbrake and speed_mps > 10.0)
    if fuel <= 0.0:
        speed_mps = move_toward(speed_mps, 0.0, 2.0 * delta)

func _read_input() -> void:
    throttle_input = 1.0 if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W) else 0.0
    brake_input = 1.0 if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S) else 0.0
    steer_input = float(Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_LEFT))
    handbrake = Input.is_key_pressed(KEY_SPACE)

func shift_gear(target: int) -> void:
    if target >= 1 and target <= 5:
        gear = target

func apply_damage(amount: float) -> void:
    damage = clamp(damage + amount, 0.0, 100.0)
    if damage >= 18.0 and model_root.get_node_or_null("DamageScuff") == null:
        _add_box(model_root, "DamageScuff", Vector3(0.42, 0.045, 0.34), Vector3(0.58, 0.91, -1.48), Color("#514b46"))
    if damage >= 42.0 and model_root.get_node_or_null("BentBumper") == null:
        _add_box(model_root, "BentBumper", Vector3(0.72, 0.08, 0.10), Vector3(-0.48, 0.48, -2.25), Color("#56595b"))
    if damage >= 68.0:
        var lamp := model_root.get_node_or_null("Headlight") as MeshInstance3D
        if lamp != null:
            lamp.visible = false

func repair(amount: float) -> void:
    damage = max(0.0, damage - amount)

func refuel(amount: float) -> void:
    fuel = clamp(fuel + amount, 0.0, 32.0)

func set_surface_grip(value: float) -> void:
    grip_multiplier = clamp(value, 0.28, 1.1)

func get_speed_mph() -> int:
    return roundi(speed_mps * 2.236936)
