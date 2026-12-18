class_name FpLegs
extends RefCounted
## The cuff and boot share the sleeves' canvas and glove leather. Dimensions are millimetres.
const Parts = preload("res://game/weapons/first_person_arms.gd")

## Cloth and leather with a small emissive fill so they stay readable where the hangar light is dim.
static func mat(tone: Color, rough: float, fill: float) -> ShaderMaterial:
	var m := Parts.surface_material(tone, rough)
	m.set_shader_parameter(&"emission_color", tone)
	m.set_shader_parameter(&"emission_energy", fill)
	return m

static func build(parent: Node3D, fill: float) -> void:
	var cloth := mat(Parts.FABRIC, 0.94, fill)
	var fold := mat(Parts.FABRIC.darkened(0.14), 0.94, fill)
	var leather := mat(Parts.LEATHER, 0.85, fill)
	var cap := mat(Parts.GUARD, 0.76, fill)
	var collar := mat(Parts.LEATHER.darkened(0.2), 0.82, fill)
	var tread := mat(Parts.RUBBER, 0.90, fill)
	var cord := mat(Parts.THREAD, 0.94, fill)
	# trouser: thigh to past the knee, cuff end is bunched over the boot shaft
	Parts.loft(parent, cloth, [[-85,59,61],[-42,74,72],[-30,68,67],[-4,79,77],[9,73,71],[41,82,80],
			[80,78,78],[124,84,82,-1,2],[141,80,78,1,1],[158,86,84,1,3],[205,91,86,2,2],[221,87,83,1,-1],
			[243,92,89],[282,91,88],[305,94,91],[334,89,85],[358,96,92],[420,99,94],[720,109,107]], 0.88, true)
	# knee folds, shin crease below the knee and the cuff roll (darker bands slightly proud of the cloth)
	Parts.loft(parent, fold, [[296,96,93],[304,98,95],[312,96,93]], 0.88, true)
	Parts.loft(parent, fold, [[336,92,88],[345,94,90],[354,92,88]], 0.88, true)
	Parts.loft(parent, fold, [[22,76,74],[28,78,76],[34,76,74]], 0.88)
	Parts.loft(parent, fold, [[-48,77,75],[-40,79,77],[-32,77,75]], 0.88)
	# boot: shaft, collar, tongue
	Parts.loft(parent, leather, [[-232,49,60],[-154,61,72],[-89,63,70],[-54,68,74],[-40,65,68]])
	Parts.loft(parent, collar, [[-92,66,73],[-86,68,75],[-62,69,76],[-56,66,73]])
	Parts.loft(parent, cap, [[-85,65,72],[-80,69,77],[-58,70,78],[-53,67,75]])
	var foot := Node3D.new()
	parent.add_child(foot)
	foot.rotation.x = -PI * 0.5
	foot.scale.x = 0.94
	# heel, instep, toe box and outsole follow separate profiles along the foot
	Parts.loft(foot, tread, [[-83,34,11,0,259],[-72,58,18,0,259],[4,56,17,0,259],[45,51,13,0,257],[118,64,16,0,256],[170,59,15,0,250],[194,39,12,0,243],[201,19,7,0,240]], 0.48)
	Parts.loft(foot, leather, [[-80,36,35,0,208],[-57,56,61,0,188],[22,57,76,0,174],[80,55,60,0,190],[126,61,44,0,205],[167,56,38,0,207],[190,35,25,0,216],[196,12,15,0,221]], 0.65)
	Parts.loft(foot, cap, [[107,55,40,0,202],[118,62,47,0,201],[158,60,43,0,203],[184,50,33,0,210],[195,34,23,0,217],[199,14,15,0,222]], 0.66)   # toe cap
	Parts.loft(foot, cap, [[-83,36,38,0,208],[-72,57,63,0,190],[-46,58,66,0,186]], 0.65)   # heel counter
	Parts.loft(foot, tread, [[112,60,43,0,199],[116,62,46,0,200],[119,62,46,0,200]])       # cap seam
	Parts.loft(foot, cord, [[127,63,47,0,201],[129,63,47,0,201]], 0.65)                     # cap stitching
	Parts.loft(foot, tread, [[164,59,43,0,205],[170,60,44,0,205],[191,47,34,0,211],[201,19,19,0,220]], 0.54)   # rubber rand
	Parts.loft(parent, cord, [[-69,70,78],[-67,70,78]])
	for side in [-1, 1]:
		Parts.strip(parent, cap, Vector3(side*39,20,-90), Vector3(side*39,114,-158), 11, 6)    # eyelet rows
		Parts.strip(parent, cord, Vector3(side*45,25,-87), Vector3(side*45,108,-147), 1, 1)
		for i in 5:
			var y := 23 + i * 18
			var z := -77 - i * 13
			Parts.strip(parent, tread, Vector3(side*29,y,z), Vector3(side*46,y,z), 4, 4)
			Parts.strip(parent, cord, Vector3(side*32,y,z+1), Vector3(-side*32,y+18,z-12), 2.5, 2.5)
