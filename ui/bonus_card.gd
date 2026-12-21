extends RefCounted
# Render once from the immutable battle snapshot. No framebuffer read, HUD, or device-dependent crop.
const P=preload("res://ui/skin.gd")
const Combat=preload("res://ui/combat.gd")
const SIZE=Vector2i(1200,630)
var image=Image.create(SIZE.x,SIZE.y,false,Image.FORMAT_RGBA8)

func label(text,x,y,px,color,font=P.FONT):
	var k=Vector2i(px,0)
	var cursor=float(x)
	var tint=Color(color)
	for i in text.length():
		var symbol=font.get_glyph_index(px,text.unicode_at(i),0)
		font.render_glyph(0,k,symbol)
		var tile=Rect2i(font.get_glyph_uv_rect(0,k,symbol))
		if tile.has_area():
			var index=font.get_glyph_texture_idx(0,k,symbol)
			var mask=font.get_texture_image(0,k,index).get_region(tile)
			mask.convert(Image.FORMAT_RGBA8)
			var origin=Vector2i(roundi(cursor),y)+Vector2i(font.get_glyph_offset(0,k,symbol))
			var ink=Image.create(tile.size.x,tile.size.y,false,Image.FORMAT_RGBA8)
			ink.fill(tint)
			# Preserve the font's antialiased alpha when colouring glyphs.
			for row in tile.size.y:
				for col in tile.size.x:
					tint.a=mask.get_pixel(col,row).a
					ink.set_pixel(col,row,tint)
			image.blend_rect(ink,Rect2i(Vector2i.ZERO,tile.size),origin)
		cursor+=font.get_glyph_advance(0,px,symbol).x

func generate(s,faction):
	var tint=P.SIDES[s.faction]
	var svg="""<svg xmlns="http://www.w3.org/2000/svg" width="1200" height="630" viewBox="0 0 1200 630">
	<defs><linearGradient id="sky" x2="1" y2=".6"><stop stop-color="#101c31"/><stop offset="1" stop-color="#%s"/></linearGradient></defs>
	<rect width="1200" height="630" fill="url(#sky)"/>
	<path d="M480 630L935 49 1200 337V630" fill="#%s" opacity=".1"/>
	<path d="M0 469L251 326 410 421 706 336 961 454 1200 233V630H0Z" fill="#0a1425" opacity=".48"/>
	<path d="M0 519L163 402 417 532 645 434 868 490 1200 362 V630 H0Z" fill="#091222"/>
	<path d="%s" transform="translate(48 34) scale(3)" stroke="#%s" stroke-width="1.6" fill="none" stroke-linejoin="round"/>
	<path d="M56 141H1144 M56 465H1144" stroke="#55738f"/>
	<path d="M56 141H243" stroke="#%s" stroke-width="4"/>
	</svg>""" % [P.TINTS[s.faction],tint,P.PATHS.mark,tint,tint]
	if image.load_svg_from_string(svg)!=OK:return null
	label("BATTLE SPECTRA",142,84,37,P.LIGHT,P.DISPLAY)
	label("ВЫЖИВАНИЕ   /   БОНУС",798,79,24,tint)
	label("Бесконечный натиск",54,223,55,P.LIGHT,P.DISPLAY)
	label(s.player+"   /   "+faction,59,273,27,P.MUTED)
	label(str(s.coins),53,388,88,P.COIN,P.DISPLAY)
	label(str(s.kills),601,388,88,P.ACCENT,P.DISPLAY)
	label("ЗОЛОТА ЗА НАТИСК",60,431,23,P.COIN)
	label("ТРОЛЛЕЙ УНИЧТОЖЕНО",609,431,23,P.ACCENT)
	var values=[Combat.clock(s.seconds),str(s.groups),str(snappedf(s.totals[0].attack+s.totals[0].ability,0.1)).trim_suffix(".0"),str(s.budget)]
	for i in 4:
		var x=60+280*i
		label(["ВРЕМЯ","ГРУППЫ","УРОН","БЮДЖЕТ"][i],x,522,20,P.MUTED)
		label(values[i],x,577,34,P.LIGHT,P.DISPLAY)
	if s.records:label("Личный рекорд",879,220,27,P.COIN)
	return image
