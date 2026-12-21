extends RefCounted

const FONT = preload("res://fonts/DejaVuSans.ttf")
const DISPLAY = preload("res://fonts/DejaVuSerif-Bold.ttf")
const INK = "0b1220"
const PANEL = "141f30"
const LINE = "304057"
const LIGHT = "eff5ff"
const MUTED = "abc0d8"
const ACCENT = "66ead0"
const COIN = "ffcf78"
const FOE = "ff9187"
const SIDES = ["80bcff","c08172","c1a7ff","83deb0","70cdd9"]
const TINTS = ["213e62","45292e","352958","164137","18404e"]

static func box(fill,edge="",radius=10):
	var style=StyleBoxFlat.new()
	style.bg_color=Color(fill)
	if edge!="":
		style.border_color=Color(edge)
		style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	return style

static func build():
	var theme=Theme.new()
	theme.default_font=FONT
	theme.default_font_size=18
	theme.set_type_variation("Primary","Button")
	theme.set_type_variation("Selected","Button")
	theme.set_type_variation("Quiet","Button")
	for type in ["Primary","Selected","Button","OptionButton","Quiet","LineEdit","PopupMenu"]:
		var strong=type=="Primary"
		var bg={"Primary":ACCENT,"Selected":"174643","Quiet":"111e2a88","LineEdit":"0d1828"}.get(type,"1b2a3e")
		var border={"Primary":ACCENT,"Selected":"49c9b4","Quiet":"ffffff12"}.get(type,"344861")
		var normal=box(bg,border)
		normal.content_margin_left=8
		normal.content_margin_right=8
		theme.set_stylebox("normal",type,normal)
		theme.set_stylebox("hover",type,box("8df9e6" if strong else "294057",ACCENT))
		theme.set_stylebox("pressed",type,box("42c4b2" if strong else "124240",ACCENT))
		theme.set_stylebox("disabled",type,box("162031","253043"))
		theme.set_stylebox("focus",type,StyleBoxEmpty.new())
		for state in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
			theme.set_color(state,type,Color(INK if strong else (ACCENT if type=="Selected" else LIGHT)))
		theme.set_color("font_disabled_color",type,Color("8291a7"))
		theme.set_color("font_placeholder_color",type,Color(MUTED))
		theme.set_constant("h_separation",type,10)
	theme.set_stylebox("panel","PopupMenu",box(PANEL,LINE))
	theme.set_constant("v_separation","PopupMenu",22)
	theme.set_stylebox("slider","HSlider",box("33445c","",4))
	theme.get_stylebox("slider","HSlider").content_margin_top=7
	theme.set_stylebox("grabber_area","HSlider",box(ACCENT,"",4))
	theme.set_stylebox("grabber_area_highlight","HSlider",box(ACCENT,"",4))
	theme.set_stylebox("normal","RichTextLabel",StyleBoxEmpty.new())
	return theme

# Shared line art, rasterised once per symbol. All icons use a 24-unit grid.
const PATHS={
	"play":"M6 4 L20 12 6 20 Z",
	"tree":"M12 8 V12 H5 V16 M12 12 H19 V16 M9 2 H15 V8 H9Z M2 16 H8 V22 H2Z M16 16 H22 V22 H16Z",
	"lab":"M8 3 H16 M10 3 V10 L4 19 Q3 21 6 21 H18 Q21 21 20 19 L14 10 V3 M8 14 H16",
	"profile":"M7 8 A5 5 0 1 0 17 8 A5 5 0 1 0 7 8 M3 21 Q4 15 12 15 Q20 15 21 21",
	"settings":"M3 6 H7 M11 6 H21 M3 12 H13 M17 12 H21 M3 18 H6 M10 18 H21 M7 4 H11 V8 H7Z M13 10 H17 V14 H13Z M6 16 H10 V20 H6Z",
	"coin":"M2 12 A10 10 0 1 0 22 12 A10 10 0 1 0 2 12 M12 6 L16 12 12 18 8 12 Z",
	"gem":"M2 9 L6 4 H18 L22 9 12 21 Z M2 9 H22 M8 9 L12 21 16 9 12 4 Z",
	"camera":"M2 7 V3 H7 M17 3 H22 V7 M2 17 V21 H7 M17 21 H22 V17 M7 12 A5 5 0 1 0 17 12 A5 5 0 1 0 7 12",
	"shop":"M2 4 H5 L8 16 H19 L22 7 H6 M8 20 H10 M17 20 H19",
	"pause":"M7 4 V20 H9 V4Z M15 4 V20 H17 V4Z",
	"menu":"M3 5 H21 M3 12 H21 M3 19 H21",
	"auto":"M4 20 L20 4 M5 4 V10 M2 7 H8 M17 13 V21 M13 17 H21",
	"nearest":"M3 12 H21 M12 3 V21 M5 12 A7 7 0 1 0 19 12 A7 7 0 1 0 5 12",
	"weakest":"M3 5 L12 13 21 5 M3 12 L12 20 21 12",
	"strongest":"M3 19 L12 11 21 19 M3 12 L12 4 21 12",
	"melee":"M3 3 L9 5 18 15 15 18 5 9Z M21 3 L15 5 5 15 M12 15 L8 19 M13 20 L20 13 M4 13 L11 20 M3 21 L7 17 M17 17 L21 21",
	"ranged":"M4 3 Q20 6 20 21 Z M3 21 L21 3 M16 3 H21 V8",
	"direct":"M12 21 V3 M5 10 L12 3 19 10",
	"flank_left":"M18 21 V16 Q18 7 4 7 M10 2 L4 7 10 13",
	"flank_right":"M6 21 V16 Q6 7 20 7 M14 2 L20 7 14 13",
	"hold":"M3 5 L12 2 21 5 V11 Q21 17 12 22 Q3 17 3 11Z",
	"kite":"M3 9 H21 M16 4 L21 9 16 14 M21 16 H3 M8 11 L3 16 8 21",
	"stats":"M4 21 V12 H8 V21Z M10 21 V4 H14 V21Z M16 21 V8 H20 V21Z",
	"mark":"M2 3 L12 8 22 3 19 14 12 22 5 14 Z M12 8 V22 M2 3 L12 16 22 3 M9 4 L12 1 15 4"
}

static var icons={}
static func icon(key):
	if not icons.has(key):
		var svg='<svg width="48" height="48" viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg"><path stroke="#ffffff" fill="none" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" d="%s"/></svg>' % PATHS[key]
		var img=Image.new()
		if img.load_svg_from_string(svg)==OK:icons[key]=ImageTexture.create_from_image(img)
	return icons.get(key)
