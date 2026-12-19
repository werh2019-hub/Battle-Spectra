extends Control
# Scalable interface heraldry, drawn at the viewport's native resolution.
var faction=0

func polygon(points,color):
	draw_colored_polygon(PackedVector2Array(points),Color(color))

func _draw():
	var palette=["244f7b","64372f","4b3264","235538"]
	var gold="d7b678"
	draw_set_transform(Vector2.ZERO,0,size/Vector2(200,220))
	polygon([Vector2(14,17),Vector2(100,2),Vector2(186,17),Vector2(177,134),Vector2(151,176),Vector2(100,212),Vector2(49,176),Vector2(23,134)],gold)
	polygon([Vector2(22,24),Vector2(100,10),Vector2(178,24),Vector2(169,130),Vector2(145,170),Vector2(100,202),Vector2(55,170),Vector2(31,130)],palette[faction])
	if faction==0:
		# Rampant lion, matching the human card's blue and gold banner.
		polygon([Vector2(106,47),Vector2(117,37),Vector2(122,50),Vector2(138,53),Vector2(137,65),Vector2(122,70),Vector2(123,89),Vector2(110,98),Vector2(111,120),Vector2(129,134),Vector2(121,157),Vector2(141,168),Vector2(130,178),Vector2(104,161),Vector2(109,141),Vector2(92,135),Vector2(84,156),Vector2(65,164),Vector2(51,159),Vector2(54,149),Vector2(72,149),Vector2(76,126),Vector2(86,106),Vector2(78,93),Vector2(63,98),Vector2(49,83),Vector2(43,65),Vector2(52,61),Vector2(59,79),Vector2(73,80),Vector2(91,74),Vector2(92,59)],gold)
		polygon([Vector2(108,80),Vector2(91,84),Vector2(76,65),Vector2(62,58),Vector2(62,46),Vector2(80,52),Vector2(99,67)],gold)
		draw_polyline(PackedVector2Array([Vector2(100,124),Vector2(139,122),Vector2(151,104),Vector2(145,85),Vector2(155,74)]),Color(gold),9,true)
		draw_circle(Vector2(124,55),2.7,Color("172737"))
	elif faction==1:
		# Iron boar with paired tusks.
		polygon([Vector2(47,65),Vector2(75,77),Vector2(100,65),Vector2(125,77),Vector2(153,65),Vector2(143,102),Vector2(145,137),Vector2(123,158),Vector2(77,158),Vector2(55,137),Vector2(57,102)],"b8b8b1")
		polygon([Vector2(71,112),Vector2(129,112),Vector2(126,144),Vector2(74,144)],"5b3330")
		for side in [-1,1]:
			polygon([Vector2(100+side*28,142),Vector2(100+side*48,116),Vector2(100+side*41,91),Vector2(100+side*37,126)],"eedcb9")
			draw_line(Vector2(100+side*15,96),Vector2(100+side*27,91),Color("dba269"),5)
			draw_circle(Vector2(100+side*13,127),4,Color("201b20"))
	elif faction==3:
		# Golden tree on the elf banner.
		draw_line(Vector2(100,166),Vector2(100,62),Color(gold),9,true)
		for side in [-1,1]:
			for i in 3:
				var start=Vector2(100,88+i*28)
				var end=Vector2(100+side*(28+i*10),50+i*25)
				draw_line(start,end,Color(gold),5,true)
				draw_line(end,end+Vector2(-side*2,-18),Color(gold),3,true)
				draw_circle(end+Vector2(side*8,-7),6,Color(gold))
			draw_line(Vector2(100,158),Vector2(100+side*25,178),Color(gold),6,true)
		draw_circle(Vector2(100,43),7,Color(gold))
	else:
		# Crowned skull, lilac halo and ivory bone.
		draw_arc(Vector2(100,111),66,0,TAU,64,Color("9465b3"),4,true)
		polygon([Vector2(63,68),Vector2(56,35),Vector2(82,49),Vector2(100,24),Vector2(118,49),Vector2(144,35),Vector2(137,68)],gold)
		polygon([Vector2(65,84),Vector2(82,73),Vector2(118,73),Vector2(135,84),Vector2(140,113),Vector2(126,137),Vector2(119,163),Vector2(81,163),Vector2(74,137),Vector2(60,113)],"e4d7bf")
		for side in [-1,1]:
			draw_circle(Vector2(100+side*20,108),12,Color("392642"))
		polygon([Vector2(100,118),Vector2(93,133),Vector2(107,133)],"392642")
		for x in [88,100,112]:draw_line(Vector2(x,144),Vector2(x,160),Color("66506b"),3)
