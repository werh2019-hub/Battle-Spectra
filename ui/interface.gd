extends Node

const Palette=preload("res://ui/skin.gd")
const INK=Palette.INK
const GOLD=Palette.COIN
const TEXT=Palette.LIGHT
const DIM=Palette.MUTED
const MINT=Palette.ACCENT
const FOE=Palette.FOE
var hud=Control.new()
var buttons=[]
var serif=Palette.DISPLAY
var bold=Palette.FONT
var extent=0.0
var safe_rect=Rect2()
var hud_bounds=Rect2()

func init_layout():
	if DisplayServer.get_name()=="headless" and get_window().size==Vector2i(64,64):get_window().size=Vector2i(1280,720)
	hud.theme=Palette.build()
	hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(layout)
	layout()

func layout():
	var view=get_viewport()
	var screen=view.get_visible_rect()
	var safe=screen
	if OS.has_feature("mobile"):
		var pixels=DisplayServer.get_display_safe_area()
		if pixels.has_area():
			safe=screen.intersection(view.get_screen_transform().affine_inverse()*Rect2(pixels))
	set_safe_rect(screen,safe)

func set_safe_rect(screen,safe):
	# Uniform scale within the safe area. The arena and edge fills still use the full viewport.
	if not safe.has_area():safe=screen
	safe_rect=safe
	var factor=minf(safe.size.x/1280.0,safe.size.y/720.0)
	hud.size=Vector2(1280,720)
	hud.scale=Vector2.ONE*factor
	hud.position=safe.get_center()-hud.size*factor*0.5
	extent=maxf(0,(safe.size.x/factor-1280)*0.5)
	hud_bounds=hud.get_global_transform().affine_inverse()*screen
	for child in hud.get_children():
		if child.has_meta("full_bleed"):
			child.position=hud_bounds.position
			child.size=hud_bounds.size
		elif child.has_meta("dock"):
			dock(child,child.get_meta("dock"))
	if has_method("project_cells") and get("page")=="setup":call("project_cells")

func local_point(point):
	return hud.get_global_transform().affine_inverse()*point

func dock(control,side):
	if not control.has_meta("base_rect"):control.set_meta("base_rect",control.get_rect())
	control.set_meta("dock",side)
	var rect=control.get_meta("base_rect")
	control.position.x=rect.position.x+extent*side if side!=0 else hud_bounds.position.x
	if side==0:control.size.x=hud_bounds.size.x
	return control

func bleed(control):
	control.set_meta("full_bleed",true)
	control.position=hud_bounds.position
	control.size=hud_bounds.size
	return control

func style(fill,edge="",radius=9):
	return Palette.box(fill,edge,radius)

func place(widget,x,y,w,h):
	hud.add_child(widget)
	widget.position = Vector2(x,y)
	widget.size = Vector2(w,h)
	return widget

func panel(x,y,w,h,fill=INK,edge="3a575b",r=9):
	var p = Panel.new()
	p.add_theme_stylebox_override("panel",style(fill,edge,r))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return place(p,x,y,w,h)

func caption(s,x,y,w,h,px=21,c=TEXT,align=0,font=null):
	var l = Label.new()
	l.text = str(s)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",Color(c))
	if font:
		l.add_theme_font_override("font",font)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.clip_text = true
	return place(l,x,y,w,h)

func button(s,x,y,w,h,action,active=false,px=19):
	var b=Button.new()
	b.text=s
	b.theme_type_variation="Primary" if active else "Button"
	b.add_theme_font_size_override("font_size",px)
	b.clip_text=true
	b.focus_mode=Control.FOCUS_NONE
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.pressed.connect(action)
	buttons.append(b)
	return place(b,x,y,w,h)

func glyph(b,key):
	b.icon=Palette.icon(key)
	b.expand_icon=true
	b.add_theme_constant_override("icon_max_width",23)
	if b.text.is_empty():b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
	if b.theme_type_variation=="Primary":
		for state in ["icon_normal_color","icon_hover_color","icon_pressed_color"]:
			b.add_theme_color_override(state,Color(INK))
	return b

func flat_button(s,x,y,w,h,action,px=18):
	var b=button(s,x,y,w,h,action,false,px)
	b.theme_type_variation="Quiet"
	return b

func picture(texture,x,y,w,h):
	var t=TextureRect.new()
	t.texture=texture
	t.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return place(t,x,y,w,h)

func gradient(x,y,w,h,colors,vertical=false):
	var texture=GradientTexture2D.new()
	texture.gradient=Gradient.new()
	texture.gradient.colors=PackedColorArray(colors)
	var stops=PackedFloat32Array()
	for i in colors.size():stops.append(float(i)/(colors.size()-1))
	texture.gradient.offsets=stops
	texture.width=4 if vertical else 256
	texture.height=256 if vertical else 4
	texture.fill_to=Vector2(0,1) if vertical else Vector2(1,0)
	var t=picture(texture,x,y,w,h)
	t.stretch_mode=TextureRect.STRETCH_SCALE
	return t

func backdrop():
	bleed(gradient(0,0,1280,720,[Color("122136"),Color("0a111e"),Color("101827")],true))

func blocking(x,y,w,h,fill=Palette.PANEL,edge=Palette.LINE,r=12):
	var p=panel(x,y,w,h,fill,edge,r)
	p.mouse_filter=Control.MOUSE_FILTER_STOP
	return p

func modal(tint,layer=5):
	var shade=bleed(blocking(0,0,1280,720,tint,"",0))
	shade.z_index=layer
	return shade

func title_bar(text,back):
	backdrop()
	glyph(flat_button("Назад",26,22,142,52,back),"flank_left")
	caption(text,189,15,875,63,32,TEXT,0,serif)
	picture(Palette.icon("mark"),1196,22,46,46).modulate=Color(MINT)
	panel(26,89,1228,1,Palette.LINE,"",0)

func paragraph(text,x,y,w,h,px=18,c=DIM,align=0):
	var l=caption(text,x,y,w,h,px,c,align)
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	return l

func pop_in(n):
	n.modulate.a=0.0
	n.create_tween().tween_property(n,"modulate:a",1.0,0.16)

func pill(text,x,y,w,h,action,active,px=18):
	var b=button(text,x,y,w,h,action,false,px)
	b.theme_type_variation="Selected" if active else "Quiet"
	return b

func bar(x,y,w,h,fraction,tint):
	panel(x,y,w,h,"2c394d","",h/2)
	if fraction>0:panel(x,y,w*clampf(fraction,0,1),h,tint,"",h/2)

func attach_since(parent,index):
	for child in hud.get_children().slice(index):
		if child!=parent:child.reparent(parent)
	return parent

func dispose(child):
	if is_instance_valid(child):
		child.get_parent().remove_child(child)
		child.queue_free()
		buttons=buttons.filter(func(b):return is_instance_valid(b) and b.is_inside_tree())

func scroll_text(text,x,y,w,h):
	var r = RichTextLabel.new()
	r.bbcode_enabled = true
	r.text = text
	r.scroll_active = true
	r.add_theme_font_size_override("normal_font_size",18)
	r.add_theme_color_override("default_color",Color(TEXT))
	return place(r,x,y,w,h)

func tactic_options(node_name,options,value,x,y,width):
	var menu_option=OptionButton.new()
	menu_option.name=node_name
	menu_option.fit_to_longest_item=false
	menu_option.clip_text=true
	menu_option.mouse_filter=Control.MOUSE_FILTER_STOP
	menu_option.add_theme_font_size_override("font_size",17)
	var popup=menu_option.get_popup()
	popup.add_theme_font_size_override("font_size",21)
	popup.add_theme_constant_override("v_separation",15)
	for key in options:menu_option.add_item(options[key])
	menu_option.selected=options.keys().find(value)
	return place(menu_option,x,y,width,44)
