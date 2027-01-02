extends Node
## Soljae village: main.js's intro (title turntable, launch, restart dialog)
## and play loop for the parts ported so far (walk, jump, lily, orbit camera,
## hero pose, tail, grass footsteps, clocks, save).
## Probe runs (--drive/--track/--shot) start in play; --mode=intro|play overrides.
## P (or #tour / #stopTrip) toggles ▷ 자동 여행 (systems/autoplay.gd).
## --tour=<start.json> starts it from tools/ref/tour-record.cjs's saved state,
## --clock=<trace.json> replays that recording's frame steps.
##   godot --path . res://game/soljae.tscn -- --bake=<dir> [--drive=walk] [--size=WxH]
## --drive presses keys on a timeline through Godot's Input (same path as a
## keyboard), for recordings that match tools/ref/record.cjs.

const DRIVES := "res://tools/ref/drives.json"  # [seconds, action, pressed]

var view := ThreeView.new()
var cam := Camera3D.new()
var baked: BakedScene
var player := Player.new()
var rig: HeroRig
var hero_parts: HeroParts  # Blender back hair and hands (systems/hero_parts)
var tail: MungilTail
var hero: Node3D
var t := 0.0
var elapsed := 0.0
var _choice_at := -9.0  # night-ui: when a choice came up; a press in the next half second is the tail of a double tap on 다음
var takeoff := 0.0
var _drive: Array = []
var _steps: Array[Vector3] = []
var _track := ""
var _trace: Array = []
var mode := "intro"  # main.js mode: intro | play
var spin := 0.0       # main.js spin (intro turntable)
const ROBES := ["ink", "rust", "moss", "snow", "plum", "ash", "river", "ember"]  # main.js robes (the title's swatches)
var outfit := "ink"   # main.js outfit (saved as data.outfit)
var dressing := false # main.js dressing: the whole body framed for the swatches
var back_view := false  # main.js backView (뒷모습 / 앞모습)
var saved: Dictionary = {}  # SaveStore.read(): {raw, data} or {} when damaged
const LINE_GRACE := 8.0  # s past the reading time a talk waits for the voice, at most (Sound's own stall clock is estimate + 5 s)
var _heard_saved := 0  # autoplay-story (stage15): castHeard's hash at the last write
var _sixth := -1.0  # autoplay-story (8장): seconds into the last shot of the 다원 at night (-1 = not showing)
var _sixth_step := 0  # 0 the six lights, 1 the signboard's new line, 2 the ending screen
var _sixth_lamps: Array[Node3D] = []  # 연이's lamps at the rooms whose sub was not done
var _mungil_lit := false
const SIXTH_MIST := 2.6  # 8장's last shot: the mist's thickness (npc.mist is 1)
const LAMP_HALO := 2.4  # m across: the soft glow round 연이's lamp (stage16)
const LAMP_SCALE := 1.8  # 연이's lamp at a door, a little larger than a camp's so it reads from below
var _sixth_sheets: Array = []  # [sheet, position, scale] moved before the 다원 for the shot
var _sixth_mist := Vector2(1.0, 0.0)  # the mist's amount and rise before the shot
var _sixth_dusk := false  # autoplay-story (stage16): the hour turned to 저녁 on the way into 문길's room (8장)
const SIXTH_LIGHT := 2.5  # s into the last shot when 문길's window lights, last of the six
const SIXTH_WALK := 4.5  # s into the last shot when it turns to the night path below the gate (the script's two ends)
const WALK_S := 6.0  # s a walker takes up the path
const SIXTH_SIGN := 12.5  # s into the last shot when the signboard's new line shows
const UP_FROM := Vector3(0.0, 0.0, 34.0)  # the path below the gate, in the 다원 frame (TourCast "below the 다원" → "gate")
const UP_TO := Vector3(0.0, 0.0, 23.2)  # just outside the gate (z 19.5): the path shot sees them arrive
var _kept_halo: Node3D = null  # stage20: the lamp glow that walks out with him (kept end)
var _sixth_walkers: Array = []  # [node, from, to, delay] on the path
var _sixth_away: Dictionary = {}  # id → its away state before the scene (the same person never in two places)
const SIXTH_EYE := Vector3(0.5, 13.0, -25.0)  # the last shot's eye and aim in the 다원 frame (from the back yard's rise)
const SIXTH_AIM := Vector3(-1.5, 6.6, -3.0)
var _replace_at := 0.0
var grass: GrassField  # systems/grass: dense meadow grass; --grass=1 in probes (they keep the original picture)
var trees: TreeGrove  # systems/trees: the Blender trees; --trees=1 in probes (they keep the original picture)
var mountains: MountainRange  # systems/mountains: the snowy far ranges; --mountains=1 in probes (they keep the original picture)
var dawon: DawonInn  # systems/dawon: 안개산 다원 (--dawon=1)
var biomes: Biomes  # systems/biomes: forest, wheat, snow, flower kinds (tune biome.on); --biomes=1 in probes
var sea := SeaQuests.new()  # design/sea.md S1·S3: sea errands, their things and floats (j.sea)
var fish_ring := FishRing.new()  # design/sea.md S2
var _talk: Array = []  # main.js lines: [[speaker, line], ...] while mode is 'talk'
var _line := 0
var _reading: Dictionary = {}  # autoplay-story: the voiced talk line
var _line_age := 0.0
var _line_need := 0.0
var _talk_at: Dictionary = {}  # the talk camera's speaker (main.js resident / guestSpot)
var _course_seen := false  # main.js p.courseSeen (= p.won on load)
var _end_age := 0.0
var _end_need := 0.0
var _witness := -1  # the island whose witness is talking (main.js resident.chapter)
var _notice := 0.0  # main.js noticeUntil (#toast)
var tour: Tour
var lily := Lily.new()  # lily.js: the lotus dial, goal peek (ui/lily.gd)
var narrative := Narrative.new()
var _more := false  # morePanel open
var journey: Dictionary = {}  # the save's j (read only here; main.js j)
var obstacles: Obstacles
var combat: Combat  # systems/combat.gd: journey.js fights, combat-space.js bodies, battleView
var turn: CombatTurn  # systems/combat_turn.gd: the area-end duel with a person (systems/duels.json; tune combat.duel)
var pressed: Array[String] = []
var _clock: Array = []
var _clock_raw := false  # --clock steps still need main.js's hit-stop
var _catching := false  # autoplay-story: inside a catch-up step (main.js catchUp)
var _ahead := 0.0  # seconds since the last frame the hidden-tab timer already covered
var _frame_us := 0  # Time.get_ticks_usec() at the last frame
var _fixed_fps := OS.get_cmdline_args().has("--fixed-fps")  # probe runs step a fixed clock: no catch-up
var _wake: JavaScriptObject  # web: the hidden-tab timer's callback
var touch: TouchHud  # the native stick and jump (the web draws them in #hud)
# B5 animals (systems/wildlife.gd, fox_space.gd, petting.gd, fish.gd).
var j: Dictionary = {"foes": []}  # journey state; SaveStore's j once B7 loads it
var space: FoxSpace
var wildlife: Wildlife
var petting: Petting
var fish: Fish
var _animals := ""
var _animal_trace: Array = []
var _now := -1.0  # --now0=<ms> --t0=<s>: replay main.js's clock (dt = (now - last) / 1000) for traces
var _t_js := 0.0
var _replay: Array = []
const FIRE := Vector3(2, 30, 1.6)  # journey.js places[0].fire (Soljae camp), B10 tea
var tea: Tea
var tea_hud: TeaHud
var ware := Tea.Ware.new()
var ware_root := -1
var tour_animals: TourAnimals
var doors: HomeDoors  # room.js sliding screens (canvas texture, open near the house)
var cast: Cast  # systems/cast: the people the bake left out and the 안개산 people (gd-cast)
var anhaesan: Anhaesan  # systems/cast: 안개산, the mountain north-west of 솔재 (gd-cast)
var garden_stage := MakingStage.new()  # G2: the 약초섬 bush, tray, pan, mat and can (always in the world)
var garden: Node                        # open while making tea (GardenMaking) or pottery (GardenPottery) by hand
var pottery_stage := PotteryStage.new()  # G2: the 솔바람뜰 wheel, shelf, tubs and kiln, and the 돌샘 white clay
var _garden_use := false                 # interact held last frame
var guests: TearoomGuests  # issue 1: residents visit the rebuilt hall and are served tea (systems/guests)
var water: WaterDraw  # issue 2: 물 긷기, a bucket from a source to the hall's jar (systems/water)
var vista: VistaTea  # issue 3: 야외 찻자리, tea on a mat at three island rims (systems/vista)
var charcoal: CharcoalKiln  # issue 4: 숯 굽기, timber into charcoal for the hearth and the pottery kiln (systems/charcoal)
var weather_view: WeatherView  # issue 5 (systems/seasons)
var _left_from := -1  # issue 5: the island he took off from (-1 while on land)
var _on_land := -1
var rebuild: RebuildView  # issue 6: the 빈 다실's rebuild stages read without words (systems/rebuild)
var decor: TearoomDecor  # issue 7: 다실 꾸미기, a scroll, a flower and my bowls in the hall (systems/decor)
var night: NightPlay  # issue 8: 밤의 놀이, fireflies and the camps' lanterns after dark (systems/night)
var props: CampProps  # props-tripo: the hall garden's 석등 remade (systems/props_tripo)
var paths: PathProps  # issue 10: 길과 풍경, the cairn he stacks and what stands along the ways (systems/path_props)
var bridge: BrokenBridge  # 끊긴 백합교 자리 (systems/bridge)
var war: WarTraces  # issue 12: 전쟁의 흔적 by the old bridgehead and the ferry-keeper's house (systems/war)
var rest_spots: RestSpots  # issue 11: 쉬는 자리, the 평상 under a 처마 on 솔재 where he sits and looks out (systems/rest_spots)
var ride: RidePlay  # ride-giant: 운룡, called from the 안개산 summit over the cloud sea (systems/ride)
var actor_stage: ActorStage  # actor-studio: the studio's 인물관 stage (the game stops underneath while it is open)
var haru: HaruArrival  # char-future-girl v3 (시안): 하루 and her time machine come down after a caption (systems/haru)
var _actor := Wildlife.Actor.new()  # --replay=<animals.cjs trace>: the original's player, frame by frame

func _ready() -> void:
	CombatTurn.on = Probe.value("duel", "1") != "0"  # desktop --duel=0 turns it off; the web build follows tune combat.duel
	if OS.has_feature("web"):
		_wake = JavaScriptBridge.create_callback(_on_wake)
		JavaScriptBridge.get_interface("window").setInterval(_wake, 250)
	add_child(view)
	view.pixel_ratio = minf(get_tree().root.content_scale_factor, Look.PIXEL_RATIO_CAP) if not Probe.active else float(Probe.value("ratio", "1"))
	baked = BakedScene.open(Probe.value("bake", "res://baked/soljae.scn"))
	view.viewport.add_child(baked)
	view.viewport.add_child(cam)
	view.viewport.add_child(garden_stage)
	view.viewport.add_child(pottery_stage)
	view.viewport.add_child(sea)
	sea.cue.connect(Audio.cue)
	sea.announced.connect(_announce)
	baked.apply_view(cam)
	preload("res://systems/night_gfx/river_stone.gd").apply(baked)  # night-gfx ISSUES 12: the rolling river stone as a low faceted boulder, not a glass ball
	if Probe.value("grass", "0" if Probe.active else "1") == "1":
		grass = GrassField.attach(baked)
	if Probe.value("trees", "0" if Probe.active else "1") == "1":
		trees = TreeGrove.attach(baked)  # before Tune: Toon, Komorebi and Tune patch its program too
	if Probe.value("mountains", "0" if Probe.active else "1") == "1":
		mountains = MountainRange.attach(baked)  # before Biomes (it skips this program) and Tune
	if Probe.value("biomes", "0" if Probe.active else "1") == "1":
		biomes = Biomes.attach(self)  # after grass and trees (it patches their programs), before Tune
	if Probe.value("dawon", "0") == "1":  # bundles/dawon-inn: 안개산 다원. 인물 담당의 안개산 땅이 들어오면 기본 켬으로
		dawon = DawonInn.attach(baked, DawonInn.SITE, Probe.value("dawon_ground", "0") == "1")  # before Tune: Toon, BuildingTex, Emitters find it
	cam.current = true
	LookLayer.apply(view, baked, cam)  # render/look: does nothing on the "original" profile
	var f: Variant = baked.manifest.get("finish")
	if f is Dictionary:
		for k: String in ["motion", "tint", "focal", "hero", "strength"]:
			view.set_finish(StringName(k), baked.value(f[k]))
	var shade := CanvasLayer.new()
	shade.layer = 1
	if not OS.has_feature("web"):
		shade.add_child(HudShade.new())  # on the web the DOM's #hud::before draws it
	var hud := TouchHud.new()
	touch = hud
	hud.jump.connect(_jump)
	hud.look.connect(_look)
	if FileAccess.file_exists("res://build_stamp.txt"):
		hud.stamp = FileAccess.get_file_as_string("res://build_stamp.txt").strip_edges()
	shade.add_child(hud)
	add_child(shade)
	var rigs: Array = baked.manifest.get("rigs", [])
	if not rigs.is_empty():
		hero = baked.rig_nodes[int(rigs[0].root)]
		player.heading = hero.rotation.y
	var pp: Dictionary = baked.manifest.get("player", {})
	if not pp.is_empty():
		player.x = pp.x
		player.y = pp.y
		player.z = pp.z
		player.start = Vector3(pp.x, pp.y, pp.z)
	var look: Dictionary = baked.manifest.get("look", {})
	if not look.is_empty():
		player.yaw = look.yaw
		player.pitch = look.pitch
		player.zoom = look.zoom
	player.solids = baked.manifest.get("solids", [])
	ware_root = Tea.Ware.find_root(baked.rig_nodes, rigs, FIRE)  # only in bakes made with patches/bake-teaware.patch
	obstacles = Obstacles.new(player.solids, (baked.manifest.get("obstacles", {}) as Dictionary).get("pines", []))
	player.obstacles = obstacles
	Daylight.bind(baked)
	doors = HomeDoors.new(baked)
	anhaesan = Anhaesan.attach(baked, Probe.value("dawon", "0") != "1")  # gd-cast: land, tea rows and the 다원 before the people stand on it
	if anhaesan:
		anhaesan.plant(trees)
		player.solids.append_array(anhaesan.solids)
	cast = Cast.attach(baked)  # gd-cast
	if Probe.args.has("hour"):
		Daylight.set_hour(float(Probe.value("hour")))
	if Probe.args.has("sky_rate"):
		Daylight.rate = float(Probe.value("sky_rate"))
	rig = HeroRig.new(baked)
	hero_parts = HeroParts.new(rig, baked)
	tail = MungilTail.new(baked)
	t = baked.t0
	_steps = [Vector3(0, -100, 0), Vector3(0, -100, 0), Vector3(0, -100, 0), Vector3(0, -100, 0)]
	for m: Dictionary in baked.manifest.materials:
		var v: Variant = (m.get("live", {}) as Dictionary).get("meadowSteps")
		if v is Dictionary:
			var arr: Array = baked.value(v)
			for i in 4:
				_steps[i] = arr[i]
			break
	Hud.pressed.connect(_on_pressed)
	mode = Probe.value("mode", "play" if Probe.active else "intro")
	if get_tree().root.get_meta(&"mg_mode", "") == "play":  # back from the prologue
		get_tree().root.remove_meta(&"mg_mode")
		mode = "play"
		saved = SaveStore.read()
	if mode == "intro":
		_show_launch()
	else:
		_enter_play()
	space = FoxSpace.new(Probe.value("space", "res://baked/animals/space.json"))
	wildlife = Wildlife.new(baked, space)
	if combat:
		combat.space.fox = space  # fox-space.js view() with the canopy
		wildlife.guard_fox = combat.guard_fox
	wildlife.start(t, _jj())
	wildlife.yield_fix = Probe.value("yield_fix", "1") == "1"  # owner asked: fox steps around the legs (work/wildlife.js yieldPath); --yield_fix=0 = the original
	petting = Petting.new(baked, space, wildlife)
	fish = Fish.new(baked)
	_animals = Probe.value("animals")
	if Probe.args.has("replay"):
		_replay = JSON.parse_string(FileAccess.get_file_as_string(Probe.value("replay")))
	if Probe.args.has("now0"):
		_now = float(Probe.value("now0"))
		_t_js = float(Probe.value("t0"))
		wildlife.start(_t_js, _jj())
	if Probe.args.has("drive"):
		_drive = (JSON.parse_string(FileAccess.get_file_as_string(DRIVES)) as Dictionary)[Probe.value("drive")]
	_track = Probe.value("track")
	var ext_on := not Probe.active or Probe.value("ext") == "1"  # --ext=1: a probe run with the live tour rows
	tour = Tour.new(_press, obstacles.pines, wildlife) if ext_on else Tour.new(_press)  # probes keep the B11 golden setup
	var hall: Dictionary = Tour.world.places[3].fire
	guests = TearoomGuests.attach(baked, Vector3(float(hall.x), float(hall.y), float(hall.z)))  # issue 1
	guests.serve.connect(_serve_guest)
	water = WaterDraw.attach(baked.get_parent(), Vector3(float(hall.x), float(hall.y), float(hall.z)))  # issue 2
	vista = VistaTea.attach(baked.get_parent())  # issue 3
	charcoal = CharcoalKiln.attach(baked.get_parent())  # issue 4
	decor = TearoomDecor.attach(baked.get_parent())  # issue 7
	night = NightPlay.attach(baked)  # issue 8
	night.hour_to = _hour_to
	player.solids.append(CharcoalKiln.solid())  # issue 4: he walks round the dome
	paths = PathProps.attach(baked)  # issue 10
	props = CampProps.attach(baked)  # props-tripo: before the night play and the glow first look for the lantern's light
	player.solids.append_array(PathProps.solids())  # issue 10: poles, culms, the mill and the cairn (he goes round)
	for c: Vector4 in PathProps.circles():
		space.add_solid(PathProps.ISLAND, c.x, c.y, c.z, c.w)  # issue 10: and the animals
	rest_spots = RestSpots.attach(baked.get_parent(), baked)  # issue 11 (baked: the bare grass under the 평상)
	player.solids.append_array(RestSpots.solids())  # issue 11: the platform and the posts (he goes round, sits from the front)
	for c: Vector4 in RestSpots.circles():
		space.add_solid(RestSpots.ISLAND, c.x, c.y, c.z, c.w)  # issue 11: and the animals
	obstacles.far.append(CharcoalKiln.solid())  # issue 11: Obstacles resolves the bake's boxes only near the house; these stand away from it
	obstacles.far.append_array(PathProps.solids())
	obstacles.far.append_array(RestSpots.solids())
	haru = HaruArrival.attach(baked)  # char-future-girl v3
	haru.cast = cast
	war = WarTraces.attach(baked.get_parent(), baked)  # issue 12
	player.solids.append_array(WarTraces.solids())
	obstacles.far.append_array(WarTraces.solids())
	for c: Vector4 in WarTraces.circles():
		space.add_solid(WarTraces.ISLAND, c.x, c.y, c.z, c.w)
	bridge = BrokenBridge.attach(baked.get_parent(), baked)  # 끊긴 백합교: never rebuilt
	player.solids.append_array(BrokenBridge.solids())  # the piers, for the swimmer
	weather_view = WeatherView.attach(baked.get_parent())  # issue 5: rain, mist, snow and the bush in its season
	weather_view.dress(garden_stage.props.bush as Node3D, float(MakingStage.SURFACE.bush))
	rebuild = RebuildView.attach(baked, Vector3(float(hall.x), float(hall.y), float(hall.z)))  # issue 6
	RenderingServer.global_shader_parameter_set(&"three_canopy_fade", float(Probe.value("canopy", "0" if Probe.active else "1")))  # tour-bond: probes keep the original picture
	if OS.has_feature("web") or Probe.args.has("tune"):
		add_child(Tune.new(self))  # tune.py live values (dev only, never saved)
	actor_stage = ActorStage.attach(self)  # actor-studio: opened only by the studio (window.mgActors.cmd)
	tour_animals = TourAnimals.new(wildlife, petting)  # A2: the tour bonds with B5's animals species by species
	tour_animals.player = player
	tour_animals.sea = sea  # autoplay-story: the sea errands' things, float and school for the tour
	tour_animals.fish = fish
	tour_animals.game = self  # autoplay-story: the open making (garden) for craft()
	if ext_on:
		tour.wildlife = tour_animals
		tour.ext = TourExt.new(tour_animals)
		tour.ext.landings = int(Probe.value("landings", "0"))  # autoplay-story: --landings=4 puts the free swim on the first landing
	tour.can_parry = Journey.can_parry
	ride = RidePlay.attach(self)  # ride-giant
	tour_animals.ride = ride  # ride-giant: the tour's 운룡 errand
	if get_tree().root.get_meta(&"mg_tour", false):  # autoplay-story: the prologue was on ▷ 자동
		get_tree().root.remove_meta(&"mg_tour")
		_toggle_tour(true)
	if mode == "intro" and Probe.value("autoplay") == "1":
		_on_pressed.call_deferred("start")  # --autoplay=1: the title's 시작 without a hand (captures)
	if Probe.args.has("tour"):
		var start: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Probe.value("tour")))
		_set_journey(start.j)
		if start.has("p"):
			player.x = start.p.x
			player.y = start.p.y
			player.z = start.p.z
		else:
			Flight.reset(player, int(start.stage), int(start.home))  # a save without a position starts at its island
		if start.has("t"):
			t = start.t  # combat-record.cjs: main.js t (the impact shake's clock)
		_course_seen = player.won
		_toggle_tour(true)
	if Probe.args.has("clock"):
		var rows: Array = JSON.parse_string(FileAccess.get_file_as_string(Probe.value("clock")))
		for k in range(1, rows.size()):
			# combat-record.cjs rows carry the page clock (ms): main.js dt = (now - last) / 1000, before hit-stop.
			_clock.append((float(rows[k].now) - float(rows[k - 1].now)) / 1000.0 if rows[k] is Dictionary else float(rows[k][9]) - float(rows[k - 1][9]))
		_clock_raw = rows.size() > 1 and rows[1] is Dictionary
	if Probe.args.has("shot"):
		Probe.shoot(Probe.value("shot"), int(Probe.value("frames", "10")))


func _unhandled_input(e: InputEvent) -> void:
	if actor_stage and actor_stage.active:
		return  # actor-studio: the stage takes the canvas
	# autoplay-story: a touch or click on the game hands control back (main.js pointerdown stops the tour).
	if tour.running and mode != "intro" and (e is InputEventScreenTouch or e is InputEventMouseButton) and e.is_pressed():
		_toggle_tour(false)
	if garden:
		return  # GardenMaking takes the touches
	if tea and str(journey.get("phase", "")) != "":
		return  # a tea is open: TeaHud takes the keys (main.js onkeydown returns early)
	# main.js: P toggles the tour; any other letter, arrow, digit, Space, /,
	# Enter or Escape stops it (not with Ctrl, Alt or Cmd held).
	if e is InputEventKey and e.is_pressed() and not e.is_echo() and tour.running and not e.is_action("tour"):
		var k := e as InputEventKey
		var code := k.physical_keycode
		if not (k.ctrl_pressed or k.alt_pressed or k.meta_pressed) and ((code >= KEY_A and code <= KEY_Z) or (code >= KEY_0 and code <= KEY_9) or (code >= KEY_KP_0 and code <= KEY_KP_9) \
				or code in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_SPACE, KEY_SLASH, KEY_ENTER, KEY_ESCAPE]):
			_toggle_tour(false)
	if e.is_action_pressed("time_of_day") and not e.is_echo() and mode == "play":  # main.js KeyT
		_cycle_hour()
		return
	if e.is_action_pressed("tour") and not e.is_echo() and mode == "intro":
		Hud.press("introTour")  # night-ui 20: P on the title, like its ▷
		return
	if e.is_action_pressed("tour") and not e.is_echo() and (tour.running or mode == "play"):
		_toggle_tour(not tour.running)
		return
	if not _talk.is_empty():  # main.js mode 'talk': E next line, Escape leaves
		if (e.is_action_pressed("interact") or e.is_action_pressed(str(GameInput.BUTTONS.nextLine)) or e.is_action_pressed("confirm")) and not e.is_echo():
			_advance()  # night-ui 18: Space and Enter too
		elif e.is_action_pressed("mute") and not e.is_echo():
			Hud.press("muteTalk")  # night-ui 20: M, like the talk's 소리 button
		elif e.is_action_pressed(str(GameInput.BUTTONS.lesson)) and not e.is_echo():
			_on_pressed("lesson")  # night-ui 18: a choice's second option
		elif e.is_action_pressed("cancel"):
			_bye()
		return
	if e.is_action_pressed("confirm") and not e.is_echo() and (mode == "intro" and not Hud.state.get("restart|modal", false) or mode == "end"):
		_on_pressed("resume" if mode == "intro" else "continue")  # night-ui 18: Enter on the title (이어 하기) and the ending
		return
	if e.is_action_pressed("mute") and not e.is_echo() and mode == "play":
		Hud.press("sound")  # night-ui 20: M, like the lotus's 소리 petal
		return
	if e.is_action_pressed("cancel") and ((guests and guests.pressed("gtLeave", journey)) or (decor and decor.pressed("dcClose", journey))):
		return  # night-ui 18: Esc closes the guest's tea menu or the decorating panel
	if turn != null and turn.phase != "" and e is InputEventKey and e.is_pressed() and not e.is_echo():
		var hit := false
		for id: String in GameInput.BUTTONS:  # night-ui 18: the duel's 1-4 (skills) and 1-3 (answers); CombatTurn.press keeps only the one its phase takes
			if id.begins_with("tb") and e.is_action_pressed(str(GameInput.BUTTONS[id])):
				turn.press(id)
				hit = true
		if hit:
			return
	if e.is_action_pressed("interact") and not e.is_echo() and mode == "play":
		_interact()
	if e.is_action_pressed("jump") and not e.is_echo():
		_jump()
	for id: String in ["heavy", "cut", "roll"]:  # main.js KeyL / KeyJ / KeyK → $(id).click()
		if combat and mode == "play" and e.is_action_pressed(id) and not e.is_echo():
			combat.press(id)
	_animal_keys(e)
	if e is InputEventMouseMotion and (e as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
		_look((e as InputEventMouseMotion).relative)


## main.js onpointermove (CSS px): intro spins the hero, play orbits the camera.
func _look(rel: Vector2) -> void:
	if mode == "intro":
		spin += rel.x * 0.01
	else:
		player.yaw -= rel.x * 0.006
		player.pitch = clampf(player.pitch + rel.y * 0.005, -0.16, 1.28)


## main.js showLaunch().
func _show_launch() -> void:
	Hud.show_screen("title")
	saved = SaveStore.read()
	var has: bool = saved.get("data") != null
	Hud.put("resume", "hidden", not has)
	Hud.put("resume", "attr:disabled", null if has else "")
	Hud.put("start", "attr:disabled", null if not saved.is_empty() else "")
	Hud.put("start", "class:gold", not has)
	Hud.put("start", "text", "새 여정" if has else "여정 시작")
	Hud.put("saveNotice", "hidden", not saved.is_empty())
	Hud.put("launch", "attr:inert", null)
	_dress(str((saved.data as Dictionary).get("outfit", "ink")) if saved.get("data") is Dictionary else outfit, false)


func _on_pressed(id: String) -> void:
	if haru and haru.busy():
		haru.touched()  # char-future-girl: any press skips her arrival
	if mode == "play" and lily.press(id):
		return
	if tour.running and mode != "intro" and not id in ["tour", "stopTrip"]:
		_toggle_tour(false)  # main.js pointerdown on any button but #tour/#stopTrip
	if rest_spots and rest_spots.sitting() and id in ["use", "jump"]:
		rest_spots.stand()  # issue 11: a press stands him up at once
		return
	if war and war.mourning() and id in ["use", "jump"]:
		war.stop()  # issue 12: a press lifts his head at once
		return
	if guests and guests.pressed(id, journey):
		return
	if decor and decor.pressed(id, journey):
		return  # issue 7: a place's picture (the next choice) or close
	match id:
		"openHall", "quietHall":  # issue 6: the #repairs buttons (touch, keys through TeaHud); the tour's _press already did this
			_repair("open" if id == "openHall" else "quiet")
		"hour":  # main.js $('hour').onclick: next hour, then save()
			if mode == "play":
				_cycle_hour()
		"tour", "stopTrip":
			if mode == "play":
				_toggle_tour(not tour.running if id == "tour" else false)
		"jump":
			if _talk.is_empty():
				_jump()
		"use":
			if guests and tea and garden == null and str(journey.get("phase", "")) == "" and guests.near(player):
				guests.open(false, journey)  # issue 1: the touch 차 내기 button, like E beside the guest
			elif not (water and water.use(player, journey)) and not (vista and vista.use(player, journey)) and not (charcoal and charcoal.use(player, journey)) and not (decor and decor.use(player, journey)) and not (night and night.use(player, journey)) and not (paths and paths.use(player, journey)) and not (rest_spots and rest_spots.use(player)) and not (war and war.use(player)):  # issue 12: by the spears, 묵념; issue 11: beside the 평상, sits; issue 10: beside the cairn, 돌탑; issue 8: at a lantern post after dark, 등롱; issue 2: at a spout, #use draws; issue 3: at a 찻자리, sits; issue 4: at the 숯가마, burns; issue 7: at the hall, 꾸미기
				if _at_hearth() and not _giver_near():
					tea.open_fire(0, false)  # night-ui: the touch button at the fire, like E there (_process B10)
				else:
					_interact()
		"nextLine":
			_advance()
		"continue":
			_continue()
		"lesson":
			if _talk_choice() and elapsed - _choice_at >= 0.5:
				_choose(1)
		"bye":
			_bye()
		"bond", "bondPlay":  # main.js: bond.act(p, j[, true])
			if mode == "play" and _talk.is_empty():
				petting.act(player, _jj(), id == "bondPlay")
		"bondExit":
			petting.stop_bond(true)
		_ when id.begins_with("tb") and turn != null:  # combat_turn.html
			turn.press(id)
		"cut", "heavy", "roll":  # #act buttons (390x844 touch HUD)
			if combat and mode == "play":
				combat.press(id)
		"sound":  # main.js $('sound').onclick
			Hud.put("sound", "text", "소리 켬" if Audio.toggle() else "소리 끔")
		"music":
			var on := Audio.music_toggle()
			Hud.put("music", "text", "배경음악 켬" if on else "배경음악 끔")
			Hud.put("music", "attr:aria-pressed", str(on))
		"muteTalk":  # main.js $('muteTalk').onclick: the 소리 button, then this line again when the sound comes back
			var sound_on := Audio.toggle()
			Hud.put("sound", "text", "소리 켬" if sound_on else "소리 끔")
			_mute_talk()
			if sound_on and not _reading.is_empty():
				Audio.speak(_reading)
		"more":
			_more = not _more
			Hud.put("morePanel", "hidden", not _more)
		"resume":  # main.js resume: a prologue checkpoint goes back to the ruins
			if mode == "intro" and saved.get("data") is Dictionary:
				if str(saved.data.get("outfit", "ink")) != outfit:  # night-ui: the robe picked on the title goes with the journey (main.js save() writes outfit)
					saved.data.outfit = outfit
					SaveStore.write(saved.data)
				if load("res://game/prologue.gd").can_resume(saved.data):
					get_tree().change_scene_to_file.call_deferred("res://game/prologue.tscn")
				else:
					_enter_play()
		_ when id in ROBES:  # main.js: for (const key of robes) $(key).onclick = () => dress(key)
			if mode == "intro":
				_dress(id)
		"turn":  # main.js $('turn').onclick
			if mode == "intro":
				back_view = not back_view
				_dress(outfit)
		"detail":
			if mode == "intro":
				back_view = false
				_dress(outfit, false)
		"profile":
			if mode == "intro":
				back_view = false
				_dress(outfit, false)
				spin = PI / 2.0 + 0.24
		"introTour":  # autoplay-story: the title's ▷ in one tap: go on (or begin the first journey) with the tour on
			if mode != "intro" or saved.is_empty():
				return  # an unreadable save stays protected, as for 여정 시작
			get_tree().root.set_meta(&"mg_tour", true)  # read by the prologue, or by _ready after a scene change
			if saved.get("data") is Dictionary:
				_on_pressed("resume")
			else:
				_start_fresh()
			if mode == "play" and get_tree().root.get_meta(&"mg_tour", false):
				get_tree().root.remove_meta(&"mg_tour")
				_toggle_tour(true)
		"start", "retry":  # main.js chooseStart ($('start').onclick = $('retry').onclick): the title, or 다시 날기 on the ending
			if mode != "intro" and not (id == "retry" and mode == "end"):
				return
			saved = SaveStore.read()
			if saved.is_empty():
				if mode == "intro":
					_show_launch()
				return
			if saved.get("data") == null:
				return _start_fresh()
			Hud.put("replaceSave", "attr:disabled", "")
			Hud.put("restart", "modal", true)
			_replace_at = elapsed + 0.6
		"keepSave":
			_replace_at = 0.0
			Hud.put("restart", "modal", false)
		"replaceSave":
			if _replace_at == 0.0 and SaveStore.read_raw() == saved.get("raw"):
				Hud.put("restart", "modal", false)
				_start_fresh()


## main.js $('hour').onclick and the T key: setTime(next), save() (field "hour").
func _cycle_hour() -> void:
	Daylight.cycle()
	Hud.put("hour", "text", Daylight.label())
	if saved.get("data") is Dictionary:
		saved.data.hour = Daylight.hour
		SaveStore.write(saved.data)


## issue 8: the tour's night turns the hour as the hour button does (label, save), and back.
func _hour_to(h: float) -> void:
	for i in SkyState.HOURS.size():
		if is_equal_approx(SkyState.nearest(Daylight.hour), SkyState.nearest(h)):
			return
		_cycle_hour()


## main.js startFresh → openRuins(): the fresh save (prologue step 0), then the prologue.
func _start_fresh() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/fresh_save.json"))
	d.outfit = outfit  # night-ui: the robe picked on the title
	SaveStore.begin_fresh()
	SaveStore.write(d)
	get_tree().change_scene_to_file.call_deferred("res://game/prologue.tscn")


func _enter_play() -> void:
	mode = "play"
	if journey.is_empty():
		var data: Variant = saved.get("data") if not saved.is_empty() else null
		if not data is Dictionary:
			data = JSON.parse_string(FileAccess.get_file_as_string("res://data/fresh_save.json"))
		_set_journey(data.j if data is Dictionary else {})
		if data is Dictionary:
			_dress(str(data.get("outfit", outfit)), false)  # main.js load(): dress(data.outfit || 'ink', false)
		if data is Dictionary and not saved.is_empty() and data == saved.get("data"):
			Flight.reset(player, int(data.get("stage", 0)), int(data.get("home", data.get("stage", 0))))  # main.js resume: reset(p, data.stage, data.home)
		if data is Dictionary and not Probe.args.has("hour"):
			Daylight.set_hour(float(data.get("hour", 12.0)))  # main.js load(): setTime(data.hour)
	Hud.put("hour", "text", Daylight.label())
	Hud.show_screen("play")
	_course_seen = player.won  # main.js load(): p.courseSeen = p.won
	if hero:
		hero.rotation.y = player.heading


## main.js load(): the journey and the pines it has felled (world.restoreTrees).
func _set_journey(j: Dictionary) -> void:
	journey = j
	if tea_hud:
		tea_hud.queue_free()
	tea = Tea.new(journey)  # B10: the camp tea reads and writes the journey's tea fields
	# autoplay-story (stage15): the first shared tea at the hall still sets j.finished (tea.gd) and its cue, but the ending
	# screen waits for 안개산 8장 (the sixth fire, _sixth_start), as the owner's order ends with 구름문 → 여섯 번째 불.
	tea_hud = TeaHud.new(tea)  # #ritual through Hud; tea keys and the whisk drag
	add_child(tea_hud)
	# ponytail: tea.save_requested (main.js save() after each cup) waits for the journey save (B7).
	obstacles.restore_trees(journey.get("felled", []))
	sea.bind(journey)
	# autoplay-story (stage15): the cast meetings heard live in the journey (a new key "castHeard", id → count;
	# an old save opens with none) and Cast reads and writes that very dictionary, so a save keeps them.
	if not journey.get("castHeard") is Dictionary:
		journey["castHeard"] = {}
	if cast:
		cast.progress = journey.castHeard
		_heard_saved = cast.progress.hash()
	if journey.get("foes") is Array:
		Journey.restore_animals(journey)  # main.js load()
	CombatSpace.scenery = player.solids
	combat = Combat.new(player, journey, Combat.Field.new(obstacles, space))
	combat.attach(baked)
	if wildlife:
		wildlife.guard_fox = combat.guard_fox  # combat-space.js guardFox
	combat.chop = _chop
	turn = CombatTurn.new(player, journey, baked)
	turn.cue = Audio.cue
	turn.talk = _duel_talk
	turn.space = combat.space
	turn.cast = cast  # 무진 (and the 안개산 people): a cast person's duel
	turn.elder = func() -> Node3D: return _elder  # 센리큐 on the long bench
	combat.duel = turn.drawn
	turn.talking = func() -> bool: return not _talk.is_empty()
	_show_pines()


## main.js toggleTour(). The journey comes from the save (fresh game: data/fresh_save.json).
func _toggle_tour(on: bool) -> void:
	on = on and not journey.is_empty()
	tour.toggle(player, on)
	Hud.put("stopTrip", "hidden", not on)
	Hud.put("tour", "attr:aria-pressed", str(on))
	Hud.put("tour", "text", "Ⅱ 자동 여행 중" if on else "▷ 자동 여행")


## The tour's button presses. Journey actions (gather, talk, tea, combat) are
## not ported yet; they are recorded for the trace only.
func _press(id: String) -> void:
	pressed.append(id)
	match id:  # A2: main.js #bond / #bondPlay / #bondExit and pet() for the fox
		"bond", "bondPlay":
			petting.act(player, _jj(), id == "bondPlay")
		"bondExit":
			petting.stop_bond(true)
		"pet", "belly", "playFox":
			petting.pet(player, _jj(), "back" if id == "pet" else "belly" if id == "belly" else "play", true)
	if id == "earth":
		obstacles.act(player, journey)  # main.js extra('earth')
	if id == "guide" or id == "jump":
		_jump()
	if combat and id in ["cut", "heavy", "roll"]:
		combat.press(id)
	# autoplay-story: the rest of main.js's buttons the tour presses (autoplay.js phase/talk branches).
	match id:
		"use":
			_use()
		"nextLine":
			_advance()
		"continue":
			_continue()
		"leave":
			if tea:
				tea.leave()
		"openHall", "quietHall":
			_repair("open" if id == "openHall" else "quiet")
		_:
			if tea and Tea.TEAS.has(id):
				tea.pick(id)


## G2: at the 약초섬 bush, the 솔바람뜰 wheel or the 돌샘 white clay, open the making (or dig).
## watch (autoplay-story, the tour's "use"): the making plays itself (auto) and a 다완 or, with white clay, a 개완.
func _open_garden(watch := false) -> bool:
	if garden != null or journey.is_empty() or str(journey.get("phase", "")) != "":
		return false
	var at := Vector2(player.x, player.z)
	var wheel := PotteryStage.ground("wheel")
	var clay := PotteryStage.white_clay_spot()
	if at.distance_to(MakingStage.AT.bush) < 1.8 and TeaMaking.can_pick(journey):
		garden = GardenMaking.new(journey, cam, garden_stage)
	elif at.distance_to(Vector2(wheel.x, wheel.z)) < 1.8:
		var form := ""
		if watch:
			form = "gaiwan" if int(GardenState.fill(journey).ware.clay.get("white", 0)) >= 2 else "chawan"
		garden = GardenPottery.new(journey, cam, pottery_stage, form)
	elif at.distance_to(Vector2(clay.x, clay.z)) < 1.6:
		Audio.cue("chop" if PotteryMaking.dig_white_once(journey) else "seal")
		return true
	if garden == null:
		return false
	if watch and garden.get("making") != null:
		garden.get("making").set("auto", true)
	garden.connect("closed", func(_entry: Dictionary) -> void:
		garden.queue_free()
		garden = null)  # ponytail: the save write after a can or a bowl waits for the journey save (B7)
	add_child(garden)
	return true


## issue 1: brew the guest's cup with the normal tea service (auto brewing: no timing, no repeated taps).
func _serve_guest(id: String, _ware: String) -> void:
	if tea == null:
		return
	tea.open_fire(player.ground, player.won)
	tea.pick(id)
	if str(journey.get("phase", "")) == "choose":
		tea.leave()  # nothing to brew with: the guest keeps waiting


## issue 1 / issue 2: a guest is served or water is drawn: no HUD, no narration, the tour and the stick wait.
func _held() -> bool:
	return _sixth >= 0.0 or _bench_shot >= 0.0 or (guests != null and guests.busy()) or (water != null and water.busy()) or (vista != null and vista.busy()) or (charcoal != null and charcoal.busy()) or (decor != null and decor.busy()) or (night != null and night.busy()) or (rest_spots != null and rest_spots.busy()) or (haru != null and haru.busy()) or (war != null and war.busy())  # issue 12: the tour's 묵념; char-future-girl: 하루's arrival; issue 11: the tour's 쉼 (a few breaths on the 평상); issue 8: the tour's 등롱; issue 3: the 찻자리 too; issue 4: the 숯가마; issue 7: 꾸미기


## main.js interact() for the tour's "use": the making spots, the fire, the rest through _interact (talks, gathering).
func _use() -> void:
	if water and (water.busy() or water.use(player, journey)):
		return  # issue 2: the tour's 물 긷기 at a spout (or a pour still running)
	if vista and (vista.busy() or vista.use(player, journey)):
		return  # issue 3: the tour's 찻자리
	if charcoal and (charcoal.busy() or charcoal.use(player, journey)):
		return  # issue 4: the tour's 숯 · 굽기
	if decor and (decor.busy() or (tour.label.begins_with("꾸미기") and decor.use(player, journey, true))):  # autoplay-story: only its own errand (the fire's 차 한 잔 stands on the same spot), as 밤 below
		return  # issue 7: the tour's 꾸미기 · 다실
	if night and tour.label.begins_with("밤") and (night.busy() or night.use(player, journey, true)):
		return  # issue 8: the tour's 밤 · 등롱 (only that errand may turn the hour)
	if war and tour.label.begins_with("묵념") and (war.busy() or war.use(player, true)):
		return  # issue 12: a few breaths of silence by the spears
	if rest_spots and tour.label.begins_with("쉼") and (rest_spots.busy() or rest_spots.use(player, true)):
		return  # issue 11: the tour's 쉼 · 솔재 평상 (sits a few breaths, then goes on)
	if paths and paths.use(player, journey):
		return  # issue 10: the tour's 돌탑 · 솔재 (a press within 1.5 m of the cairn), one stone a lap
	if _open_garden(true):
		return
	if tour.label.begins_with("만남") and cast and cast.near(player) != "":
		_interact(true)  # stage18: 연이 on the hall's bench (4-7) sits within the fire's reach: the meeting, not a cup
		return
	if Tour.near(player, journey) == "fire":
		if guests and player.ground == 3 and guests.stage == "wait" and TearoomGuests.can_brew(journey):
			guests.open(true, journey)  # issue 1: the tour serves the guest on the bench
		elif tea:
			tea.open_fire(player.ground, player.won)
	else:
		_interact(true)


## journey.js gather() + main.js interact 'pick': announce, cue.
func _gather() -> void:
	var g := player.ground
	journey.herbs = bool(journey.get("herbs", false)) or g == 4
	journey.spring = bool(journey.get("spring", false)) or g == 5
	var regrow: Array = journey.get("regrow", [])
	if g < regrow.size():
		regrow[g] = 9.0
	journey.harvest = 0.65
	journey.leaves = int(journey.get("leaves", 0)) + (3 if g == 4 else 1)
	journey.water = int(journey.get("water", 0)) + (4 if g == 5 else 1)
	TearoomDecor.pick_flower(journey, g)  # issue 7: the island's wild flower comes home with its water
	_announce("약초섬 · 세 묶음을 얻었다" if g == 4 else "돌샘 · 샘물 네 병을 채웠다" if g == 5 else "찻잎 한 묶음과 맑은 샘물을 얻었다")
	Audio.cue("pick")


## story.js repair() + main.js openHall/quietHall.
func _repair(style: String) -> void:
	if str(journey.get("phase", "")) != "build" or int(journey.get("build", 0)) >= 3 or int(journey.get("timber", 0)) <= 0:
		return
	if not Acts.open(journey, "build", str(int(journey.get("build", 0)) + 1)):
		return  # stage18 (stage19 3): one stage at each era's end (acts.json build), not whenever timber is in hand
	var felled: Array = journey.get("felled", []) if journey.get("felled") is Array else []
	if felled.size() > int(journey.get("pineUsed", 0)):
		journey.pineUsed = int(journey.get("pineUsed", 0)) + 1
	journey.timber = int(journey.timber) - 1
	journey.build = int(journey.get("build", 0)) + 1
	if journey.build == 3:
		journey.style = style
		journey.phase = ""
		_announce("등불이 켜졌다 · 화로에서 차를 우리세요")
	Audio.cue("build")


## main.js interact(): talk to the villager when a sea errand is theirs (design/sea.md §3).
## ponytail: only the sea errands talk here; B7 ports interact()/questTalk for the rest.
func _interact(by_tour := false) -> void:
	if not _talk.is_empty() or (tour.running and not by_tour):
		return
	if ride and ride.use(player):
		return  # ride-giant: on the 안개산 summit, the call
	var lines := _talk_lines()
	if lines.is_empty() and cast and Tour.near(player, journey) != "pick":  # gd-cast: anyone else within reach (lines from lines.json)
		var who := cast.near(player)
		lines = cast.talk(who)
		_scene_key = "meet %s.%d" % [who, int(cast.progress.get(who, 0))]  # stage21b: the meeting's time (acts.json time)
		_talk_at = cast.spot(who)
	if lines.is_empty():
		return
	_talk = lines
	_line = 0
	_clear_keys()
	Hud.put("talk", "hidden", false)
	Hud.put("hud", "hidden", true)
	_next_line()


## main.js interact(): who is near decides the talk (questTalk, a witness's
## memory, the guest's conversation); a sea errand's villager talks first.
## E at the spring gathers (the fire opens from _process, as before).
func _talk_lines() -> Array:
	var g := player.ground
	_witness = -1
	_talk_at = _speaker_spot(Tour.near(player, journey), g)
	match Tour.near(player, journey):
		"pick":
			_gather()
			return []
		"witness":
			_witness = g
			var more := _cast_after(g) if Tour._flag(journey, "memories", g) else []
			return more if not more.is_empty() else QuestTalk.memory(g)
		"villager":
			var errand := sea.talk(sea.near(player), player)
			var rest := _cast_after(g) if errand.is_empty() and Tour._flag(journey, "questDone", g) else []
			return errand if not errand.is_empty() else (rest if not rest.is_empty() else QuestTalk.talk(g, journey, g))
		"guest":
			return QuestTalk.conversation(journey)
	return sea.talk(sea.near(player), player)


## autoplay-story: the cast person standing on this island's talk spot (cast.json: the potter, the
## monk, the merchant) goes on with the meetings the quest or memory never said, once it is done.
## Meetings whose every line the quest already said are passed over.
func _cast_after(g: int) -> Array:
	var who := ""
	for c: Dictionary in (cast.people if cast != null and not _talk_at.is_empty() else []):
		if Vector2((c.at as Vector3).x - float(_talk_at.x), (c.at as Vector3).z - float(_talk_at.z)).length() < 0.6:
			who = str(c.id)  # the one standing on the talk spot (the tour talks from the villager's visit spot, beyond cast reach)
	if who == "":
		return []
	var said := {}
	var q: Dictionary = QuestTalk.ENCOUNTERS.get(g, {})
	for t: Variant in [q.get("end", ""), q.get("memory", "")] + Array(q.get("first", [])):
		said[str(t)] = true
	for e: Array in QuestTalk.memory(g):
		said[str(e[1])] = true
	while not cast.finished(who):
		if not Acts.meet(journey, who, int(cast.progress.get(who, 0)) + 1, player.ground):
			return []  # stage20: that meeting waits for its time (acts.json meet, e.g. 도공's third after the kiln's stage)
		var lines := cast.talk(who)
		for e: Array in lines:
			if not said.has(str(e[1])):
				_scene_key = "meet %s.%d" % [who, int(cast.progress.get(who, 0))]  # stage21b: the meeting's time (acts.json time)
				return lines
	return []


## villagers.js villagerSpot / witnesses.js witnessSpot / journey.js guestSpot:
## where the talk camera looks ({x, z, face, angle}); {} = the follow camera.
func _speaker_spot(kind: String, g: int) -> Dictionary:
	if g < 0 or Tour.world.is_empty():
		return {}
	var home: Variant = (Tour.world.homes as Dictionary).get(g)
	var spot: Variant = null
	var eye := 0.0
	match kind:
		"villager":
			spot = home.spot if home is Dictionary and home.role == "villager" else Tour.world.places[g].resident
			eye = [1.59, 1.6, 1.64, 0.0, 1.15][g] if g < 5 else 1.6
		"witness":
			spot = home.spot if home is Dictionary and home.role == "witness" else Tour.world.places[g].witness
			eye = {1: 1.73, 4: 1.57, 5: 1.58}.get(g, 1.6)
		"guest":
			var gs := Tour.guest_spot(journey)
			return {"x": gs.x, "z": gs.z, "face": float(gs.y), "angle": 0.0}
	if not spot is Dictionary:
		return {}
	return {"x": float(spot.x), "z": float(spot.z), "face": float(spot.y) + eye, "angle": float(spot.get("angle", PI))}


## main.js mode 'end': #end over the game (the HUD hidden), read, then 여행 계속.
func _end_screen(title: String, result: String) -> void:
	mode = "end"
	_end_age = 0.0
	_end_need = maxf(5.0, 1.0 + result.length() * 0.06)
	_clear_keys()
	Hud.put("hud", "hidden", true)
	Hud.put("ending", "text", title)
	Hud.put("result", "text", result)
	Hud.put("end", "hidden", false)
	if Probe.value("tourlog") == "1":
		print("END %.1f %s｜%s" % [elapsed, title, result.replace("\n", " / ")])


## autoplay-story (8장, 안개산 확정 대본): the last screen. Evening; the 다원 in the mist with six lights. A room whose
## sub was not done (다온, 묵연, 소월) still has the lamp 연이 lit: a camp paper lantern (the night lanterns' own mesh)
## set at its door. Then the signboard's new line (yeoni.12), then the ending screen.
func _sixth_start() -> void:
	_sixth = 0.0
	_sixth_step = 0
	if anhaesan and anhaesan.inn:
		anhaesan.inn.call("set_mungil_lit", false)  # stage16: the house with its five lights; his window lights last (SIXTH_LIGHT)
	if anhaesan:
		var m0: Variant = anhaesan._mist_mat.get_shader_parameter(&"amount") if anhaesan._mist_mat else null
		var y0: Node3D = anhaesan.mist[0] if not anhaesan.mist.is_empty() else null
		_sixth_mist = Vector2(float(m0) if m0 != null else 1.0, y0.position.y - float(y0.get_meta(&"y0")) if y0 and y0.has_meta(&"y0") else 0.0)
		anhaesan.set_mist(SIXTH_MIST, 0.0)  # the mountain's own mist sheets, thicker, and a few before the 다원 for the shot
		var fronts := [Vector3(-10.0, 3.0, -9.0), Vector3(9.0, 4.0, -8.0), Vector3(0.0, 1.5, -11.0), Vector3(12.0, 7.0, -4.0), Vector3(-12.0, 8.0, -4.0)]  # stage16: between the back yard and the house
		for i in mini(fronts.size(), anhaesan.mist.size()):
			var m: MeshInstance3D = anhaesan.mist[i]
			_sixth_sheets.append([m, m.position, m.scale])
			m.position = Anhaesan.site() * (fronts[i] as Vector3)
			m.scale = Vector3(22.0, 6.5, 1.0)
	var src: MeshInstance3D = null
	if night:
		for i: int in [0, 1, 2, 3]:
			for h: Array in night.hosts(i):
				if h[0] is MeshInstance3D and is_instance_valid(h[0]):
					src = h[0]
					break
			if src:
				break
	if src == null:
		return
	var doors := {"daon": Vector3(4.665, 5.0, -4.95), "mukyeon": Vector3(-4.0, 8.4, -3.95), "sowol": Vector3(0.0, 8.4, -3.95)}  # stage16: hung outside the room's back window (dawon_window_*), the side the last shot sees
	var ab := src.get_aabb()
	var c := src.global_transform * ab.get_center()
	for id: String in doors:
		if cast.finished(id):
			continue
		var l := src.duplicate() as MeshInstance3D
		src.get_parent().add_child(l)
		var want := Anhaesan.site() * (doors[id] as Vector3) + Vector3(0.0, ab.size.y * 0.5 * LAMP_SCALE, 0.0)
		var b := src.global_transform.basis.scaled(Vector3.ONE * LAMP_SCALE)
		l.global_transform = Transform3D(b, want - b * (src.global_transform.affine_inverse() * c))
		_sixth_lamps.append(l)
		var halo := _lamp_halo()  # stage16: a soft glow round 연이's lamp, so it reads from below the 다원
		l.get_parent().add_child(halo)
		halo.global_position = want
		_sixth_lamps.append(halo)


## stage16: a camera-facing soft warm halo (the fireflies' additive radial quad, larger and slower).
func _lamp_halo() -> MeshInstance3D:
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.82, 0.5, 0.85))
	g.set_color(1, Color(1.0, 0.7, 0.4, 0.0))
	g.add_point(0.18, Color(1.0, 0.8, 0.48, 0.55))
	g.add_point(0.45, Color(1.0, 0.75, 0.45, 0.16))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = tex
	m.disable_fog = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE * LAMP_HALO
	q.material = m
	var mi := MeshInstance3D.new()
	mi.name = "연이의 등 빛"
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _sixth_camera() -> void:
	var xf := Anhaesan.site()
	if _sixth >= SIXTH_WALK:
		var eye := PATH_EYE
		var aim := PATH_AIM
		if str(journey.get("sword", "")) != "melted":  # stage17: side-on from the far side of the path, 문길 and the guest both in; the fox sits behind him, away from us
			var mid := (_on_ground(xf * KEPT_MUNGIL) + _on_ground(xf * KEPT_GUEST)) * 0.5  # at their own ground (the slope falls away towards us)
			var e := xf * KEPT_EYE
			cam.global_position = Vector3(e.x, mid.y + 1.75, e.z)
			var rest := mid.lerp(_on_ground(xf * KEPT_MUNGIL), 0.6) + Vector3(0.0, 1.2, 0.0)
			var him := Vector3(player.x, player.y + 1.2, player.z)
			cam.look_at(him.lerp(rest, smoothstep(OUT_S * 0.7, OUT_S * 1.3, _sixth - SIXTH_WALK)), Vector3.UP)  # stage20: on him as he comes out of the gate, then settled on 문길 with the guest's shoulder in the near edge
			return
		elif _sixth >= SIXTH_WALK + ARRIVE:  # stage17: the three at the gate, together, from inside it looking down at them
			eye = GATE_EYE
			aim = GATE_AIM
		cam.global_position = _on_ground(xf * eye) + Vector3(0.0, 1.45, 0.0)  # stage20: lower, at their shoulders (from 2 m the walkers sat high over empty grass)
		cam.look_at(_on_ground(xf * aim) + Vector3(0.0, 1.15 if eye == PATH_EYE else GATE_LOOK_Y, 0.0), Vector3.UP)
		return
	cam.global_position = xf * SIXTH_EYE  # stage16: from the back yard's rise, where each room has its own window
	cam.look_at(xf * SIXTH_AIM, Vector3.UP)


const PATH_EYE := Vector3(2.6, 0.0, 22.4)  # beside the path just outside the gate, a 3/4 view down it (not through the gate posts)
const PATH_AIM := Vector3(-0.3, 0.0, 27.5)
const BENCH_SHOT := 3.6  # stage19 (6-7): s on the empty bench before the tour goes up to the 구름문
const ARRIVE := 7.4  # s after the path shot turns when the last walker has stopped at the gate (0.5 × 2 + WALK_S, a little over)
const GATE_EYE := Vector3(0.35, 0.0, 18.4)  # inside the gate, just off its middle (a post and its lantern stand to either side), looking out at the three
const GATE_AIM := Vector3(-0.2, 0.0, 24.0)
const GATE_LOOK_Y := 0.85  # stage20: a little down the path, so the frame holds the dusk near the horizon as the path shot does (level, it filled with the dark zenith)
const KEPT_EYE := Vector3(-1.4, 0.0, 27.6)  # over the guest's shoulder (he walks up past it into the frame), 문길's face beyond him
const KEPT_MUNGIL := UP_TO + Vector3(2.2, 0.0, 0.8)  # 문길 out past the gate
const KEPT_GUEST := UP_TO + Vector3(0.6, 0.0, 3.0)  # where the night guest stops, a step below him
const KEPT_GATE := Vector3(0.9, 0.0, 19.9)  # stage20: in the gate, where his walk out begins
const OUT_S := 2.8  # stage20: s for his walk out of the gate
const KEPT_FOX := Vector3(3.0, 0.0, 22.6)  # behind and beside 문길, on the side away from the camera


func _on_ground(w: Vector3) -> Vector3:
	return Vector3(w.x, Terrain.height(0, w.x, w.z), w.z)


## stage16 (대본 8장 두 끝, 있는 인물만): melted → the evening bell and island people (노 젓던 아이, 산악 도공,
## 설원 승려) coming up to drink tea; kept → 문길 at the gate with a light, a night guest (설원 승려) coming up to him.
func _sixth_ends() -> void:
	var melted := str(journey.get("sword", "")) == "melted"
	var who: Array[String] = []
	who.assign(["rower", "potter", "monk"] if melted else ["monk"])
	if melted:
		Audio.cue("bell_open")  # 저녁마다 종이 울린다
	var living := Cast._living_material(baked)
	var xf := Anhaesan.site()
	for i in who.size():
		var q := cast.person(who[i]) if cast else {}
		var scene := load("res://assets/cast/%s.glb" % who[i]) as PackedScene
		if scene == null:
			continue
		var body := Node3D.new()
		body.name = "8장 길 " + who[i]
		body.add_child(scene.instantiate())
		baked.get_parent().add_child(body)  # stage20c: in the tree before the dress (Toon._add_hull reads global_transform)
		if living:
			Cast._dress(body, living)
		var legs := _stride_legs(body)  # stage20: the legs step under the robe (the body and its outline hull alike)
		if cast and not q.is_empty():
			_sixth_away[who[i]] = bool(cast.away.get(who[i], false))
			cast.set_away(who[i], true)
		var side := (float(i) - (who.size() - 1) * 0.5) * 0.9
		var to := UP_TO + Vector3(side, 0.0, 0.8 * i) + (Vector3(0.6, 0.0, 3.0) if not melted else Vector3.ZERO)  # the guest stops a step below 문길
		_sixth_walkers.append([body, xf * (UP_FROM + Vector3(side * 0.6, 0.0, 1.3 * i)), xf * to, 0.5 * i, legs])  # stage17: close together, one group
		_sixth_lamps.append(body)
	if not melted:  # 문길 goes out to meet the guest: through the gate, down the path, a lamp's glow beside him
		_kept_halo = _lamp_halo()
		baked.get_parent().add_child(_kept_halo)
		_sixth_lamps.append(_kept_halo)
		_kept_out(0.0)


## stage20: 문길 walks out of the gate to where he waits (OUT_S s), his lamp's glow at his side; then stands.
func _kept_out(tt: float) -> void:
	var xf := Anhaesan.site()
	var a := _on_ground(xf * KEPT_GATE)
	var b := _on_ground(xf * KEPT_MUNGIL)
	var k := smoothstep(0.0, 1.0, clampf(tt / OUT_S, 0.0, 1.0))
	var at := _on_ground(a.lerp(b, k))
	var step := (b - a) / OUT_S * 1.5 * (1.0 - absf(2.0 * k - 1.0)) if tt < OUT_S else Vector3.ZERO  # smoothstep's speed, for the stride
	player.x = at.x
	player.y = at.y
	player.z = at.z
	player.vx = step.x
	player.vz = step.z
	var down := xf.basis * Vector3(0.0, 0.0, 1.0)
	var go := (b - a).normalized()
	player.heading = atan2(go.x, go.z) if tt < OUT_S * 0.85 else lerp_angle(atan2(go.x, go.z), atan2(down.x, down.z), smoothstep(OUT_S * 0.85, OUT_S * 1.1, tt))
	if is_instance_valid(_kept_halo):
		_kept_halo.global_position = at + xf.basis * Vector3(0.45, 1.1, 0.25)


func _sixth_walk() -> void:
	var tt := _sixth - SIXTH_WALK
	if is_instance_valid(_kept_halo) and tt < OUT_S * 1.2:
		_kept_out(tt)
	for w: Array in _sixth_walkers:
		var n: Node3D = w[0]
		if not is_instance_valid(n):
			continue
		var k := clampf((tt - float(w[3])) / WALK_S, 0.0, 1.0)
		var a: Vector3 = w[1]
		var b: Vector3 = w[2]
		var face := b - a
		var moving := 1.0 if k > 0.0 and k < 1.0 else 0.0
		gait(n, _on_ground(a.lerp(b, k)), atan2(face.x, face.z), a.distance_to(b) * k, moving)
		var swing := cos(a.distance_to(b) * k / STEP * PI) * moving  # the legs apart as the body is lowest (gait's bob)
		for mi: MeshInstance3D in w[4]:
			if is_instance_valid(mi):
				mi.set_blend_shape_value(0, maxf(0.0, swing))
				mi.set_blend_shape_value(1, maxf(0.0, -swing))


const STEP := 0.62  # m a step
const STRIDE := 0.22  # stage20: m the foot reaches ahead (and the other back) at the hem, fading to nothing at the knee
const KNEE := 0.34  # of the body's height: above it the robe does not move with the legs
static var _strided: Dictionary = {}  # mesh -> the same mesh with two leg blend shapes


## stage20: the one-piece cast bodies get their legs: every mesh under n (the robe and its toon hull) is swapped for a
## copy with two blend shapes, left foot ahead and right foot ahead. Below the knee a vertex moves along the body's
## forward (+Z) by its side (x), the most at the hem. Returns the mesh instances to drive.
static func _stride_legs(n: Node3D) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var all: Array[Node] = n.find_children("*", "MeshInstance3D", true, false)
	var box := AABB()
	for m: Node in all:
		var mi := m as MeshInstance3D
		if mi.mesh and mi.name != &"toon hull":
			box = box.merge(mi.mesh.get_aabb()) if box.size != Vector3.ZERO else mi.mesh.get_aabb()
	for m: Node in all:
		var mi := m as MeshInstance3D
		if mi.mesh == null or mi.mesh.get_surface_count() == 0:
			continue
		if not _strided.has(mi.mesh):
			_strided[mi.mesh] = _stride_mesh(mi.mesh, box)
		var mesh: ArrayMesh = _strided[mi.mesh]
		if mesh == null:
			continue
		var over: Array[Material] = []
		for k in mi.mesh.get_surface_count():
			over.append(mi.get_surface_override_material(k))
		mi.mesh = mesh
		for k in mini(over.size(), mesh.get_surface_count()):
			if over[k]:
				mi.set_surface_override_material(k, over[k])
		out.append(mi)
	return out


static func _stride_mesh(mesh: Mesh, box: AABB) -> ArrayMesh:
	var knee := box.position.y + box.size.y * KNEE
	var mid := box.get_center().x
	var out := ArrayMesh.new()
	out.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED  # the shapes are whole targets (RELATIVE would add them to the body: it swelled each step)
	out.add_blend_shape(&"left ahead")
	out.add_blend_shape(&"right ahead")
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var shapes: Array = []
		for side: float in [1.0, -1.0]:
			var moved := pos.duplicate()
			for i in moved.size():
				var v := moved[i]
				if v.y < knee:
					var low := (knee - v.y) / maxf(knee - box.position.y, 0.01)
					var leg := clampf((v.x - mid) / 0.06, -1.0, 1.0)  # which leg; the middle of the hem barely moves
					moved[i] = v + Vector3(0.0, 0.0, STRIDE * low * leg * side)
			var b: Array = []
			b.resize(Mesh.ARRAY_MAX)
			b[Mesh.ARRAY_VERTEX] = moved
			if a[Mesh.ARRAY_NORMAL] != null:
				b[Mesh.ARRAY_NORMAL] = a[Mesh.ARRAY_NORMAL]
			if a[Mesh.ARRAY_TANGENT] != null:
				b[Mesh.ARRAY_TANGENT] = a[Mesh.ARRAY_TANGENT]
			shapes.append(b)
		out.add_surface_from_arrays(mesh.surface_get_primitive_type(s), a, shapes)
	return out
## stage17: a walk for the one-piece cast bodies (no bones): two bobs a stride, the weight rolling from foot to
## foot, a small lean into the slope and the robe settling on each footfall (a squash). `gone` = metres walked.
static func gait(n: Node3D, at: Vector3, yaw: float, gone: float, moving: float) -> void:
	var ph := gone / STEP * PI
	var fall := absf(sin(ph))
	n.position = at + Vector3(0.0, 0.045 * fall * moving, 0.0)
	n.rotation = Vector3(0.05 * moving, yaw, 0.045 * sin(ph) * moving)
	var squash := 0.022 * (1.0 - fall) * moving
	n.scale = Vector3(1.0 + squash * 0.5, 1.0 - squash, 1.0 + squash * 0.5)


## main.js $('continue').onclick
func _continue() -> void:
	if mode != "end":
		return
	mode = "play"
	if _sixth >= 0.0:  # autoplay-story (8장): back to the hour it was, 연이's lamps put away
		_sixth = -1.0
		for l: Node3D in _sixth_lamps:
			l.queue_free()
		_sixth_lamps.clear()
		_kept_halo = null
		player.vx = 0.0
		player.vz = 0.0
		_sixth_walkers.clear()
		for id: String in _sixth_away:
			cast.set_away(id, bool(_sixth_away[id]))
		_sixth_away.clear()
		_sixth_dusk = false  # stage21b: the story's night ends with it (_story_hour)
		if anhaesan:
			for e: Array in _sixth_sheets:
				(e[0] as MeshInstance3D).position = e[1]
				(e[0] as MeshInstance3D).scale = e[2]
			_sixth_sheets.clear()
			anhaesan.set_mist(_sixth_mist.x, _sixth_mist.y)  # the mist as it was
	Hud.put("end", "hidden", true)
	Hud.put("hud", "hidden", false)
	if Probe.value("tourlog") == "1":
		print("CONTINUE %.1f" % elapsed)


## story.js ending(j)
static func _ending(j: Dictionary) -> String:
	var seat := "긴 평상 끝에 낯선 노인이 앉았다. 연이는 그의 손을 잡고 있었다. “다리 위에서 내 손을 잡아 준 사람이야.”" if j.get("style") == "open" \
		else "두 방석 사이로 소나무 그림자가 길어졌다. 낯익은 손이 금 간 사발을 내 쪽으로 밀었다. “첫 잔은 네 거야, 문길아.”"
	var scent := "연이가 풀잎 향을 맡고 웃었다. “돌샘에 아직도 그 풀이 나네.”" if float(j.get("heat", 0)) < 85.0 else "구수한 향에 연이가 웃었다. “넌 아직도 불을 너무 세게 때는구나.”"
	var cup := "이제야 혼자 연습하던 차를 내놓을 수 있었다." if int(j.get("cups", 0)) > 1 else "물 한 잎을 더 올렸다."
	return seat + "\n\n" + scent + "\n\n" + cup


## Screen text for a talk line: the story room's layer (lines.json "=화자　줄"),
## and the owner's rule that the hero is 문길 on screen (2027-01-01).
static func _shown(entry: Array) -> Array:
	var full := StoryLive.swap(str(entry[0]) + "　" + Acts.screen(str(entry[1]))).replace("무차우", "문길")
	var cut := full.find("　")
	return [full.substr(0, cut), full.substr(cut + 1)] if cut >= 0 else [str(entry[0]), full]


## journey.js places[ground].fire (the camp fire when in the air).
## issue 5: counts a flight when he reaches another island (from the air, the sea or a climb). The rule and the
## counter are GardenState.on_flight_finished (tea_data time.garden_day); nothing called it before, so garden days
## (drying pots, regrowing bushes, guests' day, the season and weather) never moved in play.
func _landed() -> void:
	if player.ground >= 0:
		if _left_from >= 0 and player.ground != _left_from:
			GardenState.on_flight_finished(journey)
		_left_from = -1
		_on_land = player.ground
	elif _left_from < 0:
		_left_from = _on_land


func _fire() -> Vector3:
	if player.ground <= 0 or Tour.world.is_empty():
		return FIRE
	var f: Dictionary = Tour.world.places[player.ground].fire
	return Vector3(float(f.x), float(f.y), float(f.z))


## main.js nextLine()
func _next_line() -> void:
	if _talk.is_empty():
		return
	if str(journey.get("truce", "")) == "drawn" and _line == 1:  # main.js: 칼 거두기
		journey.truce = "waiting"
		Audio.cue("ceramic")
		journey.slash = 0
	if _line >= _talk.size():
		if _witness >= 0 and not Tour._flag(journey, "memories", _witness):
			if not journey.get("memories") is Dictionary:
				journey.memories = {}
			journey.memories[str(_witness)] = true
			_announce("B 기록 · " + Acts.screen(QuestTalk.chapter(_witness)))
		return _bye()
	var raw: Array = _talk[_line]
	_line += 1
	if raw.size() == 2 and (Acts.skip("=" + str(raw[0]) + "　" + str(raw[1])) or Acts.screen(str(raw[1])) == ""):
		return _next_line()  # stage18: a cut line or a hidden note (acts.json skip_lines, moved_from, screen)
	_mute_talk()
	if raw.size() == 3 and cast:  # gd-cast: a choice, the buttons are nextLine (E) and lesson
		var labels: Array = raw[1]
		Audio.pause(_reading)
		_reading = {}
		Hud.put("speaker", "text", "문길")
		Hud.put("line", "text", "…")
		Hud.label("nextLine", str(labels[0]), "")  # night-ui 18: the key is the keycap (GameInput.BUTTONS)
		_choice_at = elapsed
		Hud.put("talk", "class:choice", true)  # night-ui: both options drawn as the same button (styles.css #talk.choice)
		Hud.put("lesson", "hidden", labels.size() < 2)
		if labels.size() > 1:
			Hud.put("lesson", "text", str(labels[1]))
		return
	Hud.put("talk", "class:choice", false)
	Hud.put("lesson", "hidden", true)
	var entry := _shown(raw)
	_glance = 0.0 if cast and str(entry[0]) == "문길" and str(entry[1]) == str(cast._split(cast.person("sanha"), "npc.sanha.2")[1]) else -1.0
	if not _heard_lines.has(str(entry[1])):
		_heard_lines[str(entry[1])] = true
		_news_t = elapsed  # stage20a: a new line is news for the 막힘 watch
	if Probe.value("tourlog") == "1":
		print("TALK %.1f %s｜%s" % [elapsed, entry[0], entry[1]])
	Hud.put("speaker", "text", str(entry[0]))
	Hud.put("line", "text", str(entry[1]))
	Hud.label("nextLine", "칼 거두기" if str(journey.get("truce", "")) == "drawn" else "마치기" if _line == _talk.size() else "다음", "")
	Audio.cue("book")
	# autoplay-story: every line is voiced (AI voice, live when no clip); a new line stops the old one.
	Audio.pause(_reading)
	_line_age = 0.0
	_line_need = maxf(2.5, 1.0 + str(entry[1]).length() * 0.15)  # main.js readLeft
	_reading = Sound.make_line(str(entry[0]), str(entry[1]), _line_need)
	Audio.speak(_reading)


## main.js showTalk / muteTalk: the talk's sound button shows whether the sound is on.
func _mute_talk() -> void:
	Hud.put("muteTalk", "text", "소리 끄기" if Audio.enabled else "소리 켜기")
	Hud.put("muteTalk", "attr:aria-pressed", str(not Audio.enabled).to_lower())


## gd-cast: E / 다음 picks the first option when a choice is showing.
func _advance() -> void:
	if _talk_choice() and elapsed - _choice_at < 0.5:
		return
	if _talk_choice():
		_choose(Acts.choose(str(cast._choice.get("id", ""))) if tour and tour.running else 0)  # stage18: the autoplay's branch (acts.json choose)
	else:
		_next_line()


func _talk_choice() -> bool:
	return cast != null and _line > 0 and _line <= _talk.size() and (_talk[_line - 1] as Array).size() == 3


## gd-cast: option k of the open choice; its lines go in after it.
func _choose(k: int) -> void:
	var who := str(cast._choice.get("id", ""))
	var more := cast.choose(k)
	if who == "sixth":  # autoplay-story (8장): melt the sword (the evening bell) or keep it; a new journey key only
		journey["sword"] = "melted" if k == 0 else "kept"
		if k == 0:
			Audio.cue("bell_open")
	for i in more.size():
		_talk.insert(_line + i, more[i])
	_next_line()


## autoplay-story stage18 (systems/story/acts.json, 00-spine 9장): the era (an old save infers it from what it
## has heard), 연이's letter on the night of the first cup on 솔재 (1-7), and 연이 down at the hall as its
## guest once the hall's second stage stands (4-7; she gives her seat to the guests' own 연이 once it is finished).
func _acts_step(busy: bool) -> void:
	journey["era"] = Acts.era(journey)
	if not busy and int(cast.progress.get("letter", 0)) == 0 and Acts.ok(journey, Acts.gate("letter") as Array, player.ground):
		cast.progress["letter"] = 1  # castHeard: kept by _bye's save like any meeting
		_letter_on = true  # the night the first lamp is lit (acts.json time "letter"); the morning again once it is read (_bye)
		_duel_talk([cast._split(cast.person("sign"), "npc.yeoni.1")], {})
	var yeoni := cast.person("yeoni")
	if not yeoni.is_empty() and not _yeoni_down and Acts.meet(journey, "yeoni", 4) and (player.ground != 3 or int(cast.progress.get("yeoni", 0)) >= 4):
		_yeoni_down = true
		var hall: Dictionary = Tour.world.places[3].fire
		cast.move(yeoni, Transform3D(Basis.IDENTITY, Vector3(float(hall.x), float(hall.y), float(hall.z)) + TearoomGuests.SEAT))
	if _yeoni_down:
		cast.set_away("yeoni", Tour._t(journey.get("finished")))
	var empty := Tour._flag(journey, "duels", "rikyu") and str(journey.get("truce", "")) == "" and not cast.finished("rikyu")  # his last line said (it sets truce back to "")
	if empty != _bench_empty and (not empty or _talk.is_empty()):  # he leaves once his last line is said
		_bench_empty = empty
		_hall_key = ""  # _show_hall again: 센리큐 off the bench, or back after the 구름문
		if empty and player.ground == 3 and _talk.is_empty():
			_bench_shot = 0.0


## main.js $('bye').onclick (the save itself is the lead's save path)
func _bye() -> void:
	if str(journey.get("truce", "")) == "waiting":
		journey.harvest = 0.65
		_announce("화로에서 차를 한 잔 더 내세요")
	Audio.pause(_reading)
	_reading = {}
	_talk = []
	_letter_on = false  # stage18: the letter read, the next morning (2-1)
	Hud.put("lesson", "hidden", true)
	Hud.put("talk", "hidden", true)
	Hud.put("hud", "hidden", false)
	if turn and turn.phase == "" and Tour.near(player, journey) == "villager":  # the area's errand is done: its duel opens
		turn.open(turn.due(player.ground))
	if turn:
		turn.heard()  # a cast meeting that sends the person to their duel spot (무진 after the 군령장)
	if _sixth >= 0.0 and _sixth_step == 1:
		_sixth_step = 2  # the ending screen now, after the sixth fire (stage15)
		_end_screen("둘을 위한 다실" if journey.get("style") == "quiet" else "문이 없는 다실", _ending(journey))
	elif cast and journey.has("sword") and cast.finished("sixth") and not journey.get("sixthSeen", false):
		journey["sixthSeen"] = true
		_sixth_start()
	if cast and cast.progress.hash() != _heard_saved and saved.get("data") is Dictionary and is_same(saved.data.get("j"), journey):
		_heard_saved = cast.progress.hash()  # autoplay-story (stage15): a meeting heard is kept at once (the journey is this save's j)
		SaveStore.write(saved.data)


## CombatTurn: a duel's lines (the story room's duel.<id>.* only), spoken like any talk.
func _duel_talk(lines: Array, spot: Dictionary) -> void:
	if not _talk.is_empty() or lines.is_empty():
		return
	_talk = lines
	_line = 0
	_talk_at = spot
	_clear_keys()
	Hud.put("talk", "hidden", false)
	Hud.put("hud", "hidden", true)
	_next_line()


func _clear_keys() -> void:  # main.js keys.clear()
	for a: String in GameInput.KEYS:
		Input.action_release(a)
	Hud.move_stick(Vector2.ZERO, false)


func _announce(text: String) -> void:  # main.js announce(): one noticeUntil, shared with combat's toasts
	if _held():
		return  # issue 1: the guest's face says it; no flavour line over it (issue 2: nor over the drawing hands)
	if Probe.value("tourlog") == "1":
		print("NOTE %.1f %s" % [elapsed, text])
	Hud.put("toast", "text", text)
	if combat:
		combat.notice_until = t + 2.0
	else:
		_notice = 2.0


func _giver_near() -> bool:
	return sea.near(player) != "" or (cast != null and cast.near(player) != "")


## night-ui: the 솔재 fire in reach, the same check as E there (_process B10), so #use shows and opens it on touch.
func _at_hearth() -> bool:
	return tea != null and garden == null and str(journey.get("phase", "")) == "" and Vector2(player.x - FIRE.x, player.z - FIRE.z).length() < 2.6


## The parts of main.js's HUD pass the sea and the fish need: #use near a
## giver (이야기), #bond while bond.js has a target, the toast timeout.
func _sea_hud() -> void:
	var giver := _giver_near() and _talk.is_empty()
	var host := guests != null and guests.near(player) and _talk.is_empty() and str(journey.get("phase", "")) == ""
	var well := water != null and not water.busy() and str(journey.get("bucket", "")) == "" and str(journey.get("phase", "")) == "" and WaterDraw.near_source(player, journey) != ""
	var seat := vista != null and not vista.busy() and not well and not host and VistaTea.near(player) != "" and VistaTea.can_sit(journey)  # issue 3
	var kiln := charcoal != null and not charcoal.busy() and not well and not host and not seat and CharcoalKiln.near(player) and CharcoalKiln.can_burn(journey)  # issue 4
	var deco := decor != null and not decor.busy() and not well and not host and not seat and not kiln and TearoomDecor.near(player) and TearoomDecor.can_open(journey)  # issue 7
	var lamp := night != null and not well and not host and not seat and not kiln and not deco and night.can_use(player, journey)  # issue 8
	var cairn := paths != null and not well and not host and not seat and not kiln and not deco and not lamp and paths.can_stack(player, journey)  # issue 10
	var bench := rest_spots != null and not well and not host and not seat and not kiln and not deco and not lamp and not cairn and (rest_spots.sitting() or rest_spots.can_sit(player))  # issue 11
	var summon := ride != null and not giver and not well and not host and not seat and not kiln and not deco and not lamp and not cairn and not bench and ride.can_call(player)  # ride-giant: 운룡
	var mourn := war != null and not well and not host and not seat and not kiln and not deco and not lamp and not cairn and not bench and not summon and (war.mourning() or war.can_mourn(player))  # issue 12
	var hearth := not giver and not well and not host and not seat and not kiln and not deco and not lamp and not cairn and not bench and not summon and not mourn and _talk.is_empty() and _at_hearth()  # night-ui: touch had no button at the fire
	Hud.put("use", "hidden", not giver and not host and not well and not seat and not kiln and not deco and not lamp and not cairn and not bench and not summon and not mourn and not hearth)
	if not journey.is_empty():
		Lily.note = VistaTea.stamps(journey)  # issue 3: the lotus root shows the 찻자리 stamps
	if summon:  # ride-giant: a cloud with a dragon's curve through it, no words
		Hud.put("use", "html", '<svg aria-hidden="true" width="26" height="26" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5"><path d="M2 17q3-3 6 0t6 0 6 0M4 12q4-8 9-4t7-2M17 4l3 2-3 1"/></svg>')
	elif mourn:  # issue 12: a chrysanthemum, no words
		Hud.put("use", "html", '<svg aria-hidden="true" width="26" height="26" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5"><path d="M12 22v-9M12 18q-3-2-5-1M12 13c-3 0-4.5-2-3-4.5c-2-1-1-4 1.5-3c0-2.5 4.5-2.5 4.5 0c2.5-1 3.5 2 1.5 3c1.5 2.5 0 4.5-3 4.5Z"/></svg>')
	elif bench and rest_spots.sitting():  # issue 11: standing up, no words
		Hud.put("use", "html", '<svg aria-hidden="true" width="26" height="26" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5"><path d="M12 21V9M7 13l5-5 5 5M4 4h16"/></svg>')
	elif bench:  # issue 11: the 평상 under its roof, no words
		Hud.put("use", "html", '<svg aria-hidden="true" width="26" height="26" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5"><path d="M2 10L12 4l10 6M5 9v12M19 9v12M7 16h10M8 16v3M16 16v3"/></svg>')
	elif cairn:  # issue 10: stacked stones, no words
		Hud.put("use", "html", '<svg aria-hidden="true" width="26" height="26" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5"><path d="M4 21h16M5.5 21q-.5-3 6.5-3t6.5 3M8 18q-1-3 4-3t4 3M9.5 15q0-2.5 2.5-2.5t2.5 2.5M12 12.5v-3M10 6l2 2 2-2"/></svg>')
	elif lamp:  # issue 8: a paper lantern, no words
		Hud.put("use", "html", '<svg aria-hidden="true" width="26" height="26" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5"><path d="M12 1v3M9 4h6M8 20h8M12 20v3M7.5 7Q6 12 7.5 17H16.5Q18 12 16.5 7ZM7.5 7H16.5"/></svg>')
	elif deco:  # issue 7: a hanging scroll, no words
		Hud.put("use", "html", '<svg aria-hidden="true" width="26" height="26" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5"><path d="M12 1v2M6 3h12M6 21h12M7.5 3v18h9V3M9.5 15l2.5-5 2.5 5"/></svg>')
	elif kiln:  # issue 4: a kiln and its smoke, no words
		Hud.put("use", "html", '<svg aria-hidden="true" width="26" height="26" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5"><path d="M3 20Q3 7 12 7t9 13ZM10 20v-4h4v4M12 7V3m2 0q3-2 1-3"/></svg>')
	elif seat:  # issue 3: a cup picture, no words
		Hud.put("use", "html", '<svg aria-hidden="true" width="26" height="26" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5"><path d="M3 11h18q-1 8-9 8t-9-8Zm5 10h8M8 8c-3-3 2-3 0-6m5 6c-3-3 2-3 0-6m5 6c-3-3 2-3 0-6"/></svg>')
	elif well and not host:  # issue 2: a bucket picture, no words
		Hud.put("use", "html", '<svg aria-hidden="true" width="26" height="26" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5"><path d="M5 9h14l-2 11H7ZM5 9q7-7 14 0M12 2v4"/></svg>')
	elif host:  # issue 1: a cup picture, no words
		Hud.put("use", "html", '<svg aria-hidden="true" width="26" height="26" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5"><path d="M3 11h18q-1 8-9 8t-9-8Zm5 10h8M8 8c-3-3 2-3 0-6m5 6c-3-3 2-3 0-6m5 6c-3-3 2-3 0-6"/></svg>')
	elif giver:
		Hud.put("use", "html", '<span class="actionLabel" data-full="E  이야기"><span><span>E  </span>이야기</span></span>')  # actionLabel(use, '', 'E  ', '이야기')
	Hud.put("bond", "hidden", petting.label == "")
	if petting.label != "":
		Hud.put("bond", "text", petting.label)
	Hud.put("bondPlay", "hidden", petting.trust < 2 or petting.target_name() == "")
	if giver or host or well or seat or kiln or deco or lamp or cairn or bench or summon or mourn or hearth:  # issue 2: the web HUD draws only #act buttons with a slot (styles.css); #bond keeps "action"
		var mark: String = "M7 12H25L22 27H10ZM7 12Q16 3 25 12M16 3V8" if well and not host else "M4 15H28Q27 25 16 25T4 15ZM11 29H21M11 11C7 7 14 7 11 3M17 11C13 7 20 7 17 3M23 11C19 7 26 7 23 3" if host or seat or hearth else "M4 26Q4 9 16 9T28 26ZM13 26V20H19V26M16 9V4M19 4Q23 2 21 0" if kiln else "M16 2V5M9 5H23M9 29H23M10 5V29H22V5M13 21L16 14L19 21" if deco else "M3 23Q7 19 11 23T19 23T27 23M5 16Q10 5 17 10T27 8M23 5L27 8L23 10" if summon else "M16 2V6M12 6H20M11 27H21M16 27V30M10 9Q8 16 10 23H22Q24 16 22 9ZM10 9H22M10 23H22" if lamp else "M5 28H27M7 28Q6 24 16 24T25 28M10 24Q9 20 16 20T22 24M12 20Q12 16 16 16T20 20M16 16V12M13 7L16 10L19 7" if cairn else ("M16 28V12M10 18L16 11L22 18M5 5H27" if rest_spots.sitting() else "M3 14L16 6L29 14M7 13V28M25 13V28M10 21H22M11 21V25M21 21V25") if bench else "M16 30V18M16 24Q12 21 9 23M16 18C12 18 10 15 12 12C9 11 10 7 13 8C13 5 19 5 19 8C22 7 23 11 20 12C22 15 20 18 16 18Z" if mourn else Lily.STROKES["eye"]  # issue 11: stand up / the 평상
		var verb := "긷기" if well and not host else "차 내기" if host else "차" if hearth else "찻자리" if seat else "숯" if kiln else "꾸미기" if deco else "등롱" if lamp else "운룡" if summon else "돌탑" if cairn else ("일어서기" if rest_spots.sitting() else "쉬기") if bench else "묵념" if mourn else "이야기"
		Hud.put("use", "attr:data-slot", "action" if petting.label == "" else "side")
		Hud.put("use", "attr:data-short", verb)
		Hud.put("use", "attr:aria-label", verb)
		Hud.put("use", "style:--mark", 'url("data:image/svg+xml,%s")' % ('<svg xmlns="http://www.w3.org/2000/svg" fill="none" stroke="black" stroke-linecap="round" stroke-linejoin="round" viewBox="0 0 32 32" stroke-width="1.7"><path d="%s"/></svg>' % mark).uri_encode())
	if _notice > 0.0:
		_notice -= get_process_delta_time()
		if _notice <= 0.0:
			Hud.put("toast", "text", "")


func _jump() -> void:
	if rest_spots and rest_spots.sitting():
		rest_spots.stand()  # issue 11: Space / #jump stands him up (no jump from the cushion)
		return
	if war and war.mourning():
		war.stop()  # issue 12: Space / #jump lifts his head
		return
	if ride and ride.jump(player):
		return  # ride-giant: onto the passing back, or the leap off it
	var was := player.ground
	player.action()
	if was >= 0 and player.ground < 0:
		takeoff = elapsed


## autoplay-story: main.js catchUp(). A hidden tab gets no frames and a paused app none at all, so the
## first frame back (or the web timer below) runs the tour's missed time in 65 ms steps, the last 5 s at
## most, and only the last one is drawn. Returns the rest (under 80 ms) for the frame itself.
func _catch_up(gap: float) -> float:
	_catching = true
	gap = minf(gap, 5.0)
	while tour.running and gap > 0.08:
		_process(0.065)
		gap -= 0.065
	_catching = false
	return minf(gap, 0.1)


## web: main.js setInterval(…, 250) — while the tab is hidden the tour keeps going from the timer.
func _on_wake(_args: Array) -> void:
	var since := (Time.get_ticks_usec() - _frame_us) / 1e6
	if _catching or not tour.running or not _clock.is_empty() or _fixed_fps or since - _ahead <= 0.23 or (actor_stage and actor_stage.active):
		return
	_catch_up(since - _ahead)
	_ahead = since


func _process(dt: float) -> void:
	if actor_stage and actor_stage.active:  # actor-studio: the game holds still under the 인물관 (no clock, tour, save)
		_frame_us = Time.get_ticks_usec()  # and no catch-up for the time spent there
		return
	if not _catching:  # Godot hands at most ~0.13 s per frame, so the gap is read from the clock
		var now := Time.get_ticks_usec()
		var gap := (now - _frame_us) / 1e6 - _ahead if _frame_us > 0 else 0.0
		_frame_us = now
		_ahead = 0.0
		if gap > 0.18 and tour.running and _clock.is_empty() and not _fixed_fps:
			dt = _catch_up(gap)
	# --clock: the original's own frame steps (its ms clock rounds dt differently).
	if not _clock.is_empty():
		dt = _clock.pop_front()
	if (_clock_raw or Probe.value("clock") == "") and mode == "play" and combat:
		dt = combat.frame_dt(dt)  # main.js advance(): hit-stop
	if elapsed == 0.0:
		print("mungil: first frame at %d ms" % Time.get_ticks_msec())
	_show_hall()
	if rebuild and not journey.is_empty():
		rebuild.update(dt, journey, _hall, cast)  # issue 6: smoke, fresh timber, lamps and the residents who come back
	if elapsed == 0.0:
		_keys()  # later keys land after the animals' step (_update_animals)
	elapsed += dt
	t += dt
	if _replace_at > 0.0 and elapsed >= _replace_at:  # main.js confirmTimer (600 ms)
		_replace_at = 0.0
		Hud.put("replaceSave", "attr:disabled", null)
	var aspect := float(view.viewport.size.x) / maxf(1.0, float(view.viewport.size.y))
	if mode == "intro":
		_intro_frame(aspect)
	else:
		# G2: interact at the 약초섬 bush (1.8 m) makes tea by hand (TeaMaking checks there is a flush); at the
		# 솔바람뜰 wheel it makes a bowl; at the 돌샘 white clay it digs a bowl's worth (once a garden day).
		var use := Input.is_action_pressed("interact")
		if use and not _garden_use:
			_open_garden()
		if guests and tea and garden == null and use and not _garden_use and str(journey.get("phase", "")) == "" and guests.near(player):
			guests.open(false, journey)  # issue 1: E / #use beside the guest opens the cup pictures
		if water and garden == null and use and not _garden_use:
			if not water.use(player, journey) and not (vista and vista.use(player, journey)) and not (charcoal and charcoal.use(player, journey)) and decor:  # issue 2: E at a spout draws; issue 3: E at a 찻자리 sits; issue 4: E at the 숯가마 burns
				if not decor.use(player, journey) and not (night and night.use(player, journey)) and paths:  # issue 7: E beside the hall sets out the things; issue 8: E at a lantern post after dark
					if not paths.use(player, journey) and rest_spots:  # issue 10: E beside the cairn stacks a stone
						if not rest_spots.use(player) and war:  # issue 11: E beside the 평상 sits, E again stands
							war.use(player)  # issue 12: E by the spears, 묵념
		# B10: main.js interact() at the fire (2.6 m; ponytail: the spring's 2.35 m check comes with its port),
		# then journey tick (tea timers, tea clock) and brew().
		if tea and garden == null and use and not _garden_use and str(journey.get("phase", "")) == "" \
				and Vector2(player.x - FIRE.x, player.z - FIRE.z).length() < 2.6:
			tea.open_fire(0, false)
		_garden_use = use
		var brewing: bool = tea != null and str(journey.get("phase", "")) != ""
		if tea:
			if combat == null:  # combat.tick runs Journey.tick, which already counts these down
				Tea.tick_timers(journey, dt)
				Tea.tick_phase(journey, dt)
			if str(journey.get("phase", "")) != "":
				tea.brew(maxi(0, player.ground))  # autoplay-story: the tour brews at every island's fire
			tea_hud.covered = not _talk.is_empty() or mode == "end"  # night-ui: a talk or the ending keeps #hud hidden (show() runs every frame)
			tea_hud.hud_off = _held()  # issue 1: no stick, jump or other HUD while a guest is served (issue 2: or water is drawn)
			var hands_free := not OS.has_feature("web") and not tea_hud.hud_off
			if touch.controls != hands_free:
				touch.controls = hands_free
				touch.queue_redraw()
			if garden == null:  # autoplay-story: a making keeps #hud hidden (showCamp would show it again every frame)
				tea_hud.show()  # main.js showCamp() every frame (Hud.put drops unchanged values)
		player.diving = Input.is_action_pressed("jump") and not brewing  # main.js keys.has('Space')
		pressed.clear()
		if turn:
			turn.auto = tour.running
		var turning: bool = turn != null and garden == null and not brewing and turn.update(dt)
		var active: bool = combat != null and str(journey.get("phase", "")) == "" and not turning
		if combat:
			combat.begin(dt, active)  # main.js combatStep before the frame
		# autoplay-story: a talk advances once its subtitle had time to be read and the voice is done
		# (main.js mode 'talk' → tour nextLine); the walk waits while someone speaks.
		var travel: Variant = null
		if tour.running and not _talk.is_empty():
			_line_age += dt
			if _line_age >= _line_need and (not Audio.dialogue_busy() or _line_age >= _line_need + LINE_GRACE):  # autoplay-story (stage15): a voice that never reports its end no longer holds the line
				tour.update(dt, player, journey, "talk")
		elif tour.running and mode == "end":
			_end_age += dt
			if _end_age >= _end_need:  # the ending stays up long enough to read, then 여행 계속
				tour.update(dt, player, journey, "end")
		elif tour.running and _held():
			pass  # issue 1: the tour waits while the guest is served and reacts (issue 2: and while water is drawn or poured)
		elif tour.running and not turning:  # the duel picks and answers by itself (turn.auto)
			travel = tour.update(dt, player, journey, "play")
		if mode == "play" and player.won and not _course_seen:  # main.js: the course's end, once
			_course_seen = true
			_end_screen("다리의 끝에 남은 집", "다리의 나무는 피란선이 되었고, 그 배는 다실이 되었다.\n“저녁에 불빛이 보이면 차를 마시러 갈게.”  ─ 연이\n여행 계속을 눌러 북쪽 화로에서 다실을 고치세요.")
		if tour.running and GameInput.move_vector().length() > 0.3:
			_toggle_tour(false)  # main.js pointerdown on #stick: the user takes over
		lily.update(dt, tour.running)
		if Probe.value("tourlog") == "1" and tour.running:
			_tour_log()
		if tour.running:
			_stuck_watch()
			if tour.ext:
				tour.ext.clock = elapsed  # stage22: the story's wait in game time (the ride and the talks too)
		if turning:
			Journey.update_exits(player, journey, dt)  # the duel holds the real-time fight; a beaten animal still walks off
		elif combat:
			combat.clock = t
			combat.tick(dt)  # journey.js tick: timers, regrow, foes
		if tour.running:
			# main.js: actionLabel($('tour'), 'Ⅱ ' + tour.label + ' · ', 'P ', '멈춤')
			var full := "Ⅱ " + tour.label + " · P 멈춤"
			Hud.put("tour", "html", '<span class="actionLabel" data-full="%s"><span>Ⅱ %s · <span>P </span>멈춤</span></span>' % [full, tour.label])
		var flown := player.update(dt, Vector2.ZERO if garden or brewing or turning or _held() or travel != null or not _talk.is_empty() or mode == "end" else GameInput.move_vector(), travel)  # main.js: travel?.x ?? stick
		if flown == "seal":  # main.js loop: event 'seal' → j.timber++ (the ferry's plank: the hall's timber past the first pine)
			journey.timber = int(journey.get("timber", 0)) + 1
			Audio.cue("seal")
		if combat and not turning:
			combat.status()
			if t > combat.notice_until and combat.notice_until > -INF:  # main.js: t > noticeUntil
				Hud.put("toast", "text", "")
				combat.notice_until = -INF
		doors.update(dt, player)
		if cast:
			cast.update(dt, player)
		if haru and not journey.is_empty():  # char-future-girl v3: after a caption in haru_arrival.json, once each
			haru.update(dt, player, journey, narrative, mode != "play" or garden != null or brewing or turning or _held() or not _talk.is_empty() or (petting != null and petting.kind != "") or _sixth >= 0.0)
			var said := haru.take_lines()
			if not said.is_empty():  # only once the story layer has her lines (none yet: the slots are empty)
				_talk = said
				_line = 0
				_talk_at = haru.spot()
				_clear_keys()
				Hud.put("talk", "hidden", false)
				Hud.put("hud", "hidden", true)
				_next_line()
			cast.set_away("rikyu", not cast.cloud_gate(journey))  # autoplay-story: 구름문 (7장) only after 센리큐's name at the 빈 다실
			cast.set_away("sixth", not cast.finished("rikyu") or cast.finished("sixth"))  # autoplay-story: 8장 only after 구름문, once
			if not _mungil_lit and int(cast.progress.get("sixth", 0)) > 0 and anhaesan and anhaesan.inn:
				_mungil_lit = true  # 8장: 문길 lights his own room (kept: the meeting is in castHeard)
				anhaesan.inn.call("set_mungil_lit", true)
				if not _talk.is_empty():
					Audio.cue("spark")
		if _glance >= 0.0:
			_glance += dt
		if _bench_shot >= 0.0:
			_bench_shot = _bench_shot + dt if _bench_shot + dt < BENCH_SHOT else -1.0
		if cast and not journey.is_empty():
			_acts_step(mode != "play" or garden != null or brewing or turning or _held() or not _talk.is_empty() or _sixth >= 0.0)
		if cast and not _sixth_dusk and _sixth < 0.0 and cast.finished("rikyu") and not cast.finished("sixth"):
			var room: Dictionary = cast.person("sixth")
			var at: Vector3 = room.at if not room.is_empty() else Vector3.INF
			if absf(player.y - at.y) < 1.5 and Vector2(player.x - at.x, player.z - at.z).length() < 7.0:  # on his floor, at the 3F gallery
				_sixth_dusk = true  # stage16: evening falls as he walks into his own room, so its lamp is seen to light (stage21b: acts.json time "meet sixth.1")
		if _sixth >= 0.0:
			var was := _sixth
			_sixth += dt
			if was < SIXTH_LIGHT and _sixth >= SIXTH_LIGHT and anhaesan and anhaesan.inn:
				anhaesan.inn.call("set_mungil_lit", true)  # the sixth fire: his window, last
				Audio.cue("spark")
			if was < SIXTH_WALK and _sixth >= SIXTH_WALK:
				_sixth_ends()
			_sixth_walk()
			if _sixth_step == 0 and _sixth >= SIXTH_SIGN and _talk.is_empty() and cast:
				_sixth_step = 1  # 8장: a new line on the signboard at the door
				_duel_talk([cast._split(cast.person("sign"), "npc.yeoni.12")], {})
		if guests and not journey.is_empty():
			guests.update(dt, t, journey, player)
		if water and not journey.is_empty():
			water.update(dt, player, journey, hero != null and hero.visible, not (guests and guests.busy()))
		if vista and not journey.is_empty():
			vista.update(dt, player, journey)  # issue 3
		if decor and not journey.is_empty():
			decor.update(dt, journey)  # issue 7
		if night:
			night.update(dt, player, journey, tour.label if tour.running else "", _held())  # issue 8
		if paths:
			paths.update(dt, journey)  # issue 10: the stone he set settles, the wheel turns, the chimes swing
		if charcoal and not journey.is_empty():
			charcoal.update(dt, player, journey, _fire() + Vector3(0, 0.02, 0), brewing and bool(journey.get("coal", false)))  # issue 4: and the hearth's glowing pieces
		if not journey.is_empty():
			_landed()  # issue 5: four flights between islands make a garden day (tea_data time.garden_day)
			var me := Vector3(player.x, player.y, player.z)
			weather_view.update(journey, cam.global_position.lerp(me, 0.7), player.ground >= 0 and (Flight.inside(Flight.home(player.ground), player) or (rest_spots != null and RestSpots.under_roof(player))), player.ground == 4, cam)  # issue 11: under the 처마 too
		if rest_spots:
			rest_spots.update(dt, player, tour.running, GameInput.move_vector(), weather_view.weather == "rain")  # issue 11: the stick stands him up; the rain round the roof
		if war:
			war.update(dt, player, journey, tour.running, GameInput.move_vector())  # issue 12: the stick ends the 묵념; the house follows the rebuild stage; the cloth in the wind
		if anhaesan:
			anhaesan.update(dt, player)
		if not journey.is_empty():
			obstacles.update(dt, [player], journey, str(journey.get("phase", "")) == "", player)
		if combat and active:
			combat.settle()
			player.heading = combat.face(player.heading, dt)
		if hero:
			hero.position = Vector3(player.x, player.y, player.z)
			_clear_crowns()
			hero.rotation.y = player.heading
		if not brewing and not _tea_hidden.is_empty():
			_clear_tea_view(Vector3.ZERO, Vector3.ZERO)
		var follow := false  # the orbit camera behind him (ClearView.props)
		var chest := Vector3(player.x, player.y + 1.15, player.z)
		var subject: Variant = null  # night-ui 17: what CameraClear keeps clear of walls, animals and leaves (null: a framed view of a place)
		if _sixth >= 0.0:
			_sixth_camera()  # autoplay-story (8장): the 다원 from below in the evening mist, six lights
		elif haru and haru.framing():
			haru.camera(cam, aspect)  # char-future-girl v3: the sky, the machine coming down, her
		elif garden:
			garden.set("aspect", aspect)  # GardenMaking / GardenPottery move the camera between their stations
		elif water and water.busy():
			water.camera(cam, aspect)  # issue 2: the hands, the bucket and the stream
			subject = water.focus() + Vector3(0, 1.05, 0)
		elif vista and vista.busy():
			vista.camera(cam, aspect)  # issue 3: him, the fox and the teaware, then the view
			subject = vista.focus() + Vector3(0, 1.05, 0)
		elif charcoal and charcoal.busy():
			charcoal.camera(cam, aspect)  # issue 4: the kiln, its fire and smoke, and him
			subject = charcoal.focus() + Vector3(0, 1.05, 0)
		elif decor and decor.busy():
			decor.camera(cam, aspect)  # issue 7: the back wall, the vase and the shelf while choosing
		elif guests and guests.framing():
			guests.camera(cam, aspect)  # issue 1: the guest while choosing, brewing for them and reacting
			subject = guests.focus() + Vector3(0, 1.05, 0)
		elif rebuild and rebuild.framing():
			rebuild.camera(cam, aspect)  # issue 6: a stage rose: the hall from the path for a moment
		elif night and night.framing():
			night.camera(cam, aspect, player)  # issue 8: 등롱: him and the post's lantern from the side
			subject = chest
		elif war and war.mourning():
			war.camera(cam)  # issue 12: from his side, the spears before him
			subject = chest
		elif rest_spots and rest_spots.sitting():
			rest_spots.camera(cam, aspect)  # issue 11: him on the 평상 under the eave, then what he looks at
			subject = chest
		elif brewing:
			var eye: Array[Vector3] = Tea.camera(_fire(), journey, aspect, tea.lesson) if player.ground <= 0 else _tea_side_shot(aspect)
			cam.global_position = eye[0]
			cam.look_at(eye[1], Vector3.UP)
			_clear_tea_view(eye[0], eye[1])
			subject = eye[1]
		elif mode == "end" and player.ground == 3:  # main.js: the hall from outside while the ending shows
			var a: Dictionary = Tour.world.places[3].fire
			cam.global_position = Vector3(float(a.x) + 3.0, float(a.y) + 2.6, float(a.z) + (12.0 if aspect < 0.8 else 6.6))
			cam.look_at(Vector3(float(a.x), float(a.y) + 0.85, float(a.z) - 2.0), Vector3.UP)
		elif _bench_shot >= 0.0 and player.ground == 3:  # stage19 (6-7): the empty bench and the warm kettle, then up to the 구름문
			var f: Dictionary = Tour.world.places[3].fire
			var fire := Vector3(float(f.x), float(f.y), float(f.z))
			var drift := smoothstep(0.0, BENCH_SHOT, _bench_shot)
			cam.global_position = fire + Vector3(0.2 - 0.3 * drift, 2.7, 3.4 - 0.3 * drift)  # past the kettle (small, near) to his end of the bench (far), now empty; stage20: higher and back
			cam.look_at(fire + Vector3(-1.6, 0.5, -1.4), Vector3.UP)  # stage20: aimed left of the kettle, the water jar out past the right edge
		elif _glance >= 0.0 and not _talk.is_empty() and rig != null:  # stage19 (2-7): 문길's eye goes down to his own sword
			var fwd := Vector3(sin(player.heading), 0.0, cos(player.heading))
			var hilt := rig.hilt.global_position
			var face := Vector3(player.x, player.y + 1.45, player.z)
			var side := fwd.cross(Vector3.UP)
			if side.dot(hilt - face) < 0.0:
				side = -side
			cam.global_position = face + fwd * 0.75 + side * 1.25 - Vector3(0.0, 0.25, 0.0)  # in front of him on the sword side: his face, then the eye drops to the hilt
			cam.look_at(face.lerp(hilt, smoothstep(0.4, 1.6, _glance)), Vector3.UP)
		elif not _talk.is_empty() and not _talk_at.is_empty():
			# main.js mode 'talk': a portrait of the speaker's face from in front (phone r 1.83, wide 1.52)
			var r := 1.83 if aspect < 0.8 else 1.52
			var ang := float(_talk_at.angle)
			var at := Vector3(float(_talk_at.x), float(_talk_at.face), float(_talk_at.z))
			cam.global_position = Vector3(at.x + r * sin(ang), at.y + 0.09, at.z + r * cos(ang))
			cam.look_at(Vector3(at.x, at.y - 0.24, at.z), Vector3.UP)
			subject = at
		else:
			follow = true
			if bridge:
				bridge.frame_camera(player, dt)  # 끊긴 백합교: by the bridgehead the camera looks along the bridge
			player.place_camera(cam, aspect)
			subject = chest
			if rest_spots:
				rest_spots.clear_camera(cam, player)  # issue 11: under the 처마 the boom stays below the eave
			if anhaesan:
				anhaesan.clear_camera(cam, player)  # gd-cast: a short, low boom on the 다원's roofed storeys
			if bridge:
				bridge.clear_camera(cam, player)  # 끊긴 백합교: not inside a pier or the tower
		ClearView.props(self, cam.global_position if follow else Vector3.INF, hero)  # systems/taste: small things the follow camera would pass through step aside
		if hero:
			hero.visible = (_talk.is_empty() or _talk_at.is_empty() or _glance >= 0.0) and _bench_shot < 0.0 and not (guests and guests.hides_hero()) and not (water and water.hides_hero())  # main.js: hero hidden while a portrait talks; issue 1: his hands brew for the guest
		if tea and ware_root >= 0:
			Tea.Ware.pose(baked.rig_nodes, ware_root, ware.update(t, journey, brewing, tea.lesson))
		if turn:
			turn.camera(cam, dt)
		if combat:
			combat.camera(cam, dt, t, active)
			combat.dress(t)
		CameraClear.apply(cam, subject, player.solids, CameraClear.animals_of(wildlife, player.ground), dt)  # night-ui 17: last, over every camera above
		sea.update(player, dt)  # reads the swimmer only
		_sea_hud()
		if not journey.is_empty():
			narrative.update(dt, player, journey, "closet" if _held() or (turn != null and turn.phase != "") else ("talk" if not _talk.is_empty() else mode), tour.running)  # issue 1: no other narration over the guest; nor over a spar (held, read after it)
			_story_time()
		Audio.update(t, dt, garden.call("sound_state") if garden else _sound_state())
	rig.unarmed = str(journey.get("sword", "")) == "melted"  # autoplay-story (stage16): 8장's melted sword, from the save
	rig.update(t, dt, _hero_state(), HeroRig.body(player, _hero_j()))  # b4 HeroRig: character.js update()
	if water:
		water.pose(rig)  # issue 2: his arms reach for the bucket and the stream
	if vista:
		vista.pose(rig)  # issue 3: kneeling on the mat
	if charcoal:
		charcoal.pose(rig)  # issue 4: the logs in his arms, the reach into the mouth
	if rest_spots:
		rest_spots.pose(rig)  # issue 11: cross-legged on the 평상
	if war:
		war.pose(rig)  # issue 12: head bowed
	hero_parts.update(_hero_state())
	tail.update(t, dt, player)
	if mode == "play":
		_update_animals(dt)
		if not journey.is_empty() and fish_ring.update(player, dt, fish, SeaQuests.ensure(journey)):
			Audio.cue("ripple")
	else:
		_keys()
	_meadow(dt)
	baked.set_clock(t)
	Daylight.apply(view, cam.global_position, Vector3(player.x, player.y, player.z), player.ground)
	_save_seq()
	if _track != "":
		var foe_now: Dictionary = combat.foe() if combat else {}
		_trace.append([snappedf(elapsed, 0.001), player.x, player.y, player.z, cam.global_position.x, cam.global_position.y, cam.global_position.z, tour.label if tour.running else "", " ".join(pressed),
			foe_now.get("x", 0.0), foe_now.get("z", 0.0), foe_now.get("hp", 0.0), foe_now.get("wind", 0.0), foe_now.get("active", false), journey.get("hp", 0.0)])
		if elapsed >= float(Probe.value("track_for", "8")):
			var fa := FileAccess.open(_track, FileAccess.WRITE)
			fa.store_string(JSON.stringify(_trace))
			fa.close()
			_track = ""


## What sound.js update() reads from p, j and journey.js places (sound.gd notes).
func _sound_state() -> Dictionary:
	Tour.load_world()
	var i := player.ground
	var places: Array = Tour.world.places
	var at := Vector3(player.x, player.y, player.z)
	var dist := func(k: String) -> float:
		if i < 0 or i >= places.size() or not places[i].get(k) is Dictionary:
			return INF
		var a: Dictionary = places[i][k]
		return at.distance_to(Vector3(a.x, a.y, a.z))
	var foes: Array = journey.get("foes", []) if journey.get("foes") is Array else []
	var foe: Dictionary = foes[i] if i >= 0 and i < foes.size() and foes[i] is Dictionary else {}
	if turn and turn.phase == "foe":
		foe = turn.stage  # the duel's foe: warn, ready and swing sounds
	return {"mode": mode, "ground": i, "vx": player.vx, "vy": player.vy, "vz": player.vz, "swim": player.swim, "climb": player.climb, "glide": player.glide,
		"fire_dist": minf(dist.call("fire"), charcoal.fire_dist(player) if charcoal else INF), "spring_dist": dist.call("spring"), "phase": str(journey.get("phase", "")), "heat": float(journey.get("heat", 0)),  # issue 4: fire_dist, the 숯가마's fire crackles too
		"slash": int(journey.get("slash", 0)), "build": int(journey.get("build", 0)), "style": str(journey.get("style", "")),
		"foe_active": foe.get("active", false), "foe_wind": float(foe.get("wind", 0)) > 0.0, "foe_swing": float(foe.get("swing", 0)) > 0.0, "ready": Journey.can_parry(player, journey, foe),
		"kettle": haru.kettle if haru else 0.0}  # char-future-girl v3: the kettle boiling in the sky


## main.js dress(id, full): the robe (HeroParts.dress, the one place outfits change) and the
## title's swatch states; full = the whole body framed (dressing).
func _dress(id: String, full := true) -> void:
	if not id in ROBES:
		id = "ink"
	outfit = id
	dressing = full
	spin = PI if back_view else 0.0
	Hud.put("intro", "class:dressing", full)
	for k: String in ROBES:
		Hud.put(k, "attr:aria-pressed", str(id == k).to_lower())
	Hud.put("turn", "text", "앞모습" if back_view else "뒷모습")
	if hero_parts:
		hero_parts.dress(id)


## main.js tick, mode intro: the hero turns on the island; the camera frames the face,
## or the whole body while dressing.
func _intro_frame(aspect: float) -> void:
	var home := player.start
	if hero:
		hero.position = home
		hero.rotation.y = spin - (0.05 if dressing else 0.24 - sin(t * 0.5) * 0.09)
	var portrait := aspect < 0.8
	if dressing:
		cam.position = Vector3(0, home.y + 1.18, 3.48 if portrait else 2.62)
		cam.look_at(Vector3(0.0 if portrait else -0.49 * aspect, home.y + (0.83 if portrait else 0.94), 0.0))
		return
	cam.position = Vector3(0, home.y + 1.54, 1.74 if portrait else 1.33)
	cam.look_at(Vector3(0.0 if portrait else -0.27 * aspect, home.y + (1.26 if portrait else 1.45), 0.0))


## meadow.js updateMeadow(): footsteps that press the grass.
func _meadow(dt: float) -> void:
	var blend := 1.0 - exp(-6.0 * maxf(0.0, dt))
	var heel := Vector3(0, -100, 0) if player.ground < 0 else Vector3(player.x, player.y, player.z)
	_steps[0] = heel
	if heel.distance_squared_to(_steps[1]) > 16.0:
		_steps[1] = heel
	else:
		_steps[1] = _steps[1].lerp(heel, blend)
	_steps[2] = Vector3(0, -100, 0)
	_steps[3] = _steps[3] if _steps[3].distance_squared_to(_steps[2]) <= 16.0 else _steps[2]
	baked.set_uniform(&"meadowSteps", _steps)


func _keys() -> void:
	while not _drive.is_empty() and float(_drive[0][0]) <= elapsed + 1e-6:
		var ev: Array = _drive.pop_front()
		if ev[2]:
			Input.action_press(ev[1])
			if ev[1] == "jump":
				_jump()
			var k := InputEventAction.new()
			k.action = ev[1]
			k.pressed = true
			_animal_keys(k)
		else:
			Input.action_release(ev[1])


## main.js loop order: wildlife, petting, bond, fish (after the hero's pose).
## autoplay-story: while a making is open the fox (the companion or a wild one near) sits a step behind and to the left of the camera, facing the
## work, so it never walks through the hands' shot. ponytail: the seat is not checked against rocks (out of shot).
func _making_seat() -> Dictionary:
	if _sixth >= SIXTH_WALK and str(journey.get("sword", "")) != "melted":  # stage17: the kept end: out of the side-on shot's way
		var sx := Anhaesan.site()
		var fs := sx * KEPT_FOX
		var fw := sx.basis * Vector3(0.0, 0.0, 1.0)
		return {"x": fs.x, "z": fs.z, "yaw": atan2(fw.x, fw.z)}
	if haru and haru.busy():
		return haru.fox_seat()  # char-future-girl: the fox waits at his side, out of the shot
	if vista and vista.busy():
		return vista.fox_seat()  # issue 3: at his left on the mat
	if rest_spots and rest_spots.sitting():
		return rest_spots.fox_seat()  # issue 11: at his feet by the 평상
	if garden == null and not (water and water.busy()):  # issue 2: drawing and pouring water too
		return {}
	var f := -cam.global_transform.basis.z
	f = Vector3(f.x, 0.0, f.z).normalized()
	var s := cam.global_position - f * 1.4 - Vector3(-f.z, 0.0, f.x) * 0.7
	return {"x": s.x, "z": s.z, "yaw": atan2(f.x, f.z)}


func _update_animals(frame_dt: float) -> void:
	var j := _jj()
	var at := t
	var dt := frame_dt
	if _now >= 0.0:
		var last := _now
		_now += 1000.0 / 60.0
		dt = maxf(0.0, minf(0.1, (_now - last) / 1000.0))
		_t_js += dt
		at = _t_js
	if not _replay.is_empty():
		var k := mini(_animal_trace.size() + 1, _replay.size() - 1)
		var v: Array = _replay[k].pv
		_actor.x = v[0]
		_actor.y = v[1]
		_actor.z = v[2]
		_actor.vx = v[3]
		_actor.vy = v[4]
		_actor.vz = v[5]
		_actor.ground = int(v[6])
		_actor.swim = v[7]
		_actor.dive = v[8]
		for i in (_replay[k].foes as Array).size():
			if j.foes.size() <= i:
				j.foes.append({})
			j.foes[i] = _replay[k].foes[i]
		# The original's rolling rocks (environment.js, B3), as fox-space solids and scares.
		var zones: Array = _replay[k].get("zones", [])
		for i in zones.size():
			space.set_rock(i, zones[i][0], zones[i][1])
		if _actor.ground >= 0 and _actor.ground < zones.size():
			var z: Array = zones[_actor.ground]
			wildlife.warn(_actor.ground, Vector4(z[0], z[1], z[2], z[3]), Wildlife.foe(j, _actor.ground), null, Wildlife.truthy(z[5]), j)
		if hero:
			hero.position = Vector3(_actor.x, _actor.y, _actor.z)
			hero.rotation.y = float(_replay[k - 1].get("hy", hero.rotation.y))
	var p: Object = player if _replay.is_empty() else _actor
	var us := Time.get_ticks_usec()
	space.calls = 0
	petting.update_call(at, p, j, true)
	wildlife.making_seat = _making_seat()
	wildlife.update(at, p, null, j)
	# design #1 (main.js bond gate): the tour lets bond run only during its 교감 errands.
	petting.update(at, dt, p, j, cam, float(view.viewport.size.x) / maxf(1.0, float(view.viewport.size.y)), (not tour.running or tour.bonding) and not (haru and haru.busy()))  # char-future-girl: no fox greeting over her arrival
	fish.update(at, dt, p, petting.bond_state(), petting.hand_point(), hero.rotation.y if hero else 0.0)
	if hero:
		player.heading = hero.rotation.y  # petting/bond turn 문길 (hero.root.rotation.y)
	# Timeline keys land between frames, like a keydown before the next tick
	# (and before record.cjs/animals.cjs sample that tick).
	_keys()
	if _animals != "":
		var row := wildlife.trace_row(p, j)
		row.merge({"us": Time.get_ticks_usec() - us, "obstacles": space.calls, "clock": _t_js if _now >= 0.0 else t, "bond": petting.bond_state(), "petting": petting.state(), "fish": fish.state()})
		_animal_trace.append(row)
		if elapsed >= float(Probe.value("track_for", "8")):
			var fa := FileAccess.open(_animals, FileAccess.WRITE)
			fa.store_string(JSON.stringify(_animal_trace))
			fa.close()
			_animals = ""


## main.js keys: G greet, 1/2 bond and play, Esc leave, , and . belly / play with the fox.
func _animal_keys(e: InputEvent) -> void:
	if e.is_echo():
		return
	var q: Object = player if _replay.is_empty() else _actor
	var j := _jj()
	if e.is_action_pressed("greet"):
		petting.greet(q, j)
	elif e.is_action_pressed("choice_1") and petting.target_name() != "" and not petting.domestic():
		petting.act(q, j)
	elif e.is_action_pressed("choice_2") and petting.target_name() != "" and petting.trust >= 2:
		petting.act(q, j, true)
	elif e.is_action_pressed("cancel"):
		petting.stop_bond(true)
	elif e.is_action_pressed("belly") or e.is_action_pressed("play_fox"):
		if Wildlife.truthy(Wildlife.pet_of(j).get("tamed")) and wildlife.hint(q, j) != "":
			petting.pet(q, j, "belly" if e.is_action_pressed("belly") else "play")


## main.js has one j: the save's journey once loaded. Trace runs (--now0/--replay)
## keep this file's own, the state animals.cjs recorded from.
func _jj() -> Dictionary:
	return j if journey.is_empty() or _now >= 0.0 or not _replay.is_empty() else journey


var _heard_lines: Dictionary = {}  # stage20a: line texts shown this run
var _news_t := 0.0  # stage20a: elapsed at the last new line or order step
var _news_step := -1
const STUCK_S := 180.0


## stage20a: the autoplay's safety line. 180 s of game time with no new line and no new order step (acts.json
## order.steps) prints "막힘: <era>, <what it waits for>" once a window. It does not push the story on.
var _step_t := 0.0  # stage22: when the last step closed, and the one waited for since
var _step_name := ""


func _stuck_watch() -> void:
	if journey.is_empty():
		return
	var w := Acts.waiting(journey, player.ground)
	var era := Acts.era(journey)
	if era != _era_seen:  # stage20c: one line as an era begins
		print("시대 %.1f: %s%d (닫힌 단계 %d)" % [elapsed, "" if _era_seen < 0 else "%d → " % _era_seen, era, int(w[0])])
		_era_seen = era
	if int(w[0]) != _news_step:
		if _news_step >= 0 and elapsed - _step_t > 180.0:  # stage22: the story's long waits, one line each
			print("긴 기다림 %.1f: %s %.0f초 (시대 %d)" % [elapsed, _step_name, elapsed - _step_t, Acts.era(journey)])
		_news_step = int(w[0])
		_news_t = elapsed
		_step_t = elapsed
		_step_name = str(w[1])
	if elapsed - _news_t < STUCK_S:
		return
	_news_t = elapsed
	if str(w[1]) == "":
		if _all_closed:
			return
		_all_closed = true  # stage20c: once (the ending runs on with nothing left to wait for)
		print("막힘 %.1f: 시대 %d, 순서의 단계는 모두 닫힘" % [elapsed, Acts.era(journey)])
	else:
		print("막힘 %.1f: 시대 %d, %s 기다림 (%s)%s · 지금 %s, 섬 %d, 화면 %s" % [elapsed, Acts.era(journey), str(w[1]), str(w[2]), "" if (w[3] as Array).is_empty() else ", 열쇠에 모자란 것: " + ", ".join(PackedStringArray(w[3] as Array)), tour.label, player.ground, mode])


var _scene_key := ""  # stage21b: the opening key of the meeting being heard ("meet yeoni.3"), "" none
var _time_why := "-"
var _tod := ""  # stage21b: the story time in force (an acts.json time key), "" = the player's own hour
var _tod_at := Vector3.INF  # where it began
var _tod_ground := -9
var _tod_since := 0.0
const TOD_MIN := 6.0  # s a story time stays at least before the day comes back (a short meeting and off at once)
var _in_hall := false  # stage21b: at 센리큐's 빈 다실 (in on its ground, out past HALL_OUT or on another island)
const TOD_OUT := 12.0  # m from where the scene began before the day comes back (or another island, or flight)
const HALL_OUT := 60.0
const STORY_HOURS := {"저녁": 18.28, "밤": 20.1, "새벽": SkyState.DAWN}  # stage21b: acts.json time words (노을, 저녁 = the night's look)
const TOD_RANK := {"저녁": 1, "밤": 2, "새벽": 3}  # meetings that follow on in one place only go on (evening to night), never back


## stage21b (91-time-of-day): the one place the story turns the sky: the meeting or scene now (acts.json time),
## 6-8's night, 연이's letter (1-7), the 구름문, and the 빈 다실's evening light; else the player's own hour.
## A scene's time stays until he leaves its place (TOD_OUT, another island, flight); a scene that opens meanwhile
## goes straight to its own time. Daylight.story_hour is never saved: the save's "hour" stays the player's pick,
## and the studio's tune lies on top. Daylight glides every change over SkyState.GLIDE_S.
func _story_time() -> void:
	var here := Vector3(player.x, player.y, player.z)
	var hall := Terrain.island(3)
	if player.ground == 3:
		_in_hall = true
	elif _in_hall and (player.ground >= 0 or Vector2(player.x - hall.x, player.z - hall.z).length() > HALL_OUT):
		_in_hall = false
	var now := ""
	if _sixth_dusk or _sixth >= 0.0:
		now = "meet sixth.1"
	elif _letter_on:
		now = "letter"
	elif ride and str(ride.get("_scene")) == "gate":
		now = "cloud"
	elif _scene_key != "" and not _talk.is_empty() and Acts.time(_scene_key) != "":
		now = _scene_key
	elif narrative.current != "" and Acts.time("scene " + narrative.current) != "":
		now = "scene " + narrative.current
	if now != "" and now != _tod:
		var near := _tod != "" and here.distance_to(_tod_at) < TOD_OUT and player.ground == _tod_ground
		if not near or int(TOD_RANK.get(Acts.time(now), 0)) >= int(TOD_RANK.get(Acts.time(_tod), 0)):
			_tod = now
			_tod_at = here
			_tod_ground = player.ground
			_tod_since = elapsed
	elif now == "" and _tod != "" and elapsed - _tod_since >= TOD_MIN and (here.distance_to(_tod_at) > TOD_OUT or player.ground != _tod_ground):
		_tod = ""
	var key := _tod if _tod != "" else ("ground 3" if _in_hall else "")
	var t := Acts.time(key) if key != "" else ""
	Daylight.story_hour = float(STORY_HOURS.get(t, -1.0))
	if key + t != _time_why:
		_time_why = key + t
		print("때 %.1f: %s %s" % [elapsed, key if key != "" else "-", t if t != "" else "낮(고른 때)"])


var _era_seen := -1
var _all_closed := false
var _log_label := ""
var _log_skips := 0


## --tourlog=1: print each label change and skip record (checks of the live tour rows).
func _tour_log() -> void:
	if tour.label != _log_label:
		_log_label = tour.label
		print("TOUR %.1f %s home=%d at %.1f,%.1f bonded=%s trust=%s" % [elapsed, tour.label, tour.home, player.x, player.z, JSON.stringify(tour.ext.bonded.keys()) if tour.ext else "", JSON.stringify(_jj().get("animalTrust", {}))])
	if tour.ext and tour.ext.skipped.size() > _log_skips:
		for k in range(_log_skips, tour.ext.skipped.size()):
			print("SKIP %.1f %s" % [elapsed, JSON.stringify(tour.ext.skipped[k])])
		_log_skips = tour.ext.skipped.size()


var _pine_mesh := {}  # pine id -> baked mesh node (world.js trunks)


var _yeoni_down := false  # stage18: 연이 moved to the hall's bench (4-7)
var _letter_on := false  # stage18: 연이's letter (1-7) is being read
var _glance := -1.0  # stage19 (2-7): s into 문길's "내가 끊었어" line: the eye goes down to his own sword
var _bench_empty := false  # stage19 (6-7): after the cup brewed again the long bench is empty (센리큐 is up at the 구름문)
var _bench_shot := -1.0  # stage19 (6-7): s into the shot of the empty bench and the warm kettle
var _hall := {}  # camp.js teaHouse stage role -> baked meshes named 'hall <role>' (tools/ref/bake.cjs)
var _hall_key := ""
var _elder: Node3D  # 센리큐 on the long bench (camp.js teaHouse guest)


## autoplay-story: a small prop between the tea camera and the tea things hides while the tea is open
## (camp.js hides the hall lamps with clearView the same way); eye == target puts them all back.
var _tea_props: Array[GeometryInstance3D] = []
var _tea_props_at := -2
var _tea_hidden: Array[GeometryInstance3D] = []


func _clear_tea_view(eye: Vector3, target: Vector3) -> void:
	if eye == target:
		for g in _tea_hidden:
			g.visible = true
		_tea_hidden.clear()
		_hall_key = ""  # the hall's own stage roles decide again
		return
	if _tea_props_at != player.ground:
		_tea_props_at = player.ground
		_tea_props.clear()
		for i: int in baked.mesh_nodes:
			var g := baked.mesh_nodes[i] as GeometryInstance3D
			if g:
				var box := g.global_transform * g.get_aabb()
				if box.size.length() < 1.5 and box.get_center().distance_to(target) < 5.0:
					_tea_props.append(g)
	var near := target.lerp(eye, 0.15)  # the kettle, bowl and brazier at the target stay
	for g in _tea_props:
		if g.visible and (g.global_transform * g.get_aabb()).grow(0.05).intersects_segment(eye, near) != null:
			g.visible = false
			_tea_hidden.append(g)


## autoplay-story: the tea close-up is framed for Soljae's baked teaware (FIRE only); at another
## home's fire it only found the big kettle. There: 문길 and the fire from the side, both in frame.
func _tea_side_shot(aspect: float) -> Array[Vector3]:
	var f := _fire()
	var h := Vector3(player.x, player.y, player.z)
	var along := Vector2(f.x - h.x, f.z - h.z)
	along = along.normalized() if along.length() > 0.3 else Vector2(0.0, -1.0)
	var side := Vector3(-along.y, 0.0, along.x)
	if side.x + side.z < 0.0:
		side = -side  # the close-up's side (+x, +z of the fire)
	var mid := h.lerp(f, 0.5) + Vector3(0.0, 0.75, 0.0)
	var back := Vector3(along.x, 0.0, along.y) * (3.0 if aspect < 0.85 else 1.0)  # portrait: from behind his shoulder, so he and the fire line up in the narrow width
	return [mid + side * 3.0 - back + Vector3(0.0, 1.4, 0.0), h.lerp(f, 0.3) + Vector3(0.0, 0.75, 0.0)]


## camp.js teaHouse() update: the empty tearoom's stages by j.build / style / finished.
## ponytail: no clearView cut-away (sections blocking the camera stay drawn) and no
## constrainHall walls; Yeoni (quiet style) has no bench model yet.
func _show_hall() -> void:
	var level := int(journey.get("build", 0))
	var open := str(journey.get("style", "")) == "open"
	var key := "%d %s %s %d" % [level, open, journey.get("finished", false), int(journey.get("pineUsed", 0))]
	if key == _hall_key:
		return
	_hall_key = key
	if _hall.is_empty():
		for i: int in baked.mesh_nodes:
			var n := str(baked.manifest.meshes[i].name)
			if n.begins_with("hall "):
				if not _hall.has(n.substr(5)):
					_hall[n.substr(5)] = []
				_hall[n.substr(5)].append(baked.mesh_nodes[i])
	var shown := {"broken": level == 0, "frame": level < 2, "deck": level >= 1, "pineSteps": level >= 1 and int(journey.get("pineUsed", 0)) > 0,
		"roof": level >= 2, "back": level >= 2, "rail": level >= 2, "pillar": level >= 2, "lamps": level >= 3, "curtain": level >= 3 and open,
		"scroll": level >= 3 and not open, "open": level >= 3 and open, "quiet": level >= 3 and not open, "guest": Tour._t(journey.get("finished")), "garden": true}
	for role: String in _hall:
		for n: Node3D in _hall[role]:
			n.visible = shown.get(role, true)
	# camp.js: elder.visible = open.visible (inside guest, shown once finished); rikyu.glb from the cast bundle
	var elder_on: bool = shown.open and shown.guest
	if elder_on and _elder == null and ResourceLoader.exists("res://assets/cast/rikyu.glb"):
		_elder = (load("res://assets/cast/rikyu.glb") as PackedScene).instantiate() as Node3D
		var a: Dictionary = Tour.world.places[3].fire
		_elder.position = Vector3(float(a.x) - 1.08, float(a.y) + 0.64, float(a.z) - 1.76)
		baked.get_parent().add_child(_elder)  # beside the bake, as Cast.attach does
		var living := Cast._living_material(baked)
		if living:
			Cast._dress(_elder, living)
	if _elder:
		_elder.visible = elder_on and not _bench_empty


## world.restoreTrees / fell: a felled pine's mesh is hidden.
func _show_pines() -> void:
	if _pine_mesh.is_empty():
		for i: int in baked.mesh_nodes:
			var m: Array = baked.manifest.meshes[i].matrix
			for t: Dictionary in obstacles.pines:
				if absf(float(m[12]) - float(t.x)) < 0.05 and absf(float(m[14]) - float(t.z)) < 0.05:
					_pine_mesh[int(t.id)] = baked.mesh_nodes[i]
	for id: int in _pine_mesh:
		(_pine_mesh[id] as Node3D).visible = not obstacles.pines[id].felled


## main.js chop(q, kind): J twice or L once fells the pine within 2.1 m.
func _chop(q: Object, kind: String) -> bool:
	if q.ground < 0 or kind == "dodge" or Wildlife.truthy(Journey.foe(journey, q.ground).get("active")):
		return false
	var tree: Variant = null
	for t: Dictionary in obstacles.pines:
		if not t.felled and int(t.id) / 2 == q.ground and Obstacles.dist(q, t) < 2.1:
			tree = t
			break
	if tree == null:
		return false
	if Tour._n(journey.get("rest")) > 0.0:
		return true  # '베는 중'
	journey.rest = 0.45
	journey.slash = 0.38
	journey.combo = 3 if kind == "heavy" else 1
	player.heading = atan2(float(tree.x) - q.x, float(tree.z) - q.z)
	if not journey.get("treeCuts") is Dictionary:
		journey.treeCuts = {}
	var key := str(tree.id)
	journey.treeCuts[key] = int(journey.treeCuts.get(key, 0)) + (2 if kind == "heavy" else 1)
	var result := "소나무 · 한 번 더 베기"
	if int(journey.treeCuts[key]) >= 2:
		tree.felled = true
		if not journey.get("felled") is Array:
			journey.felled = []
		journey.felled.append(int(tree.id))
		journey.timber = int(journey.get("timber", 0)) + 1
		result = "소나무 목재 +1 · 빈 다실 화로에서 재건" if int(journey.get("build", 0)) < CharcoalKiln.HALL_TIMBER else "소나무 목재 +1"  # issue 4: after the hall, timber goes to the 숯가마
		Audio.cue("build")
		_show_pines()
	else:
		Audio.cue("chop")
	combat.say(result)
	return true


var _crowns: Array = []  # grove.js trees {x, y, z, r, h, hidden} from the bake (obstacles.groves)


## grove.js clearCrowns(groves, eye, p): trees on the camera→문길 line are hidden
## (colour pass only; the shader takes the first 4 as x, z, radius, base y).
func _clear_crowns() -> void:
	if _crowns.is_empty():
		for g: Dictionary in (baked.manifest.get("obstacles", {}) as Dictionary).get("groves", []):
			for tr: Dictionary in g.trees:
				_crowns.append({"x": float(tr.x), "y": float(tr.y), "z": float(tr.z), "r": float(tr.r), "h": float(tr.h), "hidden": false})
	var eye := cam.global_position
	var me := water.focus() if water and water.busy() else vista.focus() if vista and vista.busy() else charcoal.focus() if charcoal and charcoal.busy() else guests.focus() if guests and guests.framing() else Vector3(player.x, player.y, player.z)  # issue 1: the guest or the table; issue 2: the spout
	var dx := eye.x - me.x
	var dy := eye.y - me.y - 1.05
	var dz := eye.z - me.z
	var out: Array[Vector4] = []
	for tr: Dictionary in _crowns:
		var vx: float = tr.x - me.x
		var vz: float = tr.z - me.z
		var vy: float = tr.y + 0.68 * tr.h - me.y - 1.05
		var k := pow((tr.r + 0.38) / (0.39 * tr.h + 0.22), 2.0)
		var u := clampf((vx * dx + vy * dy * k + vz * dz) / (dx * dx + dy * dy * k + dz * dz + 0.0001), 0.0, 1.0)
		tr.hidden = (vx - u * dx) ** 2 + k * (vy - u * dy) ** 2 + (vz - u * dz) ** 2 < (tr.r + (0.52 if tr.hidden else 0.36)) ** 2
		tr.hidden = tr.hidden or (Vector2(tr.x - eye.x, tr.z - eye.z).length() < tr.r + (0.7 if tr.hidden else 0.5) and eye.y < tr.y + tr.h + 0.3)  # systems/taste: the lens in its crown or at its trunk (PathProps CLUMP_CLEAR's rule)
		if tr.hidden and out.size() < 4:
			out.append(Vector4(tr.x, tr.z, tr.r + 0.25, tr.y))
	# ponytail: 4 slots; the original hides any number. Raise when a view line crosses more trees.
	for i in 4:
		RenderingServer.global_shader_parameter_set(StringName("three_crown%d" % i), out[i] if i < out.size() else Vector4.ZERO)


## main.js hero.update(t, dt, state, …): the pose from the journey timers first.
func _hero_state() -> String:
	var ph := str(journey.get("phase", ""))
	if (ph != "" and ph != "build") or mode == "closet":
		return "idle"
	if mode == "end":
		return "run" if _sixth >= SIXTH_WALK and player.speed() > 0.25 else "win"  # stage20: his walk out of the gate (kept end)
	for k: String in ["slash", "dodge"]:
		if Tour._t(journey.get(k)):
			return k
	if Tour._t(journey.get("soothe")):
		return "calm"
	if Tour._t(journey.get("harvest")):
		return "pick"
	if Tour._t(journey.get("hurt")):
		return "hurt"
	return player.pose_state()


func _hero_j() -> Dictionary:
	var out := {}
	for k: String in ["slash", "dodge", "hurt", "drink", "harvest", "combo", "counter", "bright", "soothe"]:
		out[k] = journey.get(k, 0)
	return out


## --seq=<dir> [--every=N]: every N-th frame as a jpg (A2; ffmpeg joins them).
func _save_seq() -> void:
	if not Probe.args.has("seq") or Engine.get_process_frames() % int(Probe.value("every", "6")) != 0:
		return
	var dir := Probe.value("seq")
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_jpg("%s/%06d.jpg" % [dir, Engine.get_process_frames()], 0.8)
