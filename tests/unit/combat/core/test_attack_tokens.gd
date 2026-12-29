extends GutTest

var tokens: AttackTokens
var actors: Array[PlainActor]


func before_each() -> void:
	tokens = AttackTokens.new()
	actors = []
	for i: int in 3:
		actors.append(autofree(PlainActor.new()) as PlainActor)


func test_at_most_two_attack_at_once() -> void:
	assert_true(tokens.acquire(actors[0]))
	assert_true(tokens.acquire(actors[1]))
	assert_false(tokens.acquire(actors[2]))
	assert_true(tokens.acquire(actors[0]), "who holds one may ask again")
	tokens.release(actors[0])
	assert_true(tokens.acquire(actors[2]))


func test_a_freed_actor_gives_its_token_back() -> void:
	tokens.acquire(actors[0])
	tokens.acquire(actors[1])
	actors[1].free()
	assert_eq(tokens.count(), 1)
	assert_true(tokens.acquire(actors[2]))
