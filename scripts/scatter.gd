@tool
extends MultiMeshInstance3D
## Scatters a mesh (trees, rocks) around the level but keeps the road free:
## a point is rejected if it is closer than `road_clearance` to the track curve.
## Click "Regenerate" in the Inspector.

@export var track: Path3D
@export var ground: Node3D                 # Ground with the terrain script (optional)
@export var source_scene: PackedScene      # e.g. tree.glb, used instead of `mesh` if set
@export var mesh: Mesh
@export var count := 500
@export var area_size := Vector2(200, 200) # scatter area around this node (x, z)
@export var road_clearance := 8.0          # half road width + margin
@export var scale_range := Vector2(2.5, 5.0)
@export var random_seed := 1
@export_tool_button("Regenerate") var regenerate_action := scatter


func scatter() -> void:
	var src := _get_mesh()
	var m: Mesh = src[0]
	var mesh_xf: Transform3D = src[1]
	if track == null or m == null:
		push_warning("Scatter: assign track and mesh / source scene first")
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = random_seed

	var xforms: Array[Transform3D] = []
	var tries := 0
	while xforms.size() < count and tries < count * 10:
		tries += 1
		var local_pos := Vector3(
				rng.randf_range(-area_size.x / 2.0, area_size.x / 2.0), 0.0,
				rng.randf_range(-area_size.y / 2.0, area_size.y / 2.0))
		var world_pos := to_global(local_pos)
		if ground and ground.has_method("height_at"):
			world_pos.y = ground.height_at(world_pos)
			local_pos = to_local(world_pos)

		var on_track := track.to_global(track.curve.get_closest_point(track.to_local(world_pos)))
		if Vector2(world_pos.x - on_track.x, world_pos.z - on_track.z).length() < road_clearance:
			continue

		var s := rng.randf_range(scale_range.x, scale_range.y)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s)
		xforms.append(Transform3D(basis, local_pos) * mesh_xf)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = m
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	multimesh = mm
	print("Scatter: placed %d instances" % xforms.size())


## Mesh with the materials from the scene's MeshInstance3D baked in, plus its transform.
func _get_mesh() -> Array:
	if source_scene == null:
		return [mesh, Transform3D.IDENTITY]
	var root := source_scene.instantiate()
	var mis := root.find_children("*", "MeshInstance3D", true, false)
	if mis.is_empty():
		push_warning("Scatter: no MeshInstance3D in source scene")
		root.free()
		return [null, Transform3D.IDENTITY]
	if mis.size() > 1:
		push_warning("Scatter: %d meshes in scene, using the first" % mis.size())

	var mi: MeshInstance3D = mis[0]
	var m: Mesh = mi.mesh.duplicate()
	for s in m.get_surface_count():
		var mat := mi.material_override
		if mat == null:
			mat = mi.get_surface_override_material(s)
		if mat == null:
			mat = mi.mesh.surface_get_material(s)
		m.surface_set_material(s, mat)

	# transform of the mesh relative to the scene root (import scale/rotation)
	var xf := Transform3D.IDENTITY
	var n: Node = mi
	while n != root:
		xf = (n as Node3D).transform * xf
		n = n.get_parent()
	root.free()
	return [m, xf]
