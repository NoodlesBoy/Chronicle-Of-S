# VFX MVP — 7 hiệu ứng đang làm, 20/11/2026

Dự án: `V1.5/Nine Sols Sam/project.godot`. Sếp chốt tám mục; Ultimate được người dùng cho chờ, chưa làm. Bản này hoàn thiện phần lõi của bảy mục còn lại. Không coi phần Ultimate là DONE.

## DONE được kiểm tra như thế nào

| Hiệu ứng | Điều kiện đã kiểm tra | Chỗ thử trong game |
| --- | --- | --- |
| Chém | Vệt theo thời điểm/hướng chém; hụt và bị từ chối sát thương không có lóe trúng. Combo có phản hồi tiếp xúc; hồi sinh/đổi phòng xóa lóe cũ và trả đúng vật liệu, tốc độ game. | R01, chém vào khoảng trống rồi chém quái. |
| Dash | Chỉ phát khi dash được chấp nhận; bóng kéo theo Sam và tự tan. Hồi sinh/đổi phòng không để bóng cũ. | Sau khi mở kỹ năng Dash, Shift khi đang di chuyển. |
| Nhảy | Có dấu nhấc chân; nhảy đôi có hai nét cong riêng. Bấm nhảy thêm khi đã hết lượt không phát giả. Hiệu ứng tự kết thúc và dừng đúng khi pause. | R01, nhảy một lần, nhảy đôi khi đã mở kỹ năng. |
| Laser | Cảnh báo trước đúng nhịp laser thật; đầu tia gọn; hình cảnh báo và trạng thái nguy hiểm dùng cùng bộ đếm. Không đổi vùng va chạm hay thời lượng. | R02, laser ngắt quãng cạnh checkpoint hành lang. |
| Nhặt đồ | Chỉ phát sau nhận thật, thưởng đúng một lần; chờ đóng bảng thông báo rồi mới bay về Sam. Đồ đã nhận không phát lại khi dựng lại phòng. | V1.5: mảnh S3 ở Đà Nẵng R07; chip ký ức ở phòng ẩn R02. |
| Trắc nghiệm | Hover chuột, khung chọn và xác nhận bàn phím cùng một đáp án. Sai/đúng có màu và dấu riêng, giữ rõ đến lượt trả lời tiếp hoặc đóng. Sai được thử lại, đúng thưởng một lần; đóng trả game về bình thường. | Bảng mở khóa kỹ năng, thử cả chuột và phím. |
| Bụi chạy/nhảy | Bật nhảy để bụi lại đúng điểm rời sàn; nhảy đôi không có bụi đất giữa không trung. Bụi chạy theo quãng đường thực trên đất; đứng yên/dash/trên không không phát bụi chạy. Tiếp đất phản hồi theo tốc độ rơi. | Chạy, dừng, bật nhảy và tiếp đất ở R01. |

Các dấu hiệu hữu hạn dùng pool giới hạn, xóa khi hồi sinh/đổi phòng; âm ngắn cũ dừng cả khi tải lại chính phòng đang đứng. Giữ nhạc khu hiện tại. Không sửa map, vật thể, va chạm, sát thương, nhịp đòn, phần thưởng và âm thanh gốc. Giữ mức điện/hơi nước đã giảm trước đó.

## Chỉnh và lưu trong Godot

1. Mở đúng `V1.5/Nine Sols Sam/project.godot`.
2. Trong FileSystem tìm file `.tres` bên dưới, bấm vào để hiện Inspector. Đây là chỉnh Local, lưu được bằng Ctrl+S.
3. Chỉnh từng thông số một, Ctrl+S rồi chạy lại F5. Chỉnh trên Remote chỉ phục vụ thử tạm trong lượt chạy đó.

### Nhảy, dash, bụi, laser, nhặt đồ và trắc nghiệm

Mở `res://assets/vfx/world/polished_world.tres`:

| Nhóm trong Inspector | Thuộc tính / mặc định | Cách chỉnh |
| --- | --- | --- |
| Jump and Run Dust | Jump Gain 0.60 / Air Jump Gain 0.65 | Độ rõ của dấu nhảy đất / nhảy đôi; 0 để tắt riêng. |
| Jump and Run Dust | Jump Size 1.0 | Cỡ nét nhảy, thử 0.9–1.15. |
| Jump and Run Dust | Run Dust Enabled / Gain 0.55 | Bật/tắt, độ đậm bụi chạy. |
| Jump and Run Dust | Run Dust Distance 72 px | Quãng đường giữa hai cụm bụi: nhỏ hơn thì dày hơn. |
| Feet and Dash | Dust Gain 0.9 / Dust Tint | Bụi bật nhảy và tiếp đất; Tint alpha quyết định độ đậm chung của bụi. |
| Feet and Dash | Dash Gain 0.62 / Ghost Opacity 0.18 | Độ rõ vệt hạt / bóng dash. |
| Feet and Dash | Ghost Count 7 / Lifetime 0.28 s / Interval 0.035 s | Số bóng / thời gian tan / khoảng cách phát bóng theo thời gian. Không thay tốc độ dash. |
| Ground Response | Landing Gain 0.8 | Cường độ phản hồi tiếp đất. |
| Map Response | Laser Warning Gain 0.65 | Độ rõ cảnh báo, không chỉnh nhịp nguy hiểm. |
| Laser Contact | Laser Contact Gain 0.65 | Độ rõ sợi sáng tại đầu tiếp xúc. |
| Pickup Receipt | Gain 0.65 / Size 1.0 / Duration 0.8 s | Độ rõ, cỡ và thời gian mảnh sáng nhận đồ. |
| Quiz Feedback | Quiz Gain 0.6 / Feedback Duration 0.45 s | Độ rõ / thời gian nhấn sáng ban đầu; dấu đúng/sai vẫn giữ sau nhịp nhấn. |

Node sinh lúc chạy: Remote → root → main → ParticlePrototype; dấu nhảy nằm ở Actors → Sam → JumpFeedback, vệt hạt/bóng dash dưới Sam và ParticlePrototype. Dùng ô tìm node vì tên root có thể khác. Bụi chạy tái sử dụng ba bộ phát nhỏ. Local không có các node được tạo lúc chạy; muốn lưu lâu dài hãy chỉnh file `.tres`.

### Chém

Mở `res://assets/vfx/sam/hollow_knight_style.tres`:

- Clean Size 145×120, Second Size 150×122, Third Size 174×140: cỡ nhát 1/2/3. Đây là cỡ đang có của PIC, bản này giữ nguyên.
- Clean Glow 0.18, Heavy Glow 0.25, Afterglow 0.065: độ sáng và đuôi tan; tăng nhẹ từng bước để giữ rõ Sam/quái.
- Ray Thickness 0.90, Ray Lifetime 0.22, Ray Glow 0.85: độ dày, thời gian, glow của vệt trúng.
- Aura Gain 0.65, Aura Radius 132: aura đòn mạnh; giảm Gain trước nếu thấy che quái. Bản này giữ giá trị hiện có.
- Electric Gain 0.20, Spark Reach 40: điện nhỏ khi trúng.

Không cần làm video mới cho các phần lõi này. Không thay trường sát thương, hitbox, thời gian attack/dash hoặc timer laser để chỉnh hình ảnh.

## Bằng chứng và giới hạn

Ba bài thử mới tái hiện lỗi rồi xác minh sửa: vòng đời chém/âm thanh; chọn đáp án và dấu kết quả; nhảy thật, bụi sàn, chạy/đứng yên, pause, hồi sinh. Tổng cộng 32 bài thử, gồm kiểm tra sáu phòng Đà Nẵng, tương thích V1.5 và các bài cũ về map, laser, nhặt đồ, audio và combo. Có video native trong game với bảy phần, dùng âm thanh thực của engine. Scene thử quái/camera và chữ đánh số chỉ có trong công cụ quay, không thêm vào game.

Đây là xác nhận vận hành và bản xem thử để duyệt visual. Cảm giác chơi/độ rõ trên các màn hình khác nhau vẫn cần PIC hoặc sếp chơi thử. Chưa làm Ultimate; không thêm boss/door/checkpoint mới, không thêm trang trí map và không tạo ZIP trong lượt này.


## Ghép vào V1.5

Đã đối chiếu với chính V1.5 trước khi ghép, giữ nguyên toàn bộ scene map và asset của PIC. Không đưa lại boss Red Centaur đã bị bỏ, không phục hồi wall-climb cũ, không đổi máu/sát thương mới của Scrap Mite, camera cảnh phim, chế độ chưa có vũ khí hoặc dữ liệu Ultimate đã có sẵn. Ultimate VFX vẫn chờ theo yêu cầu. Chỉ chip ký ức mới có thêm phản hồi nhận thành công; không đổi nội dung hội thoại hay phần thưởng của nó. VFX chuyển động theo Sam sang Đà Nẵng, còn điện/hơi nước/môi trường lab chỉ ở ba map Hà Nội đầu.

Trong V1.5, checkpoint R02 nằm ở (2350, 1008), laser bên phải ở (2660, 995). Rương găng tay cũ không còn trong map R02; không thêm lại. Muốn thử nhận đồ theo bố trí mới: mảnh ký ức S3 ở Đà Nẵng R07 hoặc chip ký ức ở phòng ẩn R02. Cách bố trí và điều kiện mở các vật phẩm giữ theo PIC.
