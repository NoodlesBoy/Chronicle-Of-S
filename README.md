# Medusam — Chronicles of S

Dự án Godot 2D của nhóm. Mốc khởi đầu: **V1.5 đã tích hợp VFX**, Godot **4.7.2**.

## Thiết lập một lần trên máy chạy Godot

Chỉ clone lần đầu. Các lượt làm việc sau dùng branch và Fetch/Pull phần thay đổi, không tải lại nguyên folder version. Ta kiểm tra clone sạch trong lần thiết lập để bảo đảm kho đủ source/asset.
1. Cài Git/Git LFS và Godot 4.7.2. Có thể dùng GitHub Desktop để clone kho Private này.
2. Clone kho bằng tài khoản được cấp quyền; dùng `git lfs pull` nếu asset chưa tải đủ.
3. Import `project.godot` trong Godot. Lần đầu đợi Godot tạo cache rồi F5.

Chỉ dùng thư mục clone này để làm tiếp; không chép nguyên folder v1.6/v1.7 đè lên. Bản V1.5 cũ là nguồn lưu trữ của mốc ban đầu.

## Làm chung
- `main`: bản đã tích hợp, dùng để chạy thử.
- Mỗi task tạo nhánh ngắn, ví dụ `feature/gameplay-...`, `feature/vfx-...`, `fix/...`.
- Fetch/Pull main trước khi bắt đầu; commit/push phần của mình rồi tạo Pull Request.
- Review diff, chạy test và xem visual trong Godot trước khi merge; hai người cập nhật main sau merge.
- Khi hai người cùng sửa một scene/đoạn code, trao đổi người ghép; Git vẫn cần xử lý xung đột đó.

## VFX và kiểm tra
- [Danh mục VFX và các điểm cần giữ](docs/VFX_REGISTRY.md).
- [Chỉnh 7 hiệu ứng MVP trong Godot](docs/vfx/VFX-MVP-7-HieuUng-20-11.vi.md).
- [Hướng dẫn làm chung trên Windows](docs/WORKFLOW_GITHUB.vi.md).

```powershell
.\tools\verify-vfx.ps1 -GodotPath "C:\Tools\Godot\Godot_v4.7.2-stable_win64.exe"
```

Lệnh trên import sạch khi cần và chạy bộ 32 bài thử. Log và dữ liệu thử nằm ở `.test-data/`, không đụng save đang chơi. Có thể chọn một bài bằng `-Tests mvp_jump_dust_test`. Visual vẫn xem trong bản game chạy thật.

Git LFS giữ texture/audio/video nhị phân; scene, script, shader và resource dạng text vẫn diff/merge được. `.godot`, build và archive chuyển giao cũ không được đưa lên kho.

Ultimate VFX đang chờ theo yêu cầu. Dữ liệu/cơ chế Ultimate đã có của PIC giữ nguyên. Môi trường lab/điện/hơi nước vẫn giới hạn ở ba map Hà Nội đầu; các map Đà Nẵng giữ bố trí của PIC.
