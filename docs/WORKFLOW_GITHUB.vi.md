# Quy trình Medusam trên Windows

## Một nguồn làm việc
Kho Private `Dungsamsung/medusam` lưu dự án V1.5 đã ghép. Các bản mới là commit/tag trong cùng kho. Dùng thư mục chứa `project.godot` và `.git` của kho làm thư mục làm việc cho Godot và Codex.

## GitHub Desktop
Clone chỉ thực hiện một lần trên máy cần chạy Godot; những lần sau làm trên branch và Fetch/Pull phần thay đổi. Đăng nhập tài khoản của mình trong GitHub Desktop. Người mới chọn File → Clone repository; chọn Medusam và thư mục trên máy. Máy đã có kho chọn File → Add local repository, trỏ đúng thư mục gốc chứa project.godot. Không tạo thư mục repository lồng bên trong dự án.

Hằng ngày: Fetch origin → chuyển main → Pull → New branch theo task → mở Godot/Codex ở thư mục đó → sửa/test → kiểm tra Changes → Commit → Publish/Push branch → Create Pull Request. Chỉ merge sau review và kiểm tra. Sau đó cả nhóm Pull main mới.

Kiên và Dũng dùng tài khoản riêng. Chủ kho thêm đúng username của đồng nghiệp tại Settings → Collaborators; tài khoản đó cần chấp nhận lời mời rồi mới clone được kho Private.

## Codex
Mở dự án local từ đúng thư mục clone. Task chỉ rõ phạm vi, nhánh và hiệu ứng liên quan; `AGENTS.md` chứa quy tắc, `docs/VFX_REGISTRY.md` chứa vị trí VFX thật. Plugin GitHub dùng để đọc repo/PR; Git Windows dùng đăng nhập riêng để push/pull. Nếu dùng Codex Cloud, cấp quyền kho Medusam trong phần kết nối/môi trường của tài khoản đó; cài Git LFS và đúng Godot khi muốn chạy kiểm tra headless.

Ví dụ task: “Trong nhánh feature/gameplay-dash, chỉ sửa logic dash theo yêu cầu này. Đọc mục Dash trong VFX_REGISTRY, giữ hook/trail/UID, chạy long_dash_vfx_test và mvp_jump_dust_test. Báo diff và ảnh hưởng VFX; chưa merge.”

## Kiểm tra trước PR
Chạy `tools/verify-vfx.ps1 -GodotPath <đường dẫn Godot>` cho mốc ghép. Thay đổi nhỏ chọn các bài liên quan bằng `-Tests`. Chạy F5 kiểm tra visual, pause/hồi sinh/chuyển phòng nếu task chạm các phần đó. Xác nhận Git Changes không chứa cache/build/dữ liệu thử; `.uid` của script và `.import` cạnh asset là dữ liệu cần giữ.

Đợt thiết lập đầu chạy từ bản source không có cache và khôi phục bằng Git để kiểm chứng. Quy trình review/test được ghi rõ; việc bật ruleset bảo vệ nhánh hoặc Actions tự động phụ thuộc cấu hình/quyền gói GitHub của chủ kho, không được coi là đã bật chỉ vì có tài liệu này.
