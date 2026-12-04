extends SceneTree
## Dựng lại animation nhảy của Sam trên rig Bone2D (sam_jump.tscn).
##
## Chạy:  Godot.exe --headless --path <project> --script res://scenes/actors/sam/rigs/sam_v1_2026120/team_rigs/jump/tools/build_jump.gd
##
## - Tư thế khoá (KEYS) khai báo theo toạ độ thế giới: mặt đất y = 0, nhân vật quay mặt sang phải (+x).
## - Chân dùng IK 2 xương (Thigh -> Shin), gối luôn gập về phía trước.
## - Chân "plant" = bàn chân bám đất: điểm thấp nhất của sprite bàn chân đúng y = 0,
##   điểm mũi bàn chân (ball) giữ nguyên x  => không lún, không trượt.
## - Bake mỗi frame (24 fps) để IK đúng ở mọi frame, không chỉ ở key.
## - Sinh: run_to_jump (trọn cú nhảy, không lặp) + jump_start / jump_air / jump_land (để game ghép),
##   giữ clip cũ thành old_run_to_jump để so sánh.

const SCENE := "res://scenes/actors/sam/rigs/sam_v1_2026120/team_rigs/jump/sam_jump.tscn"
const FPS := 24.0

# POSE GỐC (pose chạy ban đầu của rig — RESET cũ). Frame 0 dùng đúng các góc này;
# tool chỉ tự tính độ cao hông để bàn chân chạm đúng mặt đất.
const ORIG := {
	"torso": 0.69719, "head": -0.34842,
	"uaf": -2.53716, "faf": -0.00574, "sw": -0.01776, "uab": 1.87509, "fab": -1.68519,
	"F": [1.84048, 2.21719, -0.49964], "B": [-2.38476, 0.39377, -0.48655],
}

# Pose gốc: chân sau (B) kiễng mũi chạm đất, chân trước (F) co gối trên không.
# Diễn biến (24 fps):
#   f0  pose gốc
#   f3  chân trước bước xuống, hông bắt đầu hạ
#   f5  LẤY ĐÀ: hạ hông sâu, chùng gối, hai tay vung ra sau
#   f8  BẬT: chân trụ (F) duỗi thẳng hết cỡ, kiễng mũi; gối chân B đẩy lên trước
#   f12 vừa rời đất: chân trụ F vẫn duỗi ra sau, chân B ra trước (hai chân tách nhau)
#   f16 ĐỈNH: đùi B nâng ra trước, chân F co về sau; f20 rơi: chân B duỗi xuống đón đất. Thân luôn nghiêng nhẹ về trước, khuỷu tay kiếm co nhẹ
#   f23 CHẠM ĐẤT bằng chân B
#   f25  VA CHẠM: chùng gối, hạ hông ngay
#   f28  PHỤC HỒI nhanh: chân F đưa lên trước co gối, chân B lùi về sau kiễng mũi
#   f31 pose gốc
# Kiếm (sw) dao động theo quán tính: lên -> mũi kiếm trễ xuống, đỉnh -> vung lên, rơi -> trễ lên, chạm đất -> giật xuống.
#
# Mỗi chân, một trong các dạng:
#   {"plant": x_mũi_bàn_chân, "foot": góc}   bàn chân bám đất ("plant": "orig" = đúng chỗ của pose gốc)
#   {"ankle": Vector2 cổ chân, "foot": góc}  cổ chân ở trên không (toạ độ thế giới)
#   {"rel": Vector2, "foot": góc}            cổ chân tính từ hông (đi theo hông khi bay)
#   {"reach": độ, "ext": 0..1, "foot": góc}   chân hướng theo góc (90 = thẳng xuống, <90 ra trước, >90 ra sau),
#                                             ext = độ duỗi so với chân thẳng hoàn toàn (0.97 ≈ duỗi thẳng)
# "foot" = góc xoay sprite bàn chân (0 = phẳng, dương = mũi chúi xuống).
# "orig": true  => lấy toàn bộ góc từ ORIG.
# "hip_on": {"leg": "F", "reach": độ, "ext": e}  => tự đặt hông sao cho chân đang bám đất đó duỗi đúng góc/độ duỗi
#                                                 (dùng cho lúc đạp đất và lúc chạm đất, thay cho "pelvis").
var KEYS := [
	{"f": 0, "orig": true},
	{"f": 3, "pelvis": Vector2(3, -292), "torso": 0.80, "head": -0.40,
		"uaf": -2.60, "faf": 0.10, "sw": 0.00, "uab": 2.20, "fab": -1.40,
		"F": {"ankle": Vector2(-15, -125), "foot": 0.3}, "B": {"ankle": Vector2(-260, -150), "foot": 1.2}},
	# LẤY ĐÀ sâu hơn + giữ nén 1 frame (f5 -> f6) rồi bật bùng trong 2 frame => lực đạp mạnh
	{"f": 5, "pelvis": Vector2(6, -215), "torso": 1.00, "head": -0.52,
		"uaf": -2.80, "faf": 0.15, "sw": -0.10, "uab": 2.75, "fab": -0.85,
		"F": {"plant": -40.0, "foot": 0.05}, "B": {"ankle": Vector2(-150, -170), "foot": 1.1}},
	{"f": 6, "pelvis": Vector2(12, -222), "torso": 1.02, "head": -0.50,
		"uaf": -2.82, "faf": 0.20, "sw": -0.05, "uab": 2.85, "fab": -0.80,
		"F": {"plant": -40.0, "foot": 0.35}, "B": {"ankle": Vector2(-115, -180), "foot": 1.05}},
	{"f": 8, "hip_on": {"leg": "F", "reach": 97.0, "ext": 0.97}, "torso": 0.66, "head": -0.30,
		"uaf": -2.50, "faf": 0.35, "sw": -0.50, "uab": 3.20, "fab": -0.50,
		"F": {"plant": -40.0, "foot": 1.15}, "B": {"reach": 88.0, "ext": 0.88, "foot": 0.9}},
	# BAY LÊN (tranh 4): một gối (B) co nâng cao ra trước, chân trụ (F) duỗi thẳng ra sau
	{"f": 12, "pelvis": Vector2(55, -640), "torso": 0.70, "head": -0.34,
		"uaf": -2.45, "faf": 0.45, "sw": -0.40, "uab": 3.50, "fab": -0.40,
		"F": {"reach": 118.0, "ext": 0.97, "foot": 1.2}, "B": {"rel": Vector2(130, 140), "foot": 0.6}},
	# ĐỈNH (tranh 5): hai chân cùng co lên về một hướng — hai gối ra trước, bàn chân thu về dưới/sau
	{"f": 16, "pelvis": Vector2(52, -690), "torso": 0.70, "head": -0.34,
		"uaf": -2.35, "faf": 0.55, "sw": -0.33, "uab": 3.70, "fab": -0.30,
		"F": {"rel": Vector2(55, 200), "foot": 0.85}, "B": {"rel": Vector2(120, 175), "foot": 0.75}},
	# RƠI: chân B duỗi xuống đón đất, chân F co theo ngay phía sau
	{"f": 20, "pelvis": Vector2(40, -600), "torso": 0.70, "head": -0.34,
		"uaf": -2.40, "faf": 0.50, "sw": -0.17, "uab": 3.50, "fab": -0.40,
		"F": {"rel": Vector2(10, 250), "foot": 0.8}, "B": {"reach": 82.0, "ext": 0.93, "foot": 0.4}},
	{"f": 23, "hip_on": {"leg": "B", "reach": 86.0, "ext": 0.93}, "torso": 0.74, "head": -0.38,
		"uaf": -2.50, "faf": 0.45, "sw": -0.25, "uab": 3.10, "fab": -0.60,
		"F": {"ankle": Vector2(-35, -185), "foot": 0.6}, "B": {"plant": 75.0, "foot": 0.25}},
	# TIẾP ĐẤT (tranh 6): chân B chạm trước (f23), chân F chạm sau 2 frame, cách ~90px (f25); hông sụp sâu, giữ thấp 1 frame
	{"f": 25, "pelvis": Vector2(12, -250), "torso": 1.08, "head": -0.62,
		"uaf": -2.62, "faf": 0.25, "sw": -0.45, "uab": 2.60, "fab": -0.90,
		"F": {"plant": -15.0, "foot": 0.2}, "B": {"plant": 75.0, "foot": 0.0}},
	{"f": 26, "pelvis": Vector2(10, -246), "torso": 1.06, "head": -0.58,
		"uaf": -2.62, "faf": 0.20, "sw": -0.30, "uab": 2.55, "fab": -0.95,
		"F": {"plant": -15.0, "foot": 0.0}, "B": {"plant": 75.0, "foot": 0.0}},
	# phục hồi nhanh: 1 key trung gian rồi về pose gốc
	{"f": 28, "pelvis": Vector2(6, -300), "torso": 0.82, "head": -0.42,
		"uaf": -2.58, "faf": 0.08, "sw": 0.03, "uab": 2.10, "fab": -1.40,
		"F": {"ankle": Vector2(-20, -140), "foot": 1.0}, "B": {"plant": -150.0, "foot": 0.6}},
	{"f": 31, "orig": true},
]
const SLICES := {"jump_start": [0, 8], "jump_air": [8, 23], "jump_land": [23, 31]}

const BONE_PATHS := {
	"torso": "Skeleton2D/Root/Pelvis/Torso",
	"head": "Skeleton2D/Root/Pelvis/Torso/Head",
	"uaf": "Skeleton2D/Root/Pelvis/Torso/UpperArm_F",
	"faf": "Skeleton2D/Root/Pelvis/Torso/UpperArm_F/Forearm_F",
	"sw": "Skeleton2D/Root/Pelvis/Torso/UpperArm_F/Forearm_F/SwordHand_F",
	"uab": "Skeleton2D/Root/Pelvis/Torso/UpperArm_B",
	"fab": "Skeleton2D/Root/Pelvis/Torso/UpperArm_B/Forearm_B",
}
const LEG_PATHS := {
	"F": ["Skeleton2D/Root/Pelvis/Thigh_F", "Skeleton2D/Root/Pelvis/Thigh_F/Shin_F",
		"Skeleton2D/Root/Pelvis/Thigh_F/Shin_F/Foot_F", "Parts/Foot_F"],
	"B": ["Skeleton2D/Root/Pelvis/Thigh_B", "Skeleton2D/Root/Pelvis/Thigh_B/Shin_B",
		"Skeleton2D/Root/Pelvis/Thigh_B/Shin_B/Foot_B", "Parts/Foot_B"],
}

var scene: Node
var legs := {}   # side -> {l1, l2, rt_pos, rt_rot, pts(PackedVector2Array, đã nhân scale), ball}
var pelvis_rot := -PI / 2.0


func _initialize() -> void:
	scene = (load(SCENE) as PackedScene).instantiate()
	var root_bone: Bone2D = scene.get_node("Skeleton2D/Root")
	root_bone.position = Vector2.ZERO          # mặt đất y = 0 trùng gốc rig
	root_bone.rest = Transform2D(0.0, Vector2.ZERO)
	pelvis_rot = (scene.get_node("Skeleton2D/Root/Pelvis") as Bone2D).rotation
	for side in LEG_PATHS:
		legs[side] = _leg_info(side)
		legs[side].thigh0 = ORIG[side][0]
		legs[side].shin0 = ORIG[side][1]
		legs[side].foot0 = ORIG[side][2]
	_resolve_orig()
	_resolve_hips()

	var frames := _bake()
	_secondary(frames)
	_setup_head_mesh()
	var lib: AnimationLibrary = (scene.get_node("AnimationPlayer") as AnimationPlayer).get_animation_library("")
	if lib.has_animation("run_to_jump") and not lib.has_animation("old_run_to_jump"):
		var old := lib.get_animation("run_to_jump")
		lib.remove_animation("run_to_jump")
		old.resource_name = "old_run_to_jump"
		lib.add_animation("old_run_to_jump", old)
	for n in ["run_to_jump", "jump_start", "jump_air", "jump_land", "RESET"]:
		if lib.has_animation(n):
			lib.remove_animation(n)
	lib.add_animation("run_to_jump", _make_anim("run_to_jump", frames, 0, frames.size() - 1))
	for n in SLICES:
		lib.add_animation(n, _make_anim(n, frames, SLICES[n][0], SLICES[n][1]))
	lib.add_animation("RESET", _make_anim("RESET", frames, 0, 0))
	_apply_pose(frames[0])   # tư thế đứng trong editor = frame 0

	var ps := PackedScene.new()
	var err := ps.pack(scene)
	if err == OK:
		err = ResourceSaver.save(ps, SCENE)
	print("build_jump: saved %s (err=%d), %d frames" % [SCENE, err, frames.size()])
	quit()


# --- CHUYỂN ĐỘNG THỨ CẤP (quán tính) ---------------------------------------------------------
# Lò xo tắt dần được kích bởi gia tốc dọc của hông (đạp đất, rơi tự do, va chạm) và gia tốc xoay của đầu.
# Dùng cho: tóc sau, cọng tóc trên đỉnh (ahoge), khuỷu tay + cổ tay cầm kiếm.
#   [omega (độ cứng, rad/s), zeta (giảm chấn), gain theo gia tốc dọc, gain theo xoay đầu]
const SPRINGS := {
	"hair":  [12.0, 0.28, 0.65, -0.40],
	"ahoge": [18.0, 0.25, 0.38, -0.20],
	"faf":   [11.0, 0.40, 0.18, 0.0],
	"sw":    [9.0, 0.35, 0.18, 0.0],
}
const DRIVE_SCALE := 20000.0   # px/s² ứng với drive = 1
const FADE_END := 4            # số frame cuối kéo dần về 0 để frame cuối khớp pose gốc

# Lưới tóc trên ảnh head.png (toạ độ pixel): vùng tóc sau (bên trái) và ahoge (trên đỉnh).
const HAIR_PIVOT := Vector2(120, 150)
const AHOGE_PIVOT := Vector2(240, 70)
const MESH_CELL := 15.0

var head_rest := PackedVector2Array()   # đỉnh lưới (toạ độ local của Polygon2D, gốc ở tâm ảnh)
var head_w := []                        # [w_hair, w_ahoge] cho từng đỉnh
var head_size := Vector2.ZERO


func _sstep(a: float, b: float, x: float) -> float:
	var t: float = clamp((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func _secondary(frames: Array) -> void:
	var n := frames.size()
	var dt := 1.0 / FPS
	var drive := []
	var drive_rot := []
	for i in n:
		var a_y := 0.0
		var a_rot := 0.0
		if i > 0 and i < n - 1:
			a_y = (frames[i + 1].pelvis.y - 2.0 * frames[i].pelvis.y + frames[i - 1].pelvis.y) * FPS * FPS
			var al := func(fr): return fr.torso + fr.head
			a_rot = (al.call(frames[i + 1]) - 2.0 * al.call(frames[i]) + al.call(frames[i - 1])) * FPS * FPS
		drive.append(clamp(a_y / DRIVE_SCALE, -0.9, 0.5))
		drive_rot.append(clamp(a_rot / 400.0, -1.0, 1.0))
	for key in SPRINGS:
		var p: Array = SPRINGS[key]
		var th := 0.0
		var v := 0.0
		var sub := 10
		var h := dt / sub
		for i in n:
			var target: float = p[2] * drive[i] + p[3] * drive_rot[i]
			for s in sub:
				var acc: float = p[0] * p[0] * (target - th) - 2.0 * p[1] * p[0] * v
				v += acc * h
				th += v * h
			var fade := 1.0 - _sstep(n - 1 - FADE_END, n - 1, i)
			var val := th * fade
			if key in ["faf", "sw"]:
				frames[i][key] += val
			else:
				frames[i][key] = val
		var line := "lò xo %s:" % key
		for i in n:
			line += " %.2f" % (frames[i][key] if not key in ["faf", "sw"] else 0.0)
		if not key in ["faf", "sw"]:
			print(line)


## Đổi sprite đầu thành Polygon2D (lưới) để uốn được phần tóc; giữ nguyên tên node, lớp, vị trí.
func _setup_head_mesh() -> void:
	var old: Node2D = scene.get_node("Parts/Head")
	var tex: Texture2D = old.texture
	head_size = tex.get_size()
	var poly: Polygon2D
	if old is Polygon2D:
		poly = old
	else:
		poly = Polygon2D.new()
		poly.name = "Head"
		poly.texture = tex
		poly.z_index = old.z_index
		poly.texture_filter = old.texture_filter
		poly.transform = old.transform
		var parent := old.get_parent()
		var idx := old.get_index()
		parent.remove_child(old)
		old.free()
		parent.add_child(poly)
		parent.move_child(poly, idx)
		poly.owner = scene
	var cols := int(ceil(head_size.x / MESH_CELL))
	var rows := int(ceil(head_size.y / MESH_CELL))
	var uv := PackedVector2Array()
	head_rest = PackedVector2Array()
	head_w = []
	for r in rows + 1:
		for c in cols + 1:
			var px := Vector2(min(c * MESH_CELL, head_size.x), min(r * MESH_CELL, head_size.y))
			uv.append(px)
			head_rest.append(px - head_size * 0.5)
			var wh := _sstep(115.0, 20.0, px.x) * _sstep(55.0, 85.0, px.y)
			var wa := _sstep(75.0, 15.0, px.y) * _sstep(195.0, 215.0, px.x)
			head_w.append([wh, wa])
	var polys := []
	for r in rows:
		for c in cols:
			var i0 := r * (cols + 1) + c
			polys.append(PackedInt32Array([i0, i0 + 1, i0 + cols + 2, i0 + cols + 1]))
	poly.uv = uv
	poly.polygon = head_rest
	poly.polygons = polys


func _head_polygon(fr: Dictionary) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(head_rest.size())
	var pv_h := HAIR_PIVOT - head_size * 0.5
	var pv_a := AHOGE_PIVOT - head_size * 0.5
	for i in head_rest.size():
		var p := head_rest[i]
		var w: Array = head_w[i]
		if w[0] > 0.0:
			p = pv_h + (p - pv_h).rotated(fr.hair * w[0])
		if w[1] > 0.0:
			p = pv_a + (p - pv_a).rotated(fr.ahoge * w[1])
		out[i] = p
	return out


func _leg_info(side: String) -> Dictionary:
	var p: Array = LEG_PATHS[side]
	var thigh: Bone2D = scene.get_node(p[0])
	var shin: Bone2D = scene.get_node(p[1])
	var foot: Bone2D = scene.get_node(p[2])
	var spr: Sprite2D = scene.get_node(p[3])
	var rt: RemoteTransform2D = null
	for c in foot.get_children():
		if c is RemoteTransform2D:
			rt = c
	var img := Image.load_from_file(ProjectSettings.globalize_path(spr.texture.resource_path))
	var sz := Vector2(img.get_width(), img.get_height())
	var pts := PackedVector2Array()
	var bottom := 0
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.5:
				bottom = max(bottom, y)
				# chỉ giữ điểm biên để tính nhanh
				var edge := x == 0 or y == 0 or x == img.get_width() - 1 or y == img.get_height() - 1
				if not edge:
					edge = img.get_pixel(x - 1, y).a <= 0.5 or img.get_pixel(x + 1, y).a <= 0.5 \
						or img.get_pixel(x, y - 1).a <= 0.5 or img.get_pixel(x, y + 1).a <= 0.5
				if edge:
					pts.append((Vector2(x + 0.5, y + 0.5) - sz * 0.5) * rt.scale)
	# "ball" = điểm ở đế giày, khoảng 72% chiều dài đế tính từ gót
	var xmin := INF
	var xmax := -INF
	for x in img.get_width():
		for y in range(bottom - 2, bottom + 1):
			if img.get_pixel(x, y).a > 0.5:
				xmin = min(xmin, x)
				xmax = max(xmax, x)
	var ball := (Vector2(xmin + 0.72 * (xmax - xmin), bottom + 1.0) - sz * 0.5) * rt.scale
	return {"l1": shin.position.length(), "l2": foot.position.length(),
		"rt_pos": rt.position, "rt_rot": rt.rotation, "pts": pts, "ball": ball,
		"thigh0": thigh.rotation, "shin0": shin.rotation, "foot0": foot.rotation}


## Điểm trên sprite bàn chân, tính từ cổ chân, khi sprite xoay góc phi.
func _foot_offset(L: Dictionary, phi: float, local: Vector2) -> Vector2:
	var g_foot: float = phi - L.rt_rot
	return (L.rt_pos as Vector2).rotated(g_foot) + local.rotated(phi)


func _foot_lowest(L: Dictionary, phi: float) -> float:
	var m := -INF
	for q in L.pts:
		m = max(m, _foot_offset(L, phi, q).y)
	return m


## Cổ chân để bàn chân bám đất với mũi (ball) tại x = anchor_x.
func _plant_ankle(L: Dictionary, phi: float, anchor_x: float) -> Vector2:
	return Vector2(anchor_x - _foot_offset(L, phi, L.ball).x, -_foot_lowest(L, phi))


func _leg_key(side: String, k: Dictionary) -> Dictionary:
	var spec: Dictionary = k[side]
	var L: Dictionary = legs[side]
	var phi: float = spec.foot
	var ankle: Vector2
	if spec.has("plant"):
		ankle = _plant_ankle(L, phi, spec.plant)
	elif spec.has("rel"):
		ankle = (k.pelvis as Vector2) + (spec.rel as Vector2)
	elif spec.has("reach"):
		ankle = (k.pelvis as Vector2) + Vector2.from_angle(deg_to_rad(spec.reach)) * spec.ext * (L.l1 + L.l2)
	else:
		ankle = spec.ankle
	return {"ankle": ankle, "phi": phi, "plant": spec.get("plant", null)}


## Key có "hip_on": đặt hông để chân bám đất đã chỉ định duỗi theo đúng góc / độ duỗi.
func _resolve_hips() -> void:
	for k in KEYS:
		if not k.has("hip_on"):
			continue
		var h: Dictionary = k.hip_on
		var L: Dictionary = legs[h.leg]
		var spec: Dictionary = k[h.leg]
		var ankle := _plant_ankle(L, spec.foot, spec.plant)
		k.pelvis = ankle - Vector2.from_angle(deg_to_rad(h.reach)) * h.ext * (L.l1 + L.l2)
		print("f%d: hông đặt theo chân %s -> %s" % [k.f, h.leg, str(k.pelvis.round())])


## Đổi key {"orig": true} thành key thường: giữ đúng góc của pose gốc (FK), hạ/nâng hông cho chân chạm đất.
## Chân nào chạm đất ở pose gốc => "plant" tại đúng chỗ đó; các key sau ghi "plant": "orig" sẽ dùng chỗ này.
func _resolve_orig() -> void:
	var fk := {}
	var lowest := -INF
	for side in legs:
		var L: Dictionary = legs[side]
		var a: Array = ORIG[side]
		var g_thigh: float = pelvis_rot + a[0]
		var g_shin: float = g_thigh + a[1]
		var ankle: Vector2 = Vector2.from_angle(g_thigh) * L.l1 + Vector2.from_angle(g_shin) * L.l2
		var phi: float = wrapf(g_shin + a[2] + L.rt_rot, -PI, PI)
		var low: float = ankle.y + _foot_lowest(L, phi)
		fk[side] = {"ankle": ankle, "phi": phi, "low": low}
		lowest = max(lowest, low)
	var hip := Vector2(0, -lowest)
	var anchors := {}
	for k in KEYS:
		if not k.get("orig", false):
			continue
		k.pelvis = hip
		for c in ["torso", "head", "uaf", "faf", "sw", "uab", "fab"]:
			k[c] = ORIG[c]
		for side in fk:
			var d: Dictionary = fk[side]
			if d.low > lowest - 2.0:
				var ax: float = hip.x + d.ankle.x + _foot_offset(legs[side], d.phi, legs[side].ball).x
				anchors[side] = ax
				k[side] = {"plant": ax, "foot": d.phi}
			else:
				k[side] = {"ankle": hip + d.ankle, "foot": d.phi}
			print("pose gốc: chân %s %s, foot=%.2f" % [side, str(k[side]), d.phi])
	print("pose gốc: hông y = %.1f" % hip.y)
	for k in KEYS:
		for side in legs:
			if k.has(side) and typeof(k[side].get("plant")) == TYPE_STRING:
				if not anchors.has(side):
					push_error("chân %s không chạm đất ở pose gốc — không dùng được plant: orig" % side)
					k[side].plant = 0.0
				else:
					k[side].plant = anchors[side]


# --- nội suy Catmull-Rom (Hermite) theo thời gian không đều --------------------------------
func _spline(times: Array, vals: Array, t: float):
	var n := times.size()
	if t <= times[0]:
		return vals[0]
	if t >= times[n - 1]:
		return vals[n - 1]
	var i := 0
	while t > times[i + 1]:
		i += 1
	var t0: float = times[i]
	var t1: float = times[i + 1]
	var h := t1 - t0
	var m0 = (vals[i + 1] - vals[i - 1]) / (times[i + 1] - times[i - 1]) if i > 0 else vals[0] * 0.0
	var m1 = (vals[i + 2] - vals[i]) / (times[i + 2] - times[i]) if i + 2 < n else vals[0] * 0.0
	var s := (t - t0) / h
	var s2 := s * s
	var s3 := s2 * s
	return (2 * s3 - 3 * s2 + 1) * vals[i] + (s3 - 2 * s2 + s) * h * m0 \
		+ (-2 * s3 + 3 * s2) * vals[i + 1] + (s3 - s2) * h * m1


func _seg_index(times: Array, t: float) -> int:
	for i in times.size() - 1:
		if t >= times[i] and t <= times[i + 1]:
			return i
	return times.size() - 2


func _bake() -> Array:
	var times := []
	for k in KEYS:
		times.append(float(k.f))
	var chans := {}
	for c in ["pelvis", "torso", "head", "uaf", "faf", "sw", "uab", "fab"]:
		chans[c] = []
		for k in KEYS:
			chans[c].append(k[c])
	var legkeys := {}
	for side in legs:
		legkeys[side] = []
		for k in KEYS:
			legkeys[side].append(_leg_key(side, k))
		for c in ["ankle", "phi"]:
			chans[side + c] = []
			for lk in legkeys[side]:
				chans[side + c].append(lk[c])

	var frames := []
	var prev := {}
	var last: int = KEYS[-1].f
	for f in range(0, last + 1):
		var t := float(f)
		var fr := {"t": f / FPS}
		for c in ["torso", "head", "uaf", "faf", "sw", "uab", "fab"]:
			fr[c] = _spline(times, chans[c], t)
		var hip: Vector2 = _spline(times, chans.pelvis, t)
		fr.pelvis = hip
		var i := _seg_index(times, t)
		for side in legs:
			var L: Dictionary = legs[side]
			var phi: float = _spline(times, chans[side + "phi"], t)
			var ankle: Vector2 = _spline(times, chans[side + "ankle"], t)
			var a: Dictionary = legkeys[side][i]
			var b: Dictionary = legkeys[side][i + 1]
			if a.plant != null and b.plant != null and is_equal_approx(a.plant, b.plant):
				ankle = _plant_ankle(L, phi, a.plant)       # đang bám đất
			else:
				var low := ankle.y + _foot_lowest(L, phi)
				if low > 0.0:
					ankle.y -= low                           # không cho lún xuống đất
			var sol := _ik(L, hip, ankle, side, f)
			var g_foot: float = phi - L.rt_rot
			var thigh_l: float = sol.x - pelvis_rot
			var shin_l: float = sol.y - sol.x
			var foot_l: float = g_foot - sol.y
			var p0: Array = prev.get(side, [L.thigh0, L.shin0, L.foot0])
			thigh_l = _near(thigh_l, p0[0])
			shin_l = _near(shin_l, p0[1])
			foot_l = _near(foot_l, p0[2])
			prev[side] = [thigh_l, shin_l, foot_l]
			fr[side] = [thigh_l, shin_l, foot_l]
		frames.append(fr)
	return frames


## Trả về Vector2(góc_đùi_toàn_cục, góc_cẳng_toàn_cục); gối gập về phía trước (+x).
func _ik(L: Dictionary, hip: Vector2, ankle: Vector2, side: String, f: int) -> Vector2:
	var d := ankle - hip
	var dist := d.length()
	var l1: float = L.l1
	var l2: float = L.l2
	var maxd := l1 + l2 - 0.01
	if dist > maxd:
		push_warning("frame %d chân %s duỗi quá (%.0f > %.0f) — hạ pelvis xuống" % [f, side, dist, maxd])
		dist = maxd
	dist = max(dist, abs(l1 - l2) + 0.01)
	var th := d.angle()
	var a := acos(clamp((l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist), -1.0, 1.0))
	var g_thigh := th - a
	var knee := hip + Vector2.from_angle(g_thigh) * l1
	var g_shin := (hip + d.normalized() * dist - knee).angle()
	return Vector2(g_thigh, g_shin)


func _near(a: float, ref: float) -> float:
	return a + TAU * round((ref - a) / TAU)


func _make_anim(anim_name: String, frames: Array, f0: int, f1: int) -> Animation:
	var an := Animation.new()
	an.resource_name = anim_name
	an.length = max((f1 - f0) / FPS, 0.001)
	an.step = 1.0 / FPS
	an.loop_mode = Animation.LOOP_NONE
	var tr := an.add_track(Animation.TYPE_VALUE)
	an.track_set_path(tr, "Skeleton2D/Root/Pelvis:position")
	for f in range(f0, f1 + 1):
		an.track_insert_key(tr, (f - f0) / FPS, frames[f].pelvis)
	var rot_tracks := {}
	for c in BONE_PATHS:
		rot_tracks[BONE_PATHS[c]] = [c, -1]
	for side in LEG_PATHS:
		for j in 3:
			rot_tracks[LEG_PATHS[side][j]] = [side, j]
	for path in rot_tracks:
		var info: Array = rot_tracks[path]
		tr = an.add_track(Animation.TYPE_VALUE)
		an.track_set_path(tr, path + ":rotation")
		for f in range(f0, f1 + 1):
			var v = frames[f][info[0]]
			an.track_insert_key(tr, (f - f0) / FPS, v if info[1] < 0 else v[info[1]])
	# tóc: lưới đầu uốn theo lò xo
	tr = an.add_track(Animation.TYPE_VALUE)
	an.track_set_path(tr, "Parts/Head:polygon")
	for f in range(f0, f1 + 1):
		an.track_insert_key(tr, (f - f0) / FPS, _head_polygon(frames[f]))
	for i in an.get_track_count():
		an.track_set_interpolation_type(i, Animation.INTERPOLATION_LINEAR)
		an.value_track_set_update_mode(i, Animation.UPDATE_CONTINUOUS)
	return an


func _apply_pose(fr: Dictionary) -> void:
	(scene.get_node("Skeleton2D/Root/Pelvis") as Bone2D).position = fr.pelvis
	(scene.get_node("Parts/Head") as Polygon2D).polygon = _head_polygon(fr)
	for c in BONE_PATHS:
		(scene.get_node(BONE_PATHS[c]) as Bone2D).rotation = fr[c]
	for side in LEG_PATHS:
		for j in 3:
			(scene.get_node(LEG_PATHS[side][j]) as Bone2D).rotation = fr[side][j]
