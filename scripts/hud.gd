extends CanvasLayer
class_name RaceHud

var game: Node
var root: Control
var status_label: Label
var speed_label: Label
var gear_label: Label
var fuel_label: Label
var damage_label: Label
var rival_label: Label
var warning_label: Label
var mirror_view: SubViewport
var mirror_camera: Camera3D
var mirror_image: TextureRect
var mirror_frame: PanelContainer
var toolbar_buttons: Array[Button] = []
var gauges: Dictionary = {}

func setup(owner_game: Node) -> void:
    game = owner_game
    _build_ui()

func _build_ui() -> void:
    root = Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(root)

    var top := PanelContainer.new()
    top.name = "TopToolbar"
    top.set_anchors_preset(Control.PRESET_TOP_WIDE)
    top.offset_left = 0
    top.offset_top = 0
    top.offset_right = 0
    top.offset_bottom = 56
    top.add_theme_stylebox_override("panel", _panel_style(Color("#111820"), 0.96))
    root.add_child(top)

    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 8)
    row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    top.add_child(row)

    var title := Label.new()
    title.text = "  HIGHWAY DUEL '89"
    title.add_theme_font_size_override("font_size", 20)
    title.add_theme_color_override("font_color", Color("#f4e8c8"))
    row.add_child(title)

    var spacer := Control.new()
    spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(spacer)

    _add_button(row, "WEATHER", func(): game.cycle_weather())
    _add_button(row, "DAY / NIGHT", func(): game.toggle_day_cycle())
    _add_button(row, "CAMERA", func(): game.toggle_camera())
    _add_button(row, "ROUTE", func(): game.cycle_route())
    _add_button(row, "SCREENSHOT", func(): game.save_screenshot())
    _add_button(row, "RESTART", func(): game.restart_race())

    status_label = Label.new()
    status_label.position = Vector2(20, 66)
    status_label.add_theme_font_size_override("font_size", 16)
    status_label.add_theme_color_override("font_color", Color("#f4dfaa"))
    root.add_child(status_label)

    _build_mirror()
    _build_dashboard()
    _build_center_warning()

    var help := Label.new()
    help.text = "↑/W GAS   ↓/S BRAKE   ←/→ STEER   SPACE HANDBRAKE   A/Z SHIFT   F1 AUTO   E SERVICE   F12 SCREENSHOT"
    help.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
    help.offset_left = 16
    help.offset_top = -24
    help.offset_bottom = -5
    help.add_theme_font_size_override("font_size", 12)
    help.add_theme_color_override("font_color", Color("#d5d9dc"))
    root.add_child(help)

func _add_button(parent: HBoxContainer, caption: String, action: Callable) -> void:
    var button := Button.new()
    button.text = caption
    button.custom_minimum_size = Vector2(104, 38)
    button.add_theme_font_size_override("font_size", 13)
    button.add_theme_color_override("font_color", Color("#fff3d9"))
    button.add_theme_stylebox_override("normal", _panel_style(Color("#344957"), 1.0))
    button.add_theme_stylebox_override("hover", _panel_style(Color("#466274"), 1.0))
    button.add_theme_stylebox_override("pressed", _panel_style(Color("#8d512b"), 1.0))
    button.pressed.connect(action)
    parent.add_child(button)
    toolbar_buttons.append(button)

func _build_mirror() -> void:
    mirror_view = SubViewport.new()
    mirror_view.name = "RearMirrorViewport"
    mirror_view.size = Vector2i(360, 128)
    mirror_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    mirror_view.transparent_bg = false
    mirror_view.world_3d = game.get_world_3d()
    add_child(mirror_view)

    mirror_camera = Camera3D.new()
    mirror_camera.name = "RearMirrorCamera"
    mirror_camera.position = Vector3(0, 1.55, 0.35)
    mirror_camera.rotation.y = PI
    mirror_camera.fov = 77
    mirror_camera.near = 0.1
    mirror_view.add_child(mirror_camera)
    mirror_camera.current = true

    mirror_frame = PanelContainer.new()
    mirror_frame.name = "RearMirrorFrame"
    mirror_frame.position = Vector2(-390, 68)
    mirror_frame.anchor_left = 1.0
    mirror_frame.anchor_right = 1.0
    mirror_frame.offset_left = -390
    mirror_frame.offset_right = -14
    mirror_frame.offset_top = 68
    mirror_frame.offset_bottom = 220
    mirror_frame.add_theme_stylebox_override("panel", _panel_style(Color("#090d12"), 1.0))
    root.add_child(mirror_frame)

    var mirror_column := VBoxContainer.new()
    mirror_column.add_theme_constant_override("separation", 2)
    mirror_frame.add_child(mirror_column)
    mirror_image = TextureRect.new()
    mirror_image.custom_minimum_size = Vector2(356, 126)
    mirror_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    mirror_image.stretch_mode = TextureRect.STRETCH_SCALE
    mirror_image.texture = mirror_view.get_texture()
    mirror_column.add_child(mirror_image)
    var label := Label.new()
    label.text = "REAR VIEW MIRROR"
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.add_theme_font_size_override("font_size", 12)
    label.add_theme_color_override("font_color", Color("#e7dec9"))
    mirror_column.add_child(label)

func _build_dashboard() -> void:
    var panel := PanelContainer.new()
    panel.name = "CockpitDashboard"
    panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
    panel.offset_left = 0
    panel.offset_top = -205
    panel.offset_right = 0
    panel.offset_bottom = 0
    panel.add_theme_stylebox_override("panel", _panel_style(Color("#141a20"), 0.98))
    root.add_child(panel)

    var columns := HBoxContainer.new()
    columns.alignment = BoxContainer.ALIGNMENT_CENTER
    columns.add_theme_constant_override("separation", 46)
    panel.add_child(columns)

    _add_gauge(columns, "SPEED", "000", "MPH")
    _add_gauge(columns, "TACHOMETER", "0.0", "RPM x1000")
    var centre := VBoxContainer.new()
    centre.custom_minimum_size = Vector2(220, 100)
    centre.alignment = BoxContainer.ALIGNMENT_CENTER
    columns.add_child(centre)
    gear_label = _dashboard_label("GEAR 1 / AUTO", 22, Color("#f3d084"))
    centre.add_child(gear_label)
    fuel_label = _dashboard_label("FUEL 32.0 L", 17)
    centre.add_child(fuel_label)
    damage_label = _dashboard_label("DAMAGE 00%", 17)
    centre.add_child(damage_label)
    rival_label = _dashboard_label("RIVAL 000 M", 15)
    centre.add_child(rival_label)
    _add_gauge(columns, "FUEL", "32", "LITRES")
    _add_gauge(columns, "CONDITION", "100", "PERCENT")

func _add_gauge(parent: HBoxContainer, title: String, value: String, suffix: String) -> void:
    var holder := VBoxContainer.new()
    holder.custom_minimum_size = Vector2(125, 112)
    holder.alignment = BoxContainer.ALIGNMENT_CENTER
    parent.add_child(holder)
    var caption := _dashboard_label(title, 12, Color("#b7c5cc"))
    caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    holder.add_child(caption)
    var amount := _dashboard_label(value, 27, Color("#f0e9d8"))
    amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    holder.add_child(amount)
    var units := _dashboard_label(suffix, 11, Color("#a4adb3"))
    units.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    holder.add_child(units)
    gauges[title] = amount

func _dashboard_label(text_value: String, size: int, tint: Color = Color("#e4e8e9")) -> Label:
    var label := Label.new()
    label.text = text_value
    label.add_theme_font_size_override("font_size", size)
    label.add_theme_color_override("font_color", tint)
    return label

func _build_center_warning() -> void:
    warning_label = Label.new()
    warning_label.set_anchors_preset(Control.PRESET_CENTER)
    warning_label.position = Vector2(-230, 90)
    warning_label.size = Vector2(460, 48)
    warning_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    warning_label.add_theme_font_size_override("font_size", 22)
    warning_label.add_theme_color_override("font_color", Color("#ffdb88"))
    root.add_child(warning_label)

func update_hud() -> void:
    if game == null or not is_instance_valid(game.player):
        return
    var car: PlayerCar = game.player
    var mph: int = car.get_speed_mph()
    gauges["SPEED"].text = "%03d" % mph
    gauges["TACHOMETER"].text = "%.1f" % (car.engine_rpm / 1000.0)
    gauges["FUEL"].text = "%.1f" % car.fuel
    gauges["CONDITION"].text = "%03d" % roundi(100.0 - car.damage)
    gear_label.text = "GEAR %d / %s" % [car.gear, "AUTO" if car.automatic else "MANUAL"]
    fuel_label.text = "FUEL %.1f L" % car.fuel
    damage_label.text = "DAMAGE %02d%%" % roundi(car.damage)
    var gap: float = float(game.rival_gap())
    rival_label.text = "RIVAL %03d M %s" % [roundi(abs(gap)), "AHEAD" if gap > 0 else "BEHIND"]
    status_label.text = "STAGE %d / 3     TIME %05.1f     %s     %s" % [min(3, int(game.distance() / 8000.0) + 1), game.race_time, game.weather_name(), game.route_name()]
    if game.notice_timer > 0.0:
        warning_label.text = game.notice
    else:
        warning_label.text = "SERVICE BAY: HOLD E WHILE STOPPED" if game.near_service_bay() else ""
    warning_label.visible = not warning_label.text.is_empty()
    mirror_camera.global_position = car.to_global(Vector3(0.0, 1.62, 0.25))
    mirror_camera.global_rotation = car.global_rotation + Vector3(0.0, PI, 0.0)
    mirror_frame.visible = not car.chase_view

func show_result(title: String, detail: String) -> void:
    var panel := PanelContainer.new()
    panel.name = "RaceResultPanel"
    panel.set_anchors_preset(Control.PRESET_CENTER)
    panel.position = Vector2(-260, -120)
    panel.size = Vector2(520, 240)
    panel.add_theme_stylebox_override("panel", _panel_style(Color("#111820"), 0.98))
    root.add_child(panel)
    var box := VBoxContainer.new()
    box.alignment = BoxContainer.ALIGNMENT_CENTER
    box.add_theme_constant_override("separation", 16)
    panel.add_child(box)
    var heading := _dashboard_label(title, 30, Color("#f4d28c"))
    heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    box.add_child(heading)
    var line := _dashboard_label(detail, 16)
    line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    box.add_child(line)
    var button := Button.new()
    button.text = "RACE AGAIN"
    button.pressed.connect(func(): panel.queue_free(); game.restart_race())
    box.add_child(button)

func save_screenshot() -> void:
    var save_directory: String
    if Engine.is_editor_hint():
        save_directory = ProjectSettings.globalize_path("user://screenshots")
    else:
        save_directory = OS.get_executable_path().get_base_dir()
    var directory_error := DirAccess.make_dir_recursive_absolute(save_directory)
    if directory_error != OK:
        game.set_notice("SCREENSHOT FOLDER ERROR")
        push_warning("Could not create screenshot directory: " + save_directory)
        return
    var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace(" ", "_")
    stamp += "_%03d" % (Time.get_ticks_msec() % 1000)
    var image: Image = get_viewport().get_texture().get_image()
    var path := save_directory.path_join("HighwayDuel_" + stamp + ".png")
    var result := image.save_png(path)
    if result == OK:
        print("Screenshot saved: " + path)
        game.set_notice("SCREENSHOT SAVED BESIDE EXE" if not Engine.is_editor_hint() else "SCREENSHOT SAVED")
    else:
        game.set_notice("SCREENSHOT FAILED: " + error_string(result))

func _panel_style(color: Color, alpha: float) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = Color(color.r, color.g, color.b, alpha)
    style.border_color = Color("#667781")
    style.set_border_width_all(1)
    style.set_corner_radius_all(5)
    style.content_margin_left = 12
    style.content_margin_right = 12
    style.content_margin_top = 7
    style.content_margin_bottom = 7
    return style
