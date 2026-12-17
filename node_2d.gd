extends Node2D

@export var player: Node

# S = start, E = end, B = blue dot, # = wall, . = empty
# wire = how much wire the level gives, time = seconds
var levels = [
	{ "wire": 34, "time": 45, "map": [
		"S....B..",
		".#....#.",
		"..B...#.",
		".#.B#..B",
		"B...#.#.",
		"......#.",
		"..#B#...",
		".......E"] },
	{ "wire": 30, "time": 50, "map": [
		"S.......",
		".#...B..",
		"B#B#....",
		"...#..#.",
		"...#B#..",
		".#...#BB",
		"..B#....",
		".....##E"] },
	{ "wire": 38, "time": 60, "map": [
		"S.......B",
		"....##...",
		"..B.....B",
		"#..##....",
		"..B...B..",
		"#...##...",
		".B....B..",
		"...##....",
		".B......E"] },
	{ "wire": 42, "time": 65, "map": [
		"S.........",
		"..#B..#...",
		".......B..",
		".B#.#B#...",
		"........#.",
		"..#B#.#B..",
		"........#B",
		"....#B....",
		".B......#.",
		".........E"] },
	{ "wire": 48, "time": 80, "map": [
		"S..B......",
		".##....B..",
		"....B##...",
		".B##.B....",
		"......##..",
		"...##.##B.",
		".....B##..",
		"...##....B",
		"..B###.##.",
		"......B..E"] },
]

# stats (change these to test)
var agility = 1
var engineering = 1


var level_index = 0
var cols = 8
var rows = 8
var cell = 64
var start_cell = Vector2i.ZERO
var end_cell = Vector2i.ZERO
var blues = []
var walls = []
var path = []
var wire_limit = 0
var time_left = 0.0
var drawing = false
var state = "waiting"    # waiting, playing, won, lost

func _ready() -> void:
	position = Vector2(80, 80)
	if player == null:
		player = get_tree().get_first_node_in_group("player")
	load_level(0)

func load_level(i: int) -> void:
	level_index = i
	var map: Array = levels[i]["map"]
	var first: String = map[0]
	rows = map.size()
	cols = first.length()
	cell = 512 / maxi(cols, rows)    # keeps every board about the same size
	blues = []
	walls = []
	for y in rows:
		var line: String = map[y]
		for x in cols:
			var c = Vector2i(x, y)
			match line[x]:
				"S": start_cell = c
				"E": end_cell = c
				"B": blues.append(c)
				"#": walls.append(c)
	wire_limit = levels[i]["wire"] + (engineering - 1) * 2    # +2 wire per engineering
	time_left = levels[i]["time"] + agility * 5.0             # +5 seconds per agility
	path = [start_cell]
	drawing = false
	state = "waiting"

func _process(delta: float) -> void:
	if state == "playing":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		time_left -= delta
		if time_left <= 0:
			finish("lost")
	queue_redraw()

func _input(event: InputEvent) -> void:
	# H starts, continues to the next level, or retries
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_H:
		if state == "won" and level_index < levels.size() - 1:
			load_level(level_index + 1)
		elif state == "lost":
			load_level(level_index)
		if state == "waiting":
			state = "playing"
			lock_player(true)
		return
	if state != "playing":
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		drawing = event.pressed
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and drawing:
		drag_to(Vector2i((get_local_mouse_position() / cell).floor()))
		get_viewport().set_input_as_handled()

func lock_player(locked: bool) -> void:
	if player != null:
		player.set_process_input(not locked)
		player.set_process_unhandled_input(not locked)
		player.set_physics_process(not locked)
		if "can_move" in player:
			player.can_move = not locked
		if "mouse_captured" in player:
			player.mouse_captured = not locked
	if locked:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func finish(result: String) -> void:
	state = result
	drawing = false
	lock_player(false)

# moves the wire toward the mouse one cell at a time so fast drags don't skip cells
func drag_to(target: Vector2i) -> void:
	for i in 20:
		var last: Vector2i = path.back()
		var diff: Vector2i = target - last
		if diff == Vector2i.ZERO:
			return
		var steps = [Vector2i(signi(diff.x), 0), Vector2i(0, signi(diff.y))]
		if absi(diff.y) > absi(diff.x):
			steps.reverse()
		for s in steps:
			add_cell(last + s)
			if path.back() != last:
				break
		if path.back() == last:
			return    # blocked

func add_cell(c: Vector2i) -> void:
	var last: Vector2i = path.back()
	if c.x < 0 or c.y < 0 or c.x >= cols or c.y >= rows or c in walls:
		return
	if absi(c.x - last.x) + absi(c.y - last.y) != 1:
		return
	if path.size() >= 2 and c == path[-2]:
		path.pop_back()                              # drag backward = undo
	elif c in path or path.size() - 1 >= wire_limit:
		return                                       # no crossing yourself, no extra wire
	else:
		path.append(c)
	if path.back() == end_cell and blues.all(func(b): return b in path):
		finish("won")

func center(c: Vector2i) -> Vector2:
	return Vector2(c) * cell + Vector2(cell, cell) / 2.0

func _draw() -> void:
	draw_rect(Rect2(0, 0, cols * cell, rows * cell), Color(0.05, 0.07, 0.1, 0.9))
	for x in cols:
		for y in rows:
			draw_rect(Rect2(x * cell, y * cell, cell, cell), Color(0.3, 0.3, 0.35), false)
	for w in walls:
		draw_rect(Rect2(w.x * cell + 4, w.y * cell + 4, cell - 8, cell - 8), Color(0.5, 0.15, 0.15))
	for b in blues:
		draw_circle(center(b), cell * 0.22, Color.DODGER_BLUE)
	draw_circle(center(start_cell), cell * 0.28, Color.MAROON)
	draw_circle(center(end_cell), cell * 0.28, Color.MAROON)
	for i in range(path.size() - 1):
		draw_line(center(path[i]), center(path[i + 1]), Color.YELLOW, cell * 0.1)

	var font = ThemeDB.fallback_font
	draw_string(font, Vector2(0, -10), "Level %d/%d   Wire: %d   Time: %d" % [
		level_index + 1, levels.size(), wire_limit - (path.size() - 1), time_left],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.YELLOW)
	var msg = ""
	if state == "waiting":
		msg = "Press H to start"
	elif state == "won" and level_index < levels.size() - 1:
		msg = "Power restored! Press H for the next level"
	elif state == "won":
		msg = "All levels complete!"
	elif state == "lost":
		msg = "Out of time! Press H to retry"
	if msg != "":
		draw_string(font, Vector2(0, rows * cell + 30), msg,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.YELLOW)
