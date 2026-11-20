# Chỉnh 12 nhóm VFX trong Godot — bản 1611 v1.3

Mở đúng `1611 v1.3/Nine Sols Sam/project.godot`. Bộ này chạy bằng Godot 4.7.2 Compatibility; không cần plugin tạo video.

## Xem và chỉnh nhanh nhất

1. Dừng game bằng **F8**. Trong FileSystem, gõ `vfx_studio.tscn`, mở scene tại `res://scenes/vfx/vfx_studio.tscn`.
2. Chọn root **VFXStudio** ở tab **Local**. Inspector có hai resource **Combat Style** và **World Style**. Bấm vào resource để mở các nhóm thông số bên dưới.
3. Sửa số, **Ctrl+S**, rồi **F6** để chạy riêng studio. Phím **1–6** chọn nhát 1, nhát 2, nhát 3, gồng, chém trên không và phản đòn; **H** đổi trúng/hụt, **Space** phát lại. Dùng Playback Speed để xem chậm.
4. **F5** để xem trong game thật. Ở Hanoi_R01, hoàn thành hội thoại và nhặt vũ khí theo kịch bản PIC trước khi chém. Dash cần được mở khóa như cũ.

Studio dùng chính hai file resource của game. Sửa hai file mặc định bên dưới rồi lưu sẽ áp dụng cho game. Đừng tạo New Resource/Save As nếu chưa muốn tách thành preset riêng.

## File điều khiển chính

| Muốn chỉnh | Chọn file trong FileSystem |
|---|---|
| Động tác, bán nguyệt, nhịp, tia trúng, aura, điện và phản hồi | `res://assets/vfx/sam/hollow_knight_style.tres` |
| Hạt map, bụi, dư ảnh dash, quái bị hạ và thiết bị | `res://assets/vfx/world/polished_world.tres` |
| Một đèn hoặc đoạn điện cụ thể trong map | Chọn instance `CyberLED` / `CyberArc` trong scene map |

## 1–7: Chém và phản hồi trúng đòn

Trong `hollow_knight_style.tres`:

### Nhát 1: bán nguyệt mới lớn và liền nét

Mở **Clean First Strike** ở đầu Inspector. Nhát 1 dùng một mask dựng trực tiếp bằng shader: vẽ từ trên xuống rồi xóa dần theo cung, không chồng thêm bán nguyệt cũ. Các đòn còn lại dùng cùng nét sạch, với kích thước riêng trong **Clean Combo**. Không cần tạo video mới.

| Thuộc tính | Mặc định | Cách chỉnh |
|---|---|---|
| **Clean First Enabled** | On | Tắt để so với nhát 1 cũ. |
| **Clean Size X / Y** | 145 / 120 | X là độ vươn thực của nét, Y là chiều cao. Thử 160 / 130 nếu muốn lớn hơn; các số này khác hệ kích thước atlas của Crescent Size cũ. |
| **Clean Belly** | 0,32 | Độ dày phần bụng. Thử 0,27 cho thanh hơn hoặc 0,38 cho nặng hơn. |
| **Clean Offset X / Y** | 8 / −12 | Dịch bán nguyệt so với tay; Y âm nâng lên. |
| **Clean Glow / Clean Glow Width** | 0,18 / 4 | Độ sáng / độ lan của viền mềm. Thử 0,25 / 5; tăng vừa phải để giữ nét trắng rõ. |
| **Clean Draw End / Erase Start / Erase End** | 0,24 / 0,40 / 0,94 | Mốc vẽ xong / bắt đầu xóa / xóa xong trong vòng đời 0–1. Giữ thứ tự tăng dần. |

Nhịp tổng của nhát 1 vẫn dùng **Normal Sweep** và **Afterglow**. **Clean Draw End / Erase Start / Erase End** điều khiển nhịp vẽ/xóa của tất cả nét sạch. **Crescent Size / Brush Body / Draw End / Erase Start / Erase End** trong nhóm Crescent dành cho chế độ atlas dự phòng. Chỉ số sát thương, hitbox và nhịp combat của PIC được giữ nguyên.

Chỉnh ở **Local → Combat Style** hoặc mở file resource, **Ctrl+S**, chạy lại **F6**, chọn **1**. **F5** xem trong game. Video `first-slash-before-after.mp4` đặt cạnh tài liệu này cho phép so trước/sau ở cùng tỷ lệ, xem chậm 0,5x.

### Nhát 2, nhát 3, gồng, trên không và phản đòn

Mở **Clean Combo**. **Second Size** = 150×122; **Third Size** = 174×140; **Charged Size** = 208×144; **Counter Size** = 192×146; **Air Size** = 130×112. X là độ vươn, Y là chiều cao. Nhát 2 quét ngược nhát 1; nhát 3 và gồng có bụng dày hơn. **Heavy Belly** mặc định 0,34; **Heavy Glow** 0,25 cho nhát 3/gồng/phản đòn. Tắt **Clean Combo Enabled** để dùng lại atlas trước đó cho nhóm này.

Tia trúng vẫn chỉ sinh khi combat xác nhận trúng quái: nhát 1 một hướng, nhát 2 hai hướng, nhát 3 ba hướng. Điện chi tiết nay dựng bằng các nhánh mảnh trong shader; **Electric Gain** điều khiển độ sáng nhánh, **Spark Reach / Electric Max Size** giới hạn độ vươn. Aura nặng là quầng xanh mềm lệch nhẹ quanh điểm chạm. F6 studio bật/tắt **Show Hit** hoặc phím **H** để so chém hụt/trúng. Studio mô phỏng điểm chạm để xem visual; F5 dùng va chạm thật của game.

| Mục | Nhóm / thuộc tính | Tác dụng và mốc thử |
|---|---|---|
| 1. Động tác Sam | **Crescent → Pose Gain** | Độ nghiêng/dồn lực của động tác kiếm có sẵn. Mặc định 0,85; thử 0,65–1,0. Không đổi collider. |
| 2. Nét bán nguyệt | **Clean First Strike / Clean Combo / Crescent Tint** | Size chỉnh độ vươn/chiều cao; Clean Belly và Heavy Belly chỉnh bụng nét. Atlas cũ có Brush Body riêng khi tắt chế độ clean. |
| 3. Nhịp quét | **Normal/Heavy/Charged/Counter Sweep**, **Afterglow** | Thời gian quét và lưu sáng, tính bằng giây. Nhát thường mặc định 0,16; nhát 3 0,24; Afterglow 0,065. Vệt tự chờ đúng startup của combat trước khi bung ra. |
| 3. Vẽ/xóa theo cung | **Clean Draw End / Clean Erase Start / Clean Erase End** | Các mốc tương đối 0–1 trong vòng đời. Giữ thứ tự tăng dần; hiện tại 0,24 / 0,40 / 0,94. |
| 4. Tia va chạm | **Contact Rays**, **Normal Hit - Short Streaks** | Ray Lengths/Normal Ray Lengths là độ dài; Ray Thickness là độ dày. Tia chỉ ra khi trúng quái, đặt gần bề mặt hurtbox. Nhát 1/2/3 giữ đúng số tia. |
| 5. Aura nhát 3 | **Heavy Hit - Soft Aura → Aura Radius / Gain / Tint** | Radius mở rộng quầng; Gain tăng độ sáng. Mặc định 132 / 0,65. Quầng mờ lệch nhẹ, không có viền vòng tròn cứng. |
| 6. Chớp trắng | **Hit Feedback → Flash Gain / Flash Duration** | Chớp trắng đúng silhouette của quái. Mặc định 0,9 / 0,065 giây. |
| 6. Khựng / rung | **Hitstop Enabled / Normal Hitstop / Heavy Hitstop / Normal Shake / Heavy Shake** | Mặc định khựng 0,035 / 0,055 giây, rung 1,75 / 3,5. Có thể tắt Hitstop Enabled để so sánh cảm giác. |
| 7. Điện nhỏ | **Fine Electrical Sparks** | Spark Count/Reach là số/độ vươn tia mảnh; Electric Gain/Max Size điều khiển lớp điện chi tiết. Mặc định Reach 40, Gain 0,2, Max Size 76. |

Giảm chói nhát 3: hạ **Aura Gain** về 0,4–0,5 và **Ray Thickness** về 0,7–0,8; vẫn giữ Ray Lengths dài. Muốn đòn gọn hơn: giảm **Ray Lifetime** xuống 0,18 và Normal Lifetime xuống 0,13–0,15. Những số này là preset dành cho game của ta, không phải số đo nguyên bản Hollow Knight.

Các nút Shake ở đây điều khiển rung **khi trúng đòn**. Rung riêng từ chiêu gồng/phản đòn hoặc boss của PIC vẫn thuộc hiệu ứng chiêu đó.

## 8–12: Di chuyển, quái và thế giới

Trong `polished_world.tres`:

| Mục | Nhóm / thuộc tính | Cách chỉnh |
|---|---|---|
| 8. Bụi chân | **Feet and Dash → Dust Gain / Dust Tint** | Mặc định 0,9. Nhảy tạo bụi nhỏ; đáp mạnh tạo bụi lớn hơn. Thử 0,6 nếu bụi che chân; 1,1 nếu muốn rõ hơn. Dust Tint chỉnh màu và alpha của màn bụi thấp. |
| 9. Dư ảnh dash | **Dash Ghosts / Ghost Opacity / Ghost Lifetime / Ghost Interval** | Bật/tắt, độ đậm, thời gian tồn tại và khoảng cách thời gian giữa các bóng. Pool mặc định 7 bóng (Ghost Count, giới hạn 10); mặc định 0,18 / 0,28 giây / 0,035 giây. |
| 10. Quái bị hạ | **Cyborg Shutdown → Death Enabled / Death Gain / Metal Fragments** | Lõi tắt, điện dư và vài mảnh kim loại; không có lửa/giọt cam. Mặc định Gain 0,85, 5 mảnh. |
| 11. Tương tác | **Equipment → Checkpoint Gain / Skill Gain** | Độ rõ hạt vàng đi lên ở checkpoint và nét năng lượng tụ vào lõi trạm kỹ năng. Giữ khói và luồng câu hỏi của PIC. |
| 12. Hạt gần/xa | **Ambient Depth → Near Motes / Far Motes / Ambient Opacity / Ambient Area / Mote Scale / Mote Drift** | Mặc định 12 / 16 / 0,65. Lớp xa nhỏ và mờ hơn. Điểm sinh được lọc khỏi nền đặc/tường; hạt cũ trôi trong tọa độ thế giới. Mote Scale X/Y là min/max kích thước lớp gần (0,13/0,25), Mote Drift là min/max tốc độ (3/8). |
| 12. Đèn thiết bị | **Equipment LEDs / LED Gain** | Bật đèn nhẹ ở checkpoint/trạm kỹ năng. Mặc định Gain 0,3. Tắt Equipment LEDs nếu muốn giảm tải ánh sáng. |

Vệt tốc độ dash hiện dùng glint thuôn dài. Nếu cần chỉnh sâu loại hạt, vẫn có các preset trong `particle_factory.gd`; những chỉnh sửa thường ngày ở bảng trên không cần sửa script.

## Đặt thêm LED và điện môi trường

1. Mở scene map ở tab **2D**.
2. Kéo `res://scenes/vfx/environment/cyber_led.tscn` từ FileSystem vào vị trí trên máy, mép sàn hoặc tường. Dùng Rotation để xoay dọc.
3. Chọn đèn, Inspector chỉnh **Length**, **Thickness**, **Tint**, **Intensity**, **Halo Width**. Bật **Surface Light** để hắt sáng lên bề mặt gần đó. Thử Intensity 0,2–0,45.
4. Kéo `res://scenes/vfx/environment/cyber_arc.tscn` vào đầu dây điện. **Endpoint X/Y** là vị trí đầu kia so với root. **Flash Period** là chu kỳ nháy, tính bằng giây; thử 2–4 giây. Intensity 0,4–0,7 cho điện nhỏ.
5. Hai scene xem được ngay trong editor. **Ctrl+S** lưu map, **F6** xem phòng. Bộ nâng cấp tự đặt đèn/điện nhỏ tại các thiết bị có sẵn; các vị trí trang trí khác do ngươi kéo vào map theo bố cục của PIC.

Đèn tự tạo ở checkpoint/trạm điều khiển chung bằng **World Style**. Đèn tự kéo vào map là node **Local**, có thông số riêng để chỉnh màu và hướng từng chỗ.

## Local và Remote

**Local/resource đã lưu** là nơi chỉnh để giữ lâu dài. **Remote** để thử nhanh khi game chạy; thay đổi ở đó mất sau khi dừng.

- Trong game: Scene → **Remote → Game → ParticlePrototype** xem Style/bật tắt bụi, ambient.
- **Game → Actors → Sam → AmbientMotes / AmbientMotesFar / DashTrail** xem emitter thật.
- Chọn emitter → **Process Material → Display → Scale** để xem kích thước hạt. Các Process Material có cache dùng chung; muốn lưu thay đổi chung, sửa resource/preset đã chỉ ở trên rồi chạy lại.

## Mốc nhẹ cho máy yếu

Đặt Near Motes = 8, Far Motes = 10, tắt Equipment LEDs, Ghost Opacity = 0,12 hoặc tắt Dash Ghosts. Giữ tia chém sắc và aura thấp sẽ giúp hình rõ hơn mà không tăng số particle.

## Đã kiểm tra

Main/MetSys và quái thật của PIC; chém 1/2/3, gồng chém, nhảy/dash, chuyển phòng, P1–P5; pause/khôi phục time scale; quái queue_free khi đang chớp; dọn pool/dư ảnh/death cue; hủy trạm đang chờ hỏi; scene LED/điện/studio. Có clip và ảnh render bằng Compatibility thực tế. Damage, collider, cooldown, di chuyển, câu hỏi và map PIC giữ nguyên; chỉ đồng bộ thời điểm hiển thị theo startup và tinh chỉnh phản hồi hình ảnh.

## Bản hoàn thiện các VFX còn lại

- **World Style → Feet and Dash → Dash Gain**: độ sáng tia tốc độ, mặc định 0,62; vệt ngắn và ít hạt hơn, dư ảnh tan nhanh ở cuối.
- **World Style → Equipment → Smoke Gain / Smoke Tint**: độ đậm và màu khói trạm kỹ năng. Mặc định 0,85 và xanh xám alpha 0,23; thử Gain 1,0–1,2 nếu map sáng khó thấy. Khói vẫn theo tương tác mở câu hỏi của PIC.
- Checkpoint có hạt vàng đi lên với độ cao khác nhau; trạm kỹ năng có sợi cyan tụ vào lõi; quái bị hạ ra vài mảnh kim loại thuôn và điện nhỏ. Chỉnh các Gain trong Equipment / Cyborg Shutdown.
- **CyberLED / CyberArc → Thickness / Halo Width / Intensity**: LED có viền mềm, điện môi trường lõi mảnh với nhánh ngắn, nháy theo Flash Period. Default Thickness mới 1,1; giá trị đã ghi riêng trong map vẫn ưu tiên.
- Clip `remaining-vfx-preview.mp4` và ảnh `VFX-clean-overview.png` cùng thư mục cho thấy bản này ở engine thật. Clip first-slash-before-after cũ chỉ so riêng nhát 1.

Sau khi chỉnh resource ở Local, **Ctrl+S → chạy lại F6/F5**. Kích thước nét VFX thay đổi hình nhìn thấy; hitbox và sát thương vẫn do combat của PIC điều khiển.

## Cửa, dash dài, boss và câu hỏi

Xem `VFX-cua-dash-boss-tracnghiem.vi.md`. Cảnh F6 mới: `res://scenes/vfx/interaction_showcase.tscn`; có World Style và phím 1–5 để thử các phản hồi. Bản này bổ sung các tương tác gọn; các giá trị nét/độ lóe của đòn chém vẫn ở Combat Style để chỉnh riêng.
