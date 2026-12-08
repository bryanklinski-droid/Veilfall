extends Node2D

const PINE := preload("res://assets/art/world/greyhaven_pine.svg")
const STONE := preload("res://assets/art/world/greyhaven_stone.svg")
const VERGE_BED := preload("res://assets/art/world/greyhaven_verge_bed.svg")
const FOLIAGE := preload("res://assets/art/world/greyhaven_foliage_cluster.svg")
const FLOWERS := preload("res://assets/art/world/greyhaven_flower_bed.svg")
const FENCE := preload("res://assets/art/world/greyhaven_fence.svg")
const WALL := preload("res://assets/art/world/greyhaven_mossy_wall.svg")
const LANTERN := preload("res://assets/art/world/greyhaven_lantern.svg")
const CORRUPT := preload("res://assets/art/world/greyhaven_corrupt_growth.svg")
const CHAPEL := preload("res://assets/art/world/greyhaven_ruined_chapel.svg")
const COTTAGE_LANDMARK := preload("res://scenes/World/greyhaven_landmark.gd")
const SIGN := preload("res://assets/art/world/greyhaven_crossroads_sign.svg")
const SIGNPOST_LAMP := Vector2(1177, 704)

const PROLOGUE_PROPS := preload("res://assets/art/world/greyhaven_prologue_props.svg")

func _ready() -> void:
	z_index = 0
	_add_organic_verges()
	_add_east_corruption()
	_add_landmarks()
	_add_foreground()
	_add_layered_verges()
	_add_prologue_clearings()
	_add_scene_lights()

func _sprite(tex: Texture2D, pos: Vector2, sc: float, tint := Color.WHITE, rot := 0.0, zoff := 0) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.position = pos
	s.scale = Vector2.ONE * sc
	s.modulate = tint
	s.rotation = rot
	s.z_index = clampi(int(pos.y) + zoff, 0, 2000)
	add_child(s)
	return s

func _patch(points: PackedVector2Array, color: Color, z := -2) -> void:
	var p := Polygon2D.new()
	p.polygon = points
	p.color = color
	p.z_index = z
	add_child(p)

func _ellipse(c: Vector2, r: Vector2, color: Color, z := -1, n := 28) -> void:
	var pts := PackedVector2Array()
	for i in range(n):
		var a := TAU * float(i) / float(n)
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	_patch(pts, color, z)

func _add_organic_verges() -> void:
	# Organic dark-green beds replace the old giant geometric forest wedges and leave
	# the central route visually open.
	_patch(PackedVector2Array([Vector2(0,560),Vector2(180,525),Vector2(350,548),Vector2(520,530),Vector2(690,555),Vector2(815,610),Vector2(835,690),Vector2(790,745),Vector2(620,725),Vector2(430,750),Vector2(225,730),Vector2(0,755)]),Color(0.055,0.086,0.058,0.58),-4)
	_patch(PackedVector2Array([Vector2(1165,545),Vector2(1290,520),Vector2(1420,540),Vector2(1540,520),Vector2(1650,545),Vector2(1770,530),Vector2(1900,555),Vector2(2048,535),Vector2(2048,790),Vector2(1870,775),Vector2(1700,795),Vector2(1535,770),Vector2(1390,790),Vector2(1240,760),Vector2(1175,700)]),Color(0.048,0.074,0.052,0.60),-4)
	for c in [Vector2(900,390),Vector2(955,515),Vector2(985,650),Vector2(1000,805),Vector2(985,970),Vector2(975,1140)]:
		_ellipse(c,Vector2(78,100),Color(0.34,0.245,0.145,0.07),-3)

func _add_east_corruption() -> void:
	# Localized dead soil hugs the chapel instead of covering the entire eastern screen.
	_patch(PackedVector2Array([Vector2(1450,270),Vector2(1540,220),Vector2(1660,235),Vector2(1780,210),Vector2(1905,250),Vector2(1980,350),Vector2(1960,520),Vector2(2000,650),Vector2(1940,805),Vector2(1830,860),Vector2(1695,835),Vector2(1580,865),Vector2(1490,790),Vector2(1440,675),Vector2(1465,555),Vector2(1425,430)]),Color(0.045,0.038,0.048,0.72),-3)
	for d in [[Vector2(1530,390),.36,-.10],[Vector2(1785,455),.40,.06],[Vector2(1595,650),.34,.04],[Vector2(1840,710),.42,-.05],[Vector2(1710,805),.32,.08]]:
		_sprite(CORRUPT,d[0],d[1],Color(0.67,0.30,0.79,0.64),d[2],3)
	for d in [[Vector2(1485,575),.25],[Vector2(1570,780),.23],[Vector2(1880,610),.24],[Vector2(1790,825),.22]]:
		_sprite(FLOWERS,d[0],d[1],Color(0.55,0.31,0.64,0.68),0.0,4)

func _add_landmarks() -> void:
	# The sign's foot sits on the verge, clear of the four-way road.
	var sign_foot: Vector2 = get_parent().CROSSROADS
	var signpost := _sprite(SIGN, sign_foot, .55, Color(0.90, 0.88, 0.78), -.025, 2)
	signpost.name = "CrossroadsSignArt"
	signpost.offset.y = -84.0
	_ellipse(sign_foot, Vector2(22, 8), Color(0.02, 0.026, 0.018, 0.36), 1)

	_sprite(CHAPEL,Vector2(1715,480),.38,Color(0.72,0.72,0.70,0.96),0.01,58)
	_ellipse(Vector2(1715,575),Vector2(82,22),Color(0.01,0.01,0.015,0.34),-1)

	# Broken masonry/fence fragments make the chapel feel embedded in a ruined site.
	for d in [[Vector2(1510,565),.27,-.05],[Vector2(1435,690),.24,.04],[Vector2(1880,650),.25,-.03]]:
		_sprite(FENCE,d[0],d[1],Color(0.50,0.43,0.35,0.75),d[2],4)
	for d in [[Vector2(1490,510),.25,-.03],[Vector2(1850,735),.23,.04]]:
		_sprite(WALL,d[0],d[1],Color(0.45,0.45,0.41,0.74),d[2],3)
	for d in [[Vector2(1470,610),.14],[Vector2(1900,570),.13],[Vector2(1830,780),.12]]:
		_sprite(STONE,d[0],d[1],Color(0.62,0.62,0.59,0.74),0.0,2)

	# Keep the lantern artwork separate from the lighting on the canvas.
	for d in [[Vector2(860,590),.44],[Vector2(1085,405),.39],[Vector2(920,930),.42],[SIGNPOST_LAMP,.37]]:
		_sprite(LANTERN,d[0],d[1],Color(1.0,0.91,0.70,0.98),0.0,40)

func _add_foreground() -> void:
	# Dense edge clusters frame the route without filling the player's corridor.
	for d in [[Vector2(703,669),.39],[Vector2(1210,575),.36],[Vector2(1320,720),.40],[Vector2(720,880),.40],[Vector2(1260,920),.36]]:
		_sprite(FOLIAGE,d[0],d[1],Color(0.67,0.76,0.62,0.82),0.0,4)
	for d in [[Vector2(731,688),.22],[Vector2(1290,690),.24],[Vector2(755,900),.22],[Vector2(1235,895),.22]]:
		_sprite(FLOWERS,d[0],d[1],Color(0.86,0.81,0.66,0.84),0.0,6)

	for d in [[Vector2(125,1190),1.22,-.04],[Vector2(330,1270),1.08,.03],[Vector2(1815,1210),1.20,.04],[Vector2(1990,1275),1.06,-.03]]:
		_sprite(PINE,d[0],d[1],Color(0.25,0.36,0.28,0.94),d[2],260)

func _add_layered_verges() -> void:
	# The groups are hand-placed outside the road and landmark approaches.
	# Small plants stay below actors and have no collisions.
	var groves := [
		[Vector2(739, 845), Vector2(802, 850), Vector2(851, 821), Vector2(821, 922)],
		[Vector2(1075, 682), Vector2(1146, 653), Vector2(1187, 677), Vector2(1110, 635)],
		[Vector2(1317, 672), Vector2(1360, 644), Vector2(1424, 656), Vector2(1450, 709)],
		[Vector2(1298, 850), Vector2(1376, 855), Vector2(1410, 828), Vector2(1442, 899)],
		[Vector2(1497, 654), Vector2(1547, 623), Vector2(1610, 637), Vector2(1642, 592)]
	]
	for i in range(groves.size()):
		var tint := Color(0.80, 0.57, 0.88) if i == groves.size() - 1 else Color(0.96, 0.97, 0.85)
		for j in range(groves[i].size()):
			var pos: Vector2 = groves[i][j]
			var bed := _sprite(VERGE_BED, pos, 0.44 + float((i + j) % 3) * 0.16, tint, float(j - 1) * 0.12)
			bed.z_index = 4
	for d in [[Vector2(721, 944), 0.88], [Vector2(789, 973), 0.74],
			[Vector2(1126, 584), 0.70], [Vector2(1170, 561), 0.81], [Vector2(1064, 530), 0.72]]:
		var pine := _sprite(PINE, d[0], d[1], Color(0.74, 0.82, 0.67), 0.0, 12)
		pine.offset.y = -57.0

func _add_prologue_clearings() -> void:
	# Cluster small scenes around visible anchors rather than carpeting the whole map.
	_atlas_prop("WaysideWellArt", 0, Vector2(1136, 851), 0.39, 34)
	_atlas_prop("TravellersRestArt", 320, Vector2(1404, 898), 0.44, 36)
	_landmark_collision("WellStonework", Vector2(1136, 864), Vector2(57, 24))
	_landmark_collision("ShelterBench", Vector2(1396, 922), Vector2(61, 18))
	for d in [[Vector2(1194, 857), .31], [Vector2(1458, 906), .36], [Vector2(1649, 636), .33]]:
		_sprite(LANTERN, d[0], d[1], Color(1.0, 0.91, 0.72), 0.0, 20)

	for d in [[Vector2(1067, 846), .64], [Vector2(1100, 903), .69], [Vector2(1159, 918), .51],
			[Vector2(1193, 886), .75], [Vector2(1238, 908), .62], [Vector2(1279, 940), .79],
			[Vector2(1320, 923), .63], [Vector2(1355, 955), .84], [Vector2(1469, 943), .75],
			[Vector2(1518, 892), .53], [Vector2(1540, 954), .73], [Vector2(1583, 865), .72],
			[Vector2(1603, 684), .52], [Vector2(1638, 598), .64], [Vector2(1781, 596), .67],
			[Vector2(1808, 545), .76], [Vector2(1850, 493), .77]]:
		var low := _sprite(VERGE_BED, d[0], d[1], Color(0.91, 0.94, 0.78), 0.09)
		low.z_index = 2

	# Larger bushes and small flowering beds build up the north and cottage verges.
	for d in [[Vector2(810, 449), .49], [Vector2(849, 481), .32],
			[Vector2(861, 391), .50], [Vector2(1065, 463), .57], [Vector2(1122, 477), .41],
			[Vector2(1174, 447), .52], [Vector2(1283, 506), .54], [Vector2(1342, 541), .66],
			[Vector2(1401, 550), .46], [Vector2(1435, 515), .47], [Vector2(1492, 466), .56],
			[Vector2(747, 771), .50], [Vector2(706, 835), .62], [Vector2(603, 864), .71]]:
		_ellipse(d[0], Vector2(43, 10) * float(d[1]), Color(0.014, 0.024, 0.015, 0.33), 1)
		_sprite(FOLIAGE, d[0], d[1], Color(0.82, 0.92, 0.76), -.07, 8)
		var pos: Vector2 = d[0] + Vector2(18, 13)
		var growth := _sprite(VERGE_BED, pos, float(d[1]) * 0.82, Color(0.86, 0.92, 0.73), .13)
		growth.z_index = 3

	# Mixed-height groves shape the view, leaving the road and paths open.
	for d in [[Vector2(1091, 1000), .86], [Vector2(1150, 1036), 1.02], [Vector2(1220, 992), .66],
			[Vector2(1317, 1057), .93], [Vector2(1413, 1035), .73], [Vector2(1484, 1077), 1.05],
			[Vector2(1538, 1007), .87], [Vector2(1598, 957), .71], [Vector2(1667, 987), .90],
			[Vector2(1551, 436), .84], [Vector2(1612, 399), .73], [Vector2(1822, 465), .85],
			[Vector2(1904, 501), 1.00], [Vector2(1939, 447), .77]]:
		_ellipse(d[0], Vector2(27, 8) * float(d[1]), Color(0.012, 0.018, 0.014, 0.37), 1)
		var pine := _sprite(PINE, d[0], d[1], Color(0.68, 0.78, 0.61), 0.02, 2)
		pine.offset.y = -58.0

	for d in [[Vector2(1099, 861), .18], [Vector2(1172, 904), .16], [Vector2(1324, 898), .21],
			[Vector2(1452, 936), .19], [Vector2(1582, 700), .16], [Vector2(1681, 614), .19],
			[Vector2(1758, 589), .17], [Vector2(1844, 513), .24]]:
		_sprite(STONE, d[0], d[1], Color(0.72, 0.76, 0.66), -.10, 1)

func _atlas_prop(prop_name: String, atlas_x: int, at: Vector2, sc: float, ground_offset: int) -> void:
	var tex := AtlasTexture.new()
	tex.atlas = PROLOGUE_PROPS
	tex.region = Rect2(atlas_x, 0, 320, 256)
	tex.filter_clip = true
	var sprite := _sprite(tex, at, sc, Color(0.89, 0.91, 0.82), 0.0, ground_offset)
	sprite.name = prop_name

func _landmark_collision(body_name: String, at: Vector2, size: Vector2) -> void:
	var body := StaticBody2D.new()
	body.name = body_name
	body.position = at
	var rect := RectangleShape2D.new()
	rect.size = size
	var shape := CollisionShape2D.new()
	shape.shape = rect
	body.add_child(shape)
	add_child(body)

func _add_scene_lights() -> void:
	var falloff := Gradient.new()
	falloff.offsets = PackedFloat32Array([0.0, 0.24, 0.60, 1.0])
	falloff.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 0.92), Color(1.0, 1.0, 1.0, 0.66),
		Color(1.0, 1.0, 1.0, 0.22), Color(1.0, 1.0, 1.0, 0.0)
	])
	var glow := GradientTexture2D.new()
	glow.width = 192
	glow.height = 192
	glow.gradient = falloff
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1.0, 0.5)

	var amber := Color(1.0, 0.70, 0.38)
	_place_light("CottageApproach", glow, COTTAGE_LANDMARK.COTTAGE_LAMP + Vector2(8, -10), amber, 1.52, 0.68)
	_place_light("WestRoadLantern", glow, Vector2(868, 581), amber, 1.62, 0.74)
	_place_light("NorthRoadLantern", glow, Vector2(1092, 397), amber, 1.48, 0.66)
	_place_light("CrossroadsLantern", glow, Vector2(928, 921), amber, 1.82, 0.84)
	_place_light("SignpostLantern", glow, SIGNPOST_LAMP + Vector2(6, -8), amber, 1.52, 0.74)

	_place_light("WellLantern", glow, Vector2(1200, 850), amber, 1.28, 0.57)
	_place_light("ShelterLantern", glow, Vector2(1464, 899), amber, 1.36, 0.65)
	_place_light("ChapelPathLantern", glow, Vector2(1655, 629), amber, 1.22, 0.61)

	var violet := Color(0.78, 0.26, 1.0)
	_place_light("ChapelThreshold", glow, Vector2(1718, 534), violet, 1.91, 0.88)
	_place_light("EasternVeins", glow, Vector2(1598, 653), violet, 1.32, 0.57)
	_place_light("EasternFringe", glow, Vector2(1810, 622), Color(0.94, 0.31, 0.81), 1.22, 0.48)

func _place_light(light_name: String, glow: Texture2D, at: Vector2, tint: Color, spread: float, intensity: float) -> void:
	var light := PointLight2D.new()
	light.name = light_name
	light.position = at
	light.texture = glow
	light.texture_scale = spread
	light.color = tint
	light.energy = intensity
	light.range_z_min = -10
	light.range_z_max = 2000 # HUD and interaction text boxes are on a separate canvas.
	add_child(light)
