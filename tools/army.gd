extends SceneTree
# Turns lightened .glb people into game scenes with their own far-away versions:  godot --headless --script tools/army.gd -- <folder> <out>
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for f in DirAccess.get_files_at(a[0]):
		if not f.ends_with(".glb"): continue
		var d := GLTFDocument.new(); var s := GLTFState.new()
		if d.append_from_file(a[0] + "/" + f, s) != OK: print("bad ", f); continue
		var n: Node = d.generate_scene(s)
		for ap in n.find_children("*", "AnimationPlayer", true, false): ap.free()
		var tris := []
		for m in n.find_children("*", "MeshInstance3D", true, false):
			var im := ImporterMesh.new()
			var src: Mesh = m.mesh
			for i in src.get_surface_count(): im.add_surface(Mesh.PRIMITIVE_TRIANGLES, src.surface_get_arrays(i), [], {}, null, "s%d" % i, (src as ArrayMesh).surface_get_format(i) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
			im.generate_lods(60.0, 25.0, [])
			for i in im.get_surface_count():
				for q in im.get_surface_lod_count(i): tris.append(im.get_surface_lod_indices(i, q).size() / 3)
			m.mesh = im.get_mesh()
		for c in n.find_children("*", "", true, false): c.owner = n
		var p := PackedScene.new(); p.pack(n)
		var o: String = a[1] + "/" + f.get_basename() + ".scn"
		print(f, " ", tris, " ", ResourceSaver.save(p, o, ResourceSaver.FLAG_COMPRESS))
	quit()
