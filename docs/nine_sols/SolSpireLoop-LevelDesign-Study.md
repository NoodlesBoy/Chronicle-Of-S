# Thiết Kế & Triển Khai Màn Chơi Traversal: Sol Spire Loop (`sol_spire_loop.tscn`)

> [!IMPORTANT]
> **Trạng thái kiểm chứng & báo cáo trung thực:**
> - **Đã triển khai trực tiếp thành scene chơi được** tại cả hai thư mục dự án:
>   - [sol_spire_loop.tscn (D:\Nine Sols Sam)](file:///d:/Nine%20Sols%20Sam/scenes/levels/sol_spire_loop.tscn)
>   - [sol_spire_loop.tscn (D:\Chronicles Of S)](file:///d:/Chronicles%20Of%20S/scenes/levels/sol_spire_loop.tscn)
> - **Phương pháp kiểm chứng**: Đã kiểm chứng toàn bộ liên kết tài nguyên `res://`, kiểm tra hình học va chạm (`AABB / Clearance Audit`) và chạy **mô phỏng vật lý 60 Hz (`dt = 1/60s`)** khớp 100% mã nguồn [`sam.gd`](file:///d:/Nine%20Sols%20Sam/scenes/actors/sam/sam.gd) cho từng thử thách `C1`..`C6`. Do môi trường dòng lệnh không gắn binary thực thi Godot GUI trực tiếp, màn chơi **đã được kiểm chứng bằng mô phỏng vật lý 60 Hz + kiểm tra tĩnh hình học, chưa qua tay người chơi điều khiển trực tiếp trong cửa sổ runtime**.

---

## 1. Scene Map Chơi Được & Cách Truy Cập

- **Tên & đường dẫn Scene**:
  - `res://scenes/levels/sol_spire_loop.tscn` (`room_id = "SolSpireLoop"`, tiêu đề: **`"THÁP THIÊN ĐẠO · VÒNG LẶP KHÁM PHÁ"`**)
  - Giữ nguyên tuyệt đối [`room_template.tscn`](file:///d:/Nine%20Sols%20Sam/scenes/levels/room_template.tscn) gốc.
- **Cách mở và chơi ngay trong Godot**:
  1. **Cách 1 (Trong khi đang chạy game - F5)**: Nhấn phím số **`3`** (hoặc phím **`5`** trong bản *Chronicles Of S*) để chuyển tức thì sang màn **`SolSpireLoop`**.
  2. **Cách 2 (Chạy trực tiếp Scene - F6)**: Mở `res://scenes/levels/sol_spire_loop.tscn` trong Godot Editor và nhấn **F6 (Run Current Scene)** — script [`opening_room.gd`](file:///d:/Nine%20Sols%20Sam/scenes/levels/hollow_opening/opening_room.gd) tự động khởi chạy campaign tại đúng phòng `SolSpireLoop` và tự động mở khóa bộ 3 kỹ năng di chuyển (`Dash`, `Double Jump`, `Air Dash`) qua `metadata/auto_unlock_traversal_skills = true`.

---

## 2. Sơ Đồ Tổng Thể (Conceptual Topology vs. Bản Vẽ Tỷ Lệ 1:1)

### 2.1. Bản Vẽ Toàn Cảnh Theo Tỷ Lệ 1:1 (`True-to-Scale Top-Down Blueprint`)
Bản vẽ dưới đây được xuất trực tiếp từ tọa độ hình học thực tế của các node trong [`sol_spire_loop.tscn`](file:///d:/Nine%20Sols%20Sam/scenes/levels/sol_spire_loop.tscn) (`x = 960 .. 5920`, `y = 1200 .. 3560`):

![Bản vẽ tỷ lệ 1:1 Sol Spire Loop](C:/Users/Noodles/.gemini/antigravity/brain/4dc3ce8b-4e95-4b8c-9925-871d79aebd82/sol_spire_loop_blueprint.png)

### 2.2. Sơ Đồ Khái Niệm & Luồng Topology (`Conceptual Topology Graph`)

```mermaid
flowchart TD
    subgraph Tier4["TẦNG 4 (y = 1860): ĐỈNH THÁP & ĐÍCH ĐẾN"]
        Z7["★ [Z7] ĐÀI THIÊN ĐẠO (ĐÍCH) ★<br/>x = 2060..2580, y = 1860<br/>Checkpoint #3 + Cổng Đích"]
    end

    subgraph Tier3["TẦNG 3 (y = 1980..2160): CẦU TREO TẦNG THƯỢNG & NHÁNH BÍ MẬT"]
        Z6["[Z6] Bệ Phóng Đỉnh Tây<br/>x = 1420..1680, y = 2080"]
        Z4W["[Z4-West] Hành Lang Dưới Đáy Đài Thiên Đạo<br/>x = 1860..2620, y = 2160"]
        Z4E["[Z4-East] Hẻm Gió Trần Thấp (C4: Air Dash)<br/>x = 2710..3940, y = 2120..2160"]
        Z3S["[Z3-Secret] Nhánh Khám Phá: Đài Quan Sát Cổ<br/>x = 5180..5580, y = 2140 (C6: Combo 420px)"]
    end

    subgraph Tier2["TẦNG 2 (y = 2340..2600): ĐẠI SẢNH LÕI TRUNG TÂM & GIẾNG ĐÔNG/TÂY"]
        Z5["[Z5] Đáy Giếng Tháp Tây<br/>x = 1260..1820, y = 2600"]
        G2["[Shortcut #2] Cửa Khóa 1 Chiều Tây<br/>x = 1800, y = 2510 (Mở từ bên Trái)"]
        Z1["[Z1] ĐẠI SẢNH LÕI TRUNG TÂM (SPAWN & HUB)<br/>x = 1820..2580, y = 2600<br/>Checkpoint #1 (Root Node)"]
        G1["[Shortcut #1] Cửa Khóa 1 Chiều Đông<br/>x = 2800, y = 2510 (Mở từ bên Phải)"]
        Z3U["[Z3-Upper] Hành Lang Đông & Ngã Rẽ<br/>x = 3700..4760, y = 2340<br/>Checkpoint #2 (C3: Đổi hướng giữa không trung)"]
        Z3M["[Z3-Mid] Giếng Leo Tháp Đông<br/>x = 3830..4350, y = 2590..2850 (C2: Double Jump -260px)"]
    end

    subgraph Tier1["TẦNG 1 (y = 2860..3020): ĐƯỜNG NGẦM CƠ KHÍ"]
        Z2["[Z2] Đường Ngầm Cơ Khí (C1: Ground Dash)<br/>x = 2180..4360, y = 2860..2980"]
    end

    Z1 -->|"Đi xuống phải (-260px)"| Z2
    Z2 -->|"Leo lên (Đông -> Tây)"| Z3M
    Z3M -->|"C3: Nhảy ra mép + Đổi hướng"| Z3U
    Z3U ==>|"Phá chốt từ bên phải"| G1
    G1 ==>|"Mở Shortcut #1 về thẳng Hub"| Z1
    Z3U -.->|"Nhánh tùy chọn (Đông)"| Z3S
    Z3S -.->|"Lướt trả về tầng thượng"| Z4E
    Z3U -->|"Leo lên tầng 3 (Đi sang Tây)"| Z4E
    Z4E -->|"C4: Air Dash qua khe 290px"| Z4W
    Z4W -->|"Rơi xuống Giếng Tây"| Z5
    Z5 ==>|"Phá chốt từ bên trái"| G2
    G2 ==>|"Mở Shortcut #2 (Bỏ qua 85% map)"| Z1
    Z5 -->|"Leo 2 nhịp Double Jump"| Z6
    Z6 ==>|"C5: Jump -> Double Jump -> Air Dash"| Z7
    Z7 -.->|"Nhảy xuống bên phải khép vòng 360°"| Z1
```

---

## 3. Giải Thích Thiết Kế & Ứng Dụng Bài Học *Nine Sols*

### 3.1. Ba Phương Án Không Gian & Lý Do Chọn Phương Án B
1. **Phương án A (Tháp Xoắn Ốc Ngoài Trời)**: Leo zíc-zắc 4 tầng từ đáy lên đỉnh theo một trục dọc duy nhất. *Nhược điểm*: Ít tái sử dụng không gian đã thấy, khó tạo shortcut cắt ngang có ý nghĩa.
2. **Phương án B — ĐÃ CHỌN ("Đại Sảnh Lõi Xuyên Thấu & Vòng Lặp Số 8 Đan Chéo / Central Atrium Figure-8 Loop")**:
   - Đặt **Spawn & Checkpoint #1 (`Z1`)** ở **Tầng Giữa (`y = 2600`)** ngay dưới chân **Đài Thiên Đạo (`Z7`, `y = 1860`)**.
   - Người chơi phải **đi xuống đường ngầm (`Z2`, `y = 2860..2980`)** theo hướng `Trái → Phải`, **leo ngược lên Giếng Đông (`Z3`, `y = 2980 → 2340`)**, mở **Shortcut #1** nối về `Z1`, rồi **quay ngược hướng `Phải → Trái` trên Cầu Treo Tầng Thượng (`Z4`, `y = 2160`)** đi xuyên qua ngay dưới đáy Đài Thiên Đạo để sang **Giếng Tây (`Z5`)**, mở **Shortcut #2** về `Z1`, trước khi leo lên **Bệ Phóng (`Z6`)** và bay ngược `Trái → Phải` vào **Đích (`Z7`)**.
3. **Phương án C (Hai Hẻm Núi Đối Xứng)**: Xuất phát ở giữa, đi hết nhánh trái rồi đi hết nhánh phải. *Nhược điểm*: Hai nhánh tách rời nhau, thiếu cảm giác nhìn thấy lại không gian cũ từ độ cao mới.

### 3.2. Sự Khác Biệt Cấu Trúc So Với `room_template.tscn`
- **`room_template.tscn`**: Cấu trúc trải ngang (`11,964 px`), tiến triển chủ yếu theo một hành lang rộng từ `x = 1731` sang `x = 7660` rồi vòng trên mái về đấu trường Boss ở `x = -1560`.
- **`sol_spire_loop.tscn`**: Thu gọn chiều ngang vùng chơi hữu dụng vào `4,600 px` (`x = 1140 .. 5740`) nhưng xếp chồng **4 tầng cao độ giao cắt nhau cùng 1 trục trung tâm (`x = 2260`)**. Người chơi đi qua trục trung tâm `x = 2260` **3 lần ở 3 độ cao khác nhau** (`y = 2600` lúc xuất phát → `y = 2180` khi đi ngược từ Đông sang Tây → `y = 1860` khi bay vào Đích), với 2 cửa khóa một chiều hội tụ trực tiếp về đúng `Checkpoint #1`.

### 3.3. Bảng Áp Dụng Nguyên Tắc Từ *Nine Sols* (Có Bằng Chứng)

| Nguyên tắc từ *Nine Sols* | Bằng chứng / Tham chiếu từ Tài liệu Phân tích | Quyết định Layout cụ thể trong `sol_spire_loop.tscn` | Tác dụng dự kiến khi chơi |
| :--- | :--- | :--- | :--- |
| **1. Root Node Trung Tâm + Cửa Khóa 1 Chiều (`LockedDoor`)** | `A1_S2` (`level9`, `SavePoint -664, -4240` + `LockedDoor #68372`) và `A2_S1` (`level11`, 1 `SavePoint` + 3 `LockedDoor`). | Đặt `Checkpoint_1_Hub` tại `(2260, 2600)` kẹp giữa 2 cửa 1 chiều: `Gate_Shortcut1_EastBridge` (`x = 2800`, mở từ bên phải) và `Gate_Shortcut2_WestShaft` (`x = 1800`, mở từ bên trái). | Từ 1 Checkpoint duy nhất ở giữa map, mỗi khi hoàn thành 1 nửa vòng lặp, người chơi mở được 1 cửa tắt cắt bỏ toàn bộ chặng trước đó. |
| **2. Preview Đích Sớm & Chặn Sequence-Break Bằng Kiến Trúc** | `A0_S4` (`level5`) và `A1_S2`: Cho người chơi nhìn thấy tầng đích/cửa khóa ngay từ đầu nhưng đặt chênh lệch độ cao vượt tầm nhảy tại chỗ. | Tại `Z1` (`y = 2600`), người chơi nhìn thấy ngay `Z7_SanctumGoalFloor` ở `y = 1860` (`Δy = -740 px > 412 px` giới hạn nhảy đôi) và có tường chắn `Z7_EastShieldWall` (`x = 2596`) ngăn nhảy tắt từ phía Đông. | Tạo mục tiêu thị giác rõ ràng ngay giây đầu tiên mà không thể phá vỡ thứ tự tuyến đi. |
| **3. Phân Bậc Độ Cao Chuẩn Hóa Theo Kỹ Năng** | `CatanaStat` (`PathID=73953`): Nhảy đơn `~4.57` tiles vs Nhảy đôi `~9.18` tiles. | Bậc nhảy đơn đặt ở `Δy = 110 .. 140 px`; bậc bắt buộc Double Jump tại `Z3` và `Z5` đặt ở `Δy = 250 .. 260 px` (vượt qua giới hạn nhảy đơn `186.8 / 222.0 px` nhưng thấp hơn giới hạn nhảy đôi `373.3 / 412.0 px` hơn `110 px`). | Người chơi đọc được bằng mắt thường bậc nào nhảy đơn qua được và bậc nào bắt buộc dùng Double Jump; không bao giờ cần căn chuẩn từng frame. |
| **4. Nhịp "Giới Thiệu → Biến Thể → Kết Hợp → Nghỉ"** | Chuỗi `AG_Tutorial_Lear_S2..S4` (`level58`, `level60`) ra Sector thực tế. | `C1` (Ground Dash đơn) → `C2` (Double Jump thẳng đứng) → `C3` (Biến thể Double Jump đổi hướng qua mái đua) → Nghỉ + Mở Shortcut #1 → `C4` (Air Dash qua khe trần thấp) → Mở Shortcut #2 → `C5` (Kết hợp cả 3 nhịp nhảy + lướt lên Đích). | Độ khó tăng dần tự nhiên; ngay trước thử thách kết hợp khó nhất (`C5`) là `Shortcut #2` nối thẳng về `Checkpoint #1` để thời gian thử lại chỉ mất `3–4 giây`. |
| **5. Nhánh Khám Phá Có Tín Hiệu Thị Giác Riêng** | `A1_S1` (`level8`) & `AG_S2`: Các khu vực hòm đồ/cổ vật trên cao dùng màu sắc và kiến trúc tách biệt với hành lang cơ khí. | Nhánh tùy chọn `Z3-Secret` ở cực Đông (`x = 4760 .. 5580`) dùng viền vàng hổ phách (`Color(0.96, 0.78, 0.34)`) khác hẳn màu xanh ngọc lam của tuyến chính. | Người chơi nhận biết ngay đâu là đường chính cần đi tiếp (sang Tây) và đâu là thử thách phụ nâng cao (sang Đông). |

---

## 4. Bảng Thử Thách Kỹ Năng (`Skill Challenge Matrix`)

| Mã & Vị trí | Mục đích thiết kế | Kỹ năng / Chuỗi thao tác | Khoảng cách ngang (`Δx`) & Cao độ (`Δy`) | Bắt buộc / Tùy chọn | Kết quả kiểm chứng (Mô phỏng 60 Hz & Hình học) |
| :--- | :--- | :--- | :--- | :---: | :--- |
| **`C1` — Đường Ngầm Cơ Khí (`Z2`)**<br/>`x = 2740 → 3660`<br/>`y = 2860 → 2980` | Khai thác **Ground Dash** tăng tốc qua hành lang trần thấp rồi bật nhảy cuối đường băng. *(Ghi chú trung thực: Ground Dash không thu nhỏ collider nên được thiết kế dạng khuyến khích tốc độ thay vì khóa cứng).* | `Ground Dash (Shift)` trên mặt phẳng dưới trần `130 px` → `Single Jump (Space)` ở mép `x = 3440`. | Đường băng `700 px`, trần cao `130 px`, hố rộng **`Δx = 220 px`**, điểm đáp thấp hơn **`Δy = +120 px`**. | Khuyến khích mạnh trên tuyến chính (Có sàn cứu hộ bên dưới) | **Đạt dư an toàn**: Dash + Nhảy đạt tầm xa `> 480 px` so với hố `220 px`. Nếu rơi xuống hố có bậc cứu hộ `y = 3130 -> 3040` leo lên lại ngay. |
| **`C2` — Đáy Giếng Tháp Đông (`Z3-Low`)**<br/>`x = 4240 → 3960`<br/>`y = 2850 → 2590` | Kiểm tra **Double Jump** vượt bậc cao độ vượt quá tầm nhảy đơn, kết hợp đổi hướng từ Đông sang Tây. | `Jump (Space)` từ `Z3_Step1` → `Double Jump (Space)` ở đỉnh nhảy đầu tiên. | Khoảng cách mép **`Δx = 40 px`**, chênh lệch độ cao **`Δy = -260 px`** (cao hơn `260 px`). | **Bắt buộc** (Nhảy đơn chỉ đạt `186.8 / 222.0 px < 260 px`) | **Đạt dư an toàn**: Double Jump đạt `373.3 px` (CS) / `412.0 px` (NS), dư **`+113 px` đến `+152 px`** chiều cao so với bậc `260 px`. |
| **`C3` — Vòm Đua Giếng Đông (`Z3-Mid`)**<br/>`x = 4040 → 3870`<br/>`y = 2590 → 2340` | Biến thể **Double Jump đổi hướng giữa không trung**: sàn tầng trên (`Z3_UpperGallery`) che phía trên đầu nên không thể nhảy thẳng đứng. | Từ mép phải `x = 4060`, nhảy lệch sang **Phải (`Đông`)** qua khỏi mép vòm `x = 4040` → bấm **Double Jump + giữ Trái (`Tây`)** để vòng lên mặt trên vòm (hoặc đáp qua bệ phụ `x = 4250, y = 2470`). | Chênh lệch độ cao **`Δy = -250 px`** (hoặc `2 nhịp -120 px / -130 px` qua bệ phụ `Z3_PivotHintLedge`). | **Bắt buộc** | **Đạt dư an toàn**: Cả cách nhảy vòng đổi hướng trực tiếp (`Δy = -250 px`) lẫn cách đạp qua bệ dẫn hướng `Z3_PivotHintLedge` đều có biên an toàn `> 120 px`. |
| **`C4` — Hẻm Gió Trần Thấp (`Z4`)**<br/>`x = 3420 → 3130`<br/>`y = 2120 → 2160` | Khóa cơ học thực sự cho **Air Dash**: Vực ngang có **trần chắn thấp (`145 px`)** phía trên làm cụt quỹ đạo nhảy cao của Double Jump. | Nhảy nhẹ rời mép (`Δy ≈ -50 px`) → bấm **Air Dash (`Shift` trên không)** bay ngang純 túy (`vy = 0`) xuyên dưới trần chắn. | Khe vực ngang **`Δx = 290 px`**, trần chắn cách sàn **`145 px`**, điểm đáp thấp hơn **`Δy = +40 px`**. | **Bắt buộc** (Không có Air Dash: chạm trần ở `y = -91 px` và rơi ở `x = 174..221 px < 290 px`) | **Đạt dư an toàn**: Khi dùng Air Dash, Sam bay ngang đạt **`347.8 px` (CS) / `444.3 px` (NS)**, vượt qua khe `290 px` với biên an toàn **`+58 px` đến `+154 px`**. Nếu trượt sẽ rơi êm xuống cầu `Z1` (`y = 2600`). |
| **`C5` — Vực Thiên Đạo Cuối Màn (`Z6 → Z7`)**<br/>`x = 1680 → 2060`<br/>`y = 2080 → 1860` | **Thử thách Kết hợp Đỉnh điểm**: Đích đến vừa **cao hơn `220 px`** vừa **cách xa `380 px`** qua khoảng không trung tâm. | Chuỗi **`Jump → Double Jump (lên độ cao y ≈ 1760) → Air Dash`** bay ngang vào Đài Thiên Đạo `Z7`. | Khoảng cách mép **`Δx = 380 px`**, điểm đáp **cao hơn `Δy = -220 px`**. | **Bắt buộc** để vào Đích `Z7` | **Đạt dư an toàn**: Chuỗi `Jump + Double Jump + Air Dash` tại cao độ `Δy = -220 px` đạt tầm ngang **`586.8 px` (CS) / `835.2 px` (NS)** so với khe `380 px` (dư **`+206 px` đến `+455 px`**). Nếu hụt sẽ rơi xuống `Z1` ngay cạnh `Shortcut #2`. |
| **`C6` — Nhánh Khám Phá Đài Quan Sát Cổ (`Z3-Secret`)**<br/>`x = 4760 → 5180`<br/>`y = 2340 → 2140` | Thử thách **Tùy chọn nâng cao** ở rìa Đông dẫn tới Đài Quan Sát Cổ & đường lướt tầng thượng. | Chuỗi **`Jump → Double Jump → Air Dash`** tầm xa hơn tuyến chính. | Khoảng cách mép **`Δx = 420 px`**, điểm đáp **cao hơn `Δy = -200 px`**. | **Tùy chọn** (Nhánh khám phá phụ có viền vàng hổ phách) | **Đạt**: Tầm tối đa ở `Δy = -200 px` đạt `~610 px` (CS) / `~860 px` (NS) `> 420 px`. Bên dưới có sàn cứu hộ kín `y = 2560` và bậc quay lại `y = 2450`. |

---

## 5. Bảng Thông Số Tham Chiếu (`Reference Metrics Table`)

### 5.1. Thông Số Kế Thừa Từ `room_template.tscn`
| Thông số kỹ thuật | Giá trị trong `room_template.tscn` | Giá trị áp dụng trong `sol_spire_loop.tscn` | Ghi chú |
| :--- | :--- | :--- | :--- |
| **Root Script & Chế độ chạy** | `res://scenes/levels/hollow_opening/opening_room.gd` | Giữ nguyên `opening_room.gd` + `auto_unlock_traversal_skills = true` | Hỗ trợ cả chạy lẻ (F6) lẫn chuyển phòng trong Campaign (F5). |
| **Camera Viewport & Zoom** | `1920 × 1080` (`zoom = 1.125` → vùng nhìn `1707 × 960 px` trong *Nine Sols Sam*) | Giữ nguyên camera hiện có; `camera_bounds = Rect2(960, 1200, 4960, 2360)` | Ôm sát khu vực tháp để camera không cuộn vào khoảng trống vô nghĩa. |
| **Độ dày sàn One-Way Drop-Through** | `size.y <= 40.0 px` (`drop_through_enabled = true`) | Sàn xuyên qua: `size.y = 24 px`; Sàn đặc: `size.y = 40..240 px` (`drop_through_enabled = false`) | Phân biệt rõ bằng cả độ dày lẫn màu viền (`Xanh bạc hà sáng` vs `Xanh lam đậm`). |
| **Collision Layers / Masks** | Địa hình: Layer `1` · Nhân vật Sam: Layer `2`, Mask `1` | Giữ nguyên tuyệt đối | Không thay đổi hệ thống va chạm. |

### 5.2. Khả Năng Traversal Đã Đo Của Sam (Mô phỏng Vật lý 60 Hz) & Biên An Toàn Tuyến Chính
| Hành động / Chuỗi kỹ năng | Giới hạn lý thuyết — *Nine Sols Sam* (`WORLD_U = 2.95`) | Giới hạn lý thuyết — *Chronicles Of S* (`U = 40.0`) | Khoảng cách thiết kế trên Tuyến Chính (`sol_spire_loop.tscn`) | Biên an toàn thực tế (`Safety Margin`) |
| :--- | :--- | :--- | :--- | :--- |
| **Kích thước Collider & Khoảng hở trần tối thiểu** | Collider `18 × 54 px` (Hurtbox `21.6 × 61.2 px`) | Collider `20 × 44 px` | Khoảng hở trần thấp nhất: **`130 px`** (`Z2`) và **`145 px`** (`Z4`) | Dư **`+76 px` đến `+101 px`** phía trên đầu Sam. |
| **Nhảy đơn (`Single Jump`)** | Cao tối đa: **`222.0 px`**<br/>Xa ngang (cùng cao độ): **`435.3 px`** | Cao tối đa: **`186.8 px`**<br/>Xa ngang (cùng cao độ): **`293.8 px`** | Cao: **`110 – 140 px`**<br/>Ngang: **`140 – 220 px`** | Dư **`+46..112 px`** chiều cao, **`+73..215 px`** chiều ngang. |
| **Nhảy đôi (`Jump → Double Jump`)** | Cao tối đa: **`412.0 px`**<br/>Xa ngang (cùng cao độ): **`745.0 px`** | Cao tối đa: **`373.3 px`**<br/>Xa ngang (cùng cao độ): **`527.9 px`** | Cao: **`250 – 260 px`** (`C2`, `C3`, `Z5`) | Vượt trần nhảy đơn `38..73 px`, nhưng còn dư **`+113..152 px`** dưới giới hạn nhảy đôi. |
| **Dash / Air Dash đơn lẻ** | Thời lượng `0.26s`, quãng đường **`268.6 px`**, hồi chiêu dùng chung **`0.55s`** | Thời lượng `0.25s`, quãng đường **`200.0 px`**, hồi chiêu dùng chung **`0.60s`** | Hẻm gió `C4` (Nhảy nhẹ + Air Dash dưới trần `145 px`): **`290 px`** (hạ `40 px`) | Đạt `347.8 px` (CS) / `444.3 px` (NS) → dư **`+58..154 px`**. |
| **Chuỗi Kết hợp (`Jump → Double Jump → Air Dash`)** | Cao tối đa: **`412.0 px`**<br/>Xa ngang (cùng cao độ): **`1013.7 px`**<br/>Xa ngang tại `Δy = -220 px`: **`835.2 px`** | Cao tối đa: **`373.3 px`**<br/>Xa ngang (cùng cao độ): **`746.2 px`**<br/>Xa ngang tại `Δy = -220 px`: **`586.8 px`** | Tuyến chính `C5`: **`Δx = 380 px, Δy = -220 px`**<br/>Nhánh phụ `C6`: **`Δx = 420 px, Δy = -200 px`** | Tuyến chính dư **`+206..455 px`** chiều ngang và **`+153..192 px`** chiều cao. |

---

## 6. Kiểm Chứng, Tinh Chỉnh Hình Học & Danh Sách Tệp Đã Thay Đổi

### 6.1. Các Phát Hiện & Tinh Chỉnh Trong Quá Trình Kiểm Chứng
1. **Phát hiện khe hẹp `60 px` dưới tường chắn Đông của Đích (`Z7_EastShieldWall`)**:
   - *Vấn đề*: Ở bản dựng đầu tiên, `Z7_EastShieldWall` (`position.y = 1980, size.y = 240`) có đáy ở `y = 2100`, chỉ cách mặt sàn `Z4_WestCanopy_UnderSanctum` (`top_y = 2160`) đúng `60 px` — quá sát chiều cao collider `54 px` của Sam.
   - *Tinh chỉnh*: Đã nâng `Z7_EastShieldWall` lên `position = Vector2(2596, 1875), size = Vector2(48, 310)` (`bottom_y = 2030`), mở rộng khoảng hở thông thủy lên **`130 px`** ở phía dưới trong khi vẫn cao hơn sàn Đích `Z7` **`140 px`** ở phía trên để chặn nhảy tắt từ hướng Đông.
2. **Đóng kín toàn bộ đáy hố cứu hộ (`Z2_RecoveryFloor` & `Z3_Secret_RecoveryFloor`)**:
   - *Tinh chỉnh*: Tăng độ dày `Z2_RecoveryFloor` lên `180 px` và `Z3_Secret_RecoveryFloor` lên `900 × 80 px` chạm sát tường biên để loại bỏ hoàn toàn khả năng lọt xuống sàn đáy ngoài ý muốn.

### 6.2. Danh Sách Tệp Đã Tạo / Cập Nhật
- **Scene Map Mới**:
  - [sol_spire_loop.tscn (D:\Nine Sols Sam)](file:///d:/Nine%20Sols%20Sam/scenes/levels/sol_spire_loop.tscn)
  - [sol_spire_loop.tscn (D:\Chronicles Of S)](file:///d:/Chronicles%20Of%20S/scenes/levels/sol_spire_loop.tscn)
- **Script Môi Trường & Điều Hướng (Tương thích ngược 100% với các scene cũ, không chạm vào `sam.gd`)**:
  - [opening_breakable.gd](file:///d:/Nine%20Sols%20Sam/scenes/levels/hollow_opening/opening_breakable.gd): Thêm thuộc tính tùy chọn `@export var required_hit_dir_x: float = 0.0` để hỗ trợ **Cửa Khóa 1 Chiều (One-Way Shortcut Gate)** theo đúng cơ chế `LockedDoor` của *Nine Sols*.
  - [checkpoint.gd](file:///d:/Nine%20Sols%20Sam/scenes/progression/checkpoint/checkpoint.gd): Thêm `@export var instant_save_on_touch := false` để các Checkpoint trong map traversal lưu trực tiếp khi chạm mà không làm gián đoạn nhịp di chuyển bằng bảng câu hỏi.
  - [opening_room.gd](file:///d:/Nine%20Sols%20Sam/scenes/levels/hollow_opening/opening_room.gd): Hỗ trợ `metadata/auto_unlock_traversal_skills = true` để tự động mở khóa `Dash`, `Double Jump`, `Air Dash` khi vào map traversal.
  - [opening_campaign.gd](file:///d:/Nine%20Sols%20Sam/scenes/main/opening_campaign.gd): Đăng ký `"SolSpireLoop": "res://scenes/levels/sol_spire_loop.tscn"` vào `ROOM_PATHS` và gán phím tắt **`KEY_3`** (cùng `KEY_5` ở *Chronicles Of S*).
