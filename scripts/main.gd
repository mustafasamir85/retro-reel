extends Node2D
## «حارس الشاشة القديمة» — Retro Reel prototype: حلقة المعبد.
## Builds the whole level in code: tiles, rooms, time puzzles, boss, HUD, CRT overlay.

const TILE := 16
const WORLD_TILES_X := 160

var player: Player
var boss: Boss
var won := false
var stickers_found := 0
var elapsed := 0.0
var current_respawn := Vector2(56, 320)

var _tilemap: TileMapLayer
var _torch_lights: Array[PointLight2D] = []
var _battery_bar: ProgressBar
var _sticker_label: Label
var _timer_label: Label
var _hint_label: Label
var _boss_label: Label
var _win_panel: PanelContainer
var _win_text: Label
var _crt_mat: ShaderMaterial
var _death_sound: AudioStreamPlayer
var _win_sound: AudioStreamPlayer
var _t := 0.0

func _ready() -> void:
	_build_background()
	_build_tiles()
	_build_level()
	_build_player()
	_build_hud()
	_build_crt()
	_death_sound = _make_sound("res://assets/death.wav")
	_win_sound = _make_sound("res://assets/win.wav")
	TimeSys.battery_changed.connect(func(v): _battery_bar.value = v)

func _make_sound(path: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = load(path)
	add_child(p)
	return p

# ---------------- Background & lighting ----------------
func _build_background() -> void:
	var mod := CanvasModulate.new()
	mod.color = Color(0.74, 0.80, 0.82)
	add_child(mod)
	var pb := ParallaxBackground.new()
	add_child(pb)
	var far := ParallaxLayer.new()
	far.motion_scale = Vector2(0.15, 0.3)
	far.motion_mirroring = Vector2(640, 0)
	var far_sprite := Sprite2D.new()
	far_sprite.texture = load("res://assets/bg_far.png")
	far_sprite.centered = false
	far_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	far_sprite.modulate = Color(0.40, 0.47, 0.51)  # calmed: background recedes behind hero/platforms
	far.add_child(far_sprite)
	pb.add_child(far)
	var mid := ParallaxLayer.new()
	mid.motion_scale = Vector2(0.45, 0.6)
	mid.motion_mirroring = Vector2(640, 0)
	var mid_sprite := Sprite2D.new()
	mid_sprite.texture = load("res://assets/bg_mid.png")
	mid_sprite.centered = false
	mid_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mid_sprite.modulate = Color(0.54, 0.60, 0.63)
	mid.add_child(mid_sprite)
	pb.add_child(mid)
	# Near foreground silhouettes (fast parallax, drawn over the action edges)
	var near := Parallax2D.new()
	near.scroll_scale = Vector2(1.25, 1.0)
	near.repeat_size = Vector2(640, 0)
	near.z_index = 15
	var near_sprite := Sprite2D.new()
	near_sprite.texture = load("res://assets/bg_near.png")
	near_sprite.centered = false
	near_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	near_sprite.modulate = Color(0.76, 0.80, 0.82)
	near.add_child(near_sprite)
	add_child(near)

func _add_torch(pos: Vector2) -> void:
	var s := Sprite2D.new()
	s.texture = load("res://assets/torch.png")
	s.position = pos
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(s)
	var l := PointLight2D.new()
	l.texture = load("res://assets/light.png")
	l.color = Color(1.0, 0.72, 0.38)
	l.energy = 1.9
	l.texture_scale = 1.6
	l.shadow_enabled = true
	l.shadow_filter = PointLight2D.SHADOW_FILTER_PCF5
	l.position = pos + Vector2(0, -10)
	add_child(l)
	_torch_lights.append(l)
	# Rising embers
	var em := CPUParticles2D.new()
	em.amount = 5
	em.lifetime = 1.3
	em.direction = Vector2(0, -1)
	em.spread = 25.0
	em.gravity = Vector2(0, -18)
	em.initial_velocity_min = 10.0
	em.initial_velocity_max = 24.0
	em.scale_amount_min = 0.7
	em.scale_amount_max = 1.3
	em.texture = load("res://assets/dust.png")
	em.color = Color(1.0, 0.72, 0.35, 0.9)
	em.position = pos + Vector2(0, -12)
	add_child(em)

func _add_brazier(pos: Vector2) -> void:
	var s := Sprite2D.new()
	s.texture = load("res://assets/decor_brazier.png")
	s.position = pos
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(s)
	var l := PointLight2D.new()
	l.texture = load("res://assets/light.png")
	l.color = Color(1.0, 0.7, 0.36)
	l.energy = 2.1
	l.texture_scale = 1.8
	l.shadow_enabled = true
	l.shadow_filter = PointLight2D.SHADOW_FILTER_PCF5
	l.position = pos + Vector2(0, -14)
	add_child(l)
	_torch_lights.append(l)

func _decor(tex: String, pos: Vector2, flip := false, z := -1) -> void:
	var s := Sprite2D.new()
	s.texture = load(tex)
	s.position = pos
	s.flip_h = flip
	s.z_index = z
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.modulate = Color(0.70, 0.74, 0.76)  # decor sits behind the hero's brightness
	add_child(s)

func _add_ray(pos: Vector2, rot: float) -> void:
	var s := Sprite2D.new()
	s.texture = load("res://assets/ray.png")
	s.position = pos
	s.rotation = rot
	s.scale = Vector2(1.1, 1.5)
	s.z_index = -1
	s.modulate = Color(1.0, 0.9, 0.7, 0.06)
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	s.material = mat
	add_child(s)

func _add_dust(pos: Vector2) -> void:
	var d := CPUParticles2D.new()
	d.amount = 24
	d.lifetime = 8.0
	d.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	d.emission_rect_extents = Vector2(300, 110)
	d.direction = Vector2(1, 0.15)
	d.spread = 30.0
	d.gravity = Vector2(0, 3)
	d.initial_velocity_min = 4.0
	d.initial_velocity_max = 10.0
	d.scale_amount_min = 1.0
	d.scale_amount_max = 2.0
	d.texture = load("res://assets/dust.png")
	d.color = Color(0.9, 0.95, 0.9, 0.32)
	d.position = pos
	add_child(d)

# ---------------- Tiles ----------------
func _build_tiles() -> void:
	var tileset := TileSet.new()
	tileset.tile_size = Vector2i(TILE, TILE)
	tileset.add_physics_layer()
	tileset.add_occlusion_layer()
	var src := TileSetAtlasSource.new()
	src.texture = load("res://assets/tiles.png")
	src.texture_region_size = Vector2i(TILE, TILE)
	for i in 4:
		src.create_tile(Vector2i(i, 0))
	tileset.add_source(src, 0)
	for i in 4:
		src.get_tile_data(Vector2i(i, 0), 0).add_collision_polygon(0)
		src.get_tile_data(Vector2i(i, 0), 0).set_collision_polygon_points(0, 0,
			PackedVector2Array([Vector2(-8, -8), Vector2(8, -8), Vector2(8, 8), Vector2(-8, 8)]))
		# Tiles occlude torch light (real shadows)
		var occ := OccluderPolygon2D.new()
		occ.polygon = PackedVector2Array([Vector2(-8, -8), Vector2(8, -8), Vector2(8, 8), Vector2(-8, 8)])
		src.get_tile_data(Vector2i(i, 0), 0).add_occluder_polygon(0)
		src.get_tile_data(Vector2i(i, 0), 0).set_occluder_polygon(0, 0, occ)
	_tilemap = TileMapLayer.new()
	_tilemap.tile_set = tileset
	_tilemap.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_tilemap.modulate = Color(1.0, 1.0, 1.0)  # platforms keep full punch vs calmed background
	add_child(_tilemap)

func _fill(x: int, y: int, w: int, h: int) -> void:
	for ix in range(x, x + w):
		for iy in range(y, y + h):
			var t := 0 if iy == y else (1 if iy < y + 2 else 2)
			_tilemap.set_cell(Vector2i(ix, iy), 0, Vector2i(t, 0))

func _spikes(x: int, y: int, w: int) -> void:
	for ix in range(x, x + w):
		var s := Sprite2D.new()
		s.texture = load("res://assets/spikes.png")
		s.position = Vector2(ix * TILE + 8, y * TILE + 8)
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(s)
	var area := Area2D.new()
	area.collision_layer = 0
	area.collision_mask = 2
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(w * TILE - 4, 10)
	cs.shape = r
	cs.position = Vector2(x * TILE + w * TILE * 0.5, y * TILE + 11)
	area.add_child(cs)
	add_child(area)
	area.body_entered.connect(func(b): if b is Player: b.die())

# ---------------- Level pieces ----------------
func _make_platform(pos: Vector2, bottom_y: float) -> AnimatableBody2D:
	var p := AnimatableBody2D.new()
	p.set_script(load("res://scripts/falling_platform.gd"))
	p.sync_to_physics = false
	p.position = pos
	var s := Sprite2D.new()
	s.texture = load("res://assets/platform.png")
	s.position = Vector2(0, 13)  # 64x39 art: slab top aligns with collision top
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.add_child(s)
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(64, 12)
	cs.shape = r
	p.add_child(cs)
	add_child(p)
	p.call("setup", bottom_y)
	return p

func _make_checkpoint(pos: Vector2) -> Checkpoint:
	var cp := Checkpoint.new()
	cp.position = pos
	var s := Sprite2D.new()
	s.texture = load("res://assets/checkpoint.png")
	s.position = Vector2(0, -18)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cp.add_child(s)
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(28, 36)
	cs.shape = r
	cs.position = Vector2(0, -16)
	cp.add_child(cs)
	var l := PointLight2D.new()
	l.texture = load("res://assets/light.png")
	l.color = Color(0.5, 0.9, 1.0)
	l.energy = 0.7
	l.texture_scale = 1.0
	l.position = Vector2(0, -18)
	cp.add_child(l)
	add_child(cp)
	cp.set_light(l)
	cp.activated.connect(func(c): current_respawn = c.global_position)
	return cp

func _make_sticker(pos: Vector2) -> void:
	var st := Sticker.new()
	st.position = pos
	var s := Sprite2D.new()
	s.texture = load("res://assets/sticker.png")
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	st.add_child(s)
	var cs := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = 12.0
	cs.shape = c
	st.add_child(cs)
	var l := PointLight2D.new()
	l.texture = load("res://assets/light.png")
	l.color = Color(1.0, 0.85, 0.4)
	l.energy = 0.8
	l.texture_scale = 0.7
	st.add_child(l)
	add_child(st)
	st.collected.connect(func():
		stickers_found += 1
		_sticker_label.text = "ملصقات: %d/3" % stickers_found
		_pulse_sticker_icon())

func _make_arrow(pos: Vector2) -> Arrow:
	var a := Arrow.new()
	a.position = pos
	var s := Sprite2D.new()
	s.name = "Sprite2D"
	s.texture = load("res://assets/arrow.png")
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	a.add_child(s)
	var area := Area2D.new()
	area.name = "KillArea"
	area.collision_layer = 0
	area.collision_mask = 2
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(14, 5)
	cs.shape = r
	area.add_child(cs)
	a.add_child(area)
	add_child(a)
	area.body_entered.connect(func(b): if b is Player and a.active: b.die())
	return a

func _make_trap(pos: Vector2, interval: float, speed: float) -> void:
	var trap := ArrowTrap.new()
	trap.position = pos
	var s := Sprite2D.new()
	s.texture = load("res://assets/trap.png")
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	trap.add_child(s)
	add_child(trap)
	var arrows: Array = []
	for i in 5:
		arrows.append(_make_arrow(pos))
	trap.setup(interval, speed, arrows)

func _make_patrol(min_tx: int, max_tx: int, floor_y: float) -> void:
	var p := AnimatableBody2D.new()
	p.set_script(load("res://scripts/patrol_statue.gd"))
	p.sync_to_physics = false
	p.position = Vector2(min_tx * TILE, floor_y - 16)
	var s := Sprite2D.new()
	s.texture = load("res://assets/patrol.png")
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.add_child(s)
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(20, 30)
	cs.shape = r
	p.add_child(cs)
	var area := Area2D.new()
	area.collision_layer = 0
	area.collision_mask = 2
	var acs := CollisionShape2D.new()
	var ar := RectangleShape2D.new()
	ar.size = Vector2(22, 32)
	acs.shape = ar
	area.add_child(acs)
	p.add_child(area)
	add_child(p)
	p.call("setup", min_tx * TILE, max_tx * TILE)
	area.body_entered.connect(func(b): if b is Player: b.die())

func _outline(l: Label, size := 5) -> void:
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.06, 0.9))
	l.add_theme_constant_override("outline_size", size)

## World sign: fixed spot above the hero's lane (never over the play path).
## Font 9 line height is 27px (Kufi metrics: 3x size), so two lines = 54px;
## line_spacing -6 tightens to 21px/line. Callers place signs so the text
## bottom stays above the hero sprite top (~floor_y - 63).
func _sign(pos: Vector2, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_size_override("font_size", 9)
	l.add_theme_constant_override("line_spacing", -6)
	l.add_theme_color_override("font_color", Color(0.9, 0.97, 0.97))
	_outline(l, 3)
	add_child(l)

# ---------------- Level layout ----------------
func _build_level() -> void:
	# --- Room 1: rewind tutorial ---
	_fill(0, 20, 19, 3)          # entry floor
	_fill(15, 18, 2, 5)          # step up
	_fill(19, 22, 7, 1)          # pit bottom
	_spikes(19, 21, 7)
	_make_platform(Vector2(22 * TILE, 262), 310.0)
	_fill(26, 14, 19, 9)         # exit ledge block
	_make_checkpoint(Vector2(3 * TILE, 320))
	_make_sticker(Vector2(376, 176))
	_sign(Vector2(24, 206), "قف على المنصة…\nثم امسك الترجيع [Q]")
	_add_torch(Vector2(120, 300)); _add_torch(Vector2(480, 204)); _add_torch(Vector2(640, 204))
	# --- Room 2: pause room ---
	_fill(45, 20, 40, 3)
	_fill(82, 18, 2, 5)
	_make_checkpoint(Vector2(46 * TILE, 320))
	_make_patrol(53, 62, 320.0)
	_make_trap(Vector2(70 * TILE, 302), 1.7, -190.0)
	_make_trap(Vector2(78 * TILE, 286), 2.3, -170.0)
	_sign(Vector2(50 * TILE, 224), "الإيقاف [E] يجمّد السهام والتماثيل")
	_add_torch(Vector2(800, 300)); _add_torch(Vector2(1050, 300)); _add_torch(Vector2(1280, 268))
	# --- Room 3: combined ---
	_fill(85, 16, 8, 7)          # entry ledge top y16
	_fill(94, 14, 2, 9)          # step
	_fill(96, 22, 10, 1)         # pit bottom
	_spikes(96, 21, 10)
	_make_platform(Vector2(100 * TILE, 214), 302.0)
	_fill(103, 19, 2, 4)         # safe block for sticker 2
	_make_sticker(Vector2(104 * TILE + 8, 292))
	_fill(106, 11, 19, 12)       # exit ledge top y11
	_make_checkpoint(Vector2(86 * TILE, 256))
	_make_trap(Vector2(110 * TILE, 196), 1.9, -185.0)
	_sign(Vector2(85 * TILE + 16, 166), "أوقف السهام… ثم رجّع المنصة")
	_add_torch(Vector2(1420, 236)); _add_torch(Vector2(1620, 236)); _add_torch(Vector2(1850, 156))
	# --- Boss arena ---
	_fill(125, 20, 35, 3)
	_fill(144, 17, 2, 6)         # step up to the statue's arm
	_fill(0, 0, 1, 23)           # left wall
	_fill(159, 0, 1, 23)         # right wall
	_make_checkpoint(Vector2(126 * TILE, 320))
	_sign(Vector2(132 * TILE, 206), "أوقف الذراع في منتصف الضربة\nوتسلّقها إلى النواة")
	_add_torch(Vector2(2050, 300)); _add_torch(Vector2(2250, 300)); _add_torch(Vector2(2500, 300))
	_make_sticker(Vector2(2504, 150))
	_build_boss()
	_build_decor()

# Carved pillars, ruins, vines, god rays and floating dust (pure decoration)
func _build_decor() -> void:
	# Room 1
	_decor("res://assets/decor_pillar.png", Vector2(90, 245))
	_decor("res://assets/decor_pillar.png", Vector2(580, 149))
	_decor("res://assets/decor_stump.png", Vector2(430, 188))
	_decor("res://assets/decor_rubble.png", Vector2(180, 302))
	_decor("res://assets/decor_vines.png", Vector2(330, 42), false, 6)
	_decor("res://assets/decor_vines.png", Vector2(660, 32), true, 6)
	# Room 2
	_decor("res://assets/decor_pillar.png", Vector2(780, 245))
	_decor("res://assets/decor_pillar.png", Vector2(1240, 245))
	_decor("res://assets/decor_stump.png", Vector2(950, 284))
	_decor("res://assets/decor_rubble.png", Vector2(1150, 302))
	_decor("res://assets/decor_arch.png", Vector2(762, 294))
	_decor("res://assets/decor_vines.png", Vector2(900, 40), false, 6)
	# Room 3
	_decor("res://assets/decor_pillar.png", Vector2(1400, 181))
	_decor("res://assets/decor_pillar.png", Vector2(1900, 101))
	_decor("res://assets/decor_stump.png", Vector2(1700, 140))
	_decor("res://assets/decor_rubble.png", Vector2(1500, 238))
	_decor("res://assets/decor_vines.png", Vector2(1600, 32), true, 6)
	# Boss arena
	_decor("res://assets/decor_arch.png", Vector2(2080, 294))
	_decor("res://assets/decor_pillar.png", Vector2(2542, 245))
	_decor("res://assets/crystal.png", Vector2(2262, 308))
	_add_brazier(Vector2(2060, 300))
	_add_brazier(Vector2(2330, 300))
	# God rays + ambient dust
	_add_ray(Vector2(350, 120), 0.35)
	_add_ray(Vector2(1050, 120), 0.3)
	_add_ray(Vector2(1650, 100), 0.35)
	_add_ray(Vector2(2300, 110), 0.3)
	_add_dust(Vector2(320, 240))
	_add_dust(Vector2(1000, 240))
	_add_dust(Vector2(1600, 200))
	_add_dust(Vector2(2250, 240))

func _build_boss() -> void:
	boss = Boss.new()
	boss.scale = Vector2(1.12, 1.12)  # slightly larger statue to match the bigger hero
	boss.position = Vector2(2400, 177)  # feet stay on the arena floor (y=320)
	# Statue body (solid)
	var body := StaticBody2D.new()
	var bs := Sprite2D.new()
	bs.texture = load("res://assets/statue.png")
	bs.position = Vector2(48, 64)
	bs.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body.add_child(bs)
	var bcs := CollisionShape2D.new()
	var br := RectangleShape2D.new()
	br.size = Vector2(56, 124)  # narrower: lets the hero reach the chest core
	bcs.shape = br
	bcs.position = Vector2(52, 64)
	body.add_child(bcs)
	boss.add_child(body)
	# Arm (solid, rewindable) — pivot at shoulder, extends left
	var arm := AnimatableBody2D.new()
	arm.set_script(load("res://scripts/boss_arm.gd"))
	arm.name = "Arm"
	arm.sync_to_physics = false
	arm.position = Vector2(30, 40)
	arm.rotation = Boss.RAISED_ROT
	var aspr := Sprite2D.new()
	aspr.texture = load("res://assets/arm.png")
	aspr.flip_h = true
	aspr.position = Vector2(-48, 0)
	aspr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	arm.add_child(aspr)
	var acs := CollisionShape2D.new()
	var ar := RectangleShape2D.new()
	ar.size = Vector2(96, 14)
	acs.shape = ar
	acs.position = Vector2(-48, 0)
	arm.add_child(acs)
	# Fist kill area
	var fist := Area2D.new()
	fist.collision_layer = 0
	fist.collision_mask = 2
	var fcs := CollisionShape2D.new()
	var fr := RectangleShape2D.new()
	fr.size = Vector2(22, 22)
	fcs.shape = fr
	fcs.position = Vector2(-88, 0)
	fist.add_child(fcs)
	arm.add_child(fist)
	fist.body_entered.connect(func(b):
		if b is Player and boss.phase == Boss.Phase.SLAM and not TimeSys.time_paused:
			b.die())
	boss.add_child(arm)
	# Core: amber crystal seated in the statue's chest socket
	var core_area := Area2D.new()
	core_area.name = "CoreArea"
	core_area.collision_layer = 0
	core_area.collision_mask = 2
	core_area.position = Vector2(36, 64)
	var cspr := Sprite2D.new()
	cspr.name = "CoreSprite"
	cspr.texture = load("res://assets/core.png")
	cspr.position = Vector2(14, 0)  # crystal center lands on the socket (50, 64)
	cspr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	core_area.add_child(cspr)
	var ccs := CollisionShape2D.new()
	var cc := CircleShape2D.new()
	cc.radius = 19.0
	ccs.shape = cc
	core_area.add_child(ccs)
	var cl := PointLight2D.new()
	cl.texture = load("res://assets/light.png")
	cl.color = Color(1.0, 0.8, 0.35)
	cl.energy = 1.4
	cl.texture_scale = 0.9
	core_area.add_child(cl)
	boss.add_child(core_area)
	add_child(boss)
	boss.defeated.connect(_on_boss_defeated)

# ---------------- Player / HUD / CRT ----------------
func _build_player() -> void:
	player = Player.new()
	player.collision_layer = 2
	player.collision_mask = 1
	player.position = current_respawn
	add_child(player)
	player.died.connect(_on_player_died)
	boss.slam_landed.connect(func(): player.add_shake(1.0))
	boss.core_hit.connect(func(): player.add_shake(0.35))

func _on_player_died() -> void:
	if won:
		return
	_death_sound.play()
	TimeSys.spike_glitch()
	TimeSys.set_pause(false)
	TimeSys.battery = 1.0
	TimeSys.clear_buffers()
	player.respawn_at(current_respawn)

func _on_boss_defeated() -> void:
	won = true
	player.invulnerable = true
	_win_sound.play()
	_win_text.text = "استعدت الحلقة الضائعة!\nالملصقات: %d/3   |   الوقت: %s" % [stickers_found, _fmt_time(elapsed)]
	_win_panel.visible = true

func _fmt_time(s: float) -> String:
	var m := int(s) / 60
	var sec := int(s) % 60
	return "%d:%02d" % [m, sec]

var _sticker_icon: TextureRect
var _touch_btns: Dictionary = {}

func _panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.06, 0.08, 0.74)
	sb.border_color = Color(0.55, 0.85, 0.90, 0.40)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(7)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	return sb

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	# Battery (top-left, fixed)
	var bl := Label.new()
	bl.text = "بطارية الريموت"
	bl.position = Vector2(10, 2)
	bl.add_theme_font_size_override("font_size", 12)
	bl.add_theme_constant_override("line_spacing", -12)
	_outline(bl)
	layer.add_child(bl)
	_battery_bar = ProgressBar.new()
	_battery_bar.min_value = 0.0
	_battery_bar.max_value = 1.0
	_battery_bar.value = 1.0
	_battery_bar.custom_minimum_size = Vector2(130, 12)
	_battery_bar.position = Vector2(10, 28)
	_battery_bar.show_percentage = false
	layer.add_child(_battery_bar)
	# Sticker counter with icon (top-left, fixed); icon pulses on collect
	_sticker_icon = TextureRect.new()
	_sticker_icon.texture = load("res://assets/sticker.png")
	_sticker_icon.custom_minimum_size = Vector2(18, 18)
	_sticker_icon.size = Vector2(18, 18)
	_sticker_icon.position = Vector2(10, 46)
	_sticker_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sticker_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_sticker_icon.pivot_offset = Vector2(9, 9)
	_sticker_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.add_child(_sticker_icon)
	_sticker_label = Label.new()
	_sticker_label.text = "ملصقات: 0/3"
	_sticker_label.position = Vector2(32, 44)
	_sticker_label.add_theme_font_size_override("font_size", 13)
	_sticker_label.add_theme_constant_override("line_spacing", -13)
	_outline(_sticker_label)
	layer.add_child(_sticker_label)
	# Timer (top-right anchored: stays at the edge at any aspect)
	_timer_label = Label.new()
	_timer_label.anchor_left = 1.0
	_timer_label.anchor_right = 1.0
	_timer_label.offset_left = -84
	_timer_label.offset_right = -8
	_timer_label.offset_top = 4
	_timer_label.offset_bottom = 30
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_timer_label.add_theme_font_size_override("font_size", 13)
	_timer_label.add_theme_constant_override("line_spacing", -13)
	_outline(_timer_label)
	layer.add_child(_timer_label)
	# Boss HP (top-center anchored)
	_boss_label = Label.new()
	_boss_label.anchor_left = 0.5
	_boss_label.anchor_right = 0.5
	_boss_label.offset_left = -110
	_boss_label.offset_right = 110
	_boss_label.offset_top = 2
	_boss_label.offset_bottom = 30
	_boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_label.add_theme_font_size_override("font_size", 14)
	_boss_label.add_theme_constant_override("line_spacing", -14)
	_boss_label.add_theme_color_override("font_color", Color(1.0, 0.8, 0.4))
	_outline(_boss_label)
	layer.add_child(_boss_label)
	# Bottom hint: semi-transparent dark panel, fixed bottom-center between
	# the touch buttons (left group ends x=132, right starts W-140), so the
	# text never blends into the floor. Font 12: longest hint = 274px,
	# panel inner width = 330-24 = 306px. Panel height 40 fits the 36px
	# Kufi line box (ascent 24 + descent 12) with padding.
	var hint_panel := PanelContainer.new()
	hint_panel.anchor_left = 0.5
	hint_panel.anchor_right = 0.5
	hint_panel.anchor_top = 1.0
	hint_panel.anchor_bottom = 1.0
	hint_panel.offset_left = -165
	hint_panel.offset_right = 165
	hint_panel.offset_top = -46
	hint_panel.offset_bottom = -6
	hint_panel.add_theme_stylebox_override("panel", _panel_style())
	hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hint_panel)
	_hint_label = Label.new()
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint_label.add_theme_font_size_override("font_size", 12)
	_hint_label.add_theme_constant_override("line_spacing", -12)
	_hint_label.add_theme_color_override("font_color", Color(0.88, 0.97, 0.97))
	hint_panel.add_child(_hint_label)
	# Win panel (screen-centered, fixed; transient end-of-game only)
	_win_panel = PanelContainer.new()
	_win_panel.anchor_left = 0.5
	_win_panel.anchor_right = 0.5
	_win_panel.anchor_top = 0.5
	_win_panel.anchor_bottom = 0.5
	_win_panel.offset_left = -150
	_win_panel.offset_right = 150
	_win_panel.offset_top = -55
	_win_panel.offset_bottom = 55
	_win_panel.add_theme_stylebox_override("panel", _panel_style())
	_win_panel.visible = false
	var vb := VBoxContainer.new()
	_win_text = Label.new()
	_win_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_win_text.add_theme_font_size_override("font_size", 15)
	_win_text.add_theme_constant_override("line_spacing", -10)
	vb.add_child(_win_text)
	var btn := Button.new()
	btn.text = "العب مرة أخرى"
	btn.pressed.connect(func(): get_tree().reload_current_scene())
	vb.add_child(btn)
	_win_panel.add_child(vb)
	layer.add_child(_win_panel)
	# Touch controls (positions recomputed on resize: full-screen expand)
	_touch_btn(layer, "res://assets/btn_left.png", "move_left")
	_touch_btn(layer, "res://assets/btn_right.png", "move_right")
	_touch_btn(layer, "res://assets/btn_jump.png", "jump")
	_touch_btn(layer, "res://assets/btn_rewind.png", "rewind")
	_touch_btn(layer, "res://assets/btn_pause.png", "time_pause")
	_layout_touch()
	get_tree().root.size_changed.connect(_layout_touch)

func _touch_btn(layer: CanvasLayer, tex: String, action: String) -> void:
	var b := TouchScreenButton.new()
	b.texture_normal = load(tex)
	b.texture_pressed = load(tex)
	b.action = action
	b.modulate = Color(1, 1, 1, 0.42)  # lighter so fast movement stays readable
	# Light ring frame: reads as UI, not a scene object
	var ring := Sprite2D.new()
	ring.texture = load("res://assets/btn_ring.png")
	ring.position = Vector2(24, 24)
	ring.modulate = Color(1, 1, 1, 0.55)
	ring.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.add_child(ring)
	b.pressed.connect(func():
		b.modulate = Color(1, 1, 1, 0.9)
		ring.modulate = Color(1, 1, 1, 0.95))
	b.released.connect(func():
		b.modulate = Color(1, 1, 1, 0.42)
		ring.modulate = Color(1, 1, 1, 0.55))
	layer.add_child(b)
	_touch_btns[action] = b

## Corner-anchored touch layout for any viewport width (48px buttons,
## 20px margins): left pair bottom-left, rewind/jump bottom-right,
## pause above rewind. Same size/relative positions as the 16:9 layout.
func _layout_touch() -> void:
	var vp := get_viewport_rect().size
	var by := vp.y - 68.0
	_touch_btns["move_left"].position = Vector2(16, by)
	_touch_btns["move_right"].position = Vector2(84, by)
	_touch_btns["jump"].position = Vector2(vp.x - 64, by)
	_touch_btns["rewind"].position = Vector2(vp.x - 140, by)
	_touch_btns["time_pause"].position = Vector2(vp.x - 140, by - 70)

func _pulse_sticker_icon() -> void:
	var tw := create_tween()
	tw.tween_property(_sticker_icon, "scale", Vector2(1.6, 1.6), 0.12)
	tw.tween_property(_sticker_icon, "scale", Vector2.ONE, 0.25)

func _build_crt() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_crt_mat = ShaderMaterial.new()
	_crt_mat.shader = load("res://shaders/crt.gdshader")
	rect.material = _crt_mat
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(rect)

func _process(delta: float) -> void:
	_t += delta
	for i in _torch_lights.size():
		_torch_lights[i].energy = 1.95 + sin(_t * 11.0 + float(i) * 1.7) * 0.18
	_crt_mat.set_shader_parameter("glitch", TimeSys.glitch)
	if not won:
		elapsed += delta
	_timer_label.text = _fmt_time(elapsed)
	if player:
		var x := player.global_position.x
		if x < 700.0:
			_hint_label.text = "امسك الترجيع [Q] لتركب المنصة للأعلى"
		elif x < 1350.0:
			_hint_label.text = "الإيقاف [E] يجمّد الزمن — البطارية تشحن على الأرض"
		elif x < 2000.0:
			_hint_label.text = "أوقف السهام أولاً… ثم رجّع المنصة"
		else:
			_hint_label.text = "جمّد الذراع في منتصف الضربة وتسلّقها!"
		_boss_label.text = "حارس التمثال: %d" % boss.hp if x > 2000.0 and not won else ""
		if player.global_position.y > 400.0:
			player.die()
