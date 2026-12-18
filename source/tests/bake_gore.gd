extends SceneTree
## Offline split in rest space. Run headless after changing either field kit.
const PARTS := ["Core","LeftArm","RightArm","LeftUpLeg","RightUpLeg","Head"]

func _init() -> void:
	for kit in ["operator","masked"]:
		var src := load("res://assets/characters/art02/%s_kit.res" % kit) as ArrayMesh
		var a := src.surface_get_arrays(0)
		var groups := [[],[],[],[],[],[]]
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for i in range(0, idx.size(), 3):
			var c := (vs[idx[i]] + vs[idx[i+1]] + vs[idx[i+2]]) / 3.0
			var side := int(c.x > 0)
			var part := 0
			if absf(c.x) > 0.245 and c.y > 1.18:
				part = 1 + side
			elif c.y < (0.82 if kit == "masked" else 0.78):
				part = 3 + side
			elif c.y > 1.545:
				part = 5
			groups[part].append_array([idx[i], idx[i+1], idx[i+2]])
		for part in PARTS.size():
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for i in groups[part]:
				st.set_color(a[Mesh.ARRAY_COLOR][i])
				st.set_normal(a[Mesh.ARRAY_NORMAL][i])
				st.set_tangent(Plane(a[Mesh.ARRAY_TANGENT][4*i],a[Mesh.ARRAY_TANGENT][4*i+1],a[Mesh.ARRAY_TANGENT][4*i+2],a[Mesh.ARRAY_TANGENT][4*i+3]))
				st.set_uv(a[Mesh.ARRAY_TEX_UV][i])
				st.set_bones(a[Mesh.ARRAY_BONES].slice(4*i,4*i+4))
				st.set_weights(a[Mesh.ARRAY_WEIGHTS].slice(4*i,4*i+4))
				st.add_vertex(vs[i])
			st.index()
			var mesh := st.commit()
			print(kit, PARTS[part],mesh.get_aabb())
			if ResourceSaver.save(mesh, "res://game/enemies/gore/%s_%s.res" % [kit, PARTS[part]], ResourceSaver.FLAG_COMPRESS) != OK:
				quit(1)
				return
	quit()
