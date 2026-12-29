extends GutTest

var tokens: AttackTokens
var actors: Array[PlainActor]


func before_each() -> void:
	tokens = AttackTokens.new()
	actors = []
	for i: int in 4:
		actors.append(autofree(PlainActor.new()) as PlainActor)


func test_at_most_two_attack_at_once() -> void:
	assert_true(tokens.acquire(actors[0]))
	assert_true(tokens.acquire(actors[1]))
	assert_false(tokens.acquire(actors[2]))
	assert_true(tokens.acquire(actors[0]), "who holds one may ask again")
	assert_eq(tokens.count(), 2)
	tokens.release(actors[0])
	assert_true(tokens.acquire(actors[2]))


func test_a_freed_actor_gives_its_token_back() -> void:
	tokens.acquire(actors[0])
	tokens.acquire(actors[1])
	actors[1].free()
	assert_eq(tokens.count(), 1)
	assert_true(tokens.acquire(actors[2]))


func test_who_waited_longest_is_next() -> void:
	tokens.acquire(actors[0])
	tokens.acquire(actors[1])
	assert_false(tokens.has_turn(actors[2]))
	assert_false(tokens.has_turn(actors[3]))
	tokens.release(actors[0])
	assert_false(tokens.has_turn(actors[3]), "2 came first")
	assert_true(tokens.has_turn(actors[2]))
	tokens.release(actors[2])
	assert_true(tokens.has_turn(actors[3]), "2 has given up its place")


func test_a_freed_actor_does_not_block_the_queue() -> void:
	tokens.limit = 1
	assert_true(tokens.has_turn(actors[0]))
	assert_false(tokens.has_turn(actors[1]))
	actors[0].free()
	assert_true(tokens.has_turn(actors[1]))


## The camera stands 4.2 m behind Kael and sees 51.2 degrees to either side.
func test_view_cone(p: Array = use_parameters([
		[Vector3(0, 0, -5), true], [Vector3(5, 0, 0), true], [Vector3(5.5, 0, 0), false], [Vector3(-5.5, 0, 0), false],
		[Vector3(0, 0, 4), true], [Vector3(0, 0, 4.5), false], [Vector3(3, 0, 3), false], [Vector3(0, 6, -5), true]])) -> void:
	for yaw: float in [0.0, 2.0]:
		var player := Vector3(3.0, 0.0, -7.0)
		var place: Vector3 = player + (p[0] as Vector3).rotated(Vector3.UP, yaw)
		assert_eq(AttackTokens.is_in_view(place, player, yaw), p[1], "%s yaw %s" % [p[0], yaw])
