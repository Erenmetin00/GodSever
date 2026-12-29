class_name StreakMesh extends RefCounted
## One mesh with all streaks of an impact, so that a burst is a single draw call without particle simulation.
## The shader reads the direction from NORMAL, random values from COLOR and the place on the quad from UV.


static func build(style: ImpactStyle) -> ArrayMesh:
	var random := RandomNumberGenerator.new()
	# Fixed: every burst of a style shares the mesh, the pool turns it for variety.
	random.seed = style.streaks
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for streak: int in style.streaks:
		var direction: Vector3 = _direction(style, streak, random)
		var values := Color(random.randf(), random.randf(), random.randf(), random.randf())
		for corner: Vector2 in [Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0)]:
			vertices.append(Vector3.ZERO)
			normals.append(direction)
			colors.append(values)
			uvs.append(corner)
		for index: int in [0, 1, 2, 0, 2, 3]:
			indices.append(streak * 4 + index)
	return _mesh(vertices, normals, colors, uvs, indices, style.reach_m + style.streak_length_m + style.fall_m)


## Around -Z. The angle around the axis is spread evenly, otherwise few streaks clump together.
static func _direction(style: ImpactStyle, streak: int, random: RandomNumberGenerator) -> Vector3:
	var around: float = TAU * (streak + random.randf_range(-0.3, 0.3)) / style.streaks
	var away: float = deg_to_rad(style.spread_deg) * sqrt(random.randf_range(0.1, 1.0))
	return Vector3(sin(away) * cos(around), sin(away) * sin(around), -cos(away))


static func _mesh(vertices: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray,
		uvs: PackedVector2Array, indices: PackedInt32Array, extent: float) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	# All vertices lie in the origin until the shader moves them.
	mesh.custom_aabb = AABB(Vector3.ONE * -extent, Vector3.ONE * extent * 2.0)
	return mesh
