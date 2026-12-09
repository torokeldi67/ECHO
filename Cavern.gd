extends Node2D

const TITLES = ["Устье", "Спящий хор", "Сердце горы", "Глубокий колодец", "Лунная лестница", "Последний звон", "Затопленная штольня", "Осыпь", "Слепой хранитель"]
# Each ledge records its left edge, surface height and width.
const LEDGES = [
	[Vector3i(0,410,200),Vector3i(248,374,140),Vector3i(435,330,125),Vector3i(612,370,115),Vector3i(777,325,183)],
	[Vector3i(0,370,150),Vector3i(207,320,110),Vector3i(375,362,120),Vector3i(550,302,110),Vector3i(722,345,72),Vector3i(846,299,114)],
	[Vector3i(0,421,134),Vector3i(191,375,95),Vector3i(345,316,96),Vector3i(499,367,83),Vector3i(635,310,78),Vector3i(765,258,68),Vector3i(864,309,96)],
	[Vector3i(0,272,150), Vector3i(215,319,95), Vector3i(363,375,96), Vector3i(519,426,96), Vector3i(677,268,110), Vector3i(846,218,114)],
	[Vector3i(0,449,134), Vector3i(182,393,95), Vector3i(330,339,83), Vector3i(462,286,95), Vector3i(608,231,83), Vector3i(745,280,72), Vector3i(864,225,96)],
	[Vector3i(0,363,134), Vector3i(182,303,95), Vector3i(328,355,83), Vector3i(461,409,83), Vector3i(600,347,78), Vector3i(733,290,78), Vector3i(864,348,96)],
	[Vector3i(0,265,70),Vector3i(85,309,63),Vector3i(165,353,63),
		Vector3i(245,397,90),Vector3i(355,329,76),Vector3i(451,261,78),
		Vector3i(545,305,62),Vector3i(622,349,62),Vector3i(701,393,82),
		Vector3i(803,325,58),Vector3i(880,257,80)],
	[Vector3i(0,390,134),Vector3i(191,353,78),Vector3i(323,318,83),Vector3i(463,365,78),Vector3i(601,325,83),Vector3i(741,279,78),Vector3i(877,325,83)],
	[Vector3i(0,410,200),Vector3i(200,410,200),Vector3i(400,410,200),Vector3i(600,410,200),Vector3i(800,410,160)]
]
const MINT = Color("#83f9dd")
const GOLD = Color("#ffcf7d")
const CORAL = Color("#ff877e")
# The first span bridges a safe practice gap. Later spans carry crystals.
const SPANS = [Vector3i(200,410,48), Vector3i(550,302,110), Vector3i(765,258,68), Vector3i(519,426,96), Vector3i(182,393,95), Vector3i(733,290,78)]
const ROOSTS = [
	[], [Vector2(485,186)], [Vector2(485,186),Vector2(742,150)],
	[Vector2(404,187),Vector2(728,215)], [Vector2(397,160),Vector2(832,68)],
	[Vector2(291,154),Vector2(565,212),Vector2(819,146)],
	[Vector2(470,160)], [Vector2(720,170)], []
]
const WELL := 3
const MOON := 4
const BELFRY := 5
const TIDE := 6
const SCREE := 7
const ARENA := 8
enum BossState { TRACK, WARN, DASH, OPEN, DEFEATED }
const BOSS_HEALTH := [3,5,7]
var tide_time := 0.0
const TIDE_PERIOD := 3.2
const SUBMERSION_LIMIT := 0.5
var submerged_for := 0.0
var crumbling := {}
var guardian := Vector2.ZERO
var guardian_target := Vector2.ZERO
var boss_state := BossState.TRACK
var boss_time := 0.0
var boss_hp := 0

func waterline() -> float:
	return 402.0+86.0*cos(TAU*tide_time/TIDE_PERIOD)

func update_new_level(dt: float):
	match level:
		TIDE:
			tide_time += dt
			submerged_for = submerged_for+dt if hero.y-18 >= waterline() else 0.0
			if submerged_for+0.00001 >= SUBMERSION_LIMIT: lose("Ты не успел вынырнуть.")
		SCREE:
			for slab in crumbling:
				crumbling[slab] = maxf(0,crumbling[slab]-dt)
			for i in [1,3,5]:
				var slab: Vector3i = LEDGES[level][i]
				if grounded and hero.y==slab.y and hero.x>=slab.x-6 and hero.x<=slab.x+slab.z+6 and not crumbling.has(slab):
					crumbling[slab] = 0.72
		ARENA:
			update_boss(dt)

func update_boss(dt: float):
	var body := hero-Vector2(0,18)
	boss_time -= dt
	match boss_state:
		BossState.TRACK:
			var perch := Vector2(clampf(body.x+140 if guardian.x>body.x else body.x-140,30,930),body.y-72)
			guardian = guardian.move_toward(perch,dt*180)
			if boss_time<=0:
				guardian_target = Vector2(clampf(body.x+signf(body.x-guardian.x)*75,12,948),body.y)
				boss_state = BossState.WARN
				boss_time = 0.78 if difficulty==Difficulty.EASY else 0.55
				tone(120)
		BossState.WARN:
			if boss_time<=0: boss_state = BossState.DASH
		BossState.DASH:
			guardian = guardian.move_toward(guardian_target,dt*(560 if difficulty==Difficulty.HARD else 440))
			if guardian.distance_to(body)<27:
				lose("Слепой хранитель настиг тебя.",true)
			elif guardian==guardian_target:
				boss_time = 2.8 if difficulty==Difficulty.EASY else 2.15
				boss_state = BossState.OPEN
		BossState.OPEN:
			if boss_time<=0:
				boss_state = BossState.TRACK
				boss_time = 0.95

const BELLS := [Vector2(230,274), Vector2(503,380), Vector2(772,261)]
enum Difficulty { EASY, NORMAL, HARD }
const RULES = ["Без хранителей. Возрождение на текущем уровне.",
	"Обычные хранители. Контрольные точки: через уровень.",
	"Быстрые хранители. Одна жизнь."]
const PHASE_NAMES = ["Серебро","Янтарь","Аметист"]
const PHASE_COLORS = [Color("#bfd7ff"), GOLD, Color("#de9dff")]
var difficulty := Difficulty.NORMAL
var score := [1,0,2]
var phase_order := [0,1,2]
var phase_step := 0
var ledge_notes := [0,1,2]
var bell_notes := [0,1,2]
var recent_notes: Array = []
var puzzle_history := ConfigFile.new()
const HISTORY_PATH := "user://puzzles.cfg"

func physical_route(layout: Array, sequence: Array) -> Array:
	var route := []
	for note in sequence: route.append(layout.find(note))
	return route

func roll_puzzle(room: int):
	if room != MOON and room != BELFRY: return
	var section := "moon" if room == MOON else "bells"
	var layout: Array = puzzle_history.get_value(section,"layout",[0,1,2]).duplicate()
	var previous: Array = puzzle_history.get_value(section,"sequence",[0,1,2])
	var last_route := physical_route(layout,previous)
	shuffle_new(layout)
	var sequence: Array
	while true:
		sequence = [0,1,2]
		if room == BELFRY: sequence.append(randi_range(0,2))
		sequence.shuffle()
		if sequence != previous and physical_route(layout,sequence) != last_route: break
	if room == MOON:
		ledge_notes = layout
		phase_order = sequence
	else:
		bell_notes = layout
		score = sequence
	puzzle_history.set_value(section,"layout",layout)
	puzzle_history.set_value(section,"sequence",sequence)
	puzzle_history.save(HISTORY_PATH)


func shuffle_new(order: Array):
	var previous := order.duplicate()
	while previous == order:
		order.shuffle()

const CAVE_TINTS = [Color("#87ccce"),Color("#c39cda"),Color("#d6ae81"),Color("#88accf")]
var cave_palette := 0
var canopy_offset := 0.0
var formations: Array[Vector2] = []

func dress_run():
	cave_palette = (cave_palette+randi_range(1,CAVE_TINTS.size()-1)) % CAVE_TINTS.size()
	canopy_offset = randf_range(0,30)
	formations.clear()
	for i in 15:
		formations.append(Vector2(i*72+randf_range(-24,24),randf_range(28,126)))

func new_run():
	dress_run()
	lesson = Lesson.ECHO
	start(0)

func retry_level() -> int:
	match difficulty:
		Difficulty.EASY: return level
		Difficulty.NORMAL: return level - level % 2
		_: return 0

func retry():
	if difficulty == Difficulty.HARD: new_run()
	else: start(retry_level())
const NOTES := [392,523,659]
const BELL_NAMES := ["I", "II", "III"]

var played := 0
var ringing := -1
var ring_time := 0.0
var gust := 0.0

func moon_solid(index: int) -> bool:
	return index % 2 == 0 or ledge_notes[index >> 1] == phase_order[phase_step]

func mission_echo():
	match level:
		SCREE:
			for slab in crumbling.keys():
				if origin.distance_to(Vector2(slab.x+slab.z*0.5,slab.y)) < 390:
					crumbling.erase(slab)
		ARENA:
			if boss_state==BossState.OPEN and decoy and origin.distance_to(guardian)<32:
				boss_hp -= 1
				tone(195)
				boss_state = BossState.DEFEATED if boss_hp==0 else BossState.TRACK
				boss_time = 0.95
		WELL:
			if hero.x >= 510 and hero.x <= 625 and hero.y > 235:
				velocity.y = -715
				grounded = false
				grace = 0
				gust = 1.1
				tone(220)
		MOON:
			phase_step = (phase_step+1) % 3
			tone(NOTES[phase_order[phase_step]])
		BELFRY:
			for i in BELLS.size():
				if origin.distance_to(BELLS[i]) > 100: continue
				ringing = i
				ring_time = 0.9
				var note: int = bell_notes[i]
				if played < score.size():
					recent_notes.append(note)
					while recent_notes != score.slice(0,recent_notes.size()):
						recent_notes.pop_front()
					played = recent_notes.size()
				tone(NOTES[note])
				break

const SPAN_SECONDS := 3.2
var span_left := 0.0
var facing := 1
var decoy := false
var used_decoy := false
var mode = "menu"
var level = 0
var hero := Vector2.ZERO # foot position
var velocity := Vector2.ZERO
var grounded := false
var crystals: Array[Vector2] = []
var roosts: Array[Vector2] = []
var moths: Array[Vector2] = []
var targets: Array[Vector2] = []
var alarm := 0.0
var detected_left := 0.0
var danger_glow := 0.0
var warning_voice := AudioStreamPlayer.new()

const CALLS = [preload("res://Audio/Wing.wav"), preload("res://Audio/Chime.wav"), preload("res://Audio/Croak.wav"), preload("res://Audio/Whistle.wav"), preload("res://Audio/Knock.wav"), preload("res://Audio/Glass.wav"), preload("res://Audio/Moan.wav"), preload("res://Audio/Rustle.wav"), preload("res://Audio/Toll.wav"), preload("res://Audio/Trill.wav")]
var call_bag: Array = []
var last_call := -1
var pursuit := AudioStreamPlayer.new()
const CAPTURE_SECONDS := 1.74
var shade_left := 0.0

func reset_chase():
	warning_voice.stop()
	pursuit.stop()
	shade_left = 0.0

func next_call():
	if call_bag.is_empty():
		call_bag = range(CALLS.size())
		call_bag.shuffle()
		if call_bag.back() == last_call:
			call_bag.push_front(call_bag.pop_back())
	last_call = call_bag.pop_back()
	warning_voice.stream = CALLS[last_call]

func detected(seconds: float):
	if detected_left <= 0 and danger_glow < 0.12:
		next_call()
		warning_voice.play()
	if not pursuit.playing:
		pursuit.volume_db = -32
		pursuit.play()
	detected_left = maxf(detected_left,seconds)

func draw_danger():
	if danger_glow <= 0: return
	for band in 24:
		var inset := float(band*2)
		var opacity := 0.54*danger_glow*pow(1.0-band/24.0,2.0)
		draw_rect(Rect2(inset+1,inset+1,958-2*inset,538-2*inset),Color(0.88,0.07,0.13,opacity),false,2)

var wave := 10.0
const DECOY_RANGE := 195.0
var origin := Vector2.ZERO

func decoy_target(cursor: Vector2) -> Vector2:
	var center := hero - Vector2(0,12)
	var direction := (cursor-center).limit_length(DECOY_RANGE)
	return (center+direction).clamp(Vector2.ZERO,Vector2(960,540))

func draw_decoy_aim():
	var center := hero - Vector2(0,12)
	var target := decoy_target(get_local_mouse_position())
	var tint := GOLD if wave >= 1.3 else Color.SLATE_GRAY
	draw_arc(center,DECOY_RANGE,0,TAU,128,Color(tint,0.33),1,true)
	if center.distance_to(target)>2:
		draw_dashed_line(center,target,Color(tint,0.48),1,5)
	draw_arc(target,7,0,TAU,32,tint,1.5,true)
	draw_circle(target,2,tint)

var elapsed := 0.0
var grace := 0.0
var jump_buffer := 0.0
enum Lesson { ECHO, JUMP, CRYSTAL, DONE }
var lesson := Lesson.ECHO
var reason := ""
var speaker := AudioStreamPlayer.new()

func _ready():
	if FileAccess.file_exists(HISTORY_PATH): puzzle_history.load(HISTORY_PATH)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(speaker)
	add_child(warning_voice)
	warning_voice.volume_db = -4
	add_child(pursuit)
	pursuit.stream = preload("res://Audio/Pursuit.wav")
	pursuit.finished.connect(func():
		if mode == "play" and detected_left > 0: pursuit.play())

func tone(frequency: float):
	var samples := PackedByteArray()
	for i in 5600:
		var t := i / 16000.0
		var value := sin(TAU*frequency*t) + 0.3*sin(TAU*frequency*1.5*t)
		samples.append(clampi(roundi(128 + 55*value*exp(-10*t)*minf(t*160,1)),0,255))
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_8_BITS
	sound.mix_rate = 16000
	# Godot stores signed PCM.
	for i in samples.size():
		samples[i] = (samples[i]+128)%256
	sound.data = samples
	speaker.stream = sound
	speaker.play()

func start(index: int):
	level = index
	tide_time = 0
	submerged_for = 0.0
	crumbling.clear()
	guardian = Vector2(345,282)
	guardian_target = guardian
	boss_hp = BOSS_HEALTH[difficulty]
	boss_state = BossState.TRACK
	boss_time = 1.4
	roll_puzzle(level)
	recent_notes.clear()
	phase_step = 0
	played = 0
	ringing = -1
	ring_time = 0
	gust = 0
	mode = "play"
	span_left = 0
	facing = 1
	decoy = false
	used_decoy = false
	hero = Vector2(50,LEDGES[level][0].y)
	velocity = Vector2.ZERO
	grounded = true
	grace = 0.1
	jump_buffer = 0
	crystals.clear()
	var gem_ledges := [3,8] if level == TIDE else range(1,LEDGES[level].size()-1,2)
	for i in gem_ledges:
		var p: Vector3i = LEDGES[level][i]
		crystals.append(Vector2(p.x+p.z*0.5,p.y-22))
	if level in [BELFRY,ARENA]: crystals.clear()
	roosts.clear()
	if difficulty != Difficulty.EASY and level != ARENA:
		for roost in ROOSTS[level]:
			roosts.append(roost)
		if difficulty == Difficulty.HARD and level > 0:
			for extra in [Vector2(245,190),Vector2(775,185)]:
				if roosts.size() == 3: break
				roosts.append(extra)
	moths = roosts.duplicate()
	targets = roosts.duplicate()
	alarm = 0
	detected_left = 0
	danger_glow = 0
	reset_chase()
	wave = 10

func _unhandled_key_input(event: InputEvent):
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_1, KEY_2, KEY_3:
			if mode == "menu": difficulty = event.physical_keycode - KEY_1
		KEY_ESCAPE:
			reset_chase()
			mode = "menu"
		KEY_R:
			if mode in ["play","lost"]: retry()
		KEY_ENTER, KEY_SPACE, KEY_W:
			if mode == "menu" or mode == "won":
				new_run()
			elif mode == "lost": retry()
			elif mode == "play": jump_buffer = 0.13
		KEY_E:
			send_echo(Input.is_physical_key_pressed(KEY_S),get_local_mouse_position())

func _unhandled_input(event: InputEvent):
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if mode == "play":
			send_echo(true,make_input_local(event).position)
			get_viewport().set_input_as_handled()

func send_echo(is_decoy: bool, cursor: Vector2):
	if mode != "play" or wave < 1.3: return
	origin = hero - Vector2(0,12)
	decoy = is_decoy
	if decoy:
		origin = decoy_target(cursor)
		used_decoy = true
	wave = 0
	tone(485 if decoy else 330)
	mission_echo()
	if level < WELL:
		var span: Vector3i = SPANS[level]
		if origin.distance_to(Vector2(span.x+span.z*0.5,span.y)) < 350:
			span_left = SPAN_SECONDS
	if level == 0 and lesson == Lesson.ECHO:
		lesson = Lesson.JUMP
	if level == BELFRY and ring_time > 0:
		alarm = 0
		detected_left = 0
		return
	for i in moths.size():
		if moths[i].distance_to(origin) < 365:
			targets[i] = origin
			alarm = 2.2
			if not decoy: detected(2.2)

func surfaces() -> Array:
	var result: Array = LEDGES[level].duplicate()
	if level >= WELL:
		if level == SCREE:
			for slab in crumbling:
				if crumbling[slab]<=0: result.erase(slab)
		if level == MOON:
			for i in result.size():
				if not moon_solid(i): result[i] = null
			result = result.filter(func(p): return p != null)
		return result
	if level == 0:
		if span_left > 0: result.append(SPANS[level])
	elif span_left <= 0:
		result.erase(SPANS[level])
	return result

func gate_open() -> bool:
	if level == ARENA: return boss_state==BossState.DEFEATED
	return crystals.is_empty() and (level != BELFRY or played == score.size())

func exit_point() -> Vector2:
	var end: Vector3i = LEDGES[level].back()
	return Vector2(925,end.y)

func _physics_process(dt: float):
	elapsed += dt
	queue_redraw()
	if mode == "caught":
		shade_left = maxf(0,shade_left-dt)
		if shade_left == 0: mode = "lost"
		return
	if mode != "play": return
	update_new_level(dt)
	if mode != "play": return
	span_left = maxf(0,span_left-dt)
	wave += dt
	gust = maxf(0,gust-dt)
	ring_time = maxf(0,ring_time-dt)
	alarm = maxf(0,alarm-dt)
	detected_left = minf(alarm,maxf(0,detected_left-dt))
	danger_glow = move_toward(danger_glow,1.0 if detected_left>0 else 0.0,dt*(7 if detected_left>0 else 2.5))
	if pursuit.playing:
		pursuit.volume_db = move_toward(pursuit.volume_db,-10 if detected_left > 0 else -48,dt*50)
		if pursuit.volume_db <= -48: pursuit.stop()
	var old := hero
	var axis := int(Input.is_physical_key_pressed(KEY_D))-int(Input.is_physical_key_pressed(KEY_A))
	var quiet := Input.is_physical_key_pressed(KEY_S)
	if axis != 0: facing = axis
	velocity.x = axis*(118 if quiet else 270)
	grace = 0.1 if grounded else maxf(0,grace-dt)
	if jump_buffer > 0 and grace > 0:
		velocity.y = -445
		if level == 0 and lesson == Lesson.JUMP:
			lesson = Lesson.CRYSTAL
		grace = 0
		jump_buffer = 0
	jump_buffer -= dt
	velocity.y += 1030*dt
	hero += velocity*dt
	hero.x = clampf(hero.x,8,952)
	grounded = false
	for p in surfaces():
		if hero.x+6 >= p.x and hero.x-6 <= p.x+p.z and old.y <= p.y and hero.y >= p.y and velocity.y >= 0:
			hero.y = p.y
			velocity.y = 0
			grounded = true
	var hard := difficulty == Difficulty.HARD
	for i in moths.size():
		if grounded and axis != 0 and not quiet and moths[i].distance_to(hero) < (295 if hard else 94):
			targets[i] = hero-Vector2(0,10)
			alarm = 1
			detected(1.0)
		moths[i] = moths[i].move_toward(targets[i] if alarm>0 else roosts[i],dt*((245 if hard else 102) if alarm>0 else (98 if hard else 55)))
		if moths[i].distance_to(hero-Vector2(0,12))<15:
			lose("Хранитель поймал тебя.",true)
			return
	if hero.y > 555:
		lose("Под ногами оказалась пропасть.")
		return
	for i in range(crystals.size()-1,-1,-1):
		if crystals[i].distance_to(hero-Vector2(0,13)) < 24:
			crystals.remove_at(i)
			tone(660)
			if level == 0 and lesson == Lesson.CRYSTAL:
				lesson = Lesson.DONE
	if gate_open() and hero.distance_to(exit_point()) < 24:
		if level == LEDGES.size()-1:
			reset_chase()
			mode = "won"
			tone(880)
		else: start(level+1)

func lose(message: String, caught_by_guardian := false):
	reset_chase()
	mode = "lost"
	if caught_by_guardian and difficulty == Difficulty.HARD:
		mode = "caught"
		shade_left = CAPTURE_SECONDS
		warning_voice.stream = preload("res://Audio/Swoop.wav")
		warning_voice.play()
	else:
		tone(90)
	reason = message

func label(at: Vector2, message: String, size: int, color: Color):
	draw_string(ThemeDB.fallback_font,at,message,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

const SCOUT = preload("res://Pilgrim.svg")
const WARDEN = preload("res://Nightwing.svg")
const SHARD = preload("res://Dew.svg")
const BEACON = preload("res://Shrine.svg")

func sprite(texture: Texture2D, feet: Vector2, scale_factor: int, tint: Color):
	var size_px := Vector2(18,18)*scale_factor
	var corner := (feet-Vector2(size_px.x/2,size_px.y)).round()
	draw_texture_rect(texture,Rect2(corner,size_px),false,tint)

const BACKDROPS = [preload("res://Scenery/Deep0.svg"), preload("res://Scenery/Deep1.svg"), preload("res://Scenery/Deep2.svg"), preload("res://Scenery/Deep3.svg"), preload("res://Scenery/Deep4.svg"), preload("res://Scenery/Deep5.svg")]
const ROCKS = {
	78: preload("res://Scenery/Ledge78.svg"),
	200: preload("res://Scenery/Ledge200.svg"),
	140: preload("res://Scenery/Ledge140.svg"),
	125: preload("res://Scenery/Ledge125.svg"),
	115: preload("res://Scenery/Ledge115.svg"),
	183: preload("res://Scenery/Ledge183.svg"),
	150: preload("res://Scenery/Ledge150.svg"),
	110: preload("res://Scenery/Ledge110.svg"),
	120: preload("res://Scenery/Ledge120.svg"),
	72: preload("res://Scenery/Ledge72.svg"),
	114: preload("res://Scenery/Ledge114.svg"),
	134: preload("res://Scenery/Ledge134.svg"),
	95: preload("res://Scenery/Ledge95.svg"),
	96: preload("res://Scenery/Ledge96.svg"),
	83: preload("res://Scenery/Ledge83.svg"),
}

const CAPTURE_FACE = preload("res://Scenery/HushMask.svg")

func _draw():
	if mode == "caught":
		var age := CAPTURE_SECONDS-shade_left
		var lunge := smoothstep(0.45,0.59,age)
		var fade := 1.0-smoothstep(1.27,CAPTURE_SECONDS,age)
		draw_rect(Rect2(0,0,960,540),Color("#0b0811"))
		var drift := smoothstep(0.59,1.28,age)
		var focus := Vector2(332+149*lunge+12*drift,214+38*lunge)
		var zoom := 0.34+2.50*lunge+0.26*drift
		draw_set_transform(focus,lerpf(-0.26,0.035,lunge),Vector2.ONE*zoom)
		draw_texture_rect(CAPTURE_FACE,Rect2(-220,-160,440,320),false,Color(1,1,1,lunge*fade))
		for eye in [Vector2(-33,-4),Vector2(31,-7)]:
			draw_circle(eye,2.7,Color(1,.75,.49,fade*(1-lunge)))
		draw_set_transform(Vector2.ZERO)
		var sweep := smoothstep(0.52,0.91,age)*fade
		for side in [-1,1]:
			if sweep<=0.001: break
			var edge := 0.0 if side==1 else 960.0
			draw_set_transform(Vector2(edge,0),0,Vector2(side,1))
			draw_colored_polygon(PackedVector2Array([Vector2.ZERO,Vector2(155*sweep,0),Vector2(56*sweep,175),Vector2(92*sweep,152),Vector2(29*sweep,329),Vector2(65*sweep,310),Vector2(110*sweep,540),Vector2(0,540)]),Color(.035,.028,.05,sweep))
		draw_set_transform(Vector2.ZERO)
		return
	if mode != "play":
		draw_menu()
		return
	var accent: Color = CAVE_TINTS[cave_palette]
	draw_texture(BACKDROPS[level if level<TIDE else [3,1,2][level-TIDE]],Vector2(-canopy_offset-hero.x*0.042,0),accent)
	for root_point in formations:
		var x := fposmod(root_point.x+level*151-hero.x*0.064,1080)-60
		var tip := Vector2(x+8,root_point.y)
		draw_polyline(PackedVector2Array([Vector2(x,0),Vector2(x-3,tip.y*0.64),tip]),Color(accent,0.17),1.2,true)
		draw_colored_polygon(PackedVector2Array([tip-Vector2(3,6),tip-Vector2(0,11),tip+Vector2(3,-6),tip]),Color(accent,0.38))
		draw_circle(tip+Vector2(4*sin(elapsed+root_point.y),12),1.4,Color(accent,0.36))
	var light := 1.0-smoothstep(0.70,1.0,wave)
	var radius := minf(520,wave*1850) if wave < 1.0 else -1.0
	for i in LEDGES[level].size():
		var p: Vector3i = LEDGES[level][i]
		if level < WELL and p == SPANS[level]: continue
		if level == MOON and not moon_solid(i): continue
		if level == SCREE and crumbling.get(p,1.0)<=0: continue
		var rock: Texture2D = ROCKS.get(p.z,ROCKS[150])
		var ratio := float(rock.get_width())/p.z
		for offset in range(0,p.z,4):
			var width := mini(4,p.z-offset)
			var surface := Vector2(p.x+offset+width*0.5,p.y)
			var foot_light := 0.65*(1.0-smoothstep(15,74,surface.distance_to(hero)))
			var echo_light := light*(1.0-smoothstep(radius-12,radius,surface.distance_to(origin)))
			var strength := maxf(foot_light,echo_light)
			if strength <= 0: continue
			var tile := Vector2(width,rock.get_height())
			draw_texture_rect_region(rock,Rect2(Vector2(p.x+offset,p.y-17),tile),Rect2(offset*ratio,0,width*ratio,tile.y),Color(1,1,1,strength))

	if level < WELL: draw_span()
	else: draw_mission()
	if decoy and wave < 1:
		var shimmer := Color(GOLD,1.0-wave)
		draw_arc(origin,7+3*sin(wave*20),0,TAU,32,shimmer,2,true)
		for side in [-1,1]:
			draw_arc(origin,14+wave*14,side*PI/2-0.6,side*PI/2+0.6,12,shimmer,1,true)
	var tint := Color(1,1,1,light)
	for c in crystals:
		if c.distance_to(origin)<=radius:
			sprite(SHARD,c+Vector2(0,8+round(2*sin(elapsed*3))),2,tint)
	if exit_point().distance_to(origin)<=radius:
		sprite(BEACON,exit_point(),3,tint if gate_open() else Color(.65,.60,.75,light))
	for m in moths:
		if m.distance_to(origin)<=radius:
			sprite(WARDEN,m+Vector2(0,9+round(2*sin(elapsed*8))),2,tint)
	var hero_light := light if (hero-Vector2(0,12)).distance_to(origin)<=radius else 0.0
	var walking := grounded and absf(velocity.x)>0
	var bob := -absf(sin(elapsed*13))*1.7 if walking else 0.0
	draw_set_transform(hero+Vector2(0,bob),0,Vector2(facing,1))
	sprite(SCOUT,Vector2.ZERO,2,Color(1,1,1,maxf(0.56,hero_light)))
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	if radius>0 and radius<520:
		draw_arc(origin,radius,0,TAU,160,Color(.63,.84,.84,.55),1.5,true)
	if Input.is_physical_key_pressed(KEY_S): draw_decoy_aim()
	draw_danger()
	label(Vector2(30,37),"%d/%d   %s" % [level+1,TITLES.size(),TITLES[level]],20,MINT)
	if level == ARENA:
		label(Vector2(710,37),"Хранитель   %d / %d" % [boss_hp,BOSS_HEALTH[difficulty]],17,GOLD)
	elif level == BELFRY:
		label(Vector2(710,37),"Ноты   %d / %d" % [played,score.size()],17,GOLD)
	else: label(Vector2(710,37),"Кристаллов осталось   %d" % crystals.size(),17,GOLD)

	if span_left > 0:
		label(Vector2(411,38),"Мост   %.1f с" % span_left,17,GOLD if span_left < 1 else MINT)
	if level > 0 and level < WELL and not used_decoy and not moths.is_empty():
		label(Vector2(30,505),"Наведи курсор и тапни по трекпаду, чтобы отвлечь хранителя. S покажет дальность.",18,MINT)
	if level == 0:
		match lesson:
			Lesson.ECHO:
				label(Vector2(30,505),"Нажми E. Волна осветит путь и разбудит мост через первый разлом.",19,MINT)
			Lesson.JUMP:
				label(Vector2(30,505),"Иди вправо на D. У края нажми пробел или W, чтобы перепрыгнуть пропасть.",18,MINT)
			Lesson.CRYSTAL:
				label(Vector2(30,505),"Коснись светлого кристалла. Нажимай E, чтобы снова увидеть путь.",18,MINT)

func draw_mission():
	match level:
		TIDE:
			var y := waterline()
			draw_rect(Rect2(0,y,960,540-y),Color(.10,.33,.46,.59))
			draw_line(Vector2(0,y),Vector2(960,y),Color("#5bb2bd"),2,true)
			if submerged_for > 0:
				label(Vector2(403,38),"ВЫПРЫГИВАЙ",17,CORAL)
			label(Vector2(30,505),"Два спуска по три ступени. В отлив бери кристалл на дне и прыгай наверх.",18,MINT)
		SCREE:
			for slab in crumbling:
				var solid: bool = crumbling[slab]>0
				draw_dashed_line(Vector2(slab.x,slab.y),Vector2(slab.x+slab.z,slab.y),
					CORAL if solid else Color("#617275"),2,8)
			label(Vector2(30,505),"Уступы осыпаются под ногами. Прыгай сразу. E восстанавливает ближайшие.",18,MINT)
		ARENA:
			var hint := "Красная линия покажет выпад. Уйди с её пути."
			if boss_state in [BossState.WARN,BossState.DASH]:
				draw_dashed_line(guardian,guardian_target,Color(CORAL,0.8),2,8)
			if boss_state==BossState.OPEN:
				draw_arc(guardian,28,0,TAU,36,MINT,2,true)
				hint = "Хранитель оглушён. Наведи курсор на бирюзовое кольцо и тапни!"
			if boss_state!=BossState.DEFEATED:
				sprite(WARDEN,guardian+Vector2(0,35),5,Color.WHITE if boss_state==BossState.OPEN else Color("#cbadaf"))
			else:
				hint = "Хранитель повержен. Выход справа."
			label(Vector2(30,505),hint,18,MINT)
		WELL:
			for i in 40:
				var x := 518+fmod(i*37.7,100)
				var y := 423-fmod(i*29+elapsed*(60+gust*170),235)
				draw_line(Vector2(x,y),Vector2(x+2,y-5-gust*13),Color(.55,.89,.91,.24+gust*.36),1.4,true)
			label(Vector2(30,505),"Уступ слишком высок. Нажми E в потоке над дном колодца.",18,MINT)
		MOON:
			for i in [1,3,5]:
				var p: Vector3i = LEDGES[level][i]
				var active := moon_solid(i)
				var phase_id: int = ledge_notes[i >> 1]
				var hue: Color = PHASE_COLORS[phase_id]
				draw_dashed_line(Vector2(p.x,p.y),Vector2(p.x+p.z,p.y),Color(hue,0.85 if active else 0.25),2,5)
				var mark := Vector2(p.x+p.z*0.5,p.y+12)
				label(mark,BELL_NAMES[phase_id],13,hue)
			label(Vector2(30,505),"Фаза %s · %s     E → %s" % [BELL_NAMES[phase_order[phase_step]], PHASE_NAMES[phase_order[phase_step]], PHASE_NAMES[phase_order[(phase_step+1)%3]]],18,MINT)
		BELFRY:
			for i in BELLS.size():
				var b: Vector2 = BELLS[i]
				var wobble := sin(ring_time*22)*ring_time*0.32 if ringing == i else 0.0
				draw_line(b-Vector2(0,65),b-Vector2(0,12),Color("#68717e"),1,true)
				draw_set_transform(b-Vector2(0,12),wobble)
				draw_colored_polygon(PackedVector2Array([Vector2(-2,0),Vector2(-7,4),Vector2(-9,17),Vector2(-13,21),Vector2(13,21),Vector2(9,17),Vector2(7,4),Vector2(2,0)]),Color("#c09c72"))
				draw_circle(Vector2(0,22),3,GOLD)
				draw_set_transform(Vector2.ZERO)
				label(b+Vector2(-9,-20),BELL_NAMES[bell_notes[i]],15,GOLD)
			var symbols := PackedStringArray()
			for note in score: symbols.append(BELL_NAMES[note])
			var hint := "Мелодия   %s     •     E у колокола или тап по цели" % " → ".join(symbols)
			if played == score.size(): hint = "Маяк услышал мелодию. Возвращайся к свету справа."
			label(Vector2(30,505),hint,17,MINT)

func draw_span():
	var span: Vector3i = SPANS[level]
	var left := Vector2(span.x,span.y)
	var right := left+Vector2(span.z,0)
	var color := Color("#a3e5e5")
	if span_left <= 0:
		# A pair of faint notes marks where the bridge can be awakened.
		for end in [left,right]:
			if hero.distance_to(end) < 145:
				draw_arc(end,4,-PI,0,12,Color(color,0.45),1,true)
		return
	var fade := clampf(span_left*2,0.22,1)
	var glow := Color(GOLD if span_left<1 else color,fade)
	draw_line(left,right,glow,2,true)
	for i in range(0,span.z,4):
		var a := left+Vector2(i,6+4*sin(i*0.14+elapsed*4))
		var b := left+Vector2(mini(i+4,span.z),6+4*sin((i+4)*0.14+elapsed*4))
		draw_line(a,b,Color(glow,fade*0.65),1,true)
	for end in [left,right]:
		draw_arc(end,5,0,TAU,20,glow,1.5,true)

func draw_fallen_bell():
	draw_rect(Rect2(0,0,960,540),Color("#1e1724"))
	# A fallen bell lies in a bed of ash; the empty rope still swings.
	var end := Vector2(244+sin(elapsed*1.6)*5,228)
	draw_line(Vector2(240,0),end,Color("#785660"),2,true)
	draw_polyline(PackedVector2Array([end+Vector2(-4,8),end,end+Vector2(4,6)]),Color("#b48b83"),1.5,true)
	draw_colored_polygon(PackedVector2Array([Vector2(0,417),Vector2(145,387),Vector2(245,396),Vector2(329,375),Vector2(480,428),Vector2(960,485),Vector2(960,540),Vector2(0,540)]),Color("#392832"))
	draw_set_transform(Vector2(244,387),-0.47)
	draw_colored_polygon(PackedVector2Array([Vector2(-65,-7),Vector2(-44,-27),Vector2(-28,-70),Vector2(-10,-80),Vector2(9,-78),Vector2(26,-58),Vector2(42,-22),Vector2(62,-10),Vector2(62,-4),Vector2(-65,0)]),Color("#986f69"))
	draw_polyline(PackedVector2Array([Vector2(-8,-76),Vector2(5,-56),Vector2(-5,-43),Vector2(12,-25),Vector2(3,-5)]),Color("#392832"),3,true)
	draw_set_transform(Vector2.ZERO)

const LOSS_ART = [preload("res://Scenery/Loss0.svg"), preload("res://Scenery/Loss1.svg"), preload("res://Scenery/Loss2.svg"), preload("res://Scenery/Loss3.svg"), preload("res://Scenery/Loss4.svg")]
const LOSS_BACK = [Color("#12212a"), Color("#1c1b31"), Color("#241c2d"), Color("#101e30"), Color("#161e38"), Color("#1e1724")]
const LOSS_INK = [Color("#83b9a4"), Color("#ac9ac7"), Color("#daa9ac"), Color("#84c2cb"), Color("#bec7ef"), Color("#db9e96")]
const LOSS_TITLES = ["Споры осели", "Хор умолк", "Разлом", "На глубине", "Безлунье", "Тишина"]

func draw_loss():
	var art_right: bool = level in [1,3]
	var x := 66 if art_right else 475
	if level == BELFRY or level >= TIDE:
		draw_fallen_bell()
	else:
		draw_rect(Rect2(0,0,960,540),LOSS_BACK[level])
		draw_texture(LOSS_ART[level],Vector2(520 if art_right else 0,0))
	var ink: Color = LOSS_INK[mini(level,BELFRY)]
	label(Vector2(x,166),TITLES[level].to_upper(),17,ink)
	label(Vector2(x-3,243),(LOSS_TITLES[level] if level<TIDE else ["Прилив","Осыпавшийся путь","Гул затих"][level-TIDE]),57,ink.lightened(0.65))
	label(Vector2(x,289),reason,20,Color("#d3ced5"))
	var retry_text := "Enter   /   С уровня %d" % (retry_level()+1)
	if difficulty == Difficulty.HARD: retry_text = "Enter   /   Новый забег"
	draw_line(Vector2(x,327),Vector2(x+52,327),ink,2)
	label(Vector2(x,373),retry_text,21,ink)
	label(Vector2(x,408),"Esc   /   В меню",16,Color("#aba9b5"))

func draw_victory():
	draw_rect(Rect2(0,0,960,540),Color("#314759"))
	for i in 36:
		draw_rect(Rect2(0,i*15,960,15),Color("#314759").lerp(Color("#ddaa80"),i/35.0))
	draw_circle(Vector2(715,269),52,Color("#ffe3ad"))
	draw_colored_polygon(PackedVector2Array([Vector2(0,358),Vector2(180,274),Vector2(340,345),Vector2(565,258),Vector2(705,312),Vector2(829,279),Vector2(960,321),Vector2(960,540),Vector2(0,540)]),Color("#566071"))
	for i in TITLES.size():
		var base := Vector2(63+i*104,388-12*sin(i))
		sprite(BEACON,base,2,Color("#ffdfa6"))
		draw_circle(base-Vector2(0,37),2.5,Color("#ffe9a7"))
	draw_colored_polygon(PackedVector2Array([Vector2(0,421),Vector2(190,403),Vector2(375,424),Vector2(601,411),Vector2(778,386),Vector2(960,402),Vector2(960,540),Vector2(0,540)]),Color("#273846"))
	sprite(SCOUT,Vector2(785,388),3,Color.WHITE)
	label(Vector2(62,105),"ВЫХОД ИЗ ГОРЫ ОТКРЫТ",16,Color("#ffdfab"))
	label(Vector2(56,195),"Рассвет",78,Color("#fff3d7"))
	label(Vector2(62,236),"Ты нашёл выход из горы.",22,Color.WHITE)
	label(Vector2(62,478),"Enter   /   Пройти снова       Esc   /   В меню",19,Color("#ffe6be"))

func draw_menu():
	if mode == "lost":
		draw_loss()
		return
	if mode == "won":
		draw_victory()
		return
	draw_rect(Rect2(0,0,960,540),Color("#151423"))
	for i in 28:
		var x := float(i*38)
		var length := 25+90*absf(sin(i*1.8))
		draw_colored_polygon(PackedVector2Array([Vector2(x-47,0),Vector2(x+31,0),Vector2(x+7,length*0.46),Vector2(x-2,length)]),Color("#243040"))
	for i in 70:
		var mote := Vector2(fmod(53+i*137.6,960),fmod(i*i*13.7+elapsed*3,540))
		draw_circle(mote,1.1,Color("#4f656e"))
	sprite(BEACON,Vector2(750,344),12,Color("#aea1bd"))
	sprite(SCOUT,Vector2(708,350),5,Color.WHITE)
	sprite(SHARD,Vector2(803,274+round(3*sin(elapsed*2))),4,Color.WHITE)
	var title := "E C H O"
	var caption := "Нажми E в темноте. Запомни путь, пока видно."
	var prompt := "ENTER   /   Начать спуск"
	label(Vector2(60,135),"ПОДЗЕМНАЯ ЭКСПЕДИЦИЯ",16,MINT)
	label(Vector2(56,230),title,78,Color.WHITE)
	label(Vector2(60,282),caption,20,Color.LIGHT_GRAY)
	if mode == "menu":
		for i in 3:
			var names := ["1   Лёгкая","2   Средняя","3   Ужас"]
			var point := Vector2(60+i*163,314)
			label(point,names[i],19,GOLD if difficulty==i else Color.SLATE_GRAY)
			if difficulty==i: draw_line(point+Vector2(0,6),point+Vector2(122,6),GOLD,2)
		label(Vector2(60,347),RULES[difficulty],16,MINT)
	draw_rect(Rect2(60,360,330,54),Color("#34304b"))
	draw_rect(Rect2(60,360,4,54),GOLD)
	label(Vector2(78,394),prompt,20,GOLD)
	label(Vector2(60,466),"A D   шаг     •     W / пробел   прыжок     •     S   тихий ход     •     E   эхо     •     Тап   приманка",15,MINT)
	label(Vector2(60,495),"R   заново     •     Esc   меню",15,Color.LIGHT_GRAY)
