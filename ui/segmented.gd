extends Control

signal item_selected(index)
var selected=-1
var item_count=0
var entries=[]

func build(ui,labels,index,icons=[],px=16):
	item_count=labels.size()
	var w=(size.x-(item_count-1)*6)/item_count
	for i in item_count:
		var b=ui.pill(labels[i],0,0,w,size.y,choose.bind(i),false,px)
		b.reparent(self,false)
		b.position.x=i*(w+6)
		if i<icons.size():ui.glyph(b,icons[i])
		entries.append(b)
	select(index)

func set_item_disabled(index,value):
	entries[index].disabled=value

func is_item_disabled(index):
	return entries[index].disabled

func choose(index):
	if is_item_disabled(index):return
	select(index)
	item_selected.emit(index)

func select(index):
	selected=index
	for i in item_count:
		entries[i].theme_type_variation="Selected" if i==selected else "Button"
