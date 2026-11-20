# Giảm điện và hơi nước theo góp ý — 20/11/2026

Preset mới ưu tiên không gian và nhân vật. Giữ nguyên vị trí map, asset, âm thanh, gameplay và laser nguy hiểm. Chỉ giảm các lớp môi trường trang trí trong R01–R03.

- Sét dọc đường: tối đa 1 tia thay vì 3; giữ cỡ gốc 116 px và đủ 7 hướng. Mỗi điểm có chu kỳ 14 giây thay vì 5.8, mỗi lần chạy 0.75 giây. Các điểm có pha khác nhau nên đây là chu kỳ từng điểm, không phải cả màn hình chỉ lóe đúng mỗi 14 giây.
- Tia tiếp xúc phụ: tối đa 1, ngắn 0.16 giây, chu kỳ từng điểm 12 giây. Tắt lớp tia vùng trùng lặp; vẫn giữ đúng clip sét của người dùng.
- Glow LED trang trí giảm khoảng 40%; ánh sáng vẽ sẵn trong map giữ nguyên. Sét nền máy chủ giảm và thưa hơn.
- Sương vùng: độ đục sàn 0.17 → 0.055, chiều cao 1.45 → 0.65; lớp mờ trong không khí 0.07 → 0.012.
- R02: hơi phun giảm Gain 0.85 → 0.18, Size 2.5 → 0.9, Rise 1.8 → 0.65, Period 3.8 → 9 giây. Lớp sương phụ cũng giảm để không cộng dồn thành màn trắng.

## Chỉnh trong Godot và lưu lại
Mở các resource dưới đây ở FileSystem → Inspector → Ctrl+S. Thay đổi có hiệu lực khi chạy lại F5. Chỉnh Remote chỉ dùng để xem tạm.

| File trong res://assets/vfx/world/ | Chỉnh gì |
| --- | --- |
| balanced_electrical_field.tres | Bolt Gain / Period / Lifetime / Cap và Spark Gain / Period / Cap |
| r01_environment_overlay.tres, r02_environment_overlay.tres, r03_environment_overlay.tres | Haze Opacity / Floor Opacity / Floor Height Scale / Light Gain. Arc Gain đang 0 để tránh tia bị cộng đôi |
| r02_lab_atmosphere.tres | Steam Gain / Size / Rise / Period và sương phụ |
| polished_world.tres → Map Atmosphere | Background Arc Gain / Period, Cryo Cold Gain, Server Activity Gain |

Muốn hạ tiếp: giảm Gain trước, rồi giảm số lượng/tăng Period. Giữ độ sáng laser nguy hiểm để người chơi còn thấy rõ vùng gây chết. Các giá trị trong hướng dẫn VFX trước đây được cập nhật bằng preset này.
