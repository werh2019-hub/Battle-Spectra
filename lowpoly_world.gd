extends RefCounted
const HALF=preload("res://match.gd").HALF_LENGTH
const Builder=preload("res://lowpoly.gd")

static func terrain(parent):
	var b=Builder.new()
	var rng=RandomNumberGenerator.new()
	rng.seed=5623
	# Outer tiles cover the wide opening view without a dense off-field mesh.
	for z in range(-64,64,8):
		for x in range(-72,72,8):
			if abs(x+4)<16 and abs(z+4)<40:continue
			var tint=Color("657e48").darkened(0.08+0.07*sin(x*0.17+z*0.11))
			b.quad(Vector3(x,0,z),Vector3(x,0,z+8),Vector3(x+8,0,z+8),Vector3(x+8,0,z),tint)
	for z in range(-40,40):
		for x in range(-16,16):
			var a=Vector3(x,0,z)
			var c=Vector3(x+1,0,z+1)
			for triangle in [[a,c,Vector3(x+1,0,z)],[a,Vector3(x,0,z+1),c]]:
				var first=b.vertices.size()
				b.tri(triangle[0],triangle[1],triangle[2],"647e45")
				for i in 3:
					var v=b.vertices[first+i]
					var shade=0.035+sin(v.x*0.52+v.z*0.17)*0.035+cos(v.z*0.37-v.x*0.18)*0.035
					b.colors[first+i]=Color("647e45").darkened(shade)
	b.finish(parent,true)

static func build(parent):
	terrain(parent)
	var b=Builder.new()
	var rng=RandomNumberGenerator.new()
	rng.seed=8323
	for i in 190:
		var x=rng.randf_range(-17,17)
		var z=rng.randf_range(-HALF-9,HALF+9)
		if (absf(x)<7 and absf(z)<HALF+3) or (z>12 and absf(x)<11):
			continue
		var h=rng.randf_range(1.7,3.8)
		b.tube(Vector3(x,0,z),Vector3(x,h*0.8,z),0.12,0.07,"72563b")
		if i%3==0:
			for n in 3:
				b.oval(Vector3(x+(n-1)*0.4,h*0.7+n*0.15,z),Vector3(h*0.35,h*0.28,h*0.32),["4b7242","66854b","3c6441"][n],7,3)
		else:
			for n in 3:
				var y=h*0.3+n*h*0.22
				b.tube(Vector3(x,y,z),Vector3(x,y+h*0.65,z),h*(0.34-n*0.07),0.02,["315c45","42714b","577c4b"][n],7)
	for side in [-1,1]:
		for i in roundi(2.0*HALF/0.8):
			var z=-HALF+i*0.8
			var x=side*(4.95+sin(z*0.6)*0.20)
			var next_x=side*(4.95+sin((z+0.8)*0.6)*0.20)
			b.quad(Vector3(x-0.31,0.008,z),Vector3(next_x-0.31,0.008,z+0.8),Vector3(next_x+0.31,0.008,z+0.8),Vector3(x+0.31,0.008,z),"91865e")
	# Rock clusters and grass leave the playable rectangle unobstructed.
	for i in 100:
		var x=rng.randf_range(-10,10)
		var z=rng.randf_range(-HALF-3,HALF+3)
		if (absf(x)<5.4 and absf(z)<HALF) or (z>12 and absf(x)<10):
			continue
		var size=rng.randf_range(0.16,0.65)
		b.oval(Vector3(x,size*0.20,z),Vector3(size,size*0.65,size*0.8),["7e847c","929080","68766d"][i%3],6,2)
	for i in 320:
		var x=rng.randf_range(-10,10)
		var z=rng.randf_range(-HALF-3,HALF+3)
		if absf(x)<5.0 and absf(z)<HALF:
			continue
		var h=rng.randf_range(0.12,0.3)
		var color=["809348","a0a657","6c8c42"][i%3]
		b.tri(Vector3(x-0.10,0.01,z),Vector3(x+0.04,h,z),Vector3(x+0.12,0.01,z),color)
		b.tri(Vector3(x,0.01,z-0.09),Vector3(x,h*0.8,z+0.04),Vector3(x,0.01,z+0.10),color)
	for side in [-1,1]:
		var x=side*6.2
		for z in range(-HALF,HALF,2):
			b.tube(Vector3(x,0,z),Vector3(x,0.65,z),0.07,0.06,"705137")
			for y in [0.27,0.55]:
				b.tube(Vector3(x,y,z),Vector3(x,y,z+1.9),0.05,0.05,"97704b")
		for z in range(-HALF+2,HALF,6):
			b.tube(Vector3(x-0.3*side,0,z),Vector3(x-0.3*side,1.05,z),0.07,0.08,"654b34")
			b.tube(Vector3(x-0.3*side,0.98,z),Vector3(x-0.3*side,1.18,z),0.13,0.18,"4e4540")
			b.tube(Vector3(x-0.3*side,1.15,z),Vector3(x-0.3*side,1.55,z),0.14,0,"e8a345",6)
			b.tube(Vector3(x-0.3*side,1.17,z),Vector3(x-0.3*side,1.46,z),0.08,0,"f4db88",5)
		for z in [-HALF+1.3,HALF-1.3]:
			b.tube(Vector3(x+0.15*side,0,z),Vector3(x+0.15*side,2.1,z),0.035,0.035,"8e7044")
			b.box(Vector3(x+0.15*side,1.92,z),Vector3(0.9,0.055,0.055),"d4ad62")
			b.box(Vector3(x+0.15*side,1.4,z),Vector3(0.74,0.9,0.04),"384b80" if z>0 else "914e42")
			b.box(Vector3(x+0.15*side,1.45,z+0.025),Vector3(0.22,0.32,0.015),"dac28b")
		# Supplies by the side of the arena.
		for i in 3:
			var at=Vector3(side*(7.1+i*0.35),0.3,11.6-i*0.55)
			b.box(at,Vector3(0.65,0.6,0.65),"86623f")
			for y in [-0.2,0.2]:
				b.box(at+Vector3(0,y,0.34),Vector3(0.67,0.07,0.035),"b18b5c")
			b.box(at+Vector3(0,0,0.35),Vector3(0.075,0.62,0.035),"b18b5c",Vector3(0,0,0.75))
	# Low vegetation in front of the camera, with taller groves beyond the back gate.
	for i in 150:
		var x=rng.randf_range(-24,24)
		var z=rng.randf_range(-HALF-19,HALF+13)
		if absf(x)<7.5 and absf(z)<HALF+2:continue
		var at=Vector3(x,0.02,z)
		var spread=rng.randf_range(0.35,1.35)
		b.oval(at,Vector3(spread*1.65,0.045,spread),["536a3e","75854c","677446"][i%3],7,2)
		if i%4==0 and (z<-HALF-3 or absf(x)>13):
			var h=rng.randf_range(2.4,4.2)
			b.tube(at,at+Vector3.UP*h,0.19,0.09,"655544")
			for tier in 3:
				var base=at+Vector3.UP*h*(0.30+tier*0.19)
				b.tube(base,base+Vector3.UP*h*0.62,spread*(1.2-tier*0.23),0.02,["365641","496642","607b49"][tier],6)
		else:
			var size=spread*0.44
			b.oval(at+Vector3.UP*size*0.38,Vector3(size,size*0.78,size*0.9),["5b713e","74834c","797b62"][i%3],6,2)
	# Fine ground detail stays below the feet and uses the scenery batch.
	for i in 700:
		var x=rng.randf_range(-5.3,5.3)
		var z=rng.randf_range(-HALF,HALF)
		if absf(x+sin(z*0.34)*0.7)<0.6 and i%3!=0:
			var dirt=["86764f","96835b","786b49"][i%3]
			b.tri(Vector3(x-0.09,0.011,z-0.08),Vector3(x+0.12,0.011,z),Vector3(x-0.02,0.011,z+0.11),dirt)
			continue
		var h=rng.randf_range(0.035,0.12)
		var color=["6e843c","8f9e4b","a5ae61","566f36"][i%4]
		b.tri(Vector3(x-0.045,0.012,z),Vector3(x,h,z+0.025),Vector3(x+0.035,0.012,z),color)
		if i%17==0:
			b.oval(Vector3(x,0.025,z),Vector3(0.045,0.03,0.06),"9b967e",5,2)
		if i%31==0:
			b.oval(Vector3(x,h,z),Vector3.ONE*0.026,"d5c997",4,2)
	# End lines and stone posts frame the two camps.
	for side in [-1,1]:
		for i in 11:
			var at=Vector3((i-5)*1.03,0.045,side*(HALF-0.2))
			b.oval(at,Vector3(0.28,0.07,0.19),"787e70",6,2)
		for x in [-5.7,5.7]:
			b.box(Vector3(x,0.35,side*(HALF-0.2)),Vector3(0.46,0.7,0.46),"747b73")
			b.box(Vector3(x,0.74,side*(HALF-0.2)),Vector3(0.6,0.12,0.6),"a3a18a")
	# Weathered stone gates beyond the battle bounds.
	for end in [-1,1]:
		var z=end*(HALF+2.1)
		for side in [-1,1]:
			var x=side*2.35
			b.bevel(Vector3(x,0.16,z),Vector3(1.0,0.32,1.0),"6c776e",0.15)
			for j in 4:
				b.bevel(Vector3(x,0.57+j*0.56,z),Vector3(0.69,0.53,0.68),["7b847b","858c7e","747e77","8d9385"][j],0.13)
			b.bevel(Vector3(x,2.52,z),Vector3(0.94,0.20,0.91),"a5a58e",0.13)
			b.bevel(Vector3(x,2.81,z),Vector3(0.48,0.40,0.49),"7c847a",0.15)
		b.bevel(Vector3(0,2.68,z),Vector3(4.5,0.35,0.64),"899080",0.12)
		b.bevel(Vector3(0,2.76,z+end*0.38),Vector3(0.52,0.65,0.16),"ac9b6c",0.18)
		for side in [-1,1]:
			b.box(Vector3(side*1.35,1.92,z+end*0.37),Vector3(0.58,1.20,0.05),"315c82" if end>0 else "824e46")
	for i in 12:
		var side=1 if i%2==0 else -1
		var at=Vector3(side*(10.0+rng.randf()*4),-0.18,-21+i*3.5)
		b.oval(at,Vector3(2.4,0.95,2.9),["536942","5b7049","64764d"][i%3],8,3)
	# Cloth tents outside the combat zone.
	for side in [-1,1]:
		var x=side*8.6
		var z=6.6
		b.tri(Vector3(x-0.9,0,z-1.0),Vector3(x,1.9,z-1.0),Vector3(x+0.9,0,z-1.0),"b5a47a")
		b.quad(Vector3(x-0.9,0,z-1.0),Vector3(x-0.9,0,z+1.0),Vector3(x,1.9,z+1.0),Vector3(x,1.9,z-1.0),"d2c49b")
		b.quad(Vector3(x,1.9,z-1.0),Vector3(x,1.9,z+1.0),Vector3(x+0.9,0,z+1.0),Vector3(x+0.9,0,z-1.0),"c4b58b")
		b.tri(Vector3(x-0.9,0,z+1.0),Vector3(x,1.9,z+1.0),Vector3(x+0.9,0,z+1.0),"443f35")
	b.finish(parent)
