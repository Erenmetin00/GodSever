class_name CancelPlan extends RefCounted
## Splits the matrix over processes, so that every action and tick rate is played in exactly one of them.

const RATES: Array[int] = [60, 120]


static func slots(table: Dictionary[StringName, Dictionary]) -> Array[StringName]:
	return table.keys() + ([CancelRules.HOLD] as Array[StringName])


## [slot, rate] of every part. The costly ones are dealt first, each to the part with the least work.
static func parts(table: Dictionary[StringName, Dictionary], count: int) -> Array[Array]:
	var cases: Array[Array] = []
	for slot: StringName in slots(table):
		for rate: int in RATES:
			var length: int = CancelRules.new(slot, table).total()
			cases.append([length * length * rate * rate, slot, rate])
	cases.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var result: Array[Array] = []
	var work: Array[int] = []
	for _i: int in count:
		result.append([])
		work.append(0)
	for case: Array in cases:
		var free: int = work.find(work.min())
		result[free].append([case[1], case[2]])
		work[free] += case[0]
	return result


## Everything when started without the runner.
static func own_part(table: Dictionary[StringName, Dictionary]) -> Array:
	var shard: PackedStringArray = OS.get_environment(CaseParts.SHARD_VARIABLE).split("/")
	return parts(table, shard[1].to_int())[shard[0].to_int() - 1] if shard.size() == 2 else parts(table, 1)[0]


static func total_cells(table: Dictionary[StringName, Dictionary]) -> int:
	var sum: int = 0
	for slot: StringName in slots(table):
		sum += CancelRules.new(slot, table).cell_count() * RATES.size()
	return sum
