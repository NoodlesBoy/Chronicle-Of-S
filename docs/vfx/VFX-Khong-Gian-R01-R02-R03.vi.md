# VFX không gian riêng cho ba map đầu — 19/11/2026

Đã bổ sung sáu lớp phản hồi thị giác trên đồ vật và ảnh nền hiện có:

- **R01:** hơi lạnh tràn nhẹ dưới các ô kính thí nghiệm, sương đọng trên kính, và một nét sáng chạy ngắn trên mép bục tụ điện.
- **R02:** vệt quét lần lượt qua hai cụm dữ liệu trên kính phân tích, có khoảng nghỉ giữa các lượt.
- **R03:** các nét LED máy chủ sáng lệch nhịp theo cụm; một tia điện nhỏ, mềm xuất hiện hiếm trên nền máy chủ, dùng đúng clip sét đã chọn.

Giữ nguyên toàn bộ file map, ảnh nền, đạo cụ và gameplay. Nhịp sét đường đi 5.8 giây vẫn giữ nguyên. Tia điện nền mới dài 88 px, chỉ phát một tia trong 0.9 giây mỗi chu kỳ 14 giây và luân phiên hai phía; điểm ngoài khung nhìn được bỏ qua.

## Chỉnh trong Godot

Mở `assets/vfx/world/polished_world.tres` trong FileSystem → Inspector → **Map Atmosphere**. Sửa rồi Ctrl+S và F5 chạy lại.

| Tham số | Mặc định | Chỉnh gì |
|---|---:|---|
| Atmosphere Enabled | Bật | Bật/tắt sáu hiệu ứng mới |
| Cryo Cold Gain | 0.18 | Độ rõ của hơi lạnh R01 |
| Condensation Gain | 0.12 | Độ đọng sương trên kính R01 |
| Podium Pulse Gain | 0.35 | Độ sáng nét chạy trên mép bục R01 |
| Analysis Scan Gain | 0.28 | Độ rõ vệt quét R02 |
| Server Activity Gain | 0.24 | Độ sáng nhịp LED máy chủ R03 |
| Background Arc Gain | 0.24 | Độ sáng tia điện nền R03; đặt 0 để tắt riêng |
| Background Arc Period | 14 s | Tăng để điện nền xuất hiện thưa hơn |
| Atmosphere Speed | 1.0 | Tốc độ hoạt động chung; thử 0.7–1.2 |

Nên chỉnh từng mức Gain trước. Các điều khiển **Ground Response** và **Map Response** của lượt trước vẫn ở cùng resource và hoạt động độc lập.

## Xem khi chơi

- R01: các ô kính mẫu trong lớp nền gần và mép bục kim loại ở khu reactor phía tây. Hiệu ứng trượt đúng theo lớp nền khi camera di chuyển.
- R02: nhìn các cụm DNA/biểu đồ ở hai phía kính hành lang phân tích. Mỗi lượt quét khoảng 2.2 giây, nghỉ phần còn lại của chu kỳ 7.8 giây, lần lượt trái/phải.
- R03: nhìn dãy máy chủ bên trái/phải. Điện nền hiếm, không lóe đồng loạt và không gây sát thương.

Remote có `MapAtmosphere` dưới phòng hiện tại. Lớp `MapSurfaceActivity` nằm dưới `R01_CustomBackdrop/Near_Laboratory` ở R01, hoặc dưới `R02_CustomBackdrop`/`R03_CustomBackdrop` ở hai map sau. Việc gắn vào lớp nền giúp mặt kính không trượt sai vị trí; không cần kéo thêm node vào file map.

Hiệu ứng dừng thời gian khi pause, vẫn căn đúng theo camera của đoạn giới thiệu; tắt lớp nền mới bằng F9 thì mặt nạ kính cũng ẩn. Đổi phòng hoặc bật/tắt nhanh sẽ dọn toàn bộ lớp được tạo. Chỉnh Remote là thử tạm; sửa resource Local để lưu lâu dài.
