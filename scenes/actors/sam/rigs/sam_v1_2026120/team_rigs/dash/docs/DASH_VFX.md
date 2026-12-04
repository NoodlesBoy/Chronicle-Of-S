# Dash của Sam: điểm gắn hiệu ứng

Logic game: Dash được đẩy bằng động cơ phản lực ở **bắp vế** và **gót chân** → 2 tia sáng xanh bắn ra sau, kèm dư ảnh.
Animation chỉ có phần thân. Tia, dư ảnh, hạt: team hiệu ứng làm.

Ảnh tham chiếu: `tools/sam_dash_preview.png` (chấm vàng = vòi chân gần, chấm cam = chân xa, vạch xanh = hướng phụt).

> **Cập nhật 01/12/2026 – dash "giữ tư thế chạy" + Run V4:** animation `dash` giờ do `tools/make_dash_anim.py` dựng
> (Python 3, không cần cài gì): `python tools/make_dash_anim.py` trong thư mục `Godot_Dash_Project`.
> - Dash = **một khung chạy giữ nguyên** (khung `run_v4` t ≈ 0.358: chân gần ra sau, gối chân xa đưa tới), hạ xuống cho giày chạm đất;
>   chân sau được xoay xuống ở hông (giữ nguyên độ gập gối như lúc chạy) để **cả hai giày cùng chạm đất**. Giữ suốt 0.25 s:
>   không hạ người, không nhấp nhô; chỉ tóc bay ra sau. Rig lướt về phía trước do game di chuyển.
> - Viewer có **hiệu ứng xem thử** (`viewer/dash_fx.gd`, phím E): tia phản lực từ 4 marker theo cường độ tia, dư ảnh, vệt tốc độ,
>   tia lửa dưới giày, mặt đất trôi. Chỉ để xem, hiệu ứng thật của game vẫn do team hiệu ứng làm (cùng marker / cùng cường độ).
> - Vào dash: game/viewer hòa 0.06 s từ khung chạy đang có (như cũ). Ra dash: **chạy tiếp `run_v4` từ lúc chân trước chạm đất**
>   (meta `run_after_dash_t` ≈ 0.487) và **hòa 0.1 s** (meta `dash_exit_blend`) – code game cần thêm blend này khi gọi lại Run.
> - Marker tia giữ chỗ cũ trên xương, hướng phụt (+X) chỉnh lại nằm ngang ra sau cho tư thế mới; cả hai tia gót giờ ở sát mặt đất. Mốc cường độ tia 0.06 / 0.18 / 0.25 không đổi.
> - Đã sửa: dash không lặp nữa (bản lưu cũ để loop nên không quay về chạy); giày trong rig trả về góc của Run V4 (bản cũ chỉnh thẳng trên sprite
>   nên giày bị nghiêng cả lúc chạy).
> - `tools/build_sam_dash_v4.gd` là bản dựng cũ (từ `run_v3`): **đừng chạy lại**, nếu lỡ chạy thì chạy lại `make_dash_anim.py`.
> - Bản trước khi sửa: `scenes/actors/sam/sam_dash_v4_rig.tscn.bak_before_dash_0112`. Xem nhanh: `docs/dash_old_vs_new.gif`.

> **Bản Run V4 (project riêng này):** rig `scenes/actors/sam/sam_dash_v4_rig.tscn`, chạy = `run_v3`. Marker cùng tên/cùng xương như bảng dưới,
> nhưng vòi đùi nằm ở **miếng dán cam** trên đùi và vòi gót ở **mép sau gót giày** (giày V4 không có quả cầu sáng). Dash vào/ra ở `run_v3` t = 0.35
> (meta `run_after_dash_t` trên root của rig). Phần dưới mô tả bản 1911 đang chạy trong game.

## Animation
- Rig: `scenes/actors/sam/sam_run_1911_rig.tscn`, animation `dash`, dài 0.25 s (= `dash_duration` trong `sam.gd`), dùng chung cho dash trên đất và trên không.
- Nhịp: 0.00 = dáng chạy (`run_refined` t = 0.375; vào Dash bằng blend 0.06 s từ khung chạy hiện tại) → 0.06 hạ thấp, sải chạy với **hai giày chạm đất** (chân gần ở sau, chân xa đặt trước) → giữ đến 0.18 → 0.25 về lại dáng chạy. Run nối tiếp từ t = 0.375.
- Dựng lại / chỉnh pose: `tools/build_sam_dash_anim.gd` (mảng `POSES`, `JET_DIR`). Thêm `-- --no-save` nếu chỉ muốn xem preview.

## Điểm gắn (Marker2D, con của xương chân, đi theo pose)
| Key `get_dash_jets()` | Node | Ghi chú |
|---|---|---|
| `thigh` | `thigh_F/JetThigh_F` | vòi bắp vế, chân gần, tia chính |
| `heel`  | `foot_F/JetHeel_F`   | quả cầu sáng ở gót giày, chân gần, tia chính |
| `thigh_far` | `thigh_B/JetThigh_B` | chân xa, phần lớn nằm sau thân |
| `heel_far`  | `foot_B/JetHeel_B`   | chân xa |

**Trục +X của marker = hướng phụt.** Trong khoảng 0.06–0.18 tia chân gần nằm ngang ra sau, tia gót đi sát mặt đất. Khi Sam quay trái, marker tự lật theo.

## API trong `scenes/actors/sam/sam_visuals.gd` (`player.visuals`)
- `signal dash_started(facing)`, `signal dash_ended`: bao trọn mỗi lần dash.
- `dash_jet_strength` (0..1): tăng dần 0→0.06 s, giữ 1 đến 0.18 s, giảm về 0 lúc 0.25 s. Dùng làm alpha / độ dài tia để tia không bị lệch lúc chân chưa duỗi.
- `get_dash_jets() -> Dictionary`: các marker ở bảng trên.
- `get_dash_body() -> Node2D`: node đang vẽ Sam (rig khi dash), dùng để chụp dư ảnh.

```gdscript
func _ready():
	player.visuals.dash_started.connect(_on_dash_started)
	player.visuals.dash_ended.connect(_on_dash_ended)

func _process(_dt):
	var jets = player.visuals.get_dash_jets()
	var s = player.visuals.dash_jet_strength
	for k in ["thigh", "heel"]:
		beam[k].global_transform = jets[k].global_transform   # tia vẽ dọc +X
		beam[k].modulate.a = s
```

Kiểm tra: `tests/dash_animation_test.gd` (hướng phụt khi quay phải/trái, tín hiệu, cường độ, Run nối tiếp sau dash).
