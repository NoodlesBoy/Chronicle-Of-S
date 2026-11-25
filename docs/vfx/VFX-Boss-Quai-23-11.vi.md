# VFX boss và ba quái đầu game — 23/11/2026

Đã gắn vào prefab đang dùng của V1.5; mọi vị trí đặt quái sẵn có tự nhận hiệu ứng.

| Nhân vật | Hiệu ứng mới / được bổ sung |
| --- | --- |
| Scrap Mite — R01 | Tiếp xúc điện nhỏ khi mất máu; tắt điện và văng 4 mảnh kim loại khi bị hạ. Mite chỉ tuần tra/va chạm nên không thêm báo đòn lao giả. |
| Patrol Eye — R02 | Hai nét điện hội tụ trước cú lao, lóe khi xuất phát, đuôi điện ngắn theo đường bay, tiếp xúc điện và mảnh vỡ khi bị hạ. |
| Security Crawler — R03 | Gom điện trước cú xông, vệt điện theo di chuyển, tiếp xúc điện và mảnh giáp khi bị hạ. |
| Mini boss ba drone | Mỗi drone có nét nạp/tung laser riêng; giữ phản hồi mất máu/bị hạ chung của encounter. |
| M7 | Nạp chiêu theo đồng hồ thật, nhấn lúc tung chiêu; phản hồi tiếp xúc điện, chuyển pha và bị hạ. |
| Neo Hornet | Nạp/lao/ném theo trạng thái thật; bổ sung phản hồi mất máu, chuyển pha và bị hạ. Đòn bị phản không giả báo mất máu. |
| iPhone 6 | Báo cú lao và nạp lớn; phản hồi mất máu/chuyển pha/bị hạ. Tắt báo nạp lúc choáng và lúc giới thiệu; khiên chặn không tạo tia trúng máu. |
| Prefab M8 còn trong dự án | Giữ tương thích báo nạp và nhấn lúc tấn công. Không tự đặt lại boss này vào map. |

## Chỉnh trong Godot

1. Mở `res://assets/vfx/world/polished_world.tres` trong FileSystem.
2. Trong Inspector, mở **Small Enemy Feedback** hoặc **Boss Feedback**.
3. Chỉnh rồi chạy game để xem. Lưu resource khi ưng ý. Chỉnh ở Local để giữ lại; thay đổi ở Remote chỉ dùng xem thử trong lần chạy đó.

| Mục | Giá trị ban đầu | Tác dụng |
| --- | --- | --- |
| Enemy Hit Gain | 0.65 | Độ sáng tia điện khi chém trúng quái nhỏ; 0 để tắt. |
| Enemy Defeat Gain | 0.60 | Độ sáng mảnh vỡ/ngắt điện khi bị hạ. |
| Enemy Attack Gain | 0.55 | Độ sáng báo lao và đuôi điện quái nhỏ. |
| Enemy Vfx Size | 1.00 | Kích thước hiệu ứng quái nhỏ; nên thử 0.85–1.15. |
| Boss Attack Gain | 0.50 | Độ sáng nét nạp và nhấn lúc boss ra đòn. |
| Boss Hit Gain | 0.30 | Độ sáng tiếp xúc điện khi boss thực sự mất máu. |
| Boss Phase Gain | 0.45 | Độ sáng nhấn chuyển pha. |
| Boss Defeat Gain | 0.50 | Độ sáng nhấn khi hạ boss. |
| Boss Radius | 64 px | Kích thước nhấn boss; tăng ít để không che người chơi. |

Không chỉnh thời gian AI để kéo dài hiệu ứng. Nét nạp đọc thời gian chiêu đang có. Vệt theo vị trí thật, giới hạn 7 điểm và xóa khi hồi chiêu/ẩn/chết/dịch chuyển xa. Hiệu ứng tiếp xúc tự hết trong 0.16–0.18 giây; ngắt điện quái nhỏ 0.48 giây. Mọi hiệu ứng dùng giới hạn chung 24 hiệu ứng hữu hạn.

## Tiêu chí hoàn thành và kiểm chứng

- Ba prefab quái đầu game có tiếp xúc điện chỉ sau hit được chấp nhận và có shutdown trước khi actor bị xóa.
- Eye/Crawler và các boss có báo chiêu theo trạng thái thật; mỗi lần bắt đầu tấn công chỉ phát một nhấn.
- Không thay đổi máu, sát thương, số hit, AI, va chạm, phần thưởng, âm thanh hoặc bố trí map.
- Giữ môi trường điện/hơi nước nhẹ và toàn bộ MVP trước đó; Ultimate VFX vẫn để sau.
- Kiểm tra `enemy_combat_vfx_test`, `boss_attack_vfx_test`, `boss_feedback_vfx_test`, cùng toàn bộ manifest 34 mục.
- Xem trực tiếp bằng Godot Compatibility/OpenGL. Clip kiểm tra dùng phòng/actor thật và va chạm thật từ Sam; thời điểm báo/tung chiêu được giữ theo kịch bản quay để dễ so sánh, không phải video AI hoặc một lượt chơi tự nhiên.

Nguồn thực thi: `scenes/vfx/combat_actor_vfx.gd`, `event_vfx.gd`, `boss_feedback.gd`. Nhánh đang làm: `feature/vfx-mvp-polish`; chưa tự commit/push/merge.
