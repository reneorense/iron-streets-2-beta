extends Node3D

# Stage 1 source: original Part I Downtown Streets; four waves, no boss.
const WAVES = [["thug","thug","runner"],["thug","bat","thug","runner"],["thug","runner","bat"],["thug","brawler","bat","runner"]]
const DATA = {"thug":[65,2.0,9,200],"runner":[52,3.0,8,240],"bat":[78,2.1,14,290],"brawler":[125,1.6,16,360]}
const HERO_HEIGHT = 1.85
var player: Dictionary
var enemies: Array[Dictionary] = []
var props: Array[Dictionary] = []
var effects: Array[Dictionary] = []
var camera: Camera3D
var hud: Label
var message: Label
var health: ProgressBar
var energy: ProgressBar
var joy = Vector2.ZERO
var stick: Control
var knob: ColorRect
var joy_id = -1
var touch_buttons: Dictionary = {}
var wave = 0
var score = 0
var hp = 100.0
var sp = 100.0
var done = false
var clock = 0.0
var next_wave = 0.0
var attack_queue = ""
var combo = 0
var combo_clock = 0.0
var audio: AudioStreamPlayer
var start_button: Button
var rng = RandomNumberGenerator.new()
var mat_cache = {}

func _ready():
	rng.seed = 137
	build_world()
	make_ui()
	reset_game()
	if "--smoke-test" in OS.get_cmdline_user_args():
		run_smoke()

func material(c: Color, texture: Texture2D = null) -> StandardMaterial3D:
	if texture == null and mat_cache.has(c):
		return mat_cache[c]
	var m = StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.86
	if texture:
		m.albedo_texture = texture
	else:
		mat_cache[c] = m
	return m

func box(parent: Node3D, at: Vector3, size: Vector3, c: Color, texture: Texture2D = null) -> MeshInstance3D:
	var m = MeshInstance3D.new()
	var b = BoxMesh.new()
	b.size = size
	m.mesh = b
	m.material_override = material(c, texture)
	parent.add_child(m)
	m.position = at
	return m

func ball(parent: Node3D, at: Vector3, size: Vector3, c: Color) -> MeshInstance3D:
	var m = MeshInstance3D.new()
	var b = SphereMesh.new()
	b.radial_segments = 12
	b.rings = 6
	m.mesh = b
	m.material_override = material(c)
	parent.add_child(m)
	m.position = at
	m.scale = size
	return m

func joint(parent: Node3D, at: Vector3) -> Node3D:
	var n = Node3D.new()
	parent.add_child(n)
	n.position = at
	return n

func route(x: float) -> float:
	return -5.0 * clampf((x - 10.5)/13.2, 0.0, 1.0)

func road_limit(p: Vector3) -> Vector3:
	p.x = clampf(p.x, 0.7, 46.0)
	p.z = clampf(p.z, route(p.x)-3.25, route(p.x)+3.25)
	return p

func build_world():
	var env = WorldEnvironment.new()
	var e = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#172027")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#aeb9c3")
	e.ambient_light_energy = 0.7
	env.environment = e
	add_child(env)
	var sun = DirectionalLight3D.new()
	sun.light_color = Color("#ffd6aa")
	sun.light_energy = 1.1
	sun.rotation_degrees = Vector3(-48,-35,0)
	sun.shadow_enabled = true
	add_child(sun)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 10.5
	camera.near = 0.1
	camera.far = 100
	add_child(camera)
	camera.current = true
	var asphalt = preload("res://assets/original/route_asphalt26.jpg")
	var sidewalk = preload("res://assets/original/route_sidewalk26.jpg")
	var facade = preload("res://assets/original/facade_downtown26.jpg")
	box(self,Vector3(23,-0.28,-2),Vector3(55,0.45,25),Color("#353b3e"))
	# Continuous planar road strips: real world geometry, no canvas stretching.
	for i in range(48):
		var x = float(i)
		var z = route(x+0.5)
		box(self,Vector3(x+0.5,-0.06,z),Vector3(1.02,0.12,7.6),Color("#b2b0a9"),asphalt)
		for side in [-1,1]:
			box(self,Vector3(x+0.5,0.025,z+side*4.1),Vector3(1.02,0.25,1.1),Color("#b8b0a3"),sidewalk)
		if i%3 == 0:
			box(self,Vector3(x+0.5,0.012,z),Vector3(0.75,0.025,0.06),Color("#a39a80"))
	for i in range(8):
		var x = 3.0+i*6.0
		var z = route(x)-6.6
		var h = 4.4+float(i%3)*0.55
		var building = box(self,Vector3(x,h/2,z),Vector3(5.65,h,3.6),Color("#625956"))
		var face = MeshInstance3D.new()
		var q = QuadMesh.new()
		q.size = Vector2(5.65, h)
		face.mesh = q
		face.material_override = material(Color.WHITE,facade)
		building.add_child(face)
		face.position = Vector3(0,0,1.806)
		box(self,Vector3(x,h+0.06,z),Vector3(5.9,0.18,3.8),Color("#48484a"))
		var lamp_x = x-2.0
		var lamp_z = route(lamp_x)-3.9
		box(self,Vector3(lamp_x,1.65,lamp_z),Vector3(0.09,3.3,0.09),Color("#505659"))
		box(self,Vector3(lamp_x,3.25,lamp_z+0.26),Vector3(0.11,0.09,0.65),Color("#505659"))
		box(self,Vector3(lamp_x,3.19,lamp_z+0.55),Vector3(0.28,0.10,0.32),Color("#e9b16c"))
		if i%2==0:
			var light = OmniLight3D.new()
			light.position=Vector3(lamp_x,3.1,lamp_z+0.55)
			light.light_color=Color("#ffc078")
			light.light_energy=1.5
			light.omni_range=5.5
			add_child(light)
	# Jeepney proxy body with the original jeepney art on a visible side panel.
	var j = joint(self,Vector3(7,0,route(7)-4.65))
	box(j,Vector3(0,0.72,0),Vector3(3.5,1.1,1.2),Color("#777c79"))
	box(j,Vector3(-0.25,1.31,0),Vector3(2.8,0.18,1.30),Color("#9b8c6d"))
	for x in [-1.1,1.1]:
		for z in [-0.57,0.57]:
			ball(j,Vector3(x,0.30,z),Vector3(0.62,0.62,0.32),Color("#202327"))
	var art = Sprite3D.new()
	art.texture = preload("res://assets/original/jeepney.png")
	art.pixel_size = 0.0034
	art.position=Vector3(0,0.77,0.62)
	art.shaded=true
	j.add_child(art)

func make_fighter(kind: String, at: Vector3) -> Dictionary:
	var root = joint(self,at)
	var visual = joint(root,Vector3.ZERO)
	var hero = kind=="hero"
	var skin = Color("#b98e73") if hero else Color("#b78062")
	var shirt = Color("#424548") if hero else (Color("#425a6c") if kind=="brawler" else Color("#813b34"))
	var pants = Color("#252a2c") if hero else Color("#3c5267")
	var hips = joint(visual,Vector3(0,0.94,0))
	box(hips,Vector3(0,0.02,0),Vector3(0.41,0.23,0.25),pants)
	var torso = joint(hips,Vector3(0,0.14,0))
	box(torso,Vector3(0,0.25,0),Vector3(0.51,0.51,0.29),shirt)
	var head = joint(torso,Vector3(0,0.62,0))
	ball(head,Vector3(0,0.04,0),Vector3(0.30,0.35,0.30),skin)
	ball(head,Vector3(0,0.16,-0.025),Vector3(0.31,0.17,0.31),Color("#242223"))
	box(head,Vector3(-0.06,0.07,0.135),Vector3(0.04,0.025,0.02),Color("#292526"))
	box(head,Vector3(0.06,0.07,0.135),Vector3(0.04,0.025,0.02),Color("#292526"))
	var arms = []
	var elbows = []
	var legs = []
	var knees = []
	var feet = []
	var hands = []
	for side in [-1,1]:
		var arm = joint(torso,Vector3(side*0.31,0.44,0))
		box(arm,Vector3(0,-0.13,0),Vector3(0.17,0.28,0.19),shirt)
		var elbow = joint(arm,Vector3(0,-0.27,0))
		box(elbow,Vector3(0,-0.12,0),Vector3(0.15,0.26,0.16),skin)
		var hand = joint(elbow,Vector3(0,-0.27,0))
		ball(hand,Vector3.ZERO,Vector3(0.18,0.18,0.18),skin)
		arms.append(arm)
		elbows.append(elbow)
		hands.append(hand)
		var leg = joint(hips,Vector3(side*0.13,-0.08,0))
		box(leg,Vector3(0,-0.19,0),Vector3(0.20,0.40,0.23),pants)
		var knee = joint(leg,Vector3(0,-0.40,0))
		box(knee,Vector3(0,-0.17,0),Vector3(0.15,0.35,0.17),skin if hero else pants)
		var foot = joint(knee,Vector3(0,-0.36,0))
		box(foot,Vector3(0,-0.025,0.055),Vector3(0.19,0.13,0.29),Color("#25282b"))
		if hero:
			box(foot,Vector3(0,-0.081,0.055),Vector3(0.20,0.045,0.30),Color("#c0c1b9"))
		legs.append(leg)
		knees.append(knee)
		feet.append(foot)
	if kind=="brawler":
		visual.scale=Vector3(1.18,1.15,1.18)
	if kind=="runner":
		visual.scale=Vector3(0.88,0.95,0.88)
	var shadow = MeshInstance3D.new()
	var disc = CylinderMesh.new()
	disc.top_radius=0.38
	disc.bottom_radius=0.38
	disc.height=0.012
	shadow.mesh=disc
	var sm=StandardMaterial3D.new()
	sm.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_color=Color(0.025,0.025,0.025,0.47)
	shadow.material_override=sm
	root.add_child(shadow)
	shadow.position.y=0.025
	var hpmax = 100 if hero else DATA[kind][0]
	var fighter={"root":root,"visual":visual,"hips":hips,"torso":torso,"arms":arms,"elbows":elbows,"legs":legs,"knees":knees,"feet":feet,"hands":hands,"kind":kind,"hp":hpmax,"maxhp":hpmax,"phase":0.0,"travel":0.0,"timer":0.0,"duration":0.0,"action":"","hit":false,"hurt":0.0,"cool":0.0,"jump":0.0,"vy":0.0,"weapon":null,"dir":Vector3(1,0,0),"knock":Vector3.ZERO}
	if kind=="bat":
		equip(fighter)
	return fighter

func equip(f: Dictionary):
	if is_instance_valid(f.weapon):
		return
	var hand: Node3D = f.hands[1]
	f.weapon=box(hand,Vector3(0,0,0.30),Vector3(0.085,0.085,0.67),Color("#8d6749"))

func pose(f: Dictionary, distance: float, dt: float):
	f.travel += distance
	var moving = distance>0.001
	var phase = f.travel*9.0
	var step = sin(phase) if moving else 0.0
	var lift = absf(step)*0.045 if moving else 0.0
	f.hips.position.y=0.94+lift
	f.torso.rotation=Vector3(0,0.09*step,0)
	for i in range(2):
		var sign_i=1.0 if i==0 else -1.0
		var swing=step*sign_i
		f.legs[i].rotation.x=swing*0.52
		f.knees[i].rotation.x=maxf(0.0,-swing)*0.72
		f.feet[i].rotation.x=-f.legs[i].rotation.x-f.knees[i].rotation.x
		f.arms[i].rotation=Vector3(-0.52-swing*0.35,0,sign_i*-0.12)
		f.elbows[i].rotation.x=-1.15+swing*0.18
	if f.action!="":
		var p=clampf(1.0-f.timer/maxf(f.duration,0.001),0.0,1.0)
		var drive=sin(clampf((p-0.16)/0.69,0,1)*PI)
		var coil=sin(clampf(p/0.22,0,1)*PI)
		if f.action=="punch" or f.action=="enemy":
			var a=combo%2 if f.kind=="hero" else 1
			f.torso.rotation.y=(drive*0.48-coil*0.25)*(1 if a==0 else -1)
			f.arms[a].rotation.x=-0.6-drive*1.0+coil*0.45
			f.elbows[a].rotation.x=-1.15+drive*1.05
			f.torso.rotation.x=drive*0.12
		elif f.action=="kick":
			f.legs[1].rotation.x=-drive*1.65
			f.knees[1].rotation.x=(1-drive)*0.30
			f.torso.rotation.x=-drive*0.17
		elif f.action=="special":
			f.torso.rotation.y=sin(p*TAU)*0.75
			f.arms[0].rotation.x=-1.25-drive*0.4
			f.arms[1].rotation.x=-1.25-drive*0.4
		elif f.action=="guard":
			f.arms[0].rotation.x=-1.0
			f.arms[1].rotation.x=-1.0
			f.elbows[0].rotation.x=-1.35
			f.elbows[1].rotation.x=-1.35
	if f.hurt>0:
		f.torso.rotation.x=-0.28
	if f.jump>0:
		f.legs[0].rotation.x=-0.35
		f.legs[1].rotation.x=0.35
		f.knees[0].rotation.x=0.4
	f.visual.position.y=f.jump

func move_fighter(f: Dictionary, delta: Vector3) -> float:
	var before: Vector3=f.root.position
	var after=road_limit(before+delta)
	# Simple circular fighter separation; no tunneling at capped timestep.
	var all: Array = [player] if not player.is_empty() else []
	all.append_array(enemies)
	for other in all:
		if other.root==f.root or other.hp<=0:
			continue
		var d: Vector3=after-other.root.position
		d.y=0
		if d.length()<0.48 and d.length()>0.001:
			after+=d.normalized()*(0.48-d.length())
	f.root.position=road_limit(after)
	return before.distance_to(f.root.position)

func face(f: Dictionary, d: Vector3):
	if d.length_squared()>0.001:
		f.dir=d.normalized()
		f.visual.rotation.y=atan2(d.x,d.z)

func action(f: Dictionary, name: String, duration: float):
	f.action=name
	f.duration=duration
	f.timer=duration
	f.hit=false

func hit_effect(at: Vector3, color: Color):
	var n=ball(self,at+Vector3(0,1,0),Vector3(0.22,0.22,0.22),color)
	effects.append({"node":n,"life":0.16})

func damage_enemy(e: Dictionary, amount: float, direction: Vector3):
	e.hp=maxf(0,e.hp-amount)
	e.hurt=0.27
	e.action=""
	e.timer=0.0
	e.knock=direction*2.4
	hit_effect(e.root.position,Color("#e6b378"))
	if e.hp<=0:
		score+=DATA[e.kind][3]
		e.visual.rotation.z=PI/2
		e.root.visible=false

func player_hit():
	var a: String=player.action
	var reach=1.75 if a=="kick" else (2.6 if a=="special" else 1.38)
	var amount=26.0 if a=="kick" else (48.0 if a=="special" else 17.0+combo*3)
	if is_instance_valid(player.weapon) and a=="punch":
		reach=1.9
		amount+=10
	for e in enemies:
		if e.hp<=0:
			continue
		var delta: Vector3=e.root.position-player.root.position
		if delta.length()<=reach and (a=="special" or player.dir.dot(delta.normalized())>0.12):
			damage_enemy(e,amount,delta.normalized())
	for p in props:
		if is_instance_valid(p.node) and p.node.position.distance_to(player.root.position)<reach and a!="guard":
			p.node.queue_free()
			p.node=null
			hp=minf(100,hp+5)
			equip(player)
			score+=50
			hit_effect(player.root.position,Color("#c8a47c"))
	tone(110 if a=="kick" else 150)

func tone(freq: float):
	var rate=22050
	var pcm=PackedByteArray()
	var length=int(rate*0.14)
	pcm.resize(length*2)
	for i in range(length):
		var t=float(i)/rate
		var v=(sin(TAU*freq*t)*0.55+sin(TAU*freq*2.13*t)*0.15+rng.randf_range(-0.32,0.32))*exp(-t*35)
		pcm.encode_s16(i*2,int(v*20000))
	var sample=AudioStreamWAV.new()
	sample.format=AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate=rate
	sample.data=pcm
	audio.stream=sample
	audio.play()

func spawn_wave():
	for e in enemies:
		e.root.queue_free()
	enemies.clear()
	var gate=4.5+wave*10.5
	for i in range(WAVES[wave].size()):
		var x=clampf(gate+2.0+i*0.85,1,45)
		var z=route(x)+(-1.9+float(i%3)*1.9)
		enemies.append(make_fighter(WAVES[wave][i],Vector3(x,0,z)))
	next_wave=0
	message.text="WAVE %d / 4  •  CLEAR THE STREET"%(wave+1)

func reset_game():
	for e in enemies:
		e.root.queue_free()
	enemies.clear()
	if not player.is_empty():
		player.root.queue_free()
	for p in props:
		if is_instance_valid(p.node):
			p.node.queue_free()
	props.clear()
	player=make_fighter("hero",Vector3(2,0,0))
	face(player,Vector3(1,0,0))
	hp=100
	sp=100
	wave=0
	score=0
	done=false
	next_wave=0
	combo=0
	combo_clock=0
	attack_queue=""
	for x in [6.0,16.0,27.0,38.0]:
		var p=box(self,Vector3(x,0.42,route(x)+2.5),Vector3(0.78,0.84,0.78),Color("#826d52"))
		for yy in [-0.28,0.28]:
			box(p,Vector3(0,yy,0.403),Vector3(0.8,0.11,0.04),Color("#514a3d"))
		props.append({"node":p})
	spawn_wave()
	camera.position=player.root.position+Vector3(8,8,10)
	camera.look_at(player.root.position+Vector3(0,0.8,0))
	start_button.hide()

func request(name: String):
	if done:
		return
	attack_queue=name

func _physics_process(dt):
	dt=minf(dt,0.05)
	clock+=dt
	for fx in effects.duplicate():
		fx.life-=dt
		fx.node.scale+=Vector3.ONE*dt*2.0
		if fx.life<=0:
			fx.node.queue_free()
			effects.erase(fx)
	if done or player.is_empty():
		return
	var keyboard=Vector2(float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))-float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))-float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
	var input=keyboard if keyboard.length()>0 else joy
	input=input.limit_length()
	var right=camera.global_basis.x
	right.y=0
	right=right.normalized()
	var forward=-camera.global_basis.z
	forward.y=0
	forward=forward.normalized()
	var d=right*input.x-forward*input.y
	combo_clock=maxf(0,combo_clock-dt)
	player.hurt=maxf(0,player.hurt-dt)
	sp=minf(100,sp+dt*7)
	if player.timer<=0 and attack_queue!="":
		var a=attack_queue
		attack_queue=""
		if a=="jump" and player.jump<=0:
			player.vy=6.0
			player.jump=0.01
		elif a=="special" and sp>=40:
			sp-=40
			action(player,a,0.66)
		elif a=="punch" or a=="kick":
			combo=(combo+1)%4 if combo_clock>0 else 0
			combo_clock=0.85
			if d.length()>0.15:
				face(player,d)
			else:
				var nearest=2.2
				for e in enemies:
					if e.hp>0:
						var offset: Vector3=e.root.position-player.root.position
						if offset.length()<nearest:
							nearest=offset.length()
							face(player,offset)
			action(player,a,0.36 if a=="punch" else 0.54)
		elif a=="guard":
			action(player,a,0.5)
	if player.jump>0:
		player.vy-=18.0*dt
		player.jump=maxf(0,player.jump+player.vy*dt)
	var dist=0.0
	if player.action=="" and player.hurt<=0:
		if d.length()>0.02:
			face(player,d)
			dist=move_fighter(player,d*4.1*dt)
	elif player.action=="punch" or player.action=="kick":
		if not player.hit and player.timer<player.duration*0.68:
			dist=move_fighter(player,player.dir*dt*1.6)
	if player.timer>0:
		player.timer-=dt
		if not player.hit and player.timer<=player.duration*0.53 and player.action!="guard":
			player.hit=true
			player_hit()
		if player.timer<=0:
			player.action=""
	pose(player,dist,dt)
	var living=0
	for e in enemies:
		if e.hp<=0:
			continue
		living+=1
		e.cool=maxf(0,e.cool-dt)
		e.hurt=maxf(0,e.hurt-dt)
		var delta: Vector3=player.root.position-e.root.position
		face(e,delta)
		var edist=0.0
		if e.hurt>0:
			edist=move_fighter(e,e.knock*dt)
			e.knock=e.knock.move_toward(Vector3.ZERO,dt*9)
		elif e.action=="enemy":
			e.timer-=dt
			if not e.hit and e.timer<=e.duration*0.48:
				e.hit=true
				if delta.length()<1.45 and player.jump<0.5 and player.hurt<=0:
					hp=maxf(0,hp-DATA[e.kind][2]*(0.25 if player.action=="guard" else 1.0))
					player.hurt=0.33
					hit_effect(player.root.position,Color("#d48d73"))
			if e.timer<=0:
				e.action=""
				e.cool=0.65+rng.randf()*0.45
		elif delta.length()>1.12:
			edist=move_fighter(e,delta.normalized()*DATA[e.kind][1]*dt)
		elif e.cool<=0:
			action(e,"enemy",0.62 if e.kind=="brawler" else 0.48)
		pose(e,edist,dt)
	if living==0:
		if wave==3:
			finish(true)
		else:
			next_wave+=dt
			message.text="MOVE TOWARD THE NEXT BLOCK"
			if player.root.position.x>=4.5+(wave+1)*10.5-4.0 or next_wave>6:
				wave+=1
				spawn_wave()
	if hp<=0:
		finish(false)
	var target: Vector3=player.root.position+Vector3(8,8,10)
	camera.position=camera.position.lerp(target,1-exp(-dt*6))
	# Do not rotate the camera during tracking.
	health.value=hp
	energy.value=sp
	hud.text="DOWNTOWN STREETS   •   STAGE 01   /   WAVE %d/4   /   SCORE %06d"%[wave+1,score]

func finish(win: bool):
	done=true
	message.text="STAGE CLEAR  •  %06d"%score if win else "GAME OVER  •  TRY AGAIN"
	start_button.text="REPLAY STAGE"
	start_button.show()

func _unhandled_key_input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_J: request("punch")
			KEY_K: request("kick")
			KEY_SPACE: request("jump")
			KEY_L: request("special")
			KEY_SHIFT: request("guard")
			KEY_R: reset_game()

func make_ui():
	var layer=CanvasLayer.new()
	add_child(layer)
	var ui=Control.new()
	layer.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter=Control.MOUSE_FILTER_IGNORE
	hud=Label.new()
	hud.position=Vector2(100,16)
	hud.add_theme_font_size_override("font_size",21)
	ui.add_child(hud)
	var portrait=TextureRect.new()
	portrait.texture=preload("res://assets/original/portrait.png")
	portrait.position=Vector2(15,12)
	portrait.size=Vector2(73,86)
	portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ui.add_child(portrait)
	health=ProgressBar.new()
	health.position=Vector2(100,48)
	health.size=Vector2(310,18)
	health.show_percentage=false
	ui.add_child(health)
	energy=ProgressBar.new()
	energy.position=Vector2(100,74)
	energy.size=Vector2(235,10)
	energy.show_percentage=false
	ui.add_child(energy)
	message=Label.new()
	message.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	message.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	message.offset_left=-340
	message.offset_right=340
	message.offset_top=95
	message.add_theme_font_size_override("font_size",24)
	ui.add_child(message)
	stick=Panel.new()
	ui.add_child(stick)
	stick.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	stick.offset_left=22
	stick.offset_right=190
	stick.offset_top=-190
	stick.offset_bottom=-22
	var style=StyleBoxFlat.new()
	style.bg_color=Color(0.07,0.09,0.11,0.62)
	style.border_color=Color(0.7,0.74,0.74,0.7)
	style.set_border_width_all(2)
	style.set_corner_radius_all(84)
	stick.add_theme_stylebox_override("panel",style)
	stick.mouse_filter=Control.MOUSE_FILTER_STOP
	stick.gui_input.connect(stick_event)
	knob=ColorRect.new()
	knob.color=Color(0.75,0.79,0.78,0.5)
	knob.size=Vector2(44,44)
	knob.position=Vector2(62,62)
	knob.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stick.add_child(knob)
	var buttons=[["PUNCH","punch",Vector2(-112,-122)],["KICK","kick",Vector2(-218,-122)],["JUMP","jump",Vector2(-112,-222)],["SPECIAL","special",Vector2(-218,-222)],["GUARD","guard",Vector2(-324,-100)]]
	for data in buttons:
		var b=Button.new()
		ui.add_child(b)
		b.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		b.offset_left=data[2].x
		b.offset_top=data[2].y
		b.offset_right=data[2].x+94
		b.offset_bottom=data[2].y+76
		b.text=data[0]
		b.add_theme_font_size_override("font_size",16)
		b.focus_mode=Control.FOCUS_NONE
		var name: String=data[1]
		touch_buttons[name]=b
		b.button_down.connect(func(): request(name))
	start_button=Button.new()
	ui.add_child(start_button)
	start_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	start_button.offset_left=-115
	start_button.offset_right=115
	start_button.offset_top=-28
	start_button.offset_bottom=28
	start_button.pressed.connect(reset_game)
	var caption=Label.new()
	ui.add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	caption.offset_top=-25
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	caption.text="PART II  •  0.1 TECHNICAL PREVIEW  |  WASD / J K SPACE L SHIFT"
	caption.add_theme_font_size_override("font_size",12)
	audio=AudioStreamPlayer.new()
	add_child(audio)

func _input(event):
	# Explicit independent touch routing: movement and attack may use different fingers.
	if not is_instance_valid(stick):
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if joy_id==-1 and stick.get_global_rect().has_point(event.position):
				joy_id=event.index
				set_joy(event.position-stick.global_position)
				get_viewport().set_input_as_handled()
				return
			for name in touch_buttons:
				if touch_buttons[name].get_global_rect().has_point(event.position):
					request(name)
					get_viewport().set_input_as_handled()
					return
		elif event.index==joy_id:
			joy_id=-1
			joy=Vector2.ZERO
			knob.position=Vector2(62,62)
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index==joy_id:
		set_joy(event.position-stick.global_position)
		get_viewport().set_input_as_handled()

func stick_event(event):
	if event is InputEventScreenTouch:
		if event.pressed and joy_id==-1:
			joy_id=event.index
			set_joy(event.position)
		elif not event.pressed and joy_id==event.index:
			joy_id=-1
			joy=Vector2.ZERO
			knob.position=Vector2(62,62)
	elif event is InputEventScreenDrag and event.index==joy_id:
		set_joy(event.position)
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed:
			set_joy(event.position)
		else:
			joy=Vector2.ZERO
			knob.position=Vector2(62,62)
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		set_joy(event.position)

func set_joy(p: Vector2):
	joy=((p-Vector2(84,84))/58).limit_length()
	knob.position=Vector2(62,62)+joy*52

func run_smoke():
	assert(WAVES.size()==4)
	assert(enemies.size()==3)
	assert(camera.projection==Camera3D.PROJECTION_ORTHOGONAL)
	assert(absf(route(24)+5.0)<0.001)
	assert(is_equal_approx(road_limit(Vector3(-4,0,99)).x, 0.7))
	var e=enemies[0]
	var before=e.hp
	damage_enemy(e,10,Vector3.RIGHT)
	assert(e.hp==before-10)
	equip(player)
	assert(is_instance_valid(player.weapon))
	assert(player.weapon.get_parent()==player.hands[1])
	print("IRON STREETS II SMOKE PASS")
	get_tree().quit()
