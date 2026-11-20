# VFX và âm thanh — v1.4, ngày 20/11/2026

Mở project.godot trong thư mục v1.4/Nine Sols Sam, chạy F5. Bản này tiếp tục toàn bộ VFX đã ghép, không đổi scene map, vật thể, va chạm, sát thương, phần thưởng hay tiến trình.

## Ba VFX bổ sung
- Rương/hồ sơ/bảo vật: mảnh sáng nhỏ bay từ vật phẩm về Sam, thay vòng aura lớn. Chỉ khi nhận thật; đọc lại save không phát. Hiệu ứng chờ đóng bảng thông báo rồi mới chạy tiếp.
- Laser: đầu tiếp xúc dùng sợi sáng mảnh, không còn ngôi sao quay. Thân tia, nhịp cảnh báo/bật/tắt và độ nguy hiểm giữ nguyên.
- R01–R03: sáu mảnh bụi tiền cảnh chậm, có chiều sâu theo camera; tránh người chơi, HUD và nền đất. Không bổ sung vào map R04 trở đi.

## Chỉnh và lưu VFX trong Godot
Ở FileSystem, mở res://assets/vfx/world/polished_world.tres, chỉnh trong Inspector rồi Ctrl+S. Không cần chuyển Remote; chỉnh Remote chỉ tạm thời khi đang chạy.

| Nhóm | Thuộc tính | Mặc định / ý nghĩa |
| --- | --- | --- |
| Pickup Receipt | Pickup Gain / Size / Duration | 0.65 / 1.0 / 0.8 giây; tăng sáng, cỡ mảnh và thời gian |
| Laser Contact | Laser Contact Gain | 0.65; đặt 0 để tắt riêng đầu tiếp xúc |
| Foreground Depth | Foreground Enabled / Count | Bật, 6 hạt; tối đa 12 |
| Foreground Depth | Opacity / Size / Speed | 0.16 / 1.0 / 1.0; chỉnh nhẹ từng bước |
| Foreground Depth | Parallax | 0.18; lượng dịch chuyển theo camera |

Trong Remote lúc chạy: current_room → ForegroundDepth. Tên root khác nhau theo map; dùng ô tìm node. Các lớp này được sinh khi chạy, nên Local không chứa node đó.

## Âm thanh vừa được ghép
Mở res://assets/audio/gameplay/mix.tres trong Inspector để chỉnh và Ctrl+S:
- Music Db -13: nhạc khám phá phòng lab; Town dùng nhạc thành phố.
- Ambience Db -23: không khí lab / giao lộ thành phố.
- Menu Duck Db -6: hạ nhạc khi bảng thông báo tạm dừng game.
- Sfx Db -9: nhảy đơn/đôi, dash, chém, nhặt đồ, hồi máu, phá cửa kim loại và thang máy.
- Footsteps Db -17: bước chân chỉ phát khi thật sự di chuyển trên đất.
- Monster Db -16: chuyển động cơ khí, quái bị hạ và tiếng bắn loạt của M8.

Số dB tiến gần 0 thì to hơn. Thử tăng/giảm 2–3 dB mỗi lần. Nút âm thanh trong Settings vẫn điều khiển toàn bộ. Game dùng tối đa 10 tiếng một lần; có chặn phát trùng khi nhận đồ và giới hạn tiếng quái ở xa. Đổi phòng xóa tiếng ngắn của phòng cũ, nhạc cùng khu tiếp tục. Vào thử thách kỹ năng giữ nhạc khu hiện tại.

File gốc của người dùng được giữ nguyên. Chuỗi chém 13 giây và chạy 8 giây đã tách thành tiếng ngắn có fade mép để bám thao tác. Danh sách nguồn và điểm cắt: res://assets/audio/gameplay/source-cuts.json. Các bản dùng trong game nằm ở gameplay; nhạc đổi sang Vorbis, tiếng ngắn dùng PCM 16-bit.

Hai WAV nhạc gốc có kiểu mã hóa mà Godot từ chối. Thư mục Music có .gdignore để giữ bản gốc mà không báo lỗi import; âm nhạc tương ứng dùng music_lab.ogg và music_city.ogg trong gameplay. Các thư mục âm thanh gốc còn lại giữ nguyên và vẫn có thể dùng làm nguồn chỉnh sửa. Không ghi đè asset gốc.

Các hook âm thanh chỉ thêm phản hồi vào hành động đã được game chấp nhận; không điều khiển hành động. Boss khác chưa có sự kiện bắn phù hợp thì không tự thêm tiếng laser. Không tạo gói ZIP hoặc bản EXE trong lượt này.

Tham khảo API chính thức: [AudioStreamWAV](https://docs.godotengine.org/en/stable/classes/class_audiostreamwav.html), [AudioStreamPlayer](https://docs.godotengine.org/en/stable/classes/class_audiostreamplayer.html).
