extends RefCounted
## Open, layered strokes. No filled aura, actor material or gameplay state.
static func stroke(fx: Node2D, a: Vector2, b: Vector2, alpha: float, width: float) -> void:
	if a.distance_squared_to(b) < 0.01: return
	fx.draw_line(a,b,Color(0.28,0.78,1.0,alpha*0.10),width+4.5,true)
	fx.draw_line(a,b,Color(0.86,0.98,1.0,alpha),width,true)

static func draw_contact(fx: Node2D) -> void:
	var t: float = clampf(fx.age/fx.lifetime,0,1)
	var size: float = fx.contact_size
	var energy: float = minf(0.95,fx.gain*2.2)
	var strike: float = 1.0-smoothstep(0.05,0.46,t)
	var angle: float = [-0.16,0.24,-0.30][fx.attack_step-1]
	var axis: Vector2 = fx.direction.rotated(angle)
	# One tapered cut, a second offset counter-cut, then a stronger third accent.
	for ray in fx.attack_step:
		var turn: float = [0.0,0.72,-0.82][ray]
		var along := axis.rotated(turn)
		var center := along.orthogonal()*float(ray-1)*2.5*size
		var length := (35.0+float(fx.attack_step)*8.0-float(ray)*8.0)*size
		for segment in 8:
			var u := float(segment)/8.0
			var v := float(segment+1)/8.0
			var a := center+along*lerpf(-length*0.42,length,u)
			var b := center+along*lerpf(-length*0.42,length,v)
			var taper := sin(PI*(u+v)*0.5)
			stroke(fx,a,b,energy*strike*(0.9-float(ray)*0.12),maxf(0.6,taper*(2.2+fx.attack_step*0.35)*size))
	# Directed electrical forks peel away from the struck plate, then vanish.
	var spark_fade := 1.0-smoothstep(0.12,0.85,t)
	for i in 3+fx.attack_step:
		var side := -1.0 if i%2 == 0 else 1.0
		var outward: Vector2 = fx.direction.rotated(side*(0.5+float(i)*0.24))
		var travel := (9.0+sqrt(t)*(17.0+float(i%3)*5.0))*size
		var head := outward*travel
		var bend := outward.orthogonal()*side*(2.4+float(i%2))*size
		var points := PackedVector2Array([head-outward*12.0*size,head-outward*8.0*size+bend,head-outward*4.0*size-bend*0.6,head])
		fx.draw_polyline(points,Color(0.28,0.8,1.0,energy*spark_fade*0.13),3.7,true)
		fx.draw_polyline(points,Color(0.72,0.95,1.0,energy*spark_fade*0.8),0.85,true)
	# Delayed open paths follow only the near side of the armor; the body stays visible.
	var armor: float = fx.armor_gain*fx.gain*2.0
	var reveal := smoothstep(0.04,0.34,t)
	var erase := smoothstep(0.34,1.0,t)
	var tangent: Vector2 = fx.direction.orthogonal()
	var normal: Vector2 = -fx.direction
	var radius: float = minf(fx.armor_extent.x,fx.armor_extent.y)*0.42
	for side in [-1.0,1.0]:
		for i in 15:
			var u := float(i)/15.0
			var v := float(i+1)/15.0
			if u < erase or v > reveal: continue
			var a: Vector2 = normal*sin(u*PI*0.8)*radius*0.3+tangent*side*u*minf(65.0,fx.armor_extent.y*0.4)
			var b: Vector2 = normal*sin(v*PI*0.8)*radius*0.3+tangent*side*v*minf(65.0,fx.armor_extent.y*0.4)
			var pulse := (1.0-u*0.65)*(1.0-t)
			stroke(fx,a,b,armor*pulse,0.8)
	# Few anisotropic steel flecks, never fire/orange puffs.
	for i in 2+fx.attack_step:
		var out: Vector2 = fx.direction.rotated(-1.0+float(i)*0.46)
		var at := out*(10.0+t*(27.0+float(i)*5.0))*size+Vector2(0,t*t*16.0)
		var edge := out.rotated(t*4.0)*1.8*size
		var chip := PackedVector2Array([at-edge,at+edge,at+edge.orthogonal()*0.45])
		fx.draw_colored_polygon(chip,Color(0.5,0.74,0.84,energy*(1.0-t)*0.7))

static func draw_weapon(fx: Node2D) -> void:
	var t: float = clampf(fx.age/fx.lifetime,0,1)
	var fade := 1.0-smoothstep(0.0,1.0,t)
	var radius := 28.0 if fx.variant in ["drone","neo_hornet_boss"] else 42.0
	var color := Color(0.66,0.89,1.0)
	if fx.variant == "m7_boss_room": color = Color(0.86,0.74,1.0)
	for i in 18:
		var u := float(i)/18.0
		var v := float(i+1)/18.0
		var a: Vector2 = fx.direction.rotated(lerpf(-1.15,0.85,u))*(radius+t*9.0)
		var b: Vector2 = fx.direction.rotated(lerpf(-1.15,0.85,v))*(radius+t*9.0)
		var taper := sin(PI*(u+v)*0.5)
		fx.draw_line(a,b,Color(color,fx.gain*fade*0.1),5.0,true)
		fx.draw_line(a,b,Color(color,fx.gain*fade*0.95),maxf(0.55,taper*2.2),true)
