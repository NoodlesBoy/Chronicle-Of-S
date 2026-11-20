# VFX cửa, dash, boss và câu hỏi — 17/11/2026

Mở đúng dự án **1611 v1.3 / Nine Sols Sam**. Các hiệu ứng mới dùng nét mảnh và viền, tập trung ở điểm tương tác để giữ nhân vật và chữ dễ đọc.

## Xem và chỉnh nhanh

1. Dừng game bằng **F8**. Tìm `interaction_showcase.tscn` trong FileSystem, mở `res://scenes/vfx/interaction_showcase.tscn`.
2. Chọn root **InteractionShowcase** ở **Local**, mở **World Style** trong Inspector. Đây là cùng resource `res://assets/vfx/world/polished_world.tres` mà game dùng.
3. **Ctrl+S → F6**. Phím **1** mở cửa, **2** dash, **3** lần lượt xem ba phản hồi boss, **4/5** xem đáp án đúng/sai, **Space** phát lại. Có thể bấm hai đáp án trong ô xem thử.
4. **F5** xem sự kiện thật trong game. Cảnh F6 chỉ trình diễn visual, không trao vàng hay mở khóa kỹ năng.

Các giá trị tạo pool như Ghost Count cần chạy lại F6/F5 sau khi lưu. Remote dùng thử nhanh; thay đổi để giữ lâu dài nằm ở Local/resource đã lưu.

## Dash — chuỗi bóng dài hơn

Trong **World Style → Feet and Dash**:

| Thuộc tính | Mặc định | Tác dụng |
|---|---:|---|
| Ghost Count | 7 | Số bóng trong pool, giới hạn 3–10. |
| Ghost Lifetime | 0,28 giây | Thời gian một bóng tan hết. Thử 0,32–0,36 để lưu dài hơn. |
| Ghost Interval | 0,035 giây | Khoảng thời gian giữa hai bóng. Giảm về 0,025 nếu muốn dày hơn. |
| Ghost Opacity | 0,18 | Độ đậm; thử 0,10–0,14 nếu bóng che nền. |
| Dash Gain | 0,62 | Độ sáng các tia tốc độ nhỏ, độc lập với bóng. |

Bóng giữ hình nhân vật trong tọa độ thế giới và dùng màu cyan nhẹ. Chúng tự xóa khi chết, dịch chuyển hoặc đổi phòng. Các thông số trên chỉ điều khiển hình ảnh; tốc độ, thời gian và cooldown dash vẫn do nhân vật của PIC điều khiển.

## Cửa — tín hiệu mở khóa ngắn

**World Style → Door Unlock → Door Gain**, mặc định **0,5**. Thử 0,3 để nhẹ hơn hoặc 0 để tắt lớp mới.

Có viền góc và vài vệt điện ngắn khi cửa thực sự bắt đầu mở. Cổng boss, cổng keycard R03, cửa phụ R03, cửa thép nứt R01, cửa plasma và hai cửa mini-boss được nối sẵn. Cửa đã mở từ lần lưu trước sẽ không phát lại hiệu ứng. Hoạt ảnh cửa, yêu cầu mở và thời điểm bỏ va chạm vẫn theo logic có sẵn.

## Boss — một bộ phản hồi chung

Trong **World Style → Boss Feedback**:

| Thuộc tính | Mặc định | Tác dụng |
|---|---:|---|
| Boss Hit Gain | 0,3 | Vệt điện ngắn quanh thân khi nhận sát thương thật. |
| Boss Phase Gain | 0,45 | Nét cung đứt và sợi sáng lúc tăng pha. |
| Boss Defeat Gain | 0,5 | Nét điện thu lại và hạt mảnh khi bị hạ. |
| Boss Radius | 64 | Phạm vi nét quanh thân; thử 50–55 để gọn hơn. |

Đã nối vào các boss dùng M8/NEO, Red Centaur, HTC One M7 và cụm robot Mini Boss 1. Bộ phản hồi theo sát thương/pha thực tế, không phát lúc đòn bị chặn và không phát lại chiến thắng khi tải boss đã bị hạ. Boss hồi sinh sẽ được theo dõi lại.

Để PIC gắn cho boss mới: boss cần có `health`, có thể có `current_phase`; gọi `load("res://scenes/vfx/boss_feedback.gd").attach(self)` ở cuối `_ready()`. Các signal `damaged`, `phase_changed`, `defeated` được dùng nếu có; hai boss dạng room-controller được theo dõi qua trạng thái. Mặc định lấy điểm neo từ Hurtbox hoặc robot con.

## Câu hỏi — nhấn viền, giữ chữ rõ

**World Style → Quiz Feedback → Quiz Gain**, mặc định **0,6**; **Quiz Feedback Duration**, mặc định **0,45 giây**.

- Khi mở: góc khung lóe nhẹ rồi tắt.
- Khi chọn đáp án: nhấn viền cyan ngắn.
- Đúng: viền xanh dịu và dấu kiểm ngoài khung.
- Sai: viền đỏ dịu và dấu chéo ngoài khung; vẫn chọn lại bình thường.

Hiệu ứng chạy cả khi game tạm dừng, không nhận chuột/bàn phím và không thay câu hỏi, đáp án, vàng thưởng hay thời gian chờ đóng. Chế độ ôn tập đặt lại phản hồi cho từng câu tiếp theo.

## Tệp xem lại

`interaction-vfx-preview.mp4`: cảnh xem thử, câu hỏi đang pause trong game và phản hồi M7 thật. `Interaction-VFX.png` và `Quiz-VFX.png`: ảnh lấy từ engine.
