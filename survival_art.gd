extends RefCounted
const Builder=preload("res://lowpoly.gd")

# Textured water and one scenery batch. Keep reeds outside the walkable strip.
static func build_swamp(parent):
	var b=Builder.new()
	var rng=RandomNumberGenerator.new()
	rng.seed=864
	var water=Builder.new()
	for z in range(-64,64,8):
		for x in range(-72,72,8):
			var tint=Color("36575a").darkened(0.11+0.08*sin(x*0.3+z*0.13))
			water.quad(Vector3(x,-0.08,z),Vector3(x,-0.08,z+8),Vector3(x+8,-0.08,z+8),Vector3(x+8,-0.08,z),tint)
	water.finish(parent,true)
	var length=preload("res://match.gd").HALF_LENGTH
	for z in range(-length,length):
		var x=5.6+0.3*sin(z)
		var nx=5.6+0.3*sin(z+1)
		b.quad(Vector3(-x,0,z),Vector3(-nx,0,z+1),Vector3(nx,0,z+1),Vector3(x,0,z),["526447","536749","506244"][rng.randi_range(0,2)])
		for side in [-1,1]:
			var p=Vector3(side*rng.randf_range(6,11),0,z)
			b.oval(p,Vector3(0.7,0.12,0.54),"36584c",6,2)
			for i in 3:
				var base=p+Vector3(i*0.16,0,0)
				var tip=base+Vector3(0.1,rng.randf_range(0.55,1.3),0)
				b.tube(base,tip,0.035,0.02,"93a655",4)
				b.tube(tip,tip+Vector3.UP*0.2,0.06,0.04,"b67f42",5)
			if z%5==0:
				b.tube(p,p+Vector3(0.45,2,0),0.34,0.12,"493e40",6)
				b.tube(p+Vector3(0.2,1,0),p+Vector3(-0.7,1.6,0),0.15,0.04,"594849",5)
				b.oval(p+Vector3(0.45,2,0),Vector3(1.7,0.65,1.1),"26463d",7,3)
			var lily=Vector3(side*rng.randf_range(6,15),0,z)
			b.oval(lily,Vector3(0.4,0.035,0.4),"54826a",7,2)
			b.oval(lily+Vector3.UP*0.08,Vector3(0.14,0.14,0.14),"d7aac4",5,2)
	for i in 105:
		var side=1 if i%2==0 else -1
		var z=rng.randf_range(-length-15,length+11)
		var x=side*rng.randf_range(11,28)
		if i%5==0:
			z=-length-rng.randf_range(4,16)
			x=rng.randf_range(-12,12)
		var at=Vector3(x,0,z)
		var radius=rng.randf_range(0.5,1.75)
		b.oval(at,Vector3(radius*1.45,0.13,radius),["3e5144","4d5a48","465f4f"][i%3],7,2)
		if i%3==0:
			var crown=at+Vector3(0.33,rng.randf_range(1.7,3.8),0.1)
			b.tube(at,crown,0.26,0.065,"514849",6)
			b.tube(at.lerp(crown,0.47),crown+Vector3(-0.9,-0.32,0.45),0.13,0.025,"62544d",5)
			b.oval(crown,Vector3(1.7,0.64,1.35),["334e3f","395546","42604d"][i%3],7,3)
		else:
			for n in 3:
				var base=at+Vector3(n*0.15,0.1,n*0.09)
				b.tube(base,base+Vector3(0.13,0.38+n*0.21,0.04),0.026,0.009,"75834a",5)
	b.finish(parent)

# Temporary silhouettes on existing animated bodies.
static func monster_details(model,id):
	var b=Builder.new()
	var body=model.get_node("Body")
	match id:
		"leviathan","hydra":
			model.set_meta("base_scale",Vector3.ONE*1.65)
			model.set_meta("health_height",3.9)
			var hydra=id=="hydra"
			var skin="437f66" if hydra else "35507a"
			b.oval(Vector3(0,0.7,0),Vector3(0.76,0.68,0.79),skin,8,4)
			for i in (3 if hydra else 8):
				var v=Vector3(i-1,0,0) if hydra else Vector3.RIGHT.rotated(Vector3.UP,i*TAU/8)
				var elbow=v*(0.6 if hydra else 1.1)+Vector3.UP*(1.38 if hydra else 0.3)
				var tip=elbow+Vector3(0,0.52,0.24) if hydra else elbow+v*0.25+Vector3.UP*(1.0+i%2*0.5)
				b.tube(Vector3.UP*0.6,elbow,0.25,0.17,skin,6)
				b.tube(elbow,tip,0.17,0.14 if hydra else 0.025,skin,6)
				if hydra:
					b.oval(tip,Vector3(0.27,0.21,0.39),skin,6,3)
					b.oval(tip+Vector3(0,0,0.3),Vector3(0.18,0.05,0.09),"f9c368",5,2)
		"elder_tree","fungus","flytrap":
			var color={"elder_tree":"648736","fungus":"ba583d","flytrap":"9c3247"}[id]
			b.oval(Vector3(0,1.94,0),Vector3(0.83,0.46,0.68),color,8,4)
			for i in 6:
				var p=Vector3.RIGHT.rotated(Vector3.UP,i*TAU/6)*0.46
				b.oval(p+Vector3.UP*2.26,Vector3.ONE*(0.33 if id=="elder_tree" else 0.09),"9dbb53" if id=="elder_tree" else "ffe1ab",5,2)
			model.set_meta("health_height",2.7*model.scale.y)
		"toad","leech":
			b.oval(Vector3(0,0.37,0),Vector3(0.59,0.43,0.65 if id=="toad" else 1.0),"768e37" if id=="toad" else "692d40",8,3)
			for side in [-1,1]:
				b.oval(Vector3(0.22*side,0.67,0.3),Vector3.ONE*0.13,"e4c867",6,3)
			model.set_meta("health_height",1.0)
		"mantis","bloodsucker":
			for side in [-1,1]:
				b.tube(Vector3(0,0.5,0),Vector3(side*0.4,0.95,0.38),0.09,0.14,"789841" if id=="mantis" else "bc343b",5)
				b.tube(Vector3(side*0.4,0.95,0.38),Vector3(side*0.23,0.41,0.84),0.13,0.01,"e5cf93",4)
		"basilisk","croc","griffin":
			for i in 4:
				b.tube(Vector3(0,0.86,i*0.2-0.3),Vector3(0,1.28,i*0.2-0.47),0.13,0.01,"d9b560" if id=="griffin" else "589064",5)
		"mud","troll":
			for side in [-1,1]:
				b.oval(Vector3(side*0.42,1.38,0),Vector3(0.35,0.29,0.36),"685044" if id=="mud" else "668443",6,3)
	if not b.vertices.is_empty():b.finish(body)
