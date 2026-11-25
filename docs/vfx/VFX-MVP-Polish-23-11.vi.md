# VFX MVP — chỉnh hình ảnh ngày 23/11/2026

Nhánh: `feature/vfx-mvp-polish`, bắt đầu từ main đã ghép PR #1 (`e3cb701`). Bản này tiếp tục năm nhóm nhảy, bụi chạy/tiếp đất, laser, nhặt đồ và trắc nghiệm. Ultimate VFX vẫn chờ.

## Thay đổi nhìn thấy

| Nhóm | Bản chỉnh |
| --- | --- |
| Nhảy | Hai nét cọ mở, đầu/đuôi vuốt nhọn, hiện rồi xóa theo cung. Nhảy đôi có hai cung riêng dưới chân; không có đĩa sáng kín che Sam. Nét cọ dựng ở tọa độ cục bộ để không lỗi khi đi xa trên map lớn. |
| Bụi | Mảng bụi thấp, mép bất quy tắc và tan thành sợi nhỏ; bụi chạy rõ hơn nhẹ. Chỉnh Dust Tint cập nhật cả hai phía của cụm bụi ngay ở lần phát tiếp theo. |
| Laser | Lõi trắng–cyan và viền hẹp, bỏ vòng tròn/dải màu xoắn quanh thân. Cảnh báo có vạch nạp ngắn di chuyển; điện ở đầu tia dùng đường cong nhỏ vuốt mảnh. Hộp phát, va chạm và nhịp nguy hiểm của PIC giữ nguyên. |
| Nhặt đồ | Ba mảnh nhỏ tách tại nguồn; bảy vệt sáng bay về và đến lần lượt. Đuôi mỗi vệt giới hạn 20 px nhân Pickup Size, không kéo thành dải dài ngang màn hình. |
| Trắc nghiệm | Đáp án đang chọn có gạch sáng ngắn; dấu đúng/sai được vẽ nhanh theo nét rồi giữ trạng thái. Không rung bảng, không che chữ, không bắt thêm input. |

Chém giữ nguyên; bóng dash vẫn có Lifetime 0.32 s đã ghép trước đó. Không sửa map, thêm props, thay phần thưởng, camera, âm thanh hay tăng điện/hơi nước môi trường.

## Chỉnh và lưu trong Godot

1. Mở đúng dự án `V1.5/Nine Sols Sam/project.godot` trên nhánh này.
2. Trong FileSystem chọn `res://assets/vfx/world/polished_world.tres`.
3. Chỉnh trong Inspector ở Local, Ctrl+S rồi chạy lại F5. Remote chỉ là thử tạm khi game đang chạy.
4. Chỉnh một giá trị mỗi lần. Nếu bị lố, giảm Gain trước khi giảm cỡ.

| Nhóm Inspector | Thuộc tính | Giá trị của bản này | Khoảng thử nhẹ |
| --- | --- | --- | --- |
| Jump and Run Dust | Jump Gain / Air Jump Gain | 0.60 / 0.65 | 0.45–0.70 |
| Jump and Run Dust | Jump Size | 1.05 | 0.95–1.15 |
| Jump and Run Dust | Jump Stroke Width | 1.15 | 1.00–1.25; chỉ đổi độ dày nét |
| Jump and Run Dust | Run Dust Gain | 0.78 | 0.60–0.85 |
| Jump and Run Dust | Run Dust Distance | 72 px | 80–100 để thưa hơn |
| Feet and Dash | Dust Gain / Dust Tint | 0.90 / alpha 0.34 | Gain 0.75–1.00; alpha 0.24–0.38 |
| Feet and Dash | Dust Size | 1.00 | 0.80–1.25; dùng chung bụi chạy và bụi bật nhảy/tiếp đất |
| Laser Beam | Laser Beam Gain | 0.85 | 0.65–0.95; có mức sàn để vẫn nhìn thấy laser đang nguy hiểm |
| Laser Beam | Laser Beam Width | 1.00 | 0.85–1.05; chỉ đổi nét vẽ, không đổi hitbox |
| Map Response | Laser Warning Gain | 0.72 | 0.60–0.80 |
| Laser Contact | Laser Contact Gain | 0.65 | 0.45–0.70 |
| Pickup Receipt | Gain / Size / Duration | 0.65 / 1.00 / 0.80 s | Gain 0.50–0.75; Size 0.85–1.15 |
| Pickup Receipt | Pickup Arc Height | 32 px | 20–40; thấp hơn thì đường bay gọn hơn |
| Quiz Feedback | Quiz Gain / Feedback Duration | 0.60 / 0.45 s | Gain 0.50–0.75; Duration 0.30–0.50 s |

Không chỉnh tốc độ dash/nhảy, timer laser hoặc phần thưởng để thay hình ảnh.

## Chỗ xem

- R01: chạy, dừng, bật nhảy, nhảy đôi sau khi mở kỹ năng và tiếp đất.
- R02: laser ngắt quãng cạnh hành lang checkpoint, xem cả lúc báo trước và lúc sáng thật.
- Đà Nẵng R07: mảnh S3; R02 phòng ẩn: chip ký ức. Hiệu ứng nhận đồ chờ đóng bảng thông báo rồi mới tiếp tục.
- Bảng mở khóa kỹ năng: thử chọn bằng chuột/phím, đáp án sai rồi đáp án đúng, đóng bảng và trở về game.

## Kiểm tra

- 32/32 kiểm tra đạt trên nguồn cuối, gồm kiểm tra cũ và các tình huống hồi quy mở rộng.
- Bản quay native trước/sau và bản xuất xem thử đều hoàn thành 1290 frame, không có kiểm tra tình huống thất bại. Renderer Compatibility/OpenGL; mô phỏng 60 Hz, clip năm nhóm VFX 1280×720, 30 fps, dài 16 giây. Clip xem hình ảnh không kèm âm; asset âm thanh game giữ nguyên.
- Kiểm tra hồi quy đã tái hiện lỗi trước khi sửa: màu/độ đậm của hai phía bụi; mảnh nhặt đồ đến cùng lúc; gạch đáp án khi focus sang nút Đóng; cảnh báo laser cực ngắn; vật liệu bị dùng chung khi tạo lại một slot bụi.
- Quiz: gạch chọn chỉ nằm ở đáp án đang thực sự có focus và còn bật; dấu kết quả vẫn giữ độc lập. Laser ngắn: các nét nằm trong kích thước tia, không dồn nhiều vạch vào một điểm.
- Nét nhảy được tạo bằng offset cục bộ từ đầu, không cộng tọa độ thế giới lớn rồi trừ lại. Dọn pool/respawn/đổi phòng vẫn qua các kiểm tra đang có.

Có lượt rà mã độc lập; các điểm cần sửa đã có kiểm tra tái hiện và xác minh lại. Dữ liệu chơi thử tách riêng; không thay bản lưu người chơi. Thay đổi đang để trên nhánh riêng, chưa commit/push/merge để người dùng xem trước.

## Tinh chỉnh tiếp — bản xem v2

- Bụi được đối chiếu riêng trên nền tối và sáng. Tăng cỡ mảng bụi nhỏ, bớt xóa quá sớm và có mép trên sáng hơn/phía dưới đậm hơn. Giữ nguyên số bộ phát, quãng đường giữa hai cụm và thời gian sống ngắn.
- Thêm **Dust Size**: chỉnh cỡ độc lập với lực tiếp đất; lần phát tiếp theo cập nhật cả bụi chạy và hai phía bụi nhảy/tiếp đất. Thêm **Jump Stroke Width** để tăng độ rõ của nét nhảy mà không tăng diện tích cung.
- Nhặt đồ bay theo cung thấp hơn, bắt đầu và kết thúc mềm. Một viền mảnh giúp đọc được vệt trên nền Đà Nẵng sáng. **Pickup Arc Height** chỉnh độ cao cung; vẫn giữ bảy mảnh đến lần lượt, đuôi bị giới hạn và chỉ phát khi nhận đồ thật.
- Hình đầu mảnh sáng bỏ qua chuyển động nhỏ hơn 0.01 px để không tạo hình bị trùng điểm. Kiểm tra trực tiếp đầu/tail trùng nhau, chuyển động dưới pixel, chuyển động nhìn thấy và một lượt vẽ ở thời điểm sát lúc bắt đầu.

Nguồn v2 đã qua 32/32 kiểm tra và quay native 1290 frame với 0 tình huống thất bại. Clip v2 vẫn dài 16 giây, 1280×720, 30 fps. Nhánh và trạng thái chưa commit/push/merge giữ nguyên; clip trước được giữ lại để so sánh.
