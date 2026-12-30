extends SceneTree
# Turns the cut-up machines (json from tripo/make.py) into scenes with far-away versions:  --script tools/machines.gd -- <folder> <out>
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for f in DirAccess.get_files_at(a[0]):
		if not f.ends_with(".json"): continue
		var n := Node3D.new(); n.name = f.get_basename()
		for q in JSON.parse_string(FileAccess.get_file_as_string(a[0] + "/" + f)):
			var v := PackedVector3Array(); var no := PackedVector3Array(); var uv := PackedVector2Array()
			for p in q.v: v.append(Vector3(p[0], p[1], p[2]))
			for p in q.n: no.append(Vector3(p[0], p[1], p[2]))
			for p in q.uv: uv.append(Vector2(p[0], p[1]))
			var ix := PackedInt32Array()
			for i in range(0, q.i.size(), 3): ix.append_array([int(q.i[i]), int(q.i[i + 2]), int(q.i[i + 1])])
			var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[0] = v; arr[1] = no; arr[4] = uv; arr[12] = ix
			var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr); im.generate_lods(60.0, 25.0, [])
			var m := MeshInstance3D.new(); m.name = q.name; m.mesh = im.get_mesh(); m.position = Vector3(q.at[0], q.at[1], q.at[2])
			n.add_child(m); m.owner = n
			print(q.name, " ", ix.size() / 3, " far versions ", im.get_surface_lod_count(0))
		var p := PackedScene.new(); p.pack(n); print(ResourceSaver.save(p, a[1] + "/" + n.name + ".scn", ResourceSaver.FLAG_COMPRESS))
	quit()
