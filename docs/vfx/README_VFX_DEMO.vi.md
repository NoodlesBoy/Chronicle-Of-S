# VFX trong bản V1.5 hiện tại

Mở `V1.5/Nine Sols Sam/project.godot`. [Bảy VFX MVP và hướng dẫn chỉnh Inspector](VFX-MVP-7-HieuUng-20-11.vi.md). Ultimate VFX đang chờ. Những tài liệu cũ bên dưới ghi lại các lần ghép trước.

# VFX — Demo v1, tích hợp ngày 19/11/2026

Đã thêm sáu hiệu ứng không gian theo map: hơi lạnh/sương kính/mép bục R01, quét dữ liệu R02, nhịp LED máy chủ/điện nền R03. Xem `VFX-Khong-Gian-R01-R02-R03.vi.md`; các mức chỉnh ở **Map Atmosphere** trong `polished_world.tres`.

Đã bổ sung năm phản hồi môi trường: bụi/sương khi dash, bụi tiếp đất, laser báo trước, bệ đổi chiều và tín hiệu keycard R03. Xem `VFX-Moi-Truong-Phan-Hoi.vi.md` để chỉnh các nhóm **Ground Response** và **Map Response** trong `polished_world.tres`.

Mở `project.godot` của **Demo v1 (1)/Nine Sols Sam**, chạy F5. Bản tích hợp dùng các chỉnh sửa mới của PIC làm nền. Không thay file map, địa hình, bệ nhảy, cửa đã bị xóa, camera chuyển phòng, điều khiển Sam hoặc mức sát thương của Demo.

## Các nhóm đã ghép

- Chém bán nguyệt quét theo vòng cung; phản hồi chạm mục tiêu theo combo 1/2/3, đòn gồng, trên không và phản đòn. Lóe lớn dành cho đòn mạnh; giữ preset gọn đã chỉnh.
- Dash có bóng kéo dài, bụi bật nhảy/tiếp đất, hạt sáng có chiều sâu, phản hồi cyborg bị hạ.
- P2 tại checkpoint; P3/khói khi chém trạm mở kỹ năng; LED và tín hiệu mở khóa.
- Cửa đang tồn tại: lóe mép cửa khi mở thật, không phát lại vì tải trạng thái lưu.
- Bộ phản hồi boss chung: trúng đòn, chuyển pha, bị hạ; phủ các boss hiện có mà không đổi AI.
- Trắc nghiệm: chọn/focus, đúng/sai và kết quả; lớp hiệu ứng không chặn chuột hoặc phím.
- Môi trường **R01/R02/R03**: hạt, sương, ánh sáng, LED, điện và sét từ video đã chọn. Bám các mặt sàn/bệ đang có, kể cả bệ di chuyển. Lab gắn khi chạy ở `(3120, 1140)` trên sàn R02, không sửa file map.

## Sét giảm nhịp nhẹ

Giữ clip `Create_cyber_electrical_discharg…_4c08c683_1080p.mp4`, kích cỡ danh nghĩa 116 px, độ sáng 0.5, bảy hướng và lật hình theo chu kỳ. Tối đa ba tia đường đi, cách nhau ít nhất 125 px. Các điểm phát không lóe đồng loạt.

| Loại | Trước | Demo mới |
|---|---:|---:|
| Chu kỳ sét đường đi (`Bolt Period`) | 4.8 s | **5.8 s** |
| Chu kỳ tia điện nhỏ (`Spark Period`) | 6.8 s | **7.6 s** |
| Chu kỳ điện vùng (`Arc Period`) | 5.5 s | **6.5 s** |

Tăng Period để phát thưa hơn; giảm để phát dày hơn. Đây là chu kỳ mỗi điểm, không phải toàn màn hình. Không giảm kích cỡ hay số điểm để đổi tần suất.

## Chỉnh trong Godot và lưu lại

Trong FileSystem, mở các resource dưới đây bằng cách nhấp đúp. Inspector hiện các tham số; sửa rồi Ctrl+S. Thay đổi trong **Remote chỉ tồn tại ở lần chạy đó**. Muốn lưu lâu dài, sửa resource ở Local rồi chạy lại.

| Muốn chỉnh | Resource trong dự án | Nhóm tham số |
|---|---|---|
| Chém, lóe, combo | `assets/vfx/sam/hollow_knight_style.tres` | Crescent, Contact, Third/Charged, Timing |
| Dash, hạt, bụi, khói, checkpoint, kỹ năng | `assets/vfx/world/polished_world.tres` | Feet and Dash, Ambient Depth, Equipment |
| Cửa, boss, trắc nghiệm | `assets/vfx/world/polished_world.tres` | Door Unlock, Boss Feedback, Quiz Feedback |
| Sét đường đi và LED | `assets/vfx/world/balanced_electrical_field.tres` | Bolt Period/Length/Gain/Cap/Angles, Spark Period, LED Gain |
| Sương/bụi/điện theo map | `assets/vfx/world/r01_environment_overlay.tres`, `r02_environment_overlay.tres`, `r03_environment_overlay.tres` | Các lớp, Gain và Arc Period |
| Lab: sương, tia sáng, hơi, nước | `assets/vfx/world/r02_lab_atmosphere.tres` | Floor Mist, Light, Steam, Water |

Để xem cấu trúc Lab ở Local, mở `scenes/vfx/environment/lab_atmosphere.tscn`. Khi F5, Lab và điện nằm tại Remote → phòng hiện tại → `LabAtmosphere`, `EnvironmentOverlays`, `ElectricalAccents`. Các vùng môi trường do `scenes/vfx/environment/environment_overlay_layouts.gd` đặt, chỉ phủ ba map đầu.

VFX thế giới dừng theo pause của Demo; phản hồi câu hỏi vẫn chạy lúc bảng câu hỏi mở. Atlas dùng alpha, không cần phát MP4 trong game. Video gốc để tham khảo ở `assets/video vfx`.

Hướng dẫn chi tiết: `HUONG_DAN_12_VFX.vi.md` và `VFX-cua-dash-boss-tracnghiem.vi.md` trong cùng thư mục. Các tài liệu cũ dùng đường dẫn phiên bản cũ; các đường dẫn trong trang này là của Demo mới.


Bổ sung ngày 20/11: [VFX nhận đồ, đầu laser, bụi tiền cảnh và bộ âm thanh](VFX-Am-Thanh-20-11.vi.md). Dự án hiện ở v1.4/Nine Sols Sam.


20/11: [MVP: bảy hiệu ứng, điều kiện DONE và cách chỉnh Godot](VFX-MVP-7-HieuUng-20-11.vi.md). Ultimate đang chờ theo yêu cầu.
