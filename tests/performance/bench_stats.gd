class_name BenchStats extends RefCounted
## Summary of a list of measurements. Percentiles use the nearest rank, so every
## reported value was really measured and none is interpolated.


static func summarize(values: PackedFloat64Array) -> Dictionary:
	if values.is_empty():
		return {count = 0}
	var sorted: PackedFloat64Array = values.duplicate()
	sorted.sort()
	var sum: float = 0.0
	for value: float in sorted:
		sum += value
	return {
		count = sorted.size(),
		avg = sum / sorted.size(),
		min = sorted[0],
		p50 = percentile(sorted, 50.0),
		p95 = percentile(sorted, 95.0),
		p99 = percentile(sorted, 99.0),
		p99_9 = percentile(sorted, 99.9),
		max = sorted[-1],
	}


static func percentile(sorted: PackedFloat64Array, percent: float) -> float:
	# The small amount removes floating point noise such as 99.9 / 100 * 1000 = 999.0000001.
	var rank: int = ceili(percent / 100.0 * sorted.size() - 0.000001)
	return sorted[clampi(rank - 1, 0, sorted.size() - 1)]


## Share between 0 and 1 of values that are at most `limit`.
static func share_within(values: PackedFloat64Array, limit: float) -> float:
	if values.is_empty():
		return 0.0
	var within: int = 0
	for value: float in values:
		within += 1 if value <= limit else 0
	return float(within) / values.size()
