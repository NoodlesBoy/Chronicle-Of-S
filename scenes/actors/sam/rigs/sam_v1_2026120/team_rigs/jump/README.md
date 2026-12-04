# Jump_20261130 — Sam nhảy

## ⭐ Bản mới (01/12/2026): nhảy trên rig Chạy v4
**Mở project và chạy (F5)** = `jump_viewer_v4.tscn`: Sam chạy `run_v4` rồi tự nhảy định kỳ.
- Rig: `sam_jump_v4.tscn` = **đúng rig Chạy v4** (cùng xương, cùng hình, cùng tỉ lệ với chạy và dash), có các animation:
  `run_v4` (vòng chạy), `run_to_jump` (trọn cú nhảy, 1,272 s), và cắt sẵn `jump_start` / `jump_air` / `jump_land`.
- Nhảy **bắt đầu đúng khung chạy** `run_v4` t = 0 (meta `jump_from_run_t`) và **chạy tiếp đúng khung** t = 0,1725
  (meta `run_after_jump_t`) → không giật pose, không đổi kích thước khi chuyển chạy ↔ nhảy. Bật ở 0,252 s, chạm đất 0,872 s.
- Diễn biến giữ như bản cũ: chân trước đặt xuống lấy đà (hông hạ) → bật mạnh → bay: hai gối co lên ở đỉnh →
  chân sau duỗi đón đất → tiếp đất khuỵu sâu có trọng lượng → chạy tiếp. Hai tay vung lên khi nhảy, kiếm luôn kéo ra sau.
- Đường bay là **parabol thật** (trọng lực không đổi ~4700 px/s², đỉnh cao ~220 px); tốc độ rời đất = tốc độ lúc đạp → không khựng.
- Chân trụ ghim đất bằng IK và lùi đúng 1760 px/s như `run_v4` (animation tại chỗ, game lo di chuyển ngang).
  Không frame nào giày hay kiếm xuống dưới mặt đất. Tóc và kiếm có quán tính (lò xo theo gia tốc hông).
- Phím viewer: J/↑ nhảy đúng nhịp, N nhảy ngay (hòa 0,08 s), A tự nhảy, 1–4 xem từng clip, 0 chạy, Space dừng, ←/→ từng frame, S chậm.
- **Trong game:** chạy `run_to_jump` từ khung chạy `jump_from_run_t` (hoặc hòa ~0,08 s từ khung đang có),
  hết clip thì `run_v4` seek `run_after_jump_t`. Muốn tách theo trạng thái: `jump_start` → `jump_air` → `jump_land`.
- Chỉnh: sửa hằng số đầu file `tools/make_jump_anim.py` (thời gian bay `AIRTIME`, lực bật `V0`, độ khuỵu `DIP`/`CROUCH`,
  tư thế co chân `TUCK`, vung tay `ARM_UP`, lò xo `SPRINGS`…) rồi chạy `python tools/make_jump_anim.py` (Python 3, không cần cài gì).
- Rig nguồn: `assets/run_v4/sam_run_v4.tscn` + hình `assets/run_v4/art/` (chép từ Running/V4-2711/Godot_Run_V4).
  Khi `run_v4` bên project Chạy thay đổi: chép lại file đó (đổi đường dẫn `res://art/` → `res://assets/run_v4/art/`) rồi chạy lại tool.

**Vì sao làm lại trên rig Chạy v4:** rig nhảy cũ (`sam_jump.tscn`) dựng riêng nên lệch tỉ lệ so với chạy/dash: to hơn 39%,
đầu nhỏ hơn (so với thân), giày nhỏ hơn 20%, bắp tay sau nhỏ hơn 14%, hai ống chân gán ngược; ngoài ra lúc bật bị khựng
(tốc độ đi lên tụt từ 3460 xuống 1370 px/s trong 1 frame) và trọng lực trên không không đều.

---
## Bản cũ (giữ để so sánh) — `sam_jump.tscn`
Mở scene `sam_jump.tscn` rồi F6. Phím:
- `Space` dừng/chạy tiếp, `R` phát lại, `←/→` lùi/tiến 1 frame khi đang dừng
- `1` run_to_jump · `2` jump_start · `3` jump_air · `4` jump_land · `0` old_run_to_jump (bản cũ để so sánh)

## Animation (24 fps, không lặp)
| Clip | Frame | Nội dung |
|---|---|---|
| `run_to_jump` | 0–31 (1,292s) | trọn cú nhảy, frame cuối = pose gốc (nối liền lại frame đầu / chu kỳ chạy) |
| `jump_start` | 0–8 | **pose gốc** (f0) → chân trước bước xuống (f3) → **lấy đà**: hạ hông sâu, gập thân, giữ nén 1 frame (f5–f6) → **bật** bùng trong 2 frame: chân trụ duỗi thẳng, kiễng mũi, thân bật thẳng lên (f8) |
| `jump_air` | 8–23 | **bay lên**: một gối (B) co nâng cao ra trước, chân trụ (F) duỗi thẳng ra sau (f12) → **đỉnh**: hai chân cùng co lên về một hướng, gối ra trước, bàn chân thu về dưới (f16) → chân B duỗi xuống đón đất, chân F co theo ngay sau (f20) → chân B chạm đất (f23). Thân luôn nghiêng nhẹ về trước; khuỷu tay kiếm co nhẹ (cổ tay bù góc để kiếm vẫn gần nằm ngang); kiếm dao động theo quán tính |
| `jump_land` | 23–31 | chân B chạm trước (f23), **chân F chạm sau 2 frame, cách ~90px** (f25); **va chạm có trọng lượng**: hông sụp sâu, thân gập, đầu cúi, kiếm giật xuống, giữ thấp 1 frame (f25–f26) → **phục hồi nhanh** (f28): chân F đưa lên co gối, chân B lùi về sau kiễng mũi → **về đúng pose gốc** (f31) |
| `old_run_to_jump` | — | clip cũ (vì Root đã hạ về y=0 nên clip cũ hiển thị cao hơn 64px) |

Mặt đất là y = 0 (GroundLine). Animation tại chỗ: pelvis chỉ dịch ngang nhẹ (0→50px), game tự lo di chuyển.

## Sửa tư thế
Không sửa key bằng tay trong scene — sửa bảng `KEYS` trong `tools/build_jump.gd` rồi build lại:

```
"C:\Program Files\Godot\Godot.exe" --headless --path . --script res://tools/build_jump.gd
```

- `ORIG`: góc các xương của pose gốc. Key `{"f": 0, "orig": true}` dùng nguyên các góc này, tool chỉ tự đặt độ cao hông cho chân chạm đất.
- Chân trên không có thể khai báo `{"reach": độ, "ext": 0..1, "foot": góc}` (90° = thẳng xuống, ext 0.97 ≈ duỗi thẳng).
- `pelvis`: vị trí hông (thế giới). `torso/head/uaf/faf/sw/uab/fab`: góc xoay local (radian) của thân, đầu, tay kiếm, tay sau.
- Chân `F`/`B`: `{"plant": x, "foot": góc}` = bàn chân bám đất (mũi giày giữ ở x, đáy giày đúng y=0);
  `{"ankle": Vector2, "foot": góc}` = cổ chân ở trên không. `foot` = 0 là giày phẳng, dương = mũi chúi xuống.
- Chân dùng IK 2 xương, gối luôn gập về phía trước. Tool bake từng frame nên không có frame nào chân lún/trượt;
  nếu hông quá cao so với chân, tool in cảnh báo "duỗi quá".

### Chuyển động thứ cấp (tóc, tay kiếm)
Sau khi bake, tool chạy lò xo tắt dần (bảng `SPRINGS`) kích bởi gia tốc dọc của hông và gia tốc xoay của đầu:
- `hair` / `ahoge`: `Parts/Head` là **Polygon2D dạng lưới** (thay cho Sprite2D) — tóc sau (vùng trái ảnh head.png,
  xoay quanh `HAIR_PIVOT`) và cọng tóc trên đỉnh (`AHOGE_PIVOT`) được uốn theo góc lò xo; mặt và tai nghe không bị uốn.
  Lúc bật tóc rủ xuống, lúc bay tóc bồng lên, lúc tiếp đất tóc quất xuống rồi nảy lại.
- `faf` / `sw`: cộng thêm độ trễ quán tính cho khuỷu tay và cổ tay cầm kiếm → tay bớt cứng.
- Mỗi dòng: `[omega độ cứng, zeta giảm chấn, gain gia tốc dọc, gain xoay đầu]`. Tăng gain = lắc mạnh hơn,
  giảm zeta = nảy nhiều hơn. 4 frame cuối được kéo về 0 để frame cuối khớp pose gốc.

Kiểm tra bằng hình (cần GPU, không dùng --headless):
```
"C:\Program Files\Godot\Godot.exe" --path . --disable-vsync --script res://tools/render_frames.gd -- anim=run_to_jump
```
Ảnh ra `renders/<anim>/`, console in toạ độ đáy giày từng frame (y > 0 nghĩa là lún).

## Sao lưu
`backup_truoc_khi_sua/` — scene + script trước khi sửa (30/11/2026).
