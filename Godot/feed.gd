extends "res://view.gd"

# This Control clips just the transcript. Text is wrapped once, before typing,
# so the final word on each line stays put as new characters arrive.
const INK := Color("0b2960")
const BLUE := Color("a4deff")
const SPACING := 24
const NAME_HEIGHT := 26
const TEXT_WIDTH := 704
const PAD := 18
const TAIL := 10
var bubbles := []
var extent := 0.0
var offset := 0.0
var bottom := 0.0
var current := 0
var characters := 0

func setup(controller, archive: bool) -> void:
	super.start(controller)
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	position = Vector2(240,110)
	size = Vector2(1120,665 if archive else 568)
	clip_contents = true

func arrange(entries: Array) -> void:
	bubbles.clear()
	extent = 0
	for i in entries.size():
		var player: bool = entries[i][0]
		var message: String = entries[i][1]
		var lines := PackedStringArray()
		var line := ""
		for word in message.split(" "):
			var test := word if line == "" else line+" "+word
			if _width(test) > TEXT_WIDTH:
				lines.append(line)
				line = word
			else: line = test
		lines.append(line)
		var w := 0.0
		for part in lines: w = maxf(w,_width(part))
		var named: bool = i==0 or entries[i-1][0]!=player
		extent += NAME_HEIGHT if named else 0
		var width := w+PAD*2
		var box := Rect2(size.x-width-TAIL if player else TAIL,extent,width,SPACING*lines.size()+16)
		bubbles.append({"box":box,"player":player,"lines":lines,"named":named})
		extent = box.end.y + (12 if named else 10)

func _width(s: String) -> float:
	return ui_font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,BODY).x

func show_transcript(entries: Array) -> void:
	arrange(entries)
	current=entries.size()-1
	characters=entries[current][1].length()
	bottom=maxf(0,bubbles[current].box.end.y-size.y+7)
	offset=0
	queue_redraw()

func reveal(index: int, count: int) -> void:
	if current!=index or count==0:
		bottom = maxf(0, bubbles[index].box.end.y - size.y + 7)
		# Align auto-scrolling with the next complete speech bubble.
		if bottom>0:
			for i in range(index+1):
				var b: Dictionary = bubbles[i]
				var top: float = b.box.position.y - (NAME_HEIGHT if b.named else 5)
				if top>=bottom:
					bottom=top
					break
		offset = bottom
	current = index
	characters = count
	queue_redraw()

func scroll(amount: float) -> void:
	offset = clampf(offset+amount,0,bottom)
	queue_redraw()

func _draw() -> void:
	for i in range(mini(current+1,bubbles.size())):
		var b: Dictionary = bubbles[i]
		var r: Rect2 = b.box
		r.position.y -= offset
		if r.end.y < 0 or r.position.y-NAME_HEIGHT > size.y: continue
		var y := r.position.y - 15
		var c := Color("c5edff") if b.player else Color("153d93")
		if b.named:
			if b.player:
				label("TM-0978",r.end.x-100,y,BODY,BLUE,mono,HORIZONTAL_ALIGNMENT_RIGHT,100)
			else:
				label("tm_god",TAIL,y,BODY,WHITE,mono)
				label("TIAMAT 관리자" if game.room=="event" else "엔지니어",78,y,13,BLUE)
		strip(r,c,9,Color("d3f7ff") if b.player else Color("4c7edc"))
		if b.named:
			var d := 1 if b.player else -1
			var tip := Vector2(r.end.x-1 if b.player else r.position.x+1, r.position.y+19)
			var points := [tip+Vector2(0,-6),tip+Vector2(8*d,0),tip+Vector2(0,6)]
			draw_colored_polygon(PackedVector2Array(points),c)
			stroke(points,Color("d3f7ff") if b.player else Color("4c7edc"),1)
		var remaining := characters if i==current else 10000
		var baseline := r.position.y+20
		for line in b.lines:
			label(line.left(maxi(remaining,0)),r.position.x+PAD,baseline,BODY,INK if b.player else WHITE)
			remaining -= line.length()+1
			baseline += SPACING
