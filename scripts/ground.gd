@tool
extends StaticBody3D
## Terrain that follows the track's height near the road and turns into hills further away.
## Keep this node at position (0,0,0), rotation 0, scale 1. Tick "Generate" to rebuild.

@export var track: Path3D
@export var size := 400.0          # m, square terrain centered on this node
@export var cell := 2.0            # m between vertices (smaller = finer, slower)
@export var flat_width := 8.0      # m from road center where terrain = road height
@export var blend := 30.0          # m over which it blends into the hills
@export var sink := 0.05           # terrain sits this far below the road surface
@export var base_height := 0.0
@export var hill_height := 15.0
@export var uv_scale := 0.25       # texture repeats per meter
@export var noise: FastNoiseLite
@export var material: Material
@export var generate: bool:
	set(value):
		if value:
			build()


func build() -> void:
	if track == null:
		push_warning("Terrain: assign the track first")
		return
	if noise == null:
		noise = FastNoiseLite.new()
		noise.frequency = 0.01

	var n := int(size / cell) + 1
	var half := size / 2.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)

	for z in n:
		for x in n:
			var p := Vector3(-half + x * cell, 0.0, -half + z * cell)
			p.y = height_at(p)
			st.set_uv(Vector2(p.x, p.z) * uv_scale)
			st.add_vertex(p)

	for z in n - 1:
		for x in n - 1:
			var i := z * n + x
			st.add_index(i); st.add_index(i + 1); st.add_index(i + n)
			st.add_index(i + 1); st.add_index(i + n + 1); st.add_index(i + n)

	st.generate_normals()
	var mesh := st.commit()
	($MeshInstance3D as MeshInstance3D).mesh = mesh
	($CollisionShape3D as CollisionShape3D).shape = mesh.create_trimesh_shape()
	print("Terrain: %d x %d vertices" % [n, n])


## World height of the terrain at a world x/z position.
func height_at(world: Vector3) -> float:
	var c := track.curve
	var local := track.to_local(world)
	var p := c.get_closest_point(local)
	p = c.get_closest_point(Vector3(local.x, p.y, local.z))  # re-query at road height
	var road_y := track.to_global(p).y
	var d := Vector2(local.x - p.x, local.z - p.z).length()

	var hills := base_height + (noise.get_noise_2d(world.x, world.z) * 0.5 + 0.5) * hill_height
	var w := smoothstep(flat_width, flat_width + blend, d)
	return lerpf(road_y - sink, hills, w)
