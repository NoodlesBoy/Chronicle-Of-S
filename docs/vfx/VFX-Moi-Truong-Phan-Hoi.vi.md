# Năm VFX phản hồi môi trường — 19/11/2026

Bản Demo hiện có thêm: dash khuấy sương/bụi gần chân, hai dải bụi tiếp đất, laser báo trước bằng nét hội tụ, nhịp sáng/bụi khi bệ di chuyển đổi chiều, và tín hiệu theo màu keycard truyền về đúng khe trên cổng R03.

Không đổi map, bệ, va chạm, AI, điều khiển, sát thương, nhịp laser hoặc điều kiện nhận thẻ/mở cổng. Giữ nguyên nhịp sét đã giảm. Bộ phản hồi máy móc chỉ gắn trong R01/R02/R03; bụi chân/dash đi theo Sam.

## Chỉnh và lưu trong Godot

1. Mở đúng `Demo v1 (1)/Nine Sols Sam/project.godot`.
2. Trong FileSystem, nhấp đúp `assets/vfx/world/polished_world.tres`.
3. Sửa Inspector, Ctrl+S, F5 chạy lại. Sửa Remote chỉ dùng để thử, không lưu vào resource.

| Nhóm / tham số | Mặc định | Tác dụng |
|---|---:|---|
| Ground Response → Response Enabled | Bật | Bật/tắt lớp bụi và phản ứng sương mới |
| Wake Gain | 0.65 | Độ rõ của bụi dash và mức khuấy sương; thử 0.5–0.85 |
| Wake Radius | 96 px | Phạm vi khuấy sương cục bộ; thử 75–115 |
| Landing Gain | 0.8 | Lực bung khi tiếp đất; còn tự nhân theo tốc độ rơi |
| Map Response → Map Response Enabled | Bật | Bật/tắt nhịp bệ và tín hiệu keycard |
| Platform Gain | 0.45 | Độ sáng nhịp dưới mép bệ lúc đổi chiều |
| Data Gain | 0.55 | Độ rõ của các đoạn tín hiệu ngắn và khe nhận thẻ |
| Laser Warning Gain | 0.65 | Độ sáng nét báo trước laser; giữ nguyên nhịp nguy hiểm |

`Feet and Dash → Dust Gain` vẫn chỉnh bụi bật nhảy/tiếp đất cũ, cùng nhóm này có các tham số bóng dash. Nếu muốn giảm tổng lượng bụi, hạ Wake Gain trước; tránh tăng đồng thời nhiều tham số.

## Xem ở đâu

- **Dash / tiếp đất:** chạy, dash trên sàn hoặc nhảy xuống sàn/bệ. Rơi mạnh thì dải bụi lan rộng hơn; dash trên không giữ bóng cũ, không sinh bụi sàn giả.
- **Laser:** R02, quan sát nửa giây trước khi tia bật. Hai nét nhỏ ở đầu phát hội tụ cùng đường báo hướng mảnh; tia đang hoạt động giữ hình của PIC.
- **Bệ di chuyển:** R01 cầu ngang giữa hố và R02 bệ ngang. Mỗi lần đổi chiều có một nhịp ngắn; mới tải phòng không phát giả.
- **Keycard:** R03, nhặt một thẻ còn chưa nhặt, đóng bảng nhận đồ. Tín hiệu đỏ/xanh/vàng đi về khe tương ứng trên cổng. Tải lại thẻ đã nhặt không phát lại. VFX không mở cổng thay cho gameplay.

Remote khi chạy: `Game → ParticlePrototype → GroundResponse` chứa bộ bụi; phòng hiện tại có `RoomResponse`. Sương vẫn ở `EnvironmentOverlays/.../FloorMist` và `LabAtmosphere/FloorMist`, được tác động bằng shader cục bộ.

Giới hạn: tối đa 8 dải bụi, 3 xung khuấy sương và 6 phản hồi máy móc/thẻ cùng lúc. Chúng dừng theo pause, tự hết hạn, và được dọn khi đổi phòng/hồi sinh. Mỗi vùng sương giữ material riêng để chỉnh một nơi không ảnh hưởng vùng khác.
