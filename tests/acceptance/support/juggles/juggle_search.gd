class_name JuggleSearch extends RefCounted
## Looks for ways to keep an enemy down for ever (I-27), layer by layer: every line of the last layer with every move.
##
## Lines that lead to the same moment (JuggleLab.key) are followed once, so the moments form a graph. A circle in it is
## a combo that comes back to where it was while the enemy never stood: it is played from the start until it either
## breaks or has lasted ENDLESS_FRAMES. So a coarse key can waste time, but never invent an endless juggle.
## As long as no layer has more than `width` moments, everything up to that depth was tried (`is_exhaustive_to`);
## beyond it only the longest juggles and a seeded choice of the others go on.

## Nobody is down that long by a finite juggle: 100 weight are at most 13 hits.
const ENDLESS_FRAMES: float = 900.0
## Attacks before the enemy goes down for the first time.
const MAX_OPENING: int = 3
const START := "start"

## What counts as going on: the enemy has not stood since it went down (I-27), a standing enemy keeps reacting, or the
## enemy, standing or not, never got one whole tick for itself. Only the first one is forbidden.
enum Goal { JUGGLE, GROUND_STRING, LOCK }

var lab: JuggleLab
var width: int = 24
var max_depth: int = 60
var search_seed: int = 1
## 0 = no limit. A search that ran out of time says so.
var budget_ms: int = 0
## Known way to take the enemy down. Every step of it is one more start, because a shield or much poise would cost a
## blind search most of its depth.
var opening: String = ""
var goal: Goal = Goal.JUGGLE

var tried: int = 0
var moments: int = 0
var depth: int = 0
var is_exhaustive_to: int = 0
## True once no line is left: every line that was followed ends with a standing enemy.
var is_closed: bool = false
var is_out_of_time: bool = false
var longest_frames: float = 0.0
var longest_hits: int = 0
var longest_line: String = ""
## First line that was played for ENDLESS_FRAMES, and circles that looked endless but broke when played.
var endless_line: String = ""
var broken_circles: int = 0

var _first: Array
## Moment -> {move: moment that follows}.
var _graph: Dictionary[String, Dictionary] = {START: {}}
## Moment -> the line that first led to it.
var _lines: Dictionary[String, String] = {START: ""}
## Closing edges "moment>move" that were played already.
var _played: Dictionary[String, bool] = {}


func _init(in_lab: JuggleLab) -> void:
	lab = in_lab


func run() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = search_seed
	var until: int = Time.get_ticks_msec() + budget_ms
	_first = lab.save()
	# [saved moment, key, frames]
	var layer: Array[Array] = [[_first, START, 0.0]]
	_play_opening(layer)
	var is_complete: bool = true
	while not layer.is_empty() and depth < max_depth:
		var next: Array[Array] = []
		for node: Array in layer:
			if budget_ms > 0 and Time.get_ticks_msec() > until:
				is_out_of_time = true
				return
			_expand(node, next)
			if endless_line != "":
				return
		depth += 1
		_play_circles()
		if endless_line != "":
			return
		# Everything of this depth was tried even if not everything that follows from it will be.
		if is_complete:
			is_exhaustive_to = depth
		if next.size() > width:
			is_complete = false
			next = _choose(next, random)
		layer = next
	is_closed = layer.is_empty()


func _play_opening(layer: Array[Array]) -> void:
	var before: String = START
	for move: String in opening:
		if not lab.play(move):
			return
		var line: String = _lines[before] + move
		_note(line)
		var saved: Array = lab.save()
		var key: String = lab.key(saved)
		_graph[before][move] = key
		if _graph.has(key):
			return
		_graph[key] = {}
		_lines[key] = line
		layer.append([saved, key, _frames()])
		before = key


func summary() -> String:
	return "tried=%d moments=%d depth=%d exhaustive_to=%d closed=%s time_out=%s broken_circles=%d longest=%.0ff hits=%d line=%s endless=%s" % [
		tried, moments, depth, is_exhaustive_to, is_closed, is_out_of_time, broken_circles, longest_frames,
		longest_hits, longest_line, endless_line if endless_line != "" else "none"]


func _expand(node: Array, next: Array[Array]) -> void:
	for move: String in lab.moves:
		var line: String = _lines[node[1]] + move
		# A pause of half a second in which nothing happens is no combo.
		if line.ends_with(JuggleLab.WAIT.repeat(4)):
			continue
		lab.load_state(node[0])
		tried += 1
		var is_possible: bool = lab.play(move)
		_note(line)
		if not is_possible or not _goes_on(line):
			continue
		var saved: Array = lab.save()
		var key: String = lab.key(saved)
		_graph[node[1]][move] = key
		if _graph.has(key):
			continue
		_graph[key] = {}
		_lines[key] = line
		moments += 1
		next.append([saved, key, _frames()])


func _frames() -> float:
	return lab.down_frames if goal == Goal.JUGGLE else lab.bound_frames


func _note(line: String) -> void:
	if goal == Goal.GROUND_STRING and lab.down_frames > 0.0:
		return
	if _frames() > longest_frames:
		longest_frames = _frames()
		longest_hits = lab.hits
		longest_line = line
	if _frames() >= ENDLESS_FRAMES and endless_line == "":
		endless_line = line


func _goes_on(line: String) -> bool:
	var is_opening: bool = line.length() < maxi(MAX_OPENING, opening.length())
	match goal:
		Goal.JUGGLE:
			return not lab.has_stood_up and (lab.is_down() or is_opening)
		Goal.GROUND_STRING:
			return not lab.has_come_free and not lab.is_down() and (lab.is_bound() or is_opening)
	return not lab.has_come_free and (lab.is_bound() or is_opening)


## Half of the places for the longest lines, half for a seeded choice of the rest.
func _choose(nodes: Array[Array], random: RandomNumberGenerator) -> Array[Array]:
	nodes.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2] if a[2] != b[2] else a[1] < b[1])
	var chosen: Array[Array] = nodes.slice(0, width / 2)
	var rest: Array[Array] = nodes.slice(width / 2)
	while chosen.size() < width and not rest.is_empty():
		var index: int = random.randi_range(0, rest.size() - 1)
		chosen.append(rest[index])
		rest.remove_at(index)
	return chosen


## Walks through the graph without recursion and plays every circle whose closing edge is new.
func _play_circles() -> void:
	var done: Dictionary[String, bool] = {}
	# [moment, its moves, index of the next one]
	var path: Array[Array] = [[START, _graph[START].keys(), 0]]
	var on_path: Dictionary[String, int] = {START: 0}
	while not path.is_empty() and endless_line == "":
		var top: Array = path[-1]
		if top[2] >= top[1].size():
			done[top[0]] = true
			on_path.erase(top[0])
			path.pop_back()
			continue
		var move: String = top[1][top[2]]
		top[2] += 1
		var to: String = _graph[top[0]][move]
		if on_path.has(to):
			_play_circle(top[0] + ">" + move, path.slice(on_path[to]), _lines[to])
		elif not done.has(to):
			on_path[to] = path.size()
			path.append([to, _graph[to].keys(), 0])


## `circle` = the part of the path from the moment that comes back.
func _play_circle(edge: String, circle: Array[Array], opening: String) -> void:
	if _played.has(edge):
		return
	_played[edge] = true
	var loop: String = ""
	for step: Array in circle:
		loop += step[1][step[2] - 1]
	lab.load_state(_first)
	var line: String = ""
	while _frames() < ENDLESS_FRAMES:
		var move: String = opening[line.length()] if line.length() < opening.length() else (
			loop[(line.length() - opening.length()) % loop.length()])
		var is_possible: bool = lab.play(move)
		line += move
		_note(line)
		if not is_possible or not _goes_on(line) or line.length() > 400:
			broken_circles += 1
			return
