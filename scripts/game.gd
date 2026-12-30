extends Node3D

const PlayerCarScript = preload("res://scripts/player_car.gd")
const TrafficCarScript = preload("res://scripts/traffic_car.gd")
const RaceHudScript = preload("res://scripts/hud.gd")

const RACE_LENGTH := 24000.0
const SERVICE_INTERVAL := 8000.0

var player: PlayerCar
var hud: RaceHud
var directional_light: DirectionalLight3D
var world_environment: WorldEnvironment
var rain_particles: GPUParticles3D
var road_segments: Array[Node3D] = []
var scenery_nodes: Array[Node3D] = []
var sky_material: ProceduralSkyMaterial
var traffic: Array[TrafficCar] = []
var hazards: Array[Dictionary] = []
var service_stops: Array[Node3D] = []
var rival: TrafficCar
var police: TrafficCar
var race_time := 0.0
var world_clock := 0.38
var speeding_timer := 0.0
var police_lost_timer := 0.0
var day_cycle_enabled := true
var weather_index := 0
var route_index := 0
var lives := 3
var race_state := "title"
var notice := ""
var notice_timer := 0.0
var service_active := false
var service_distance := SERVICE_INTERVAL
var next_service_distance := SERVICE_INTERVAL
var rng := RandomNumberGenerator.new()
var rain_material: ParticleProcessMaterial

const WEATHER_NAMES := ["CLEAR", "OVERCAST", "RAIN", "DUSK", "NIGHT"]
const ROUTE_NAMES := ["MOUNTAIN", "DESERT", "FOREST"]

func _ready() -> void:
    rng.randomize()
    _setup_environment()
    _build_road()
    _build_landscape()
    _build_service_stops()
    _build_player()
    _spawn_rival()
    _spawn_traffic()
    _spawn_hazards()
    _build_rain()
    _build_hud()
    _apply_weather()
    set_notice("PRESS ENTER TO START")

func _setup_environment() -> void:
    world_environment = WorldEnvironment.new()
    var environment := Environment.new()
    environment.background_mode = Environment.BG_SKY
    var sky := Sky.new()
    sky_material = ProceduralSkyMaterial.new()
    sky_material.sky_top_color = Color("#32668e")
    sky_material.sky_horizon_color = Color("#a6c7d9")
    sky_material.ground_bottom_color = Color("#202a31")
    sky_material.ground_horizon_color = Color("#65777b")
    sky.sky_material = sky_material
    environment.sky = sky
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
    environment.ambient_light_energy = 0.65
    environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    environment.fog_enabled = true
    environment.fog_light_color = Color("#9bbacb")
    environment.fog_density = 0.0018
    environment.adjustment_enabled = true
    environment.adjustment_brightness = 1.0
    world_environment.environment = environment
    add_child(world_environment)

    directional_light = DirectionalLight3D.new()
    directional_light.name = "SunMoon"
    directional_light.rotation_degrees = Vector3(-42, -28, 0)
    directional_light.light_energy = 1.2
    directional_light.shadow_enabled = true
    directional_light.directional_shadow_max_distance = 180.0
    directional_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
    add_child(directional_light)

func _make_material(color: Color, roughness: float = 0.78, metallic: float = 0.0) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = roughness
    material.metallic = metallic
    return material

func _add_box(parent: Node3D, size: Vector3, position: Vector3, color: Color, label: String = "Mesh") -> MeshInstance3D:
    var instance := MeshInstance3D.new()
    instance.name = label
    var box := BoxMesh.new()
    box.size = size
    instance.mesh = box
    instance.material_override = _make_material(color)
    instance.position = position
    parent.add_child(instance)
    return instance

func _build_road() -> void:
    for i in range(18):
        var segment := Node3D.new()
        segment.name = "RoadSegment_%02d" % i
        segment.position.z = -float(i) * 72.0
        add_child(segment)
        road_segments.append(segment)
        _add_box(segment, Vector3(11.5, 0.22, 72.0), Vector3(0, -0.14, -36), Color("#34383d"), "Asphalt")
        _add_box(segment, Vector3(3.3, 0.10, 72.0), Vector3(-7.4, -0.20, -36), Color("#77715f"), "LeftShoulder")
        _add_box(segment, Vector3(3.3, 0.10, 72.0), Vector3(7.4, -0.20, -36), Color("#77715f"), "RightShoulder")
        _add_box(segment, Vector3(0.16, 0.035, 72.0), Vector3(-5.25, -0.015, -36), Color("#e4dfcf"), "LeftEdge")
        _add_box(segment, Vector3(0.16, 0.035, 72.0), Vector3(5.25, -0.015, -36), Color("#e4dfcf"), "RightEdge")
        _add_box(segment, Vector3(0.13, 0.035, 72.0), Vector3(-0.14, -0.01, -36), Color("#f0c443"), "CenterLineA")
        _add_box(segment, Vector3(0.13, 0.035, 72.0), Vector3(0.14, -0.01, -36), Color("#f0c443"), "CenterLineB")
        for z in range(5, 72, 12):
            _add_box(segment, Vector3(0.13, 0.035, 4.2), Vector3(2.7, -0.005, -float(z)), Color("#e8e4d7"), "LaneDash")
        for side in [-1.0, 1.0]:
            _add_box(segment, Vector3(0.18, 0.82, 72.0), Vector3(side * 8.4, 0.36, -36), Color("#929da2"), "Guardrail")
            for z in range(0, 72, 12):
                _add_box(segment, Vector3(0.22, 0.72, 0.22), Vector3(side * 8.4, 0.18, -float(z)), Color("#737e85"), "GuardrailPost")

func _build_landscape() -> void:
    var origin_z := player.global_position.z if player != null else 0.0
    for i in range(38):
        var z := origin_z - 95.0 - float(i) * 31.0
        for side in [-1.0, 1.0]:
            var x: float = float(side) * (14.0 + rng.randf_range(0.0, 10.0))
            _add_scenery_prop(x, z + rng.randf_range(-8.0, 8.0), i * 7 + int(side * 3))

func _add_scenery_prop(x: float, z: float, seed: int) -> void:
    var prop := Node3D.new()
    prop.name = "SceneryProp"
    prop.position = Vector3(x, 0, z)
    add_child(prop)
    scenery_nodes.append(prop)
    if route_index == 1:
        _add_box(prop, Vector3(2.2, 7.0, 2.0), Vector3(0, 3.5, 0), Color("#b8784d"), "MesaRock")
        _add_box(prop, Vector3(3.2, 0.4, 2.8), Vector3(0, 7.0, 0), Color("#d59a65"), "MesaCap")
        if seed % 3 == 0:
            _add_box(prop, Vector3(0.65, 2.3, 0.65), Vector3(2.0, 1.15, 0), Color("#397c4c"), "Cactus")
    elif route_index == 2:
        _add_tree(prop, seed)
    else:
        _add_box(prop, Vector3(3.8, 3.8, 3.8), Vector3(0, 1.9, 0), Color("#79664f"), "Rock")
        if seed % 2 == 0:
            _add_tree(prop, seed)

func _add_tree(parent: Node3D, seed: int) -> void:
    _add_box(parent, Vector3(0.42, 2.0, 0.42), Vector3(0, 1.0, 0), Color("#65432e"), "Trunk")
    for level in range(3):
        var cone := MeshInstance3D.new()
        var mesh := CylinderMesh.new()
        mesh.top_radius = 0.0
        mesh.bottom_radius = 1.9 - level * 0.45
        mesh.height = 2.9
        cone.mesh = mesh
        cone.material_override = _make_material(Color("#1f6a43") if level % 2 == 0 else Color("#2a8050"))
        cone.position = Vector3(0, 2.0 + level * 1.55, 0)
        parent.add_child(cone)

func _build_player() -> void:
    player = PlayerCarScript.new()
    player.name = "PlayerCar"
    add_child(player)
    player.global_position = Vector3(2.65, 0.0, -3.0)

func _spawn_rival() -> void:
    rival = TrafficCarScript.new()
    rival.role = "rival"
    rival.paint = Color("#e4e0d3")
    rival.speed = 44.0
    rival.lane = -2.65
    rival.target_lane = -2.65
    rival.global_position = Vector3(-2.65, 0.0, -155.0)
    add_child(rival)

func _spawn_traffic() -> void:
    for i in range(12):
        _create_traffic(-250.0 - float(i) * 138.0)

func _create_traffic(z: float) -> void:
    var car: TrafficCar = TrafficCarScript.new()
    car.role = "traffic"
    car.paint = [Color("#b72e2d"), Color("#2d5c91"), Color("#e2d9c5"), Color("#34744c"), Color("#aaa9a4")][rng.randi_range(0, 4)]
    car.lane = 2.65 if rng.randf() > 0.5 else -2.65
    car.target_lane = car.lane
    car.speed = rng.randf_range(21.0, 34.0)
    if rng.randf() < 0.22:
        car.speed = -rng.randf_range(23.0, 37.0)
    car.global_position = Vector3(car.lane, 0.0, z)
    add_child(car)
    traffic.append(car)

func _spawn_hazards() -> void:
    var kinds := ["debris", "tire", "oil", "cone", "gravel"]
    for i in range(34):
        var kind: String = kinds[i % kinds.size()]
        var lane := -2.65 if i % 2 == 0 else 2.65
        var z := -390.0 - float(i) * 710.0 - rng.randf_range(0, 90)
        var node := Node3D.new()
        node.name = "Hazard_" + kind
        node.position = Vector3(lane, 0.0, z)
        add_child(node)
        match kind:
            "oil":
                var oil := _add_box(node, Vector3(2.6, 0.035, 2.2), Vector3(0, 0.02, 0), Color("#171a1e"), "OilSlick")
                var oil_material := oil.material_override as StandardMaterial3D
                oil_material.roughness = 0.18
                oil_material.metallic = 0.25
            "tire":
                var tire := MeshInstance3D.new()
                var mesh := TorusMesh.new()
                mesh.inner_radius = 0.26
                mesh.outer_radius = 0.48
                tire.mesh = mesh
                tire.material_override = _make_material(Color("#17191c"))
                tire.position.y = 0.48
                node.add_child(tire)
            "cone":
                var cone := MeshInstance3D.new()
                var mesh := CylinderMesh.new()
                mesh.top_radius = 0.02
                mesh.bottom_radius = 0.25
                mesh.height = 0.62
                cone.mesh = mesh
                cone.material_override = _make_material(Color("#ed682f"))
                cone.position.y = 0.31
                node.add_child(cone)
            "gravel":
                for j in range(9):
                    _add_box(node, Vector3(0.15, 0.12, 0.19), Vector3(rng.randf_range(-0.65, 0.65), 0.08, rng.randf_range(-0.8, 0.8)), Color("#887d6d"), "Gravel")
            _:
                _add_box(node, Vector3(0.7, 0.34, 0.85), Vector3(0, 0.17, 0), Color("#66635d"), "Debris")
        hazards.append({"node": node, "kind": kind, "hit": false})

func _build_service_stops() -> void:
    for distance in [8000.0, 16000.0]:
        var station := Node3D.new()
        station.name = "ServiceStation"
        station.position = Vector3(11.5, 0.0, -distance)
        add_child(station)
        _add_box(station, Vector3(14, 0.12, 34), Vector3(0, 0.04, 0), Color("#676c6b"), "ServiceApron")
        _add_box(station, Vector3(10, 0.55, 8), Vector3(0, 3.0, -7), Color("#ded3b2"), "Canopy")
        _add_box(station, Vector3(10, 0.18, 0.3), Vector3(0, 2.68, -7), Color("#c72f28"), "CanopyStripe")
        for i in range(3):
            _add_box(station, Vector3(0.42, 1.65, 0.42), Vector3(-3.0 + i * 3.0, 0.82, 1.0), Color("#d6382c"), "FuelPump")
            _add_box(station, Vector3(0.34, 0.18, 0.28), Vector3(-3.0 + i * 3.0, 1.68, 1.0), Color("#f0e2bd"), "FuelDisplay")
        service_stops.append(station)

func _build_rain() -> void:
    rain_particles = GPUParticles3D.new()
    rain_particles.name = "RainParticles"
    rain_particles.amount = 550
    rain_particles.lifetime = 1.35
    rain_particles.emitting = false
    rain_particles.position = Vector3(0, 7, -24)
    var process := ParticleProcessMaterial.new()
    process.direction = Vector3(-0.08, -1.0, -0.12)
    process.initial_velocity_min = 18.0
    process.initial_velocity_max = 26.0
    process.gravity = Vector3(0, -4.0, 0)
    process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
    process.emission_box_extents = Vector3(18, 7, 42)
    rain_particles.process_material = process
    var drop := BoxMesh.new()
    drop.size = Vector3(0.025, 0.42, 0.025)
    rain_particles.draw_pass_1 = drop
    var drop_material := _make_material(Color("#b4c9d8"))
    drop_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    rain_particles.material_override = drop_material
    add_child(rain_particles)

func _build_hud() -> void:
    hud = RaceHudScript.new()
    add_child(hud)
    hud.setup(self)

func _process(delta: float) -> void:
    notice_timer = max(0.0, notice_timer - delta)
    if day_cycle_enabled:
        world_clock = fposmod(world_clock + delta / 720.0, 1.0)
    _update_lighting()
    _update_camera_and_world()
    if hud != null:
        hud.update_hud()

func _physics_process(delta: float) -> void:
    if race_state != "racing":
        return
    race_time += delta
    if service_active:
        _update_service(delta)
        return
    var wet_grip := 0.72 if weather_index == 2 else 0.92 if weather_index == 1 else 1.0
    player.set_surface_grip(wet_grip)
    _update_traffic(delta)
    if race_state != "racing":
        return
    _update_rival(delta)
    if race_state != "racing":
        return
    _update_police(delta)
    if race_state != "racing":
        return
    _update_hazards()
    _update_guardrail_damage(delta)
    _check_finish()

func _update_traffic(delta: float) -> void:
    for car in traffic:
        if not is_instance_valid(car):
            continue
        car.update_ai(delta, player.global_position.z, player.global_position.x, traffic, rival, player.speed_mps)
        var dz: float = absf(player.global_position.z - car.global_position.z)
        if dz < 3.8 and abs(player.global_position.x - car.global_position.x) < 1.65:
            _crash("TRAFFIC COLLISION", 24.0)
            return
        if player.global_position.z - car.global_position.z < -85.0:
            car.global_position.z = player.global_position.z - rng.randf_range(430.0, 850.0)
            car.lane = -2.65 if rng.randf() > 0.5 else 2.65
            car.target_lane = car.lane
            car.speed = rng.randf_range(22.0, 34.0)

func _update_rival(delta: float) -> void:
    if not is_instance_valid(rival):
        return
    rival.update_ai(delta, player.global_position.z, player.global_position.x, traffic, null, player.speed_mps)
    if abs(player.global_position.z - rival.global_position.z) < 4.2 and abs(player.global_position.x - rival.global_position.x) < 1.65:
        _crash("RIVAL CONTACT", 28.0)
        return
    if -rival.global_position.z >= RACE_LENGTH and -player.global_position.z < RACE_LENGTH:
        _finish_race(false)

func _update_police(delta: float) -> void:
    if player.speed_mps > 43.0:
        speeding_timer += delta
    else:
        speeding_timer = max(0.0, speeding_timer - delta * 1.8)
    if police == null and speeding_timer > 5.0:
        police = TrafficCarScript.new()
        police.role = "police"
        police.paint = Color("#e8e9e6")
        police.lane = -2.65
        police.target_lane = -2.65
        police.speed = player.speed_mps + 5.0
        police.global_position = Vector3(-2.65, 0.0, player.global_position.z + 145.0)
        add_child(police)
        set_notice("POLICE PURSUIT - SLOW DOWN")
    if police != null and is_instance_valid(police):
        police.update_ai(delta, player.global_position.z, player.global_position.x, traffic, rival, player.speed_mps)
        if abs(player.global_position.z - police.global_position.z) < 4.5 and abs(player.global_position.x - police.global_position.x) < 1.8:
            _crash("POLICE INTERCEPT", 35.0)
            return
        if player.speed_mps < 30.0:
            police_lost_timer += delta
            if police_lost_timer > 8.0:
                police.queue_free()
                police = null
                speeding_timer = 0.0
                police_lost_timer = 0.0
                set_notice("POLICE PURSUIT ENDED")
        else:
            police_lost_timer = 0.0

func _update_hazards() -> void:
    for hazard in hazards:
        if hazard.hit:
            continue
        var node: Node3D = hazard.node
        if abs(player.global_position.z - node.global_position.z) < 2.5 and abs(player.global_position.x - node.global_position.x) < 1.3:
            hazard.hit = true
            var kind: String = hazard.kind
            match kind:
                "oil":
                    player.lateral_speed += signf(player.global_position.x - node.global_position.x + 0.01) * 2.7
                    set_notice("OIL SLICK - TRACTION LOST")
                "tire":
                    player.lateral_speed += 1.3
                    player.apply_damage(9.0)
                    set_notice("ROAD TIRE IMPACT")
                "cone":
                    player.apply_damage(3.0)
                    set_notice("CONE STRIKE")
                "gravel":
                    player.lateral_speed += -0.7 if player.global_position.x > 0 else 0.7
                    set_notice("GRAVEL - REDUCED GRIP")
                _:
                    player.apply_damage(14.0)
                    set_notice("ROAD DEBRIS IMPACT")
            if kind in ["debris", "tire"] and player.speed_mps > 33.0:
                _crash("HARD ROAD IMPACT", 0.0)
                return
            node.visible = false

func _update_guardrail_damage(delta: float) -> void:
    if abs(player.global_position.x) > 7.0 and player.speed_mps > 12.0:
        player.apply_damage(delta * clamp((player.speed_mps - 10.0) * 0.12, 0.5, 5.0))
        player.lateral_speed *= -0.18
        if abs(player.global_position.x) > 8.2:
            _crash("GUARDRAIL IMPACT", 0.0)

func _update_service(delta: float) -> void:
    if not Input.is_key_pressed(KEY_E) or not near_service_bay():
        service_active = false
        set_notice("SERVICE PAUSED")
        return
    player.speed_mps = move_toward(player.speed_mps, 0.0, 14.0 * delta)
    player.refuel(8.5 * delta)
    player.repair(6.5 * delta)
    if player.fuel >= 31.99 and player.damage <= 0.01:
        player.fuel = 32.0
        player.damage = 0.0
        service_active = false
        service_distance += SERVICE_INTERVAL
        set_notice("SERVICE COMPLETE")

func near_service_bay() -> bool:
    if player == null:
        return false
    var relative: float = absf((-player.global_position.z) - service_distance)
    return relative < 32.0 and player.global_position.x > 5.8 and player.global_position.x < 9.2 and player.speed_mps < 2.8

func _try_service() -> void:
    if near_service_bay():
        service_active = true
        set_notice("HOLD E - REFUELLING / REPAIR")
    else:
        set_notice("PULL INTO SERVICE BAY AND STOP")

func _crash(cause: String, damage_amount: float) -> void:
    if race_state != "racing":
        return
    player.apply_damage(damage_amount)
    lives -= 1
    player.speed_mps = 0.0
    player.lateral_speed = 0.0
    player.heading = 0.0
    player.velocity = Vector3.ZERO
    race_state = "crashed"
    set_notice("%s - DAMAGE %d%%" % [cause, roundi(player.damage)])
    await get_tree().create_timer(1.8).timeout
    if lives > 0:
        race_state = "racing"
        player.global_position.x = clamp(player.global_position.x, -3.0, 3.0)
        player.speed_mps = 0.0
        set_notice("BACK IN RACE")
    else:
        _finish_race(false)

func _finish_race(won: bool) -> void:
    race_state = "finished"
    if hud != null:
        hud.show_result("YOU WIN" if won else "RACE OVER", "DISTANCE %.2f KM   TIME %.1f S" % [-player.global_position.z / 1000.0, race_time])
    set_notice("FINISH")

func _check_finish() -> void:
    if -player.global_position.z >= RACE_LENGTH:
        _finish_race(true)
    elif player.fuel <= 0.0 and player.speed_mps < 0.5:
        _crash("OUT OF FUEL", 0.0)

func _update_camera_and_world() -> void:
    if player == null:
        return
    var player_z := player.global_position.z
    for segment in road_segments:
        if player_z < segment.position.z - 90.0:
            var farthest := -INF
            for other in road_segments:
                farthest = min(farthest, other.position.z)
            segment.position.z = farthest - 72.0
    for prop in scenery_nodes:
        if is_instance_valid(prop) and player_z < prop.global_position.z - 48.0:
            prop.global_position.z = player_z - rng.randf_range(900.0, 1250.0)
            var side := -1.0 if prop.global_position.x < 0.0 else 1.0
            prop.global_position.x = side * rng.randf_range(14.0, 24.0)
    for child in get_children():
        if child is GPUParticles3D:
            child.global_position = player.global_position + Vector3(0, 7, -24)

func _update_lighting() -> void:
    if directional_light == null:
        return
    var solar := sin(world_clock * TAU - PI * 0.5)
    var daylight: float = clampf(solar * 0.72 + 0.32, 0.04, 1.0)
    directional_light.light_energy = 0.12 + daylight * 1.6
    directional_light.rotation_degrees = Vector3(-20.0 - solar * 52.0, world_clock * 360.0 - 80.0, 0)
    directional_light.shadow_enabled = true
    if weather_index == 4:
        directional_light.light_energy = 0.12
    if sky_material != null:
        sky_material.sky_top_color = Color("#102039").lerp(Color("#4e9bd0"), daylight)
        sky_material.sky_horizon_color = Color("#344456").lerp(Color("#b5d0dc"), daylight)
        if weather_index == 2:
            sky_material.sky_horizon_color = sky_material.sky_horizon_color.lerp(Color("#687987"), 0.68)
    if world_environment.environment != null:
        world_environment.environment.ambient_light_energy = 0.22 + daylight * 0.58
        world_environment.environment.fog_density = 0.006 if weather_index == 2 else 0.003 if weather_index == 1 else 0.0018
        world_environment.environment.fog_light_color = Color("#526578") if weather_index == 4 else Color("#80929d") if weather_index == 2 else Color("#9bbacb")
    if rain_particles != null:
        rain_particles.emitting = weather_index == 2

func _apply_weather() -> void:
    if player == null:
        return
    var grip := 0.72 if weather_index == 2 else 0.9 if weather_index == 1 else 1.0
    player.set_surface_grip(grip)
    for segment in road_segments:
        for child in segment.get_children():
            if child.name == "Asphalt":
                var road_material := (child as MeshInstance3D).material_override as StandardMaterial3D
                road_material.roughness = 0.22 if weather_index == 2 else 0.78
                road_material.albedo_color = Color("#252c32") if weather_index == 2 else Color("#34383d")
    _update_lighting()
    set_notice(weather_name())

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo:
        match event.keycode:
            KEY_ENTER:
                if race_state != "racing":
                    restart_race()
            KEY_ESCAPE:
                if race_state == "title":
                    get_tree().quit()
                else:
                    race_state = "title"
                    set_notice("PRESS ENTER TO START")
            KEY_F1:
                player.automatic = not player.automatic
                set_notice("AUTOMATIC" if player.automatic else "MANUAL")
            KEY_A:
                if not player.automatic:
                    player.shift_gear(player.gear + 1)
            KEY_Z:
                if not player.automatic:
                    player.shift_gear(player.gear - 1)
            KEY_V:
                toggle_camera()
            KEY_N:
                cycle_route()
            KEY_F2:
                cycle_weather()
            KEY_F3:
                toggle_day_cycle()
            KEY_F12:
                save_screenshot()
            KEY_R:
                restart_race()
            KEY_E:
                _try_service()

func restart_race() -> void:
    if player == null:
        return
    player.global_position = Vector3(2.65, 0, -3.0)
    player.speed_mps = 0
    player.lateral_speed = 0
    player.heading = 0
    player.fuel = 32
    player.damage = 0
    player.gear = 1
    lives = 3
    race_time = 0
    speeding_timer = 0
    police_lost_timer = 0
    service_distance = SERVICE_INTERVAL
    service_active = false
    race_state = "racing"
    if is_instance_valid(rival):
        rival.queue_free()
    if is_instance_valid(police):
        police.queue_free()
    police = null
    _spawn_rival()
    for i in range(traffic.size()):
        if is_instance_valid(traffic[i]):
            traffic[i].queue_free()
    traffic.clear()
    _spawn_traffic()
    for hazard in hazards:
        if is_instance_valid(hazard.node):
            hazard.node.queue_free()
    hazards.clear()
    _spawn_hazards()
    set_notice("RACE START")

func toggle_camera() -> void:
    player.set_chase_view(not player.chase_view)

func cycle_weather() -> void:
    weather_index = (weather_index + 1) % WEATHER_NAMES.size()
    _apply_weather()

func toggle_day_cycle() -> void:
    day_cycle_enabled = not day_cycle_enabled
    set_notice("DAY / NIGHT CYCLE ON" if day_cycle_enabled else "TIME OF DAY PAUSED")

func cycle_route() -> void:
    route_index = (route_index + 1) % ROUTE_NAMES.size()
    for prop in scenery_nodes:
        if is_instance_valid(prop):
            prop.queue_free()
    scenery_nodes.clear()
    _build_landscape()
    set_notice(route_name() + " ROUTE")

func save_screenshot() -> void:
    if hud != null:
        hud.save_screenshot()

func set_notice(text: String) -> void:
    notice = text
    notice_timer = 2.5

func weather_name() -> String:
    return WEATHER_NAMES[weather_index]

func route_name() -> String:
    return ROUTE_NAMES[route_index]

func distance() -> float:
    return -player.global_position.z

func rival_gap() -> float:
    if not is_instance_valid(rival):
        return 0.0
    return player.global_position.z - rival.global_position.z
