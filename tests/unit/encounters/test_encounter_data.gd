extends GutTest

const FOLDER := "res://data/encounters/"


func _all() -> Array[EncounterData]:
	var result: Array[EncounterData] = []
	for file: String in DirAccess.get_files_at(FOLDER):
		result.append(load(FOLDER + file) as EncounterData)
	return result


func _kinds(data: EncounterData) -> Array[String]:
	var result: Array[String] = []
	for wave: EncounterWave in data.waves:
		for spawn: EncounterSpawn in wave.spawns:
			var kind: String = spawn.scene.resource_path.get_file().get_basename()
			if kind not in result:
				result.append(kind)
	result.sort()
	return result


func test_every_encounter_is_playable() -> void:
	assert_gte(_all().size(), 3)
	for data: EncounterData in _all():
		assert_not_null(data)
		assert_eq("encounter_%s.tres" % data.id, data.resource_path.get_file())
		assert_gt(data.waves.size(), 0, data.id)
		assert_lte(data.peak(), Encounter.MAX_ACTIVE, data.id)
		for wave: EncounterWave in data.waves:
			assert_gt(wave.spawns.size(), 0, data.id)
			for spawn: EncounterSpawn in wave.spawns:
				assert_not_null(spawn.scene, data.id)
				assert_gte(spawn.place.length(), 5.0, "%s: nobody appears on top of Kael" % data.id)


func test_the_three_encounters_of_phase_3() -> void:
	assert_eq(_kinds(load(FOLDER + "encounter_levies.tres") as EncounterData), ["levy"] as Array[String])
	assert_eq(_kinds(load(FOLDER + "encounter_shield_wall.tres") as EncounterData), ["levy", "shieldbearer"] as Array[String])
	assert_eq(_kinds(load(FOLDER + "encounter_lance_and_shield.tres") as EncounterData),
			["lancer", "levy", "shieldbearer"] as Array[String])


func test_peak_counts_what_the_next_wave_may_find() -> void:
	var data := EncounterData.new()
	for row: Vector2i in [Vector2i(0, 3), Vector2i(1, 4), Vector2i(2, 1)]:
		var wave := EncounterWave.new()
		wave.begins_at_left = row.x
		for i: int in row.y:
			wave.spawns.append(EncounterSpawn.new())
		data.waves.append(wave)
	assert_eq(data.peak(), 5)
	assert_eq(data.enemy_count(), 8)
