extends Control

var canvas=Control.new()
var fingers={}
var press=Vector2.ZERO
var moved=false
var zoom=1.0

func _ready():
	clip_contents=true
	mouse_filter=Control.MOUSE_FILTER_STOP
	add_child(canvas)
	canvas.mouse_filter=Control.MOUSE_FILTER_IGNORE

func home():
	zoom=1.0
	canvas.scale=Vector2.ONE
	canvas.position=Vector2.ZERO
	clamp_pan()

func clamp_pan():
	var overflow=canvas.size*zoom-size
	for axis in 2:
		canvas.position[axis]=clampf(canvas.position[axis],-overflow[axis],0.0) if overflow[axis]>0 else -overflow[axis]*0.5

func magnify(factor,anchor=null):
	if anchor==null:anchor=size*0.5
	var next=clampf(zoom*factor,0.55,1.65)
	canvas.position=anchor-(anchor-canvas.position)*next/zoom
	zoom=next
	canvas.scale=Vector2.ONE*zoom
	clamp_pan()

func _input(event):
	if not is_visible_in_tree():return
	var mouse=event is InputEventMouseButton or event is InputEventMouseMotion
	if not mouse and not (event is InputEventScreenTouch or event is InputEventScreenDrag):return
	var local=get_global_transform().affine_inverse()*event.position
	var inside=Rect2(Vector2.ZERO,size).has_point(local)
	var key=-1 if mouse else event.index
	if mouse and event.device==InputEvent.DEVICE_ID_EMULATION:
		if inside or fingers:get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		if inside and event.pressed:
			magnify(1.14 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1/1.14,local)
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		if event.pressed:
			if not inside:return
			press=local
			moved=not fingers.is_empty() or (mouse and event.button_index!=MOUSE_BUTTON_LEFT)
			fingers[key]=local
		elif fingers.erase(key):
			if inside and not moved and not event.canceled and local.distance_to(press)<10:
				for child in canvas.get_children():
					if child is Button and child.get_global_rect().has_point(event.position):
						get_viewport().set_input_as_handled()
						child.pressed.emit()
						return
		else:return
	elif fingers.has(key):
		var old=fingers[key]
		fingers[key]=local
		if local.distance_to(press)>9:moved=true
		if fingers.size()==2:
			var other=fingers.values()[1 if fingers.keys()[0]==key else 0]
			if old.distance_to(other)>10:magnify(local.distance_to(other)/old.distance_to(other),other)
		elif moved:canvas.position+=local-old
		clamp_pan()
	else:return
	get_viewport().set_input_as_handled()
