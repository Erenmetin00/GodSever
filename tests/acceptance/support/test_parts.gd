class_name TestParts extends RefCounted
## Splits costly cases over the processes that run_tests.ps1 starts for one folder.

## Set by run_tests.ps1, "part/parts".
const SHARD_VARIABLE := "GODSEVER_SHARD"


## Every n-th case. Everything when started without the runner. A part beyond the last case repeats one, because GUT never
## ends with an empty list of parameters.
static func mine(cases: Array) -> Array:
	var shard: PackedStringArray = OS.get_environment(SHARD_VARIABLE).split("/")
	if shard.size() != 2:
		return cases
	var result: Array = []
	for i: int in range(shard[0].to_int() - 1, cases.size(), shard[1].to_int()):
		result.append(cases[i])
	return result if not result.is_empty() else [cases[(shard[0].to_int() - 1) % cases.size()]]


## Whether tests that are not split belong to this process.
static func is_first() -> bool:
	return OS.get_environment(SHARD_VARIABLE).get_slice("/", 0) in ["", "1"]
