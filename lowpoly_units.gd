extends RefCounted
const Builder=preload("res://lowpoly.gd")
const Elves=preload("res://elf_rules.gd")
const ELF_MELEE=["elf_warrior","forest_guard","blade_dancer","shadow_blade"]
const ENTS=["small_ent","ancient_ent"]
const SOLDIERS=["footman","spearman","shield_spearman","standard_bearer","halberdier","commander","knight","paladin"]
const HUMAN_CASTERS=["cleric","healer","battle_mage","archmage"]
const CROSSBOWS=["crossbowman","heavy_crossbowman"]
const SHIELDS=["footman","shield_spearman","commander","knight","paladin"]

static func part(parent,name,origin,builder):
	var node=Node3D.new()
	node.name=name
	parent.add_child(node)
	node.position=origin
	for i in builder.vertices.size():
		builder.vertices[i]-=origin
	builder.finish(node)
	return node

static func leg(model,side,bone,skin,cloth):
	var hip=Vector3(side*0.13,0.80,0)
	var knee=hip+Vector3(0,-0.38,0)
	var b=Builder.new()
	b.tube(hip,knee,0.085 if bone else 0.13,0.065 if bone else 0.10,skin if bone else cloth)
	b.oval(knee,Vector3.ONE*(0.075 if bone else 0.1),skin if bone else cloth,6,2)
	var upper=part(model,"LeftLeg" if side<0 else "RightLeg",hip,b)
	b=Builder.new()
	b.tube(knee,knee+Vector3(0,-0.34,0),0.07 if bone else 0.1,0.06 if bone else 0.08,skin if bone else "594938")
	if bone:
		b.oval(knee+Vector3(0,-0.365,0.07),Vector3(0.08,0.055,0.15),skin,6,2)
	else:
		b.box(knee+Vector3(0,-0.34,0.07),Vector3(0.22,0.16,0.33),"39302c")
	var lower=part(upper,"Shin",knee,b)
	lower.position=Vector3(0,-0.38,0)

static func pose_arm(joint,wrist):
	var elbow=wrist*0.52+Vector3(joint.get_meta("side",1)*0.065,0,-0.09)
	for item in [["Upper",Vector3.ZERO,elbow],["Forearm",elbow,wrist]]:
		var node=joint.get_node(item[0])
		var delta=item[2]-item[1]
		node.position=item[1]
		node.basis=Basis(Quaternion(Vector3.DOWN,delta.normalized()))*Basis.from_scale(Vector3(1,delta.length(),1))
	joint.get_node("Hand").position=wrist

static func arm(body,side,bone,orc,skin,cloth,clothed=false):
	var joint=Node3D.new()
	joint.name="LeftArm" if side<0 else "RightArm"
	body.add_child(joint)
	joint.position=Vector3(side*(0.37 if orc else 0.29),1.16,0)
	for name in ["Upper","Forearm"]:
		var b=Builder.new()
		b.tube(Vector3.ZERO,Vector3.DOWN,0.115 if clothed and name=="Upper" else (0.07 if bone else 0.105),0.095 if clothed and name=="Upper" else (0.055 if bone else 0.085),cloth if clothed and name=="Upper" else skin,6)
		if name=="Forearm":
			b.oval(Vector3.DOWN,Vector3(0.085,0.30,0.075),skin,6,2)
		part(joint,name,Vector3.ZERO,b)
	var grip=Node3D.new()
	grip.name="Hand"
	joint.add_child(grip)
	joint.set_meta("side",side)
	joint.set_meta("rest_hand",Vector3(side*0.06,-0.39,0.13))
	pose_arm(joint,joint.get_meta("rest_hand"))
	return grip

static func weapon(model,id):
	var arm=Node3D.new()
	arm.name="WeaponArm"
	model.add_child(arm)
	arm.position=Vector3(0,0.04,0.02)
	var b=Builder.new()
	if id in ["spearman","shield_spearman","standard_bearer","halberdier","forest_guard"]:
		b.tube(Vector3(0,-0.72,0),Vector3(0,1.45,0),0.027,0.027,"8c623a",6)
		b.tube(Vector3(0,1.45,0),Vector3(0,1.79,0),0.09,0,"d3dce1",4)
		if id=="halberdier":
			b.bevel(Vector3(0.14,1.39,0),Vector3(0.30,0.38,0.055),"bdcad5",0.2)
		if id=="standard_bearer":
			b.box(Vector3(0.35,1.13,0),Vector3(0.66,0.68,0.035),"315a8a")
			b.box(Vector3(0.35,1.13,0.025),Vector3(0.045,0.43,0.025),"e0c477")
			b.box(Vector3(0.35,1.23,0.025),Vector3(0.32,0.045,0.025),"e0c477")
	elif id=="paladin":
		b.tube(Vector3(0,-0.35,0),Vector3(0,0.57,0),0.035,0.035,"7a5639",6)
		b.bevel(Vector3(0,0.56,0),Vector3(0.55,0.27,0.28),"bbac7e",0.16)
	elif id in CROSSBOWS:
		b.bevel(Vector3(0,0,0.04),Vector3(0.09,0.11,0.66),"795333",0.1)
		b.box(Vector3(0,-0.13,-0.15),Vector3(0.08,0.22,0.09),"61432f")
		for side in [-1,1]:
			b.tube(Vector3(0,0,0.19),Vector3(side*0.36,0,0.09),0.025,0.025,"a3adb3",6)
			b.tube(Vector3(side*0.36,0,0.09),Vector3(0,0,-0.12),0.006,0.006,"d4c7a6",4)
		b.tube(Vector3(0,0.075,-0.13),Vector3(0,0.075,0.38),0.012,0.012,"cfbc88",4)
		var muzzle=Marker3D.new()
		muzzle.name="Muzzle"
		muzzle.position=Vector3(0,0.075,0.40)
		arm.add_child(muzzle)
	elif id=="archer" or id in Elves.BOWS:
		for i in 12:
			var a=-PI/2+i*PI/12
			var c=a+PI/12
			b.tube(Vector3(0,sin(a)*0.58,cos(a)*0.25-0.18),Vector3(0,sin(c)*0.58,cos(c)*0.25-0.18),0.025,0.025,"b68d56",6)
		b.tube(Vector3(0,-0.10,0.06),Vector3(0,0.10,0.06),0.035,0.035,"674832",6)
		for label in ["StringUpper","StringLower"]:
			var thread=MeshInstance3D.new()
			thread.name=label
			var shape=CylinderMesh.new()
			shape.height=1.0
			shape.top_radius=0.006
			shape.bottom_radius=0.006
			shape.radial_segments=4
			thread.mesh=shape
			var mat=StandardMaterial3D.new()
			mat.albedo_color=Color("dfd5ba")
			thread.material_override=mat
			arm.add_child(thread)
		var nocked=Builder.new()
		nocked.tube(Vector3(0,0,-0.3),Vector3(0,0,0.32),0.012,0.012,"d2b37e",4)
		nocked.tube(Vector3(0,0,0.32),Vector3(0,0,0.42),0.035,0,"c9d2ce",4)
		var arrow=Node3D.new()
		arrow.name="NockedArrow"
		arm.add_child(arrow)
		nocked.finish(arrow)
		var muzzle=Marker3D.new()
		muzzle.name="Muzzle"
		muzzle.position=Vector3(0,0,0.40)
		arm.add_child(muzzle)
	elif id in Elves.CASTERS or id in HUMAN_CASTERS or id in ["mage","necromancer","lich","soul","banshee","wood","undead"]:
		b.tube(Vector3(0,-0.7,0),Vector3(0,0.8,0),0.035,0.045,"765037")
		var gem=Builder.new()
		gem.oval(Vector3(0,0.89,0),Vector3(0.13,0.23,0.13),"ad71e6" if id in ["mage","necromancer","lich"] else ("89c85b" if id in Elves.CASTERS and id!="wind_caster" else "65bfc5"),6,2)
		var crystal=gem.finish(arm)
		crystal.material_override.emission_enabled=true
		crystal.material_override.emission=Color("9654d5" if id in ["mage","necromancer","lich"] else ("7fb64b" if id in Elves.CASTERS and id!="wind_caster" else "42a8b7"))
		crystal.material_override.emission_energy_multiplier=0.7
		crystal.material_override.roughness=0.28
		b.tube(Vector3(-0.15,0.66,0),Vector3(-0.20,0.89,0),0.035,0.01,"d4ad62")
		b.tube(Vector3(0.15,0.66,0),Vector3(0.20,0.89,0),0.035,0.01,"d4ad62")
	elif id in ["orc","ogre"]:
		b.tube(Vector3(0,-0.4,0),Vector3(0,0.44,0),0.045,0.045,"61452d")
		b.box(Vector3(0.16,0.38,0),Vector3(0.40,0.25,0.075),"afb7b0",Vector3(0,0,-0.25))
	elif id=="farmer":
		b.tube(Vector3(0,-0.55,0),Vector3(0,0.65,0),0.03,0.03,"936336")
		b.tube(Vector3(-0.17,0.63,0),Vector3(0.17,0.63,0),0.025,0.025,"b3bbb4")
		for x in [-0.16,0,0.16]:
			b.tube(Vector3(x,0.61,0),Vector3(x,0.88,0),0.02,0.018,"d6d6c6")
	else:
		var length=0.73 if id=="warrior" or id in SOLDIERS or id in ELF_MELEE else 0.39
		if id=="vampire":length=0.62
		if id=="high_vampire":length=0.92
		b.tube(Vector3(0,-0.22,0),Vector3(0,0.04,0),0.033,0.033,"6e4936")
		b.box(Vector3(0,0.06,0),Vector3(0.29,0.045,0.06),"c7a263")
		b.box(Vector3(0,0.08+length*0.5,0),Vector3(0.105,length,0.04),"c9d2ce")
		b.tri(Vector3(-0.052,0.08+length,0.02),Vector3(0,0.24+length,0.02),Vector3(0.052,0.08+length,0.02),"ecede0")
	var geometry=b.finish(arm)
	if id in ["bones","warrior","orc","ogre"]:
		geometry.material_override.metallic=0.35
		geometry.material_override.roughness=0.38

# Broad silhouettes, fitted clothing and enclosed skulls share a consistent palette.
static func skull(b,at,skin,armored=false):
	b.oval(at+Vector3(0,0.07,0),Vector3(0.215,0.215,0.18),skin)
	b.bevel(at+Vector3(0,-0.16,0.035),Vector3(0.29,0.14,0.27),skin,0.16)
	for side in [-1,1]:
		b.bevel(at+Vector3(side*0.095,0.07,0.165),Vector3(0.105,0.105,0.035),"24212c",0.15)
		b.bevel(at+Vector3(side*0.15,-0.06,0.125),Vector3(0.095,0.10,0.10),skin,0.12)
	b.tri(at+Vector3(-0.035,-0.04,0.19),at+Vector3(0,-0.11,0.19),at+Vector3(0.035,-0.04,0.19),"39303a")
	b.box(at+Vector3(0,-0.12,0.18),Vector3(0.22,0.035,0.025),"514337")
	for x in [-0.075,-0.025,0.025,0.075]:
		b.box(at+Vector3(x,-0.115,0.20),Vector3(0.025,0.055,0.02),skin)

static func hood(b,color):
	# Peaked cloth crown and cheek panels around an open face.
	b.oval(Vector3(0,1.59,-0.13),Vector3(0.255,0.29,0.20),color,8,4)
	for side in [-1,1]:
		b.drape(Vector3(side*0.26,1.72,0.13),Vector3(0,1.96,0.10),Vector3(0,1.90,-0.23),Vector3(side*0.26,1.65,-0.25),Vector3(side*0.035,0.04,-0.02),color)
		b.tube(Vector3(side*0.23,1.35,0.08),Vector3(side*0.23,1.74,0.12),0.065,0.065,color,5)
		b.tri(Vector3(side*0.24,1.35,0.10),Vector3(side*0.34,1.24,-0.16),Vector3(side*0.26,1.72,-0.17),color)

static func cloak(b,color,bottom=0.25):
	for side in [-1,1]:
		b.drape(Vector3(side*0.27,1.27,-0.18),Vector3(0,1.32,-0.24),Vector3(0,bottom,-0.31),Vector3(side*0.40,bottom+0.12,-0.25),Vector3(side*0.025,0,-0.13),color)
		b.tri(Vector3(side*0.4,bottom+0.12,-0.25),Vector3(0,bottom,-0.31),Vector3(side*0.2,bottom-0.09,-0.32),color)

static func build(model,id):
	var body=Node3D.new()
	body.name="Body"
	model.add_child(body)
	var bone=id in ["bones","archer","mage","warrior","undead","necromancer","lich"]
	var spirit=id in ["ghost","soul","banshee"]
	var orc=id in ["orc","ogre"]
	var zombie=id in ["zombie","plague"]
	var elf=id in Elves.BOWS or id in Elves.CASTERS or id in ELF_MELEE
	var ent=id in ENTS
	var caster=id in Elves.CASTERS or id in HUMAN_CASTERS or id in ["mage","undead","wood","necromancer","lich"]
	model.set_meta("motion_style","spirit" if spirit else "humanoid")
	model.set_meta("unit_id",id)
	var skin="bcae8c" if bone else ("668642" if orc else ("82915c" if zombie else "c49a6a"))
	var cloth={"farmer":"315a8a","orc":"813e32","ogre":"64513a","zombie":"733b3e","plague":"684938","archer":"513952","mage":"543179","warrior":"423b58","ghost":"297e8d","soul":"314a83","banshee":"75618d","wood":"486244","undead":"463354","necromancer":"4d286e","lich":"3f1b65"}.get(id,"695345")
	var vampire=id in ["vampire","high_vampire"]
	if vampire:
		skin="e1d4d7"
		cloth="271e2b" if id=="vampire" else "191a26"
	if spirit:
		skin={"ghost":"4aa3b0","soul":"527fb1","banshee":"ad99bd"}[id]
	if id in SOLDIERS or id in CROSSBOWS or id in HUMAN_CASTERS:cloth="315a8a"
	if elf:cloth="244d33" if id!="shadow_blade" else "24382f"
	if ent:
		skin="756044"
		cloth="63563b"
	if id=="healer":cloth="dbd8c9"
	if id=="wood":
		skin="756044"
	var trim="af8850" if not spirit else "4bb1ba"
	var b=Builder.new()
	for side in [-1,1]:
		if not spirit:
			leg(model,side,bone,skin,cloth)
	if bone:
		# The rib cage has a solid spine, pelvis and joined ribs rather than floating hoops.
		b.bevel(Vector3(0,0.79,0),Vector3(0.36,0.17,0.24),skin,0.2)
		b.tube(Vector3(0,0.82,-0.07),Vector3(0,1.28,-0.07),0.075,0.065,skin,6)
		if id=="bones":
			for y in [1.01,1.12,1.23]:
				for side in [-1,1]:
					b.tube(Vector3(side*0.04,y,-0.07),Vector3(side*0.22,y-0.025,0.035),0.045,0.04,skin,6)
					b.tube(Vector3(side*0.22,y-0.025,0.035),Vector3(side*0.075,y-0.08,0.145),0.04,0.035,skin,6)
			b.bevel(Vector3(0,1.12,0.13),Vector3(0.075,0.30,0.065),skin,0.15)
		else:
			b.bevel(Vector3(0,1.06,0),Vector3(0.43,0.50,0.29),cloth,0.15)
			if id=="archer":
				b.bevel(Vector3(0,1.13,0.17),Vector3(0.32,0.28,0.055),"755a43",0.2)
				b.box(Vector3(0.07,1.13,0.205),Vector3(0.065,0.34,0.035),"b18a57",Vector3(0,0,-0.32))
			elif id=="warrior":
				b.bevel(Vector3(0,1.09,0.08),Vector3(0.47,0.41,0.28),"77768a",0.16)
				b.bevel(Vector3(0,1.12,0.24),Vector3(0.12,0.19,0.045),trim,0.12)
	else:
		var width=0.62 if orc else (0.50 if zombie else 0.46)
		b.bevel(Vector3(0,1.04,0),Vector3(width,0.57,0.33),cloth,0.17)
		if orc:
			b.bevel(Vector3(0,1.12,0.13),Vector3(width*0.83,0.28,0.17),"443b33",0.18)
		elif zombie:
			b.bevel(Vector3(0.12,1.07,0.17),Vector3(0.22,0.38,0.12),skin,0.16)
			b.tri(Vector3(-0.24,0.93,0.18),Vector3(-0.03,0.94,0.19),Vector3(-0.15,0.77,0.20),cloth)
		elif id=="farmer":
			b.bevel(Vector3(0,0.96,0.19),Vector3(0.3,0.34,0.055),"71604b",0.12)
		elif id in SOLDIERS or id=="heavy_crossbowman":
			b.bevel(Vector3(0,1.08,0.08),Vector3(0.48,0.43,0.29),"8996a5",0.16)
	if spirit or caster:
		b.tube(Vector3(0,0.16,0),Vector3(0,1.04,0),0.36,0.22,cloth,8)
		for side in [-1,1]:
			b.tri(Vector3(side*0.31,0.48,0.13),Vector3(side*0.08,0.28,0.30),Vector3(side*0.22,0.02,0.14),cloth)
		b.tube(Vector3(0,0.18,0),Vector3(0,0.25,0),0.365,0.35,trim,8)
		cloak(b,Color(cloth).darkened(0.15),0.08)
	elif id in ["archer","warrior","zombie","plague"]:
		for side in [-1,1]:
			b.bevel(Vector3(side*0.13,0.73,0),Vector3(0.22,0.25,0.33),cloth,0.12)
		if id in ["archer","warrior"]:
			cloak(b,Color(cloth).darkened(0.18),0.38)
	b.bevel(Vector3(0,0.83,0.015),Vector3(0.49 if not orc else 0.64,0.10,0.36),"42372e",0.12)
	b.bevel(Vector3(0,0.83,0.215),Vector3(0.12,0.10,0.05),trim,0.12)
	b.tube(Vector3(0,1.26,0),Vector3(0,1.39,0),0.085,0.08,skin,6)
	if bone:
		skull(b,Vector3(0,1.56,0.015),skin)
	elif spirit:
		b.bevel(Vector3(0,1.57,0.06),Vector3(0.33,0.38,0.26),"162333",0.2)
		for side in [-1,1]:
			b.bevel(Vector3(side*0.075,1.60,0.20),Vector3(0.075,0.045,0.025),"57cfda",0.15)
		if id=="soul":
			b.bevel(Vector3(0,1.45,0.19),Vector3(0.09,0.10,0.04),"0c1827",0.2)
	else:
		b.oval(Vector3(0,1.55,0.01),Vector3(0.25 if orc else 0.21,0.24,0.20),skin)
		if orc:
			b.bevel(Vector3(0,1.37,0.08),Vector3(0.40,0.17,0.31),skin,0.15)
			for side in [-1,1]:
				b.tube(Vector3(side*0.15,1.34,0.21),Vector3(side*0.17,1.50,0.25),0.042,0.004,"cfc29e",5)
	if elf or id in HUMAN_CASTERS or id in ["archer","mage","ghost","soul","banshee","undead","necromancer","lich"]:
		hood(b,cloth)
	if vampire:
		b.oval(Vector3(0,1.69,-0.04),Vector3(0.23,0.14,0.22),"211b26",7,2)
		b.bevel(Vector3(0,1.30,0.015),Vector3(0.44,0.12,0.39),"821d3a",0.15)
		b.box(Vector3(0,1.06,0.18),Vector3(0.11,0.36,0.035),"821d3a")
		if id=="high_vampire":
			model.scale=Vector3.ONE*1.12
			cloak(b,"191321",0.19)
			b.bevel(Vector3(0,1.07,0.12),Vector3(0.49,0.39,0.23),"414052",0.22)
			b.oval(Vector3(0,1.19,0.25),Vector3(0.06,0.09,0.04),"d52347",5,2)
			for side in [-1,1]:
				b.bevel(Vector3(side*0.31,1.26,0),Vector3(0.32,0.23,0.41),"494758",0.19)
				b.tri(Vector3(side*0.27,1.27,-0.34),Vector3(side*0.38,0.32,-0.4),Vector3(0,0.2,-0.48),"981330")
	if id=="warrior" or id in SOLDIERS:
		b.bevel(Vector3(0,1.77,-0.01),Vector3(0.48,0.18,0.40),"7b7c8c",0.2)
		for side in [-1,1]:
			b.bevel(Vector3(side*0.205,1.56,-0.035),Vector3(0.07,0.32,0.34),"676577",0.15)
	if id in ["commander","knight","paladin"]:
		cloak(b,"315a8a",0.18)
		b.bevel(Vector3(0,1.94,0),Vector3(0.06,0.22,0.35),"d9bb6c" if id!="knight" else "315a8a",0.15)
	if id in HUMAN_CASTERS:
		b.box(Vector3(0,1.12,0.18),Vector3(0.045,0.24,0.03),"d8b968")
		b.box(Vector3(0,1.17,0.18),Vector3(0.18,0.045,0.03),"d8b968")
	if id=="farmer":
		b.tube(Vector3(0,1.77,0),Vector3(0,1.82,0),0.37,0.37,"b89451",10)
		b.tube(Vector3(0,1.82,0),Vector3(0,1.98,0),0.22,0.17,"99703c",8)
	for side in [-1,1]:
		var at=Vector3(side*(0.37 if orc else 0.29),1.22,0)
		if id in ["archer","warrior","mage","orc","ogre","necromancer","lich"]:
			b.bevel(at,Vector3(0.26 if not orc else 0.34,0.17,0.35),("77768a" if id=="warrior" else ("61503e" if orc else cloth)),0.22)
		else:
			b.oval(at,Vector3.ONE*(0.11 if bone else 0.14),skin if bone or zombie else cloth,6,2)
	if elf:
		cloak(b,cloth,0.28)
		for side in [-1,1]:
			b.tri(Vector3(side*0.19,1.56,0),Vector3(side*0.43,1.71,-0.05),Vector3(side*0.22,1.48,0.02),skin)
			b.bevel(Vector3(side*0.3,1.27,0),Vector3(0.24,0.13,0.31),"7e9a47",0.2)
			b.tube(Vector3(side*0.22,1.33,0.12),Vector3(0,1.25,0.21),0.018,0.018,"d5bc63",5)
		if id in ["elf_leader","high_druid","nature_lord"]:
			for side in [-1,1]:
				b.tube(Vector3(side*0.13,1.78,-0.05),Vector3(side*0.36,2.0,-0.12),0.035,0.008,"d5bc63",5)
	if ent or id=="wood":
		for side in [-1,1]:
			b.tube(Vector3(side*0.16,1.65,-0.05),Vector3(side*0.35,2.0,-0.12),0.065,0.025,skin,5)
			b.tube(Vector3(side*0.35,2.0,-0.12),Vector3(side*0.52,2.12,-0.05),0.025,0.005,skin,5)
			b.oval(Vector3(side*0.4,1.97,-0.10),Vector3(0.20,0.10,0.17),"668347",6,2)
	if id=="plague":
		for at in [Vector3(-0.2,1.03,0.2),Vector3(0.24,1.23,0.1),Vector3(0.19,1.56,0.17)]:
			b.oval(at,Vector3.ONE*0.065,"a2b441",6,2)
	if id=="banshee":
		for side in [-1,1]:
			b.tri(Vector3(side*0.2,1.78,-0.2),Vector3(side*0.46,1.15,-0.25),Vector3(side*0.24,1.23,-0.13),"b4a1bf")
	if id in ["necromancer","lich"]:
		for side in [-1,1]:
			b.bevel(Vector3(side*0.31,1.30,0),Vector3(0.30,0.12,0.37),"bc9b54",0.20)
		b.bevel(Vector3(0,1.07,0.18),Vector3(0.08,0.34,0.045),"b79956",0.12)
	if id=="lich":
		b.tube(Vector3(0,1.84,0),Vector3(0,1.90,0),0.255,0.255,"d0ae51",10)
		for i in 5:
			var angle=i*TAU/5
			b.tube(Vector3(cos(angle)*0.23,1.89,sin(angle)*0.23),Vector3(cos(angle)*0.25,2.08,sin(angle)*0.25),0.045,0.005,"e4c46c",5)
	b.finish(body)
	if spirit or id in ["mage","undead","necromancer","lich"]:
		var glow=Builder.new()
		var color="6dc9db" if spirit else "b07ae7"
		for side in [-1,1]:
			glow.bevel(Vector3(side*0.085,1.63,0.205),Vector3(0.032,0.03,0.014),color,0.12)
		var eyes=glow.finish(body)
		eyes.material_override.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	var left=arm(body,-1,bone,orc,skin,cloth,vampire or caster or spirit or id=="farmer")
	var right=arm(body,1,bone,orc,skin,cloth,vampire or caster or spirit or id=="farmer")
	if vampire or elf or id in SOLDIERS or id in CROSSBOWS or id in HUMAN_CASTERS or id in ["farmer","orc","ogre","bones","warrior","archer","mage","undead","wood","necromancer","lich"]:
		weapon(left if id in Elves.BOWS or id in CROSSBOWS or id=="archer" else right,id)
	if id in ["blade_dancer","shadow_blade"]:weapon(left,id)
	if spirit or caster:
		var muzzle=Marker3D.new()
		muzzle.name="Muzzle"
		muzzle.position=Vector3(0,0,0.11)
		left.add_child(muzzle)
	if id=="archer" or id in Elves.BOWS:
		var quiver=Builder.new()
		quiver.bevel(Vector3(0.21,1.04,-0.25),Vector3(0.17,0.48,0.17),"493a32",0.15)
		for i in 4:
			var at=Vector3(0.15+i*0.035,1.57,-0.25)
			quiver.tube(at-Vector3.UP*0.4,at,0.008,0.008,"a98c5d",4)
			quiver.box(at,Vector3(0.035,0.09,0.04),"907079")
		quiver.finish(body)
	if id=="forest_guard" or id=="warrior" or id in SHIELDS:
		var shield=Builder.new()
		shield.bevel(Vector3(0,0.05,0.12),Vector3(0.49,0.65,0.13),"9d8c65",0.15)
		shield.bevel(Vector3(0,0.05,0.20),Vector3(0.38,0.53,0.045),"28603b" if id=="forest_guard" else ("315a8a" if id in SHIELDS else "4c3b64"),0.15)
		shield.bevel(Vector3(0,0.08,0.235),Vector3(0.13,0.2,0.03),"b0a07e",0.15)
		shield.finish(left)
	if id=="heavy_crossbowman":
		var shield=Builder.new()
		shield.bevel(Vector3(0.45,0.9,0.13),Vector3(0.5,1.2,0.12),"b39b68",0.12)
		shield.bevel(Vector3(0.45,0.9,0.20),Vector3(0.4,1.08,0.03),"315a8a",0.12)
		shield.finish(body)
	if id=="small_ent":model.scale=Vector3.ONE*0.8
	if id=="ancient_ent":model.scale=Vector3.ONE*1.35
	if id=="ogre":
		model.scale=Vector3.ONE*1.6
	return model

static func creature(model,id):
	var body=Node3D.new()
	body.name="Body"
	model.add_child(body)
	var winged=id in ["harpy","dragon"]
	model.set_meta("motion_style","slime" if id in ["slime","tiny"] else ("spider" if id=="spider" else ("winged" if winged else "beast")))
	model.set_meta("unit_id",id)
	var b=Builder.new()
	if id in ["slime","tiny"]:
		b.oval(Vector3(0,0.31,0),Vector3(0.52,0.40,0.48),"60962e",10,5)
		b.oval(Vector3(-0.15,0.53,0.22),Vector3(0.13,0.06,0.035),"a8cb60",6,2)
		b.oval(Vector3(0.22,0.16,0.27),Vector3(0.24,0.12,0.22),"76a137",7,3)
		if id=="tiny":
			model.scale=Vector3.ONE*0.55
	elif id=="spider":
		b.oval(Vector3(0,0.45,-0.27),Vector3(0.37,0.31,0.46),"3f3148",8,4)
		b.bevel(Vector3(0,0.43,0.22),Vector3(0.48,0.29,0.38),"69506c",0.24)
		for side in [-1,1]:
			for i in 4:
				var z=0.28-i*0.21
				var origin=Vector3(side*0.17,0.45,z)
				var knee=Vector3(side*(0.62+sin(i)*0.13),0.51,z-0.1)
				var limb=Builder.new()
				limb.tube(origin,knee,0.065,0.045,"6a536b",6)
				limb.tube(knee,Vector3(side*(0.79+sin(i)*0.13),0.04,z+0.12),0.045,0.008,"302939",5)
				var node=part(model,"Limb"+str(i+(0 if side<0 else 4)),origin,limb)
				node.set_meta("rest",origin)
			for y in [0.42,0.51]:
				b.oval(Vector3(side*0.10,y,0.415),Vector3.ONE*0.047,"c85a36",6,2)
			b.tube(Vector3(side*0.13,0.36,0.39),Vector3(side*0.20,0.21,0.49),0.055,0.004,"b29b77",5)
	elif winged:
		var dragon=id=="dragon"
		var skin="874335" if dragon else "886879"
		b.oval(Vector3(0,0.70,0),Vector3(0.34,0.40,0.57),skin,8,4)
		b.oval(Vector3(0,0.69,0.20),Vector3(0.24,0.32,0.30),"b58850" if dragon else "b29c88",8,3)
		b.tube(Vector3(0,0.85,0.33),Vector3(0,1.26,0.64),0.21,0.15,skin,7)
		b.bevel(Vector3(0,1.30,0.72),Vector3(0.34,0.31,0.40),skin,0.22)
		if dragon:
			b.bevel(Vector3(0,1.21,0.94),Vector3(0.31,0.16,0.30),"a55b3d",0.2)
			b.box(Vector3(0,1.18,1.06),Vector3(0.23,0.035,0.08),"351f25")
			for i in 5:
				b.tri(Vector3(0,0.83,0.1-i*0.25),Vector3(0,1.11,0.03-i*0.25),Vector3(0,0.72,-0.1-i*0.25),"b99152")
		else:
			b.tube(Vector3(0,1.27,0.9),Vector3(0,1.13,1.08),0.105,0.008,"bf9b56",5)
			b.bevel(Vector3(0,1.46,0.64),Vector3(0.40,0.16,0.32),"44384a",0.2)
		for side in [-1,1]:
			b.oval(Vector3(side*0.16,1.34,0.84),Vector3(0.025,0.045,0.06),"cbb75c",5,2)
			if dragon:
				b.tube(Vector3(side*0.13,1.43,0.63),Vector3(side*0.22,1.66,0.42),0.065,0.005,"b4a07a",6)
			var origin=Vector3(side*0.22,0.52,0.08)
			var limb=Builder.new()
			limb.tube(origin,Vector3(side*0.29,0.25,0.0),0.13,0.09,skin)
			limb.tube(Vector3(side*0.29,0.25,0.0),Vector3(side*0.30,0.08,0.20),0.09,0.06,skin)
			limb.bevel(Vector3(side*0.3,0.08,0.32),Vector3(0.20,0.12,0.33),"44352e",0.2)
			for j in 3:
				limb.tube(Vector3(side*0.3+(j-1)*0.065,0.09,0.42),Vector3(side*0.3+(j-1)*0.065,0.04,0.55),0.027,0,"c5b495",5)
			var foot=part(model,"Limb"+str(0 if side<0 else 1),origin,limb)
			foot.set_meta("rest",origin)
			var shoulder=Vector3(side*0.25,1.0,-0.04)
			var elbow=Vector3(side*0.85,1.32,-0.15)
			var tip=Vector3(side*1.65,1.20,-0.46)
			var wing=Builder.new()
			wing.tube(shoulder,elbow,0.085,0.06,skin,6)
			wing.tube(elbow,tip,0.06,0.015,skin,5)
			for j in 4:
				var at=Vector3(side*(0.55+j*0.3),0.64+j*0.08,-0.91)
				wing.tri(elbow,tip if j==3 else at+Vector3(side*0.30,0.08,0),at,["ab6b4c","874b40","b47c55","975743"][j] if dragon else ["69536d","92768d","b8a0a9","80667d"][j])
				wing.tube(elbow,at,0.025,0.008,skin,4)
			part(body,"LeftWing" if side<0 else "RightWing",shoulder,wing)
		b.tube(Vector3(0,0.60,-0.42),Vector3(0,0.42,-0.95),0.18,0.08,skin,7)
		b.tube(Vector3(0,0.42,-0.95),Vector3(0.22,0.28,-1.45),0.08,0.005,skin,6)
		if dragon:
			model.scale=Vector3.ONE*1.65
	else:
		var bear=id in ["bear","cub"]
		var boar=id=="boar"
		var fur="695039" if bear else ("76513a" if boar else "65717a")
		b.oval(Vector3(0,0.62,-0.1),Vector3(0.38 if bear or boar else 0.27,0.39 if bear else 0.30,0.62),fur,8,4)
		b.oval(Vector3(0,0.74,0.20),Vector3(0.37 if bear or boar else 0.29,0.40,0.37),Color(fur).darkened(0.10),8,3)
		b.bevel(Vector3(0,0.88,0.49),Vector3(0.48 if bear else 0.39,0.41 if bear else 0.33,0.43),fur,0.25)
		b.bevel(Vector3(0,0.74,0.76),Vector3(0.32 if boar else 0.25,0.20,0.33 if not bear else 0.25),"98735a" if boar else ("8e7555" if bear else "9e9a87"),0.22)
		b.bevel(Vector3(0,0.77,0.92),Vector3(0.24 if boar else 0.14,0.12,0.06),"3c302b",0.2)
		for side in [-1,1]:
			b.oval(Vector3(side*0.19,0.93,0.62),Vector3(0.025,0.04,0.05),"29282c",5,2)
			if bear:
				b.oval(Vector3(side*0.21,1.10,0.42),Vector3(0.10,0.12,0.07),fur,6,3)
			else:
				b.tri(Vector3(side*0.13,1.0,0.35),Vector3(side*0.22,1.29,0.27),Vector3(side*0.29,1.0,0.44),fur)
				b.tri(Vector3(side*0.16,1.04,0.36),Vector3(side*0.22,1.20,0.30),Vector3(side*0.26,1.04,0.41),"9a806f")
			for z in [-0.40,0.31]:
				var origin=Vector3(side*0.25,0.55,z)
				var knee=Vector3(side*0.26,0.25,z-0.07)
				var limb=Builder.new()
				limb.tube(origin,knee,0.13 if bear or boar else 0.09,0.09,fur,6)
				limb.tube(knee,Vector3(side*0.26,0.08,z+0.07),0.09,0.065,fur,6)
				limb.bevel(Vector3(side*0.26,0.08,z+0.11),Vector3(0.18,0.14,0.25),"3f332d",0.18)
				var node=part(model,"Limb"+str((0 if side<0 else 2)+(0 if z<0 else 1)),origin,limb)
				node.set_meta("rest",origin)
			if boar:
				b.tube(Vector3(side*0.17,0.67,0.78),Vector3(side*0.29,0.77,0.87),0.06,0.035,"c3b28e",6)
				b.tube(Vector3(side*0.29,0.77,0.87),Vector3(side*0.27,0.96,0.84),0.035,0.003,"d7c8a7",6)
		if boar:
			for j in 6:
				var z=-0.52+j*0.18
				b.tri(Vector3(-0.10,0.88,z),Vector3(0,1.18,z-0.07),Vector3(0.10,0.88,z),"47362e")
			b.tube(Vector3(0,0.66,-0.65),Vector3(0.16,0.77,-0.80),0.04,0.015,fur,5)
		elif bear:
			b.oval(Vector3(0,0.67,-0.68),Vector3.ONE*0.12,fur,6,2)
		else:
			b.tube(Vector3(0,0.64,-0.61),Vector3(0,0.48,-0.94),0.12,0.07,fur,6)
			b.tube(Vector3(0,0.48,-0.94),Vector3(0,0.61,-1.17),0.07,0.005,fur,6)
		if bear:
			model.scale=Vector3.ONE*(1.75 if id=="bear" else 0.80)
		if id=="pup":
			model.scale=Vector3.ONE*0.62
	if id in ["necromancer","lich"]:
		for side in [-1,1]:
			b.bevel(Vector3(side*0.31,1.30,0),Vector3(0.30,0.12,0.37),"bc9b54",0.20)
		b.bevel(Vector3(0,1.07,0.18),Vector3(0.08,0.34,0.045),"b79956",0.12)
	if id=="lich":
		b.tube(Vector3(0,1.84,0),Vector3(0,1.90,0),0.255,0.255,"d0ae51",10)
		for i in 5:
			var angle=i*TAU/5
			b.tube(Vector3(cos(angle)*0.23,1.89,sin(angle)*0.23),Vector3(cos(angle)*0.25,2.08,sin(angle)*0.25),0.045,0.005,"e4c46c",5)
	b.finish(body)
	return model
