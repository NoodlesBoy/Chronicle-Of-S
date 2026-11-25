# Nâng cấp giao chiến với boss — 23/11/2026

Bổ sung vào bản V1.5 sau lượt boss/quái ban đầu. Các prefab và map tiếp tục dùng nguyên đường dẫn hiện tại.

## Thay đổi nhìn thấy

1. **Tiếp xúc ở mặt giáp bị chém:** lấy đúng hurtbox vừa mất máu, đặt vệt cắt ở mép hướng về Sam. Với ba drone, hiệu ứng theo đúng con vừa bị chém.
2. **Combo có phân cấp:** nhát 1 một vệt; nhát 2 thêm vệt đối góc; nhát 3/đòn gồng thêm vệt thứ ba và nhiều điện hơn. Tia ngắn, đầu nhọn, lệch nhau, không phủ một khối sáng lên boss.
3. **Điện trên giáp:** sau tiếp xúc, hai đường điện mảnh chạy ngắn dọc mép giáp và tan dần. Dư sáng bám theo hurtbox trong tối đa 0.30 giây, tự hủy khi boss dịch chuyển xa hoặc phòng bị xóa.
4. **Mảnh kim loại:** vài mảnh thép nhỏ có hướng, không có lửa/cục cam/khói nổ.
5. **Nhấn lúc boss tung chiêu:** vệt lưỡi chém mở, mảnh, có đầu đuôi; M7 hơi tím, Neo/drone thiên xanh trắng. Giữ nguyên vùng báo nguy hiểm và thời gian chiêu của PIC.
6. **Bớt chồng sáng:** đánh boss dùng lớp giáp riêng thay cho starburst và flash vật liệu chung của Sam. Quái thường vẫn dùng phản hồi cũ. Hit-stop/rung camera và flash vốn nằm trong từng boss vẫn giữ nguyên.

## Chỉnh trong Godot

Mở **FileSystem → assets/vfx/world/polished_world.tres**, xem Inspector ở **Local**, chỉnh rồi lưu resource.

| Nhóm / trường | Mặc định | Tác dụng |
| --- | --- | --- |
| Boss Contact Detail → Boss Contact Size | 1.0 | Kích thước vệt cắt và tia; nên thử 0.85–1.15 trước. |
| Boss Contact Detail → Boss Armor Gain | 0.65 | Độ sáng dư điện trên mép giáp; 0 tắt riêng lớp này. |
| Boss Contact Detail → Boss Contact Duration | 0.30 giây | Độ lâu của toàn bộ tiếp xúc và dư điện; giới hạn 0.18–0.38 giây. |
| Boss Feedback → Boss Hit Gain | 0.30 | Độ sáng tổng thể khi mất máu; 0 tắt bộ phản hồi tiếp xúc boss. |
| Boss Feedback → Boss Attack Gain | 0.50 | Độ sáng nhấn lưỡi chém khi boss bắt đầu ra đòn. |

Muốn gọn hơn: giảm Size còn 0.9 và Duration còn 0.25. Muốn rõ dư điện hơn: tăng Armor Gain lên 0.8; không cần tăng toàn bộ ánh sáng. Remote chỉ phù hợp xem thử trong lần chạy; lưu thiết lập ở resource Local.

## Luật được giữ nguyên

HP trước/sau chính lần nhận đòn là điều kiện phát vết giáp. Chém bị khiên iPhone chặn hoặc Neo phản đòn không được xem là mất máu. M7 vẫn chỉ nhận số hit PIC cho phép trong mỗi cửa sổ. Việc đọc HP và phát VFX không sửa sát thương, va chạm, AI, thời gian chiêu, phần thưởng, map hoặc âm thanh. Ultimate VFX vẫn để sau.

Cùng một lần mất máu chỉ nâng cấp một cue; đòn bắn trước đó không bị dùng lại cho nhát chém kết liễu. Tối đa 24 cue hữu hạn dùng chung, giữ pause và sở hữu theo phòng. Không gắn thêm material lên boss cho lớp điện giáp nên không ghi đè flash/shader của PIC.

Kiểm tra mới: `boss_contact_polish_test` bao gồm HP-loss/replay/counter/shield, combo, mặt tiếp xúc, drone thực sự bị đánh, follow/teleport/mute, đạn rồi melee kết liễu và loại bỏ starburst cũ riêng boss. Chạy cùng 34 kiểm tra trước, tổng manifest 35.

Clip native Godot 1280×720, 30 fps, 16 giây: Neo, M7, iPhone 6 và mini drone. Sam đứng trên sàn và sử dụng combo thật; các trạng thái nạp/tung chiêu được điều khiển theo kịch bản quay để xem rõ, không phải một lượt chơi tự nhiên. Preview không có tiếng; âm thanh game không bị thay đổi.

Nguồn: `scenes/vfx/boss_contact_art.gd` vẽ; `event_vfx.gd` quản lý cue; `boss_feedback.gd` xác nhận HP và mặt giáp; hai lời gọi trình diễn trong `nail_combat.gd` đọc trước/sau hit, `hit_feedback.gd` bỏ lớp lóe chồng riêng boss.
