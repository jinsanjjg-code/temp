extends Node3D
class_name TrafficCar

var role := "traffic"
var speed := 27.0
var lane := 2.65
var target_lane := 2.65
var paint := Color("#bd342d")
var brake_lights := false
var turn_signal := 0
var lane_timer := 0.0
var pass_until := -1.0
var aggression := 1.0
var siren_phase := 0.0
var body_root: Node3D

func _ready() -> void:
    _build_vehicle()

func _mat(color: Color, metallic: float = 0.0) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.metallic = metallic
    material.roughness = 0.43
    return material

func _box(parent: Node3D, size: Vector3, position: Vector3, color: Color, label: String = "Part") -> MeshInstance3D:
    var instance := MeshInstance3D.new()
    instance.name = label
    var mesh := BoxMesh.new()
    mesh.size = size
    instance.mesh = mesh
    instance.material_override = _mat(color)
    instance.position = position
    parent.add_child(instance)
    return instance

func _build_vehicle() -> void:
    body_root = Node3D.new()
    add_child(body_root)
    var car_color := Color("#e3e0d5") if role == "police" else paint
    _box(body_root, Vector3(1.88, 0.55, 4.05), Vector3(0, 0.62, 0), car_color, "Body")
    _box(body_root, Vector3(1.50, 0.48, 1.62), Vector3(0, 1.12, 0.06), Color("#253a4b"), "GlassCabin")
    _box(body_root, Vector3(1.53, 0.08, 1.24), Vector3(0, 1.39, 0.02), car_color, "Roof")
    for side in [-1.0, 1.0]:
        _box(body_root, Vector3(0.28, 0.15, 0.06), Vector3(side * 0.66, 0.84, -2.08), Color("#fff0bd"), "Headlight")
        _box(body_root, Vector3(0.25, 0.14, 0.06), Vector3(side * 0.68, 0.78, 2.08), Color("#c71d1e"), "TailLight")
        for z in [-1.35, 1.35]:
            var wheel := MeshInstance3D.new()
            var mesh := CylinderMesh.new()
            mesh.top_radius = 0.34
            mesh.bottom_radius = 0.34
            mesh.height = 0.24
            wheel.mesh = mesh
            wheel.material_override = _mat(Color("#17191c"))
            wheel.position = Vector3(side * 0.98, 0.36, z)
            wheel.rotation_degrees.z = 90
            body_root.add_child(wheel)
    if role == "police":
        _box(body_root, Vector3(0.84, 0.10, 0.26), Vector3(0, 1.68, 0), Color("#11151a"), "LightbarBase")
        _box(body_root, Vector3(0.34, 0.12, 0.25), Vector3(-0.22, 1.76, 0), Color("#e02024"), "RedSiren")
        _box(body_root, Vector3(0.34, 0.12, 0.25), Vector3(0.22, 1.76, 0), Color("#2468ed"), "BlueSiren")

func update_ai(delta: float, player_z: float, player_x: float, traffic: Array[TrafficCar], rival: Node3D = null, player_speed: float = 0.0) -> void:
    lane_timer = max(0.0, lane_timer - delta)
    brake_lights = false
    var blocker: Node3D = null
    var nearest := 78.0
    for other in traffic:
        if other == self or not is_instance_valid(other):
            continue
        if other.speed <= 0.0 or abs(other.lane - lane) > 1.15:
            continue
        var gap := global_position.z - other.global_position.z
        if gap > 4.0 and gap < nearest:
            nearest = gap
            blocker = other
    if blocker != null:
        brake_lights = true
        if lane_timer <= 0.0:
            var passing_lane := -2.65 if lane > 0.0 else 2.65
            if _lane_is_clear(passing_lane, traffic, player_z, player_x, rival):
                target_lane = passing_lane
                pass_until = blocker.global_position.z - 18.0
                lane_timer = 3.5
                turn_signal = -1 if passing_lane < lane else 1
            else:
                speed = max(17.0, speed - delta * 5.0)
    elif lane_timer <= 0.0 and abs(lane - 2.65) > 0.4 and global_position.z < pass_until:
        target_lane = 2.65
        turn_signal = 0
        lane_timer = 2.8
    lane = move_toward(lane, target_lane, delta * 1.25)
    if role == "rival":
        var gap_to_player: float = player_z - global_position.z
        var desired: float = 45.0 + clampf(-gap_to_player * 0.035, -4.0, 9.0)
        if blocker != null and not _lane_is_clear(target_lane, traffic, player_z, player_x, rival):
            desired -= 5.0
        speed = move_toward(speed, clamp(desired, 34.0, 57.0), delta * 4.0)
    elif role == "police":
        speed = move_toward(speed, player_speed + 8.0, delta * 2.2)
        if abs(player_z - global_position.z) < 90.0:
            target_lane = clamp(player_x, -3.1, 3.1)
    global_position.x = lane
    global_position.z -= speed * delta
    if role == "police":
        siren_phase += delta * 10.0
        for child in body_root.get_children():
            if child.name == "RedSiren":
                (child as MeshInstance3D).visible = sin(siren_phase) > 0.0
            elif child.name == "BlueSiren":
                (child as MeshInstance3D).visible = sin(siren_phase) <= 0.0

func _lane_is_clear(candidate: float, traffic: Array[TrafficCar], player_z: float, player_x: float, rival: Node3D) -> bool:
    if abs(player_z - global_position.z) < 65.0 and abs(player_x - candidate) < 1.35:
        return false
    for other in traffic:
        if other == self or not is_instance_valid(other):
            continue
        if abs(other.global_position.z - global_position.z) < 48.0 and abs(other.lane - candidate) < 1.3:
            return false
    if rival != null and rival != self and is_instance_valid(rival):
        if abs(rival.global_position.z - global_position.z) < 48.0 and abs(rival.global_position.x - candidate) < 1.3:
            return false
    return true
