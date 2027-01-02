class_name Device
extends Control
## Something fitted in the cockpit (Cockpit, CKP-1): a monitor, a radio. This node is its face, at the edge of the screen, which shows what it
## has to show small, under its name and its key (CKP-4); `screen` is what it shows opened, in the middle. The cockpit puts the face where it
## goes and the screen in its window. A new device is a script like Comms or Radio, and a line where Main fits them.

const METAL := Color(0.085, 0.1, 0.13)
const RIM := Color(0.27, 0.33, 0.41)
const GLASS := Color(0.012, 0.03, 0.055, 0.94)
const CYAN := Color(0.5, 0.85, 1.0)
const TEXT := Color(0.86, 0.92, 1.0)
const DIM := Color(0.5, 0.65, 0.8)
const LIT := Color(0.45, 1.0, 0.6)
const CASE := 11.0           # the housing round the glass

var title := ""              # what it's called on its face,
var key_name := ""           # and the key that opens it, as it's written after that (CKP-4)
var tabs: Array = []         # what's across the top of its window: the names of what it can show
var tab := 0                 # and which of them it's showing
var keys: Array = []         # the keys that open it, and put it away
var end := -1                # which end of the dash it's fitted at: -1 the left, 1 the right
var over := false            # fitted over the others at that end, not beside them: a small one
var stands := ""             # or it has no face on the dash at all: the cockpit's part of this name stands for it (Cockpit.part)
var face := Vector2(300.0, 160.0)
var window := Vector2(0.7, 0.72)      # its window: this share of the screen,
var least := Vector2(620.0, 380.0)    # and no less
var most := Vector2(1240.0, 760.0)    # or more than these
var screen: Control          # what's in the window
var cockpit: Node            # the Cockpit it's fitted in
var open: bool:
	get:
		return cockpit != null and cockpit.open == self


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP


## Whether there's anything to open just now.
func usable() -> bool:
	return true


## What's said beside the tabs.
func note() -> String:
	return ""


func opened() -> void:
	pass


func shut() -> void:
	pass


## A key, while it's open. True if it was this device's.
func key(_code: int) -> bool:
	return false


## The wheel, while it's open, when nothing under the pointer scrolled by it: so many notches, down if more than none.
func wheel(_notches: float) -> void:
	pass


func toggle() -> void:
	if cockpit != null:
		cockpit.show_device(null if open else self)


func close() -> void:
	if open:
		cockpit.show_device(null)


## With the mouse free, a click on the face opens it.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and cockpit != null:
		cockpit.show_device(self)
		accept_event()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(screen) and not screen.is_inside_tree():
		screen.free()   # nothing else has it while it's put away


## The glass in the face: what's left inside the housing. `inset` is more of the housing, on the left, top, right and bottom.
func glass(inset := [0.0, 0.0, 0.0, 0.0]) -> Rect2:
	return Rect2(Vector2(CASE + inset[0], CASE + inset[1]), size - Vector2(2.0 * CASE + inset[0] + inset[2], 2.0 * CASE + inset[1] + inset[3]))


## The housing, with a pane of glass in it, and a lamp that's lit while the device is on.
func housing(pane: Rect2, on: bool) -> void:
	case(self, Rect2(Vector2.ZERO, size))
	pane_of(self, pane, on)
	draw_circle(Vector2(size.x - 16.0, size.y - 5.5), 2.0, LIT if on else Color(RIM, 0.6))


## A housing, drawn on anything: the cockpit's frame has the instruments in the same ones.
static func case(on: CanvasItem, r: Rect2) -> void:
	var body := StyleBoxFlat.new()
	body.bg_color = METAL
	body.border_color = RIM
	body.set_border_width_all(1)
	body.border_width_top = 2
	body.set_corner_radius_all(7)
	body.shadow_color = Color(0, 0, 0, 0.5)
	body.shadow_size = 6
	on.draw_style_box(body, r)
	for corner in [r.position + Vector2(5.5, 5.5), Vector2(r.end.x - 5.5, r.position.y + 5.5), Vector2(r.position.x + 5.5, r.end.y - 5.5), r.end - Vector2(5.5, 5.5)]:
		on.draw_circle(corner, 1.6, Color(RIM, 0.8))


## And a pane of glass, lit or not.
static func pane_of(on: CanvasItem, pane: Rect2, lit: bool) -> void:
	var inner := StyleBoxFlat.new()
	inner.bg_color = GLASS
	inner.border_color = Color(CYAN, 0.32 if lit else 0.12)
	inner.set_border_width_all(1)
	inner.set_corner_radius_all(3)
	on.draw_style_box(inner, pane)
	if pane.size.x > 60.0 and pane.size.y > 40.0:
		on.draw_colored_polygon(PackedVector2Array([pane.position + Vector2(2, 2), pane.position + Vector2(pane.size.x * 0.42, 2),
			pane.position + Vector2(pane.size.x * 0.24, pane.size.y - 2), pane.position + Vector2(2, pane.size.y - 2)]), Color(1, 1, 1, 0.018))   # the light on it


## What something in the cockpit is called, written on it, and after that the key that opens it, while the key would (CKP-4). `lit` is whether
## the thing's on at all. Returns how wide that came to; with `on` null it only measures.
static func mark(on: CanvasItem, at: Vector2, name: String, key: String, works: bool, lit := true) -> float:
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	if on != null:
		on.draw_string(font, at, name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(CYAN, 0.9 if lit else 0.35))
	if works and key != "":
		var text := "(%s)" % key
		if on != null:
			on.draw_string(font, at + Vector2(w + 5.0, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, TEXT)
		w += 5.0 + font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	return w


## Words as a RichTextLabel takes them, when they're only words.
static func plain(text: String) -> String:
	return text.replace("[", "[lb]")
