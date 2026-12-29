class_name LintTestCase extends GutTest
## One planted error per rule: the untouched sample must pass, the changed one must be named.


## Label -> [change, part of the expected message]. A message of "" means the change is allowed.
func _expect(cases: Dictionary[String, Array], sample: Callable, check: Callable) -> void:
	assert_eq(check.call(sample.call()), [] as Array[String], "untouched sample")
	for label: String in cases:
		var action: ActionData = sample.call()
		(cases[label][0] as Callable).call(action)
		var findings: Array[String] = check.call(action)
		if cases[label][1] == "":
			assert_eq(findings, [] as Array[String], label)
		else:
			assert_eq(findings.size(), 1, "%s: exactly one finding in %s" % [label, findings])
			assert_string_contains(str(findings), cases[label][1])
