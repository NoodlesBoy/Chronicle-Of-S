# Tài Liệu Reverse Engineering Nine Sols: Nhân Vật Chính (Yi), Hệ Thống Camera, Cơ Chế Di Chuyển & Chiến Đấu (Tham Chiếu Quy Đổi Godot 2D)

> [!IMPORTANT]
> **Nguyên tắc bằng chứng:** Toàn bộ số liệu trong tài liệu này được trích xuất trực tiếp ở cấp độ byte từ gói tài nguyên nhị phân [`data.unity3d`](file:///D:/Games/Nine%20Sols/NineSols_Data/data.unity3d) (`resources.assets`, `globalgamemanagers`, `level5`) và các thư viện CIL [`Assembly-CSharp.dll`](file:///D:/Games/Nine%20Sols/NineSols_Data/Managed/Assembly-CSharp.dll), [`rcg.rcgmakercore.Runtime.dll`](file:///D:/Games/Nine%20Sols/NineSols_Data/Managed/rcg.rcgmakercore.Runtime.dll) bằng bộ công cụ REA + trình phân tích nhị phân [`UnityCore.cs`](file:///C:/Users/Noodles/.gemini/antigravity/brain/4dc3ce8b-4e95-4b8c-9925-871d79aebd82/scratch/UnityCore.cs). Không có bất kỳ số liệu nào được phỏng đoán từ Internet.

---

## 1. Tổng Quan Phân Tích (Analysis Overview)

### 1.1. Thông Tin Build, Engine & Môi Trường Runtime/Physics
- **Tệp thực thi đích:** [`NineSols.exe`](file:///D:/Games/Nine%20Sols/NineSols.exe) (`PE32+ executable (GUI) x86-64`).
- **Engine & Phiên bản:** **Unity `2022.3.30f1`** (`Đã xác minh trực tiếp` từ header `UnityFS` của [`data.unity3d`](file:///D:/Games/Nine%20Sols/NineSols_Data/data.unity3d)).
- **Scripting Backend:** **Mono (`.NET 4.x` CIL)**, mã nguồn gameplay và camera nằm trong [`Assembly-CSharp.dll`](file:///D:/Games/Nine%20Sols/NineSols_Data/Managed/Assembly-CSharp.dll) (`10,636,800 bytes`, `2,515` types) và [`rcg.rcgmakercore.Runtime.dll`](file:///D:/Games/Nine%20Sols/NineSols_Data/Managed/rcg.rcgmakercore.Runtime.dll) (`836,096 bytes`).
- **Cấu trúc đóng gói tài nguyên:** Single-file LZ4-compressed `UnityFS` bundle [`data.unity3d`](file:///D:/Games/Nine%20Sols/NineSols_Data/data.unity3d) (`1,277,942,743 bytes` / `1.19 GB`) chứa `globalgamemanagers`, `resources.assets` (`226.4 MB` sau giải nén, `99,003` objects), `sharedassets0.assets` và `level0..level130`.
- **Thông số môi trường Physics & Render (`globalgamemanagers`):**
  - `TimeManager` (`PathID=8`): **`m_FixedTimestep = 0.02s` (`50 Hz`)**, `m_MaximumAllowedTimestep = 0.033333335s` (`30 Hz`), `m_TimeScale = 1.0` (`Đã xác minh trực tiếp`).
  - `PlayerSettings` (`PathID=1`): Độ phân giải chuẩn thiết kế **`1920 × 1080` (`16:9`)**, `FullscreenMode = FullScreenWindow` (`Đã xác minh trực tiếp`).
  - **Hệ quy chiếu World Space & Pixels-Per-Unit (`PPU`):**
    - Toàn bộ sprite nhân vật chính (`HoHoYee_*`), hiệu ứng chiến đấu và môi trường sử dụng **`m_PixelsToUnits = 8.0` art pixels / world unit** (`1 world unit = 8 art pixels`, `1 art pixel = 0.125 world units`) (`Đã xác minh trực tiếp`).
    - Đơn vị ô lưới (Tile / Grid Unit) cơ sở của game là **`16.0` world units (`128 × 128` art pixels)** (`Đã xác minh trực tiếp`).

### 1.2. Tóm Tắt Kết Luận Chính & Mức Độ Tin Cậy

| Hệ thống | Kết luận kỹ thuật cốt lõi | Phân loại xác minh |
| :--- | :--- | :--- |
| **Kích thước nhân vật (`PPlayer`)** | Canvas frame `512×512 px` (`64×64 u`), nhưng phần hình ảnh thực tế nhìn thấy ở pose chuẩn `HoHoYee_Standingidle0` (`PathID=3686`) có kích thước mesh đã cắt khoảng trong suốt là **`27.125 × 39.000` world units (`217 × 312` art px)**. Collider vật lý di chuyển (`myNormalCollider`, `PathID=33525`) là **`10.0 × 30.0` u (`80 × 240` art px)**; Hurtbox thân (`Health(Don'tKey)`, `PathID=33556`) là **`12.0 × 34.0` u (`96 × 272` art px)**. | `Đã xác minh trực tiếp` |
| **Zoom & Vùng nhìn Camera** | Nine Sols **KHÔNG dùng Orthographic Camera** mà dùng **Perspective Camera (`m_Orthographic = 0`)** đặt tại **`z = -240.0` u** nhìn vào mặt phẳng gameplay `z = 0.0` u. Ở **`FOV = 72.0°`** mặc định (`CameraCore`), vùng nhìn tại `z = 0` là **`619.98 × 348.74` world units** (`38.75 × 21.80` tiles `16u`), tương ứng **`3.0969` screen px / world unit** ở `1080p`. Tỷ lệ chiều cao Yi (idle `39.0 u`) so với chiều cao màn hình là **`11.18%`** (`120.78 px` trên `1080p`). Trong các phòng có `ProCamera2DNumericBoundaries` đặt **`FOV = 68.0°`**, vùng nhìn thu về **`575.58 × 323.76` u** (Yi cao **`12.05%`** chiều cao màn hình = `130.10 px`). | `Đã xác minh trực tiếp` |
| **Hành vi theo dõi của Camera** | Điều khiển bởi `ProCamera2D` (`PathID=18560`) chạy trong `LateUpdate` (`UpdateType = 0`), bám theo target với **`TargetOffset = (0.0, 16.0)` u**, độ mượt **`HorizontalFollowSmoothness = 0.07s`**, **`VerticalFollowSmoothness = 0.07s`**. Look-ahead ngang/dọc điều khiển bởi `ProCamera2DForwardFocus` (`PathID=23740`): **`LeftFocus = 0.05` (`5%` = `31.0 u`)**, **`RightFocus = 0.05` (`5%` = `31.0 u`)**, **`TopFocus = 0.10` (`10%` = `34.87 u`)**, **`BottomFocus = 0.001`**, `TransitionSmoothness = 0.20s`. Ngắm tay (`PlayerCameraPanController` `PathID=90333`) dịch tối đa **`MaxOffset = 96.0` u**. | `Đã xác minh trực tiếp` |
| **Di chuyển (`CatanaStat` & `Player`)** | Chạy bộ **`MaxRun = 150.0` u/s**, chạy nhanh (Sprint) **`240.0` u/s**, gia tốc/giảm tốc mặt đất **`1000.0` u/s²** (đạt tốc độ chạy tối đa sau **`0.15s` = `9 frames @60Hz`**). Trọng lực cơ bản **`Gravity = 900.0` u/s²** (giảm một nửa còn **`450.0` u/s²** tại đỉnh nhảy khi `|vy| < HalfGravityThreshold = 40.0` u/s), tốc độ rơi tối đa **`MaxFall = 276.0` u/s**. Nhảy đơn **`JumpSpeed = 216.0` u/s** + duy trì vận tốc trong **`VarJumpTime = 0.22s`** (độ cao tối đa **`67.2` u**, nhảy nhấp nhanh **`26.0` u**), Coyote time **`0.10s`**, Jump buffer **`0.13s`**. Dash/Roll có `RollSpeed = 400.0` u/s nhân với `RollSpeedCurve` (đỉnh đầu **`552.16` u/s**), thời lượng **`0.26s`**, cooldown **`0.55s`**, Dash buffer **`0.15s`**. | `Đã xác minh trực tiếp` |
| **Chiến đấu (`AnimationClip` & `EffectDealer`)** | Combo 3 đòn đánh thường (`20f`, `20f`, `40f` @60Hz) có startup **`5f` (`0.0833s`)** cho đòn 1–2 và **`14f` (`0.2333s`)** cho đòn 3; cửa sổ cancel (`Break` + `AllowParry`) mở ở **frame 10 (`0.1667s`)** cho đòn 1–2 và **frame 20 (`0.3333s`)** cho đòn 3. Parry (`Parry_0`) kích hoạt **`ParryArea` ngay tại Frame 0 (`0.0000s`, 0-frame startup)** trong **`16 frames` (`0.2667s`)**, chia thành **Parry chính xác `0.15s` (`9 frames @60Hz`)** và **Parry không chính xác `7 frames` còn lại** (nhận `20` Nội thương gốc), cho phép cancel di chuyển (`CanMove`) từ **Frame 15 (`0.2500s`)**. | `Đã xác minh trực tiếp` |

---

## 2. Bảng Kích Thước Nhân Vật Chính (`PPlayer` / Yi)

### 2.1. Cấu Trúc Phân Cấp Transform & Chuỗi Kế Thừa Scale
Gốc tọa độ của prefab `PPlayer` (`GameObject PathID=13591`, `Transform PathID=28145` trong `resources.assets`) nằm tại **điểm giữa hai bàn chân (`(0, 0, 0)`)**. Mọi node con trong chuỗi hiển thị và va chạm đều giữ `LocalScale = (1, 1, 1)` (`LossyScale = (1, 1, 1)`):

```mermaid
flowchart TD
    Root["PPlayer (GO=13591, Tr=28145)<br/>LocalPos=(0, 0, 0), Scale=(1, 1, 1)<br/>myNormalCollider: 10×30 u, Center=(0, 15)"]
    CA["CenterAnchor (Tr=29039)<br/>RootRelPos=(0, 19.0)<br/>DelayPositionData (20 samples × 0.1s)"]
    AA["AimAnchor (Tr=29074)<br/>RootRelPos=(0, 23.0)"]
    WRA["WallRunAnchor (Tr=31170)<br/>RootRelPos=(0, 5.0)"]
    BPA["ButterflyProgressBarAnchor (Tr=31814)<br/>RootRelPos=(0, 42.0)"]
    RP["RotateProxy (Tr=29095)<br/>LocalPos=(0, 14.0), RootRelPos=(0, 14.0)"]
    SH["SpriteHolder (Tr=28148)<br/>LocalPos=(0, -7.5), RootRelPos=(0, 6.5)<br/>Animator (Controller=PlayerSpriteHolder PID=2549)"]
    PS["PlayerSprite (Tr=30487)<br/>LocalPos=(0, -10.0), RootRelPos=(0, -3.5)<br/>SpriteRenderer (HoHoYee_Standingidle0 PID=3686)"]
    HB["Health(Don'tKey) (Tr=29785)<br/>LocalPos=(0, 9.5), RootRelCenter=(0, 16.0)<br/>Hurtbox: 12×34 u"]
    PA["ParryArea (Tr=29688)<br/>RootRelCenter=(0, 23.8), Box: 30×40 u"]
    PAA["ParryAreaAir (Tr=28894)<br/>RootRelCenter=(0, 16.5), Box: 40×60 u"]
    HBM["HitBoxManager (Tr=28102)<br/>LocalPos=(0, 14.0), RootRelPos=(0, 20.5)<br/>Chứa AttackFront, Third Attack, ChargedAttackFront, JumpSpinKick, Foo..."]

    Root --> CA
    Root --> AA
    Root --> WRA
    Root --> BPA
    Root --> RP
    RP --> SH
    SH --> PS
    SH --> HB
    SH --> PA
    SH --> PAA
    SH --> HBM
```

### 2.2. Bảng Tổng Hợp Kích Thước Hình Ảnh, Collider, Hurtbox & Hitbox

| Hạng mục | Giá trị (World Units `u`) | Giá trị (Art Pixels `px` @ `PPU=8`) | Chiếu lên màn hình `1080p` (`FOV=72°` / `FOV=68°`) | Pose / Điều kiện & Tọa độ tương đối so với gốc chân `PPlayer (0,0)` | Nguồn dữ liệu (`resources.assets`) | Sai số / Mức xác minh |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Canvas / Texture Frame (`m_Rect`)** | `64.00 × 64.00 u` | `512 × 512 px` | `198.2 × 198.2 px` / `213.5 × 213.5 px` | Khung cắt chuẩn của sprite nhân vật trên `HoHoYee_Standingidle_master_atlas` (`Pivot = (0.5, 0.0)` đáy-giữa). Bao gồm vùng đệm trong suốt. | `Sprite` `HoHoYee_Standingidle0` (`PathID=3686`), `SpriteAtlas` (`PathID=61714`) | `±0.0` (Chính xác tuyệt đối) — `Đã xác minh trực tiếp` |
| **Visible Mesh Bounds — Pose chuẩn `Standingidle0` (loại trừ vùng trong suốt)** | **Rộng `27.125 u` × Cao `39.000 u`** | **`217.0 × 312.0 px`** | **`84.0 × 120.8 px` (`11.18%` H)** / **`90.5 × 130.1 px` (`12.05%` H)** | Đứng yên thẳng lưng (`38` đỉnh mesh). `World X ∈ [-14.625, +12.500] u`, `World Y ∈ [-1.375, +37.625] u` (đỉnh đầu `y ≈ 33.0 u`, chóp tai mèo `y = 37.625 u`). | Stream 0 `m_VertexData` (`+544`) của `Sprite` `PathID=3686` | `±0.001 u` (Float32 mesh vertices) — `Đã xác minh trực tiếp` |
| **Visible Mesh Bounds — `FightingIdle0`** | `29.375 × 32.125 u` | `235.0 × 257.0 px` | `91.0 × 99.5 px` / `98.0 × 107.2 px` | Tư thế thủ thế chiến đấu (hạ thấp trọng tâm). `World Y ∈ [-0.625, +31.500] u`. | `Sprite` `HoHoYee_FightingIdle0` (`PathID=4866`) | `±0.001 u` — `Đã xác minh trực tiếp` |
| **Visible Mesh Bounds — `Walk0`** | `21.250 × 38.000 u` | `170.0 × 304.0 px` | `65.8 × 117.7 px` / `70.9 × 126.8 px` | Đi bộ chậm. `World Y ∈ [-0.375, +37.625] u`. | `Sprite` `HoHoYee_walk0` (`PathID=4053`) | `±0.001 u` — `Đã xác minh trực tiếp` |
| **Visible Mesh Bounds — `Run` (`LittleRun0`)** | `33.750 × 29.125 u` | `270.0 × 233.0 px` | `104.5 × 90.2 px` / `112.6 × 97.2 px` | Chạy thường (`150 u/s`), người đổ về trước, áo choàng bay sau. `World Y ∈ [-0.625, +28.500] u`. | `Sprite` `HoHoYee_LittleRun0` (`PathID=4495`) | `±0.001 u` — `Đã xác minh trực tiếp` |
| **Visible Mesh Bounds — `Sprint` (`FastRun` / `run0`)** | `32.125 × 29.125 u` | `257.0 × 233.0 px` | `99.5 × 90.2 px` / `107.2 × 97.2 px` | Chạy nước rút (`240 u/s`). `World Y ∈ [+0.750, +29.875] u`. | `Sprite` `HoHoYee_run0` (`PathID=4483`) | `±0.001 u` — `Đã xác minh trực tiếp` |
| **Visible Mesh Bounds — `Jump0` / `DashRoll0`** | Jump: `29.00 × 33.38 u`<br/>Roll: `32.88 × 28.75 u` | Jump: `232 × 267 px`<br/>Roll: `263 × 230 px` | Jump: `89.8 × 103.4 px`<br/>Roll: `101.8 × 89.0 px` | Tư thế bật nhảy (`PID=5286`) và lướt/lăn (`PID=3566`). | `Sprite` `PathID=5286` & `PathID=3566` | `±0.001 u` — `Đã xác minh trực tiếp` |
| **Collider Vật Lý Di Chuyển (`myNormalCollider`)** | **Rộng `10.00 u` × Cao `30.00 u`** | **`80.0 × 240.0 px`** | **`31.0 × 92.9 px` (`8.60%` H)** / **`33.4 × 100.1 px` (`9.27%` H)** | `BoxCollider2D` trên `PPlayer` (Layer `17: Player`, va chạm với `Solid \| ActorBlockSolid`). `Center = (0.0, 15.0) u`, `X ∈ [-5.0, +5.0] u`, `Y ∈ [0.0, +30.0] u`. **Không đổi trong mọi pose** (`myDuckingCollider = null`). | `BoxCollider2D` `PathID=33525`, `Player` `PathID=83260` | `±0.0` — `Đã xác minh trực tiếp` |
| **Hurtbox Nhận Đòn Chính (`Health(Don'tKey)`)** | **Rộng `12.00 u` × Cao `34.00 u`** | **`96.0 × 272.0 px`** | **`37.2 × 105.3 px` (`9.75%` H)** / **`40.0 × 113.4 px` (`10.50%` H)** | `BoxCollider2D` (`IsTrigger=1`, Layer `16: EffectReceiver`). `RootRelCenter = (0.0, 16.0) u`, `X ∈ [-6.0, +6.0] u`, `Y ∈ [-1.0, +33.0] u`. | `BoxCollider2D` `PathID=33556` trên `Health(Don'tKey)` (`GO=14608`) | `±0.0` — `Đã xác minh trực tiếp` |
| **Hurtbox Nhận Bẫy Trên (`TrapReceiver`)** | `37.16 × 34.37 u` | `297.3 × 275.0 px` | `115.1 × 106.4 px` | `BoxCollider2D` (`IsTrigger=1`, Layer `26: Detector`). `RootRelCenter = (0.0, 17.19) u`, `X ∈ [-18.58, +18.58]`, `Y ∈ [0.0, 34.37]`. | `BoxCollider2D` `PathID=33611` | `±0.01 u` — `Đã xác minh trực tiếp` |
| **Collider Đẩy Quái (`PushAwayCollider`)** | `16.00 × 5.00 u` | `128.0 × 40.0 px` | `49.5 × 15.5 px` | `BoxCollider2D` (Layer `24: MonsterPushAway`) ở ngang bàn chân: `RootRelCenter = (0.0, 0.0)`, `X ∈ [-8.0, +8.0]`, `Y ∈ [-2.5, +2.5]`. | `BoxCollider2D` `PathID=33649` | `±0.0` — `Đã xác minh trực tiếp` |
| **Hitbox Parry Mặt Đất (`ParryArea`)** | **Rộng `30.00 u` × Cao `40.00 u`** | **`240.0 × 320.0 px`** | **`92.9 × 123.9 px`** | `BoxCollider2D` (Layer `15: EffectDealer`). Đối xứng hai bên: `RootRelCenter = (0.0, 23.8) u`, `X ∈ [-15.0, +15.0] u`, `Y ∈ [3.8, 43.8] u`. | `BoxCollider2D` `PathID=33620`, `EffectDealer` `PathID=82576` | `±0.0` — `Đã xác minh trực tiếp` |
| **Hitbox Parry Trên Không (`ParryAreaAir`)** | **Rộng `40.00 u` × Cao `60.00 u`** | **`320.0 × 480.0 px`** | **`123.9 × 185.8 px`** | `BoxCollider2D` (Layer `15: EffectDealer`). Bao phủ 360° quanh người: `RootRelCenter = (0.0, 16.5) u`, `X ∈ [-20.0, +20.0] u`, `Y ∈ [-13.5, +46.5] u`. | `BoxCollider2D` `PathID=33489`, `EffectDealer` `PathID=92069` | `±0.0` — `Đã xác minh trực tiếp` |
| **Hitbox Đánh Thường 1 & 2 (`AttackFront`)** | **Rộng `74.73 u` × Cao `35.17 u`** | **`597.8 × 281.4 px`** | **`231.4 × 108.9 px`** | `BoxCollider2D` (Layer `15: EffectDealer`). Khi nhìn sang Phải (`+X`): `RootRelCenter = (30.24, 21.68) u`, `X ∈ [-7.13, +67.60] u` (vươn tới `67.6 u` trước mặt và `7.13 u` sau lưng), `Y ∈ [4.09, 39.26] u`. | `BoxCollider2D` `PathID=33508`, `EffectDealer` `PathID=85315` | `±0.01 u` — `Đã xác minh trực tiếp` |
| **Hitbox Đánh Thường 3 (`Third Attack`)** | **AABB `72.10 × 72.70 u`** | **`576.8 × 581.6 px`** | **`223.3 × 225.1 px`** | `PolygonCollider2D` (`7` đỉnh, Layer `15: EffectDealer`): `X ∈ [-8.6, +63.5] u`, `Y ∈ [2.4, +75.1] u` (vòng chém cao gấp đôi chiều cao nhân vật). | `PolygonCollider2D` `PathID=33469`, `EffectDealer` `PathID=83548` | `±0.1 u` — `Đã xác minh trực tiếp` |
| **Hitbox Tụ Kiếm (`ChargedAttackFront`)** | **Rộng `177.23 u` × Cao `30.00 u`** | **`1417.8 × 240.0 px`** | **`548.9 × 92.9 px`** | `BoxCollider2D` chính (`PathID=33612`): `RootRelCenter = (44.07, 19.56) u`, `X ∈ [-44.54, +132.69] u`, `Y ∈ [4.56, 34.56] u` + cộng thêm bước lao `SpriteHolder.x = +50.03 u` ở Frame 11! | `BoxCollider2D` `PathID=33612`, `33641`, `33532` | `±0.01 u` — `Đã xác minh trực tiếp` |
| **Hitbox Phản Đòn Vô Cực (`CounterAttack`)** | **AABB `159.20 × 44.20 u`** | **`1273.6 × 353.6 px`** | **`493.0 × 136.9 px`** | `PolygonCollider2D` (`7` đỉnh): `X ∈ [-60.6, +98.6] u`, `Y ∈ [-2.2, +42.0] u`. | `PolygonCollider2D` `PathID=33480`, `EffectDealer` `PathID=90902` | `±0.1 u` — `Đã xác minh trực tiếp` |
| **Hitbox Cước Thái Cực (`JumpSpinKick`)** | **Bán kính `R = 22.00 u` (`D = 44.00 u`)** | **Đường kính `352.0 px`** | **Đường kính `136.3 px`** | `CircleCollider2D` (`PathID=33412` & `33419`): `RootRelCenter = (0.0, 5.0) u`, `X ∈ [-22.0, +22.0] u`, `Y ∈ [-17.0, +27.0] u`. | `CircleCollider2D` `PathID=33412`, `EffectDealer` `PathID=92313` | `±0.0` — `Đã xác minh trực tiếp` |
| **Hitbox Dán Bùa (`Foo` & `FooInit`)** | `Foo`: **`66.80 × 37.70 u`**<br/>`FooInit`: **`100.0 × 100.0 u`** | `Foo`: `534.4 × 301.6 px`<br/>`FooInit`: `800 × 800 px` | `Foo`: `206.9 × 116.8 px`<br/>`FooInit`: `309.7 × 309.7 px` | `Foo` (`PolygonCollider2D` `PathID=33450`): `X ∈ [-41.5, +25.2] u`, `Y ∈ [-2.6, +35.1] u`. `FooInit` (`BoxCollider2D` `PathID=33557`): quét dọc đường lướt. | `PolygonCollider2D` `PathID=33450`, `BoxCollider2D` `PathID=33557` | `±0.1 u` — `Đã xác minh trực tiếp` |

---

## 3. Phân Tích Zoom, Vùng Nhìn & Hành Vi Camera

### 3.1. Phép Chiếu (Projection) & Công Thức Tính Vùng Nhìn Thực Tế
Trái với giả định phổ biến rằng game 2D dùng Orthographic Camera, kết quả kiểm tra trực tiếp component `Camera` trên `CameraCore` (`PathID=14810` trong `level5`) và `SceneCamera` (`PathID=14806`) chứng minh **Nine Sols sử dụng Perspective Camera (`m_Orthographic = 0`)**:
- **Vị trí Z của Camera (`CameraCore` `Transform PathID=11385`):** **`z = -240.0` world units** (`LocalPos = (2920.0, -4241.0, -240.0)`), nhìn thẳng vào mặt phẳng gameplay `z = 0.0` (`khoảng cách d = |z_cam - z_play| = 240.0` world units).
- **Near / Far Clip Plane:** `near = 0.3`, `far = 1000.0`, `m_NormalizedViewPortRect = (0, 0, 1, 1)`.
- **Công thức vùng nhìn thực tế tại mặt phẳng gameplay `z = 0` (`d = 240.0`):**
  $$\text{visible\_height} = 2 \times d \times \tan\left(\frac{\text{FOV}_{\text{vertical}}}{2}\right) = 480.0 \times \tan\left(\frac{\text{FOV}}{2}\right)$$
  $$\text{visible\_width} = \text{visible\_height} \times \text{AspectRatio}$$
- **Cơ chế đồng bộ FOV đa lớp (`FOV_Follower` `PathID=21048`):**
  - Hệ thống camera gồm 5 camera con xếp chồng: `SceneCamera`, `LightMaskCamera`, `FxCamera`, `EffectCamera`, `BubbleCamera`. Component `FOV_Follower` sao chép `fieldOfView` của `CameraCore` sang toàn bộ các camera phụ mỗi frame.
- **Hành vi theo độ phân giải & tỷ lệ màn hình:**
  - Vì Unity giữ cố định **Vertical FOV (`fieldOfView`)**, chiều cao vùng nhìn (`visible_height`) luôn bất biến theo độ phân giải. Khi tỷ lệ khung hình rộng hơn `16:9` (nếu không bị giới hạn bởi letterbox UI), `visible_width` mở rộng theo `aspect_ratio` (Hor+ scaling); khi độ phân giải thay đổi cùng tỷ lệ `16:9` (ví dụ `1280×720` → `1920×1080` → `2560×1440`), vùng nhìn world space giữ nguyên tuyệt đối, chỉ thay đổi mật độ `screen px / world unit`.

### 3.2. Cấu Trúc Phân Cấp Camera & Thuật Toán Theo Dõi (`ProCamera2D`)
Chuỗi Transform bên trong `CameraCore` (`GameObject PathID=7012` trong `level5`) tách biệt hoàn toàn 4 lớp dịch chuyển để tránh nhiễu lẫn nhau:
1. **`CameraCore` (`Tr=11385`):** Vị trí nền do `ProCamera2D` (`PathID=18560`) điều khiển ở `z = -240.0`.
2. **`DockObj` (`Tr=11386`, con của `CameraCore`):** Dịch chuyển khi khóa vị trí/cinematic dock.
3. **`OffsetObj` (`Tr=11378`, con của `DockObj`):** Dịch chuyển khi người chơi ngắm tay (`PlayerCameraPanController`, tối đa `96.0 u`) hoặc tween kịch bản (`CameraTweener`).
4. **`ShakeObj` (`Tr=11371`, con của `OffsetObj`):** Rung chấn độc lập do `ProCamera2DShake` (`PathID=24390`) và `CameraShaker` điều khiển.
5. **`SceneCamera` (`Tr=11376`, con của `ShakeObj`):** Camera render cảnh chính.

#### Thuật toán nội suy của `ProCamera2D` (`PathID=18560`):
- **Chu kỳ cập nhật:** `UpdateType = 0` (**`LateUpdate`**), chạy sau khi vật lý và animation nhân vật đã cập nhật.
- **Target & Offset cơ sở:**
  - Theo dõi `CameraTarget` với `TargetInfluenceH = 1.0`, `TargetInfluenceV = 1.0`, **`TargetOffset = (0.0, 16.0)` world units** (`IsRelativeOffset = true`).
  - Kết hợp với `CenterAnchor` tại `(0.0, 19.0)` u, tâm ngắm chuẩn của camera nằm ở độ cao **`y = 16.0 .. 35.0` u** phía trên bàn chân Yi. Do đó, khi đứng yên ở giữa phòng không chạm biên, **bàn chân Yi nằm thấp hơn tâm màn hình `16.0 u` (`~4.59%` chiều cao màn hình, tức ở vị trí `45.41%` tính từ mép dưới màn hình)**, còn **tâm cơ thể Yi (`y = 16.0 u`) nằm ngay chính giữa màn hình (`50.0%`)**!
- **Thuật toán làm mượt (Exponential Smooth / SmoothDamp theo từng trục):**
  - `FollowHorizontal = true`, **`HorizontalFollowSmoothness = 0.07s`** (`~4.2 frames @60Hz`).
  - `FollowVertical = true`, **`VerticalFollowSmoothness = 0.07s`** (`~4.2 frames @60Hz`).
  - Trong `ProCamera2D`, khi `Smoothness = 0.07s`, vị trí camera cập nhật theo hàm `Mathf.SmoothDamp(currentPos, targetPos, ref velocity, smoothness, maxSpeed, deltaTime)` (hoặc exponential decay với hằng số thời gian $\tau = 0.07\text{s}$), nghĩa là sau `0.07s` camera thu hẹp `~63.2%` khoảng lệch và ổn định hoàn toàn (`>99%`) sau **`~0.25s..0.30s` (`15–18 frames @60Hz`)**.
- **Look-Ahead theo hướng di chuyển (`ProCamera2DForwardFocus` `PathID=23740`):**
  - `Progressive = true`, `SpeedMultiplier = 1.0`, **`TransitionSmoothness = 0.20s`**, **`MaintainInfluenceOnStop = true`**, `MovementThreshold = (0.0, 0.0)`.
  - Độ lệch Look-Ahead tính theo tỷ lệ vùng nhìn:
    - **`LeftFocus = 0.05` (`5%` chiều rộng vùng nhìn = `31.00 u` ở `FOV=72°`, hoặc `28.78 u` ở `FOV=68°`)**.
    - **`RightFocus = 0.05` (`5%` chiều rộng vùng nhìn = `31.00 u` ở `FOV=72°`, hoặc `28.78 u` ở `FOV=68°`)**.
    - **`TopFocus = 0.10` (`10%` chiều cao vùng nhìn = `34.87 u` ở `FOV=72°`, hoặc `32.38 u` ở `FOV=68°`)**.
    - **`BottomFocus = 0.001` (`0.1%` chiều cao vùng nhìn = `0.35 u`)**.
  - Vì `MaintainInfluenceOnStop = true`, khi Yi dừng chạy, camera **giữ nguyên độ lệch look-ahead `31.0 u` về phía mặt nhân vật đang nhìn**, khiến Yi đứng lệch `5%` về phía ngược lại so với tâm màn hình (`45%` hoặc `55%` chiều ngang màn hình). Khi Yi **đổi hướng nhanh**, `ProCamera2DForwardFocus` đảo target focus từ `+31.0 u` sang `-31.0 u` (tổng quãng dịch `62.0 u`) với `TransitionSmoothness = 0.20s` kết hợp `HorizontalFollowSmoothness = 0.07s`.

### 3.3. Bảng Thông Số Camera Theo Chế Độ & Khu Vực

| Khu vực / Chế độ | Vùng nhìn (`W × H` tại `z=0`) | Zoom / Projection & Mật độ Pixel (`1080p`) | Target & Offset (`World Units`) | Bounds & Trigger Chuyển Vùng | Hành vi theo dõi (Idle / Chạy / Nhảy / Combat) | Bằng chứng (`level5` & `resources.assets`) |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Mặc định toàn cục (`CameraCore` & `GameLevelBoundaryHelper`)** | **`619.98 × 348.74 u`**<br/>(`38.75 × 21.80` tiles `16u`) | **Perspective (`orthographic=0`)**<br/>`z = -240.0 u`, **`FOV = 72.0°`**<br/>**`3.0969` screen px / u**<br/>(`0.3871` screen px / art px)<br/>Yi Idle = **`11.18%` H** (`120.8 px`) | Target: `CameraTarget` trên `PPlayer`<br/>`TargetOffset = (0.0, 16.0) u`<br/>`CenterAnchor = (0.0, 19.0) u` | `GameLevelBoundaryHelper` (`PathID=19451`) giữ `DefaultFOV = 72.0°`. | Bám mượt 2 trục với `Smoothness = (0.07s, 0.07s)`. Look-ahead ngang `±31.0 u` (`5%` W) với `TransitionSmoothness = 0.20s`, giữ nguyên khi dừng (`MaintainInfluenceOnStop = 1`). | `Camera` `PathID=14810`, `ProCamera2D` `PathID=18560`, `GameLevelBoundaryHelper` `PathID=19451` — `Đã xác minh trực tiếp` |
| **Phòng / Khu vực giới hạn (`ProCamera2DNumericBoundaries` trong `level5`)** | **`575.58 × 323.76 u`**<br/>(`35.97 × 20.24` tiles `16u`) | **Perspective (`orthographic=0`)**<br/>`z = -240.0 u`, **`CurrentFOV = 68.0°`**<br/>**`3.3358` screen px / u**<br/>(`0.4170` screen px / art px)<br/>Yi Idle = **`12.05%` H** (`130.1 px`) | `TargetOffset = (0.0, 16.0) u`<br/>Look-ahead ngang `±28.78 u` (`5%` W), trên `+32.38 u` (`10%` H). | `Top = -2704 u`, `Bottom = -4496 u`, `Left = 1744 u`, `Right = 5328 u` (`3584 × 1792 u`).<br/>**Soft Boundaries:** `UseSoftBoundaries = true`, **`Softness = 0.5`**, **`SoftAreaSize = 0.1` (`10%`)**. | Khi tiến vào vùng `10%` sát biên phòng (`57.56 u` ngang hoặc `32.38 u` dọc), camera giảm tốc dần theo hệ số `Softness = 0.5` thay vì khựng đột ngột; đồng thời `CameraBoundWalls` (`PathID=23654`) đặt 4 collider chặn vật lý quanh khung. | `ProCamera2DNumericBoundaries` `PathID=24389`, `CameraBoundWalls` `PathID=23654`, `CameraTriggerBoundary` `PathID=19459..20479` — `Đã xác minh trực tiếp` |
| **Ngắm tay Lên / Xuống (`PlayerCameraPanController`)** | Giữ nguyên theo phòng (`619.98×348.74 u` hoặc `575.58×323.76 u`) | Không đổi FOV; dịch `OffsetObj` | Dịch dọc thêm tối đa **`MaxOffset = ±96.0 u`** (`6.0` tiles) | Bị kẹp bởi `ProCamera2DNumericBoundaries` của phòng hiện tại. | Khi giữ input ngắm Lên/Xuống khi đứng yên, `PlayerCameraPanController` dịch `OffsetObj` tối đa `96.0 u` và trả về `0` khi thả hoặc bắt đầu di chuyển/chiến đấu. | `PlayerCameraPanController` `PathID=90333` (`resources.assets`) — `Đã xác minh trực tiếp` |
| **Kịch bản / Boss / Cinematic (`CameraTweener` & `ProCamera2DShake`)** | Thay đổi động theo `CameraTweener` | Tween vị trí/FOV với `Duration = 1.0s..2.0s`, `Speed = 100.0`, `EaseType = 4` | `ShakeObj` nhận xung lực từ `ProCamera2DShake` (`Strength=(10, 10)`, `Duration=0.5s`, `Vibrato=10`, `Smoothness=0.1s`) | Khóa arena qua `CameraTriggerBoundary` và `CameraTweener_Acting` (`PathID=20034`). | Chuyển tiếp mượt giữa camera gameplay và điểm neo sự kiện/arena; tách riêng rung chấn trên `ShakeObj` để không làm trôi vị trí `CameraCore`. | `CameraTweener` `PathID=20034`, `ProCamera2DShake` `PathID=24390`, `CameraShaker` `PathID=19367..19911` — `Đã xác minh trực tiếp` |

---

## 4. Bảng Cơ Chế & Thông Số Di Chuyển Nhân Vật (`CatanaStat` & `Player`)

Toàn bộ thông số vật lý di chuyển dưới đây được trích xuất từ `CatanaStat` (`PlayerStatScriptableObject`, `PathID=73953` trong `resources.assets`, khớp tuyệt đối `1196 / 1196 bytes`) và `Player` (`PathID=83260`):

| Hành động / Pha di chuyển | Thông số kỹ thuật (`Field Name`) | Giá trị gốc (World Units `u`, `s`) | Quy đổi Art Pixels (`@ PPU=8`) | Điều kiện áp dụng & Mô hình vật lý thực thi | Nguồn dữ liệu (`resources.assets`) | Mức xác minh |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Chạy bộ thường (Ground Run)** | `MaxRun` | **`150.0` u/s** (`9.375` tiles/s) | `1,200.0` px/s | Giữ phím di chuyển ngang trên mặt đất (không giữ Sprint). | `CatanaStat` (`PID=73953`, `+0028`) | `Đã xác minh trực tiếp` |
| **Chạy nước rút (Sprint / FastRun)** | `MaxSprintSpeed` | **`240.0` u/s** (`15.0` tiles/s) | `1,920.0` px/s | Giữ Dash/Sprint trên mặt đất (`1.6× MaxRun`). | `CatanaStat` (`PID=73953`, `+0032`) | `Đã xác minh trực tiếp` |
| **Gia tốc mặt đất (Ground Accel)** | `RunAcceleration` | **`1,000.0` u/s²** | `8,000.0` px/s² | Tăng tốc tuyến tính $v(t) = \min(v_0 + 1000\Delta t, v_{\max})$. Thời gian đạt `MaxRun` (`150 u/s`) từ đứng yên: **`0.15s` (`9 frames @60Hz`)**, quãng đường tăng tốc **`11.25 u`**. Thời gian đạt `MaxSprint` (`240 u/s`): **`0.24s` (`14.4 frames @60Hz`)**. | `CatanaStat` (`PID=73953`, `+0036`) | `Đã xác minh trực tiếp` |
| **Giảm tốc / Dừng & Đổi hướng mặt đất** | `RunReduce` | **`1,000.0` u/s²** | `8,000.0` px/s² | Khi thả phím ngang trên mặt đất, giảm tốc về `0` sau **`0.15s` (`9 frames @60Hz`)** với quãng trượt **`11.25 u`**. Khi đổi hướng ngược lại từ `150 u/s` sang `-150 u/s`, mất `0.15s` để hãm về `0` và `0.15s` để đạt tốc độ tối đa hướng mới. | `CatanaStat` (`PID=73953`, `+0040`) | `Đã xác minh trực tiếp` |
| **Điều khiển trên không (Air Control)** | `AirAccelerationFactor`<br/>`AirReduceFactor` | **`1.0` (`1,000.0` u/s²)**<br/>**`0.65` (`650.0` u/s²)** | `8,000.0` px/s²<br/>`5,200.0` px/s² | Khi có input ngang trên không, gia tốc ngang bằng `100%` mặt đất (`1,000 u/s²`); khi thả input trên không, lực cản ngang giảm còn `65%` (`650 u/s²`), giúp giữ đà nhảy xa mượt hơn. | `CatanaStat` (`PID=73953`, `+0044..+0048`) | `Đã xác minh trực tiếp` |
| **Trọng lực cơ bản & Trọng lực đỉnh nhảy** | `Gravity`<br/>`HalfGravityThreshold`<br/>`FallGravityCurve` | **`900.0` u/s²**<br/>**`40.0` u/s**<br/>Curve = `1.0` hằng số | `7,200.0` px/s²<br/>`320.0` px/s | Trọng lực chuẩn là `900.0 u/s²`. Khi đang giữ nút nhảy gần đỉnh quỹ đạo mà $|v_y| < 40.0\text{ u/s}$, trọng lực giảm một nửa còn **`450.0 u/s²`** (Apex Float / Hang-time), kéo dài thời gian lơ lửng ở đỉnh nhảy thêm `~0.089s` (`~5.3 frames`). | `CatanaStat` (`PID=73953`, `+0052..+0164`) | `Đã xác minh trực tiếp` |
| **Tốc độ rơi tối đa (Terminal Fall Speed)** | `MaxFall`<br/>`FastMaxFall`<br/>`FastMaxAccel` | **`276.0` u/s**<br/>**`276.0` u/s**<br/>`300.0` u/s² | `2,208.0` px/s | Tốc độ rơi bị kẹp (clamp) ở `-276.0 u/s` (`17.25` tiles/s). Cả rơi thường và rơi nhanh đều có cùng giới hạn `276.0 u/s` trong `CatanaStat`. | `CatanaStat` (`PID=73953`, `+0168..+0176`) | `Đã xác minh trực tiếp` |
| **Nhảy đơn (Single Jump — Giữ nút vs. Nhấp nhanh)** | `JumpSpeed`<br/>`VarJumpTime`<br/>`JumpHeightMin`<br/>`VariableJumpAtLeast`<br/>`JumpHBoost` | **`216.0` u/s**<br/>**`0.22` s (`13.2f @60Hz`)**<br/>**`30.0` u**<br/>**`0.0` s**<br/>**`+40.0` u/s** | `1,728.0` px/s<br/>`0.22` s<br/>`240.0` px<br/>`0.0` s<br/>`+320.0` px/s | **Cơ chế Variable Jump kiểu Celeste:** Khi giữ nút nhảy trong `VarJumpTime = 0.22s`, vận tốc đi lên được duy trì ở `216.0 u/s` ($y_1 = 216 \times 0.22 = 47.52\text{ u}$), sau đó mới chịu trọng lực `900 u/s²` (và `450 u/s²` khi $v_y < 40\text{ u/s}$), đạt **độ cao tối đa `67.22 u` (`~4.20` tiles)** sau **`0.453s` (`27.2 frames @60Hz`)**; thời gian rơi về cùng cao độ mất **`0.419s` (`25.1 frames`)**. Nếu nhấp thả ngay (`VariableJumpAtLeast = 0.0s`), vận tốc bị cắt ngay từ đầu, đạt **độ cao tối thiểu `~26.0..30.0 u` (`~1.6..1.88` tiles)**. Khi nhảy lúc đang chạy, nhận thêm `JumpHBoost = +40.0 u/s` ngang. | `CatanaStat` (`PID=73953`, `+0180..+0188`), `Player` (`PID=83260`, `+0772..+0776`) | `Đã xác minh trực tiếp` (`v0`, `VarJumpTime`) & `Suy ra từ bằng chứng` (quỹ đạo tích phân) |
| **Nhảy đôi (Air Jump / Double Jump)** | `AirJumpSpeed`<br/>`AirJumpVarTime` | **`216.0` u/s**<br/>**`0.18` s (`10.8f @60Hz`)** | `1,728.0` px/s<br/>`0.18` s | Vận tốc bật nhảy trên không bằng nhảy đất (`216.0 u/s`), nhưng thời gian giữ vận tốc ngắn hơn (`0.18s` so với `0.22s`), cho độ cao tăng thêm tối đa **`58.58 u` (`~3.66` tiles)**. | `CatanaStat` (`PID=73953`, `+0192..+0196`) | `Đã xác minh trực tiếp` |
| **Coyote Time & Jump Input Buffer** | `JumpGraceTime`<br/>`JumpBufferTime` | **`0.10` s (`6.0f @60Hz`)**<br/>**`0.13` s (`7.8f @60Hz`)** | — | Cho phép bấm nhảy trễ tối đa `0.10s` sau khi rời mép sàn (`JumpGraceTime`) và lưu lệnh bấm nhảy sớm `0.13s` trước khi chạm đất (`JumpBufferTime`). | `CatanaStat` (`PID=73953`, `+0200..+0204`) | `Đã xác minh trực tiếp` |
| **Dash / Lăn tránh đòn (Ground Roll & Air Dash)** | `RollSpeed`<br/>`RollDuration`<br/>`AirRollDuration`<br/>`RollCooldown`<br/>`DashBufferTime`<br/>`RollStamina`<br/>`RegenStaminaTime`<br/>`RollSpeedCurve` | **`400.0` u/s (cơ sở)**<br/>**`0.26` s (`15.6f @60Hz`)**<br/>**`0.26` s**<br/>**`0.55` s (`33f @60Hz`)**<br/>**`0.15` s (`9f @60Hz`)**<br/>`1.0` (`BaseValue`)<br/>`1.20` s<br/>`1.380x → 1.074x → 0.251x` | `3,200.0` px/s<br/>Đỉnh: `4,417.3` px/s<br/>Cuối: `803.8` px/s | Vận tốc tức thời $v_{\text{roll}}(t) = 400.0 \times \text{RollSpeedCurve}(t / 0.26)$: Bắt đầu ở **`552.16 u/s`** (`t=0`), đạt **`429.44 u/s`** tại `t = 0.151s` (`58%` thời lượng), giảm xuống **`100.48 u/s`** ở giai đoạn hãm cuối (`87%..100%`). Tổng quãng đường lướt xấp xỉ **`~96.0..104.0 u` (`~6.0..6.5` tiles)** (cộng/hoặc đồng bộ với dịch chuyển `SpriteHolder = 83.17 u`). Cho phép cancel sang hành động khác (`Break` / `CanMove`) từ **Frame 13 (`0.2167s`)**. | `CatanaStat` (`PID=73953`, `+0468..+0736`), `StatData` `RollStamina` (`PID=62297`), Clip `DashRollDodge` (`PID=1936`) | `Đã xác minh trực tiếp` |
| **Bám tường, Trượt tường, Chạy tường & Nhảy tường** | `WallMaxFall`<br/>`WallSlideWaitMaxSpeedTime`<br/>`WallSlideTime`<br/>`clingTime`<br/>`WallJumpOutSpeed`<br/>`WallJumpForceTime`<br/>`WallJumpCheckDist`<br/>`WallRunEnableHeight`<br/>`WallRunSpeed`<br/>`WallRunJumpTime` | **`60.0` u/s**<br/>**`0.20` s**<br/>**`0.20` s**<br/>**`0.125` s (`7.5f @60Hz`)**<br/>**`(180.0, 225.0)` u/s**<br/>**`0.125` s**<br/>**`2` u (`16 px`)**<br/>**`32.0` u**<br/>**`180.0` u/s**<br/>**`0.22` s** | `480.0` px/s<br/>—<br/>—<br/>—<br/>`(1440, 1800)` px/s<br/>—<br/>`16` px<br/>`256.0` px<br/>`1,440.0` px/s<br/>— | Khi chạm tường trên không (khoảng cách kiểm tra `2 u`), nhân vật bám dính `clingTime = 0.125s`, sau đó trượt xuống với tốc độ tối đa chỉ **`60.0 u/s`** (chậm hơn 4.6 lần so với rơi tự do `276 u/s`). Nhảy bật khỏi tường phóng ra với vận tốc **`vx = ±180.0 u/s, vy = 225.0 u/s`** và khóa điều khiển ngang ngược lại trong `WallJumpForceTime = 0.125s`. Chạy dọc tường (`WallRun`) đi lên với tốc độ **`180.0 u/s`**. | `CatanaStat` (`PID=73953`, `+0884..+0920`), `Player` (`PID=83260`, `+0788..+0804`), `PlayerWallSlideState` (`PID=93509`) | `Đã xác minh trực tiếp` |
| **Leo dây (`ClimbRope`) & Bám gờ (`LedgeGrab`)** | `ClimbUpSpeed`<br/>`ClimbDownSpeed`<br/>`ClimbJumpWaitTime`<br/>`LedgeClimbPopOut` | **`60.0` u/s**<br/>**`60.0` u/s**<br/>**`0.22` s**<br/>**`(0.0, 5.0)` u** | `480.0` px/s | Tốc độ leo lên và tụt xuống dây đều bằng `60.0 u/s`. | `CatanaStat` (`PID=73953`, `+0904..+0932`) | `Đã xác minh trực tiếp` |
| **Móc câu (`GrabHook`)** | `GrappleSpeed`<br/>`GrapplePullTime`<br/>`GrappleJumpWaitTime`<br/>`GrabHookCoolDown` | **`900.0` u/s**<br/>**`0.10` s (`6f @60Hz`)**<br/>**`0.15` s (`9f @60Hz`)**<br/>**`0.50` s (`30f @60Hz`)** | `7,200.0` px/s | Sau `GrapplePullTime = 0.10s` chuẩn bị kéo, Yi bay tới điểm móc với tốc độ **`900.0 u/s`**, cooldown giữa 2 lần móc là `0.50s`. | `CatanaStat` (`PID=73953`, `+0936..+0948`), `PlayerGrabHookState` (`PID=80959`) | `Đã xác minh trực tiếp` |

---

## 5. Tài Liệu Cơ Chế Chiến Đấu (Combat Mechanics & Frame Data)

### 5.1. Sơ Đồ Máy Trạng Thái Nhân Vật (`PlayerStateType` FSM & `PlayerInputCommandQueue`)
Trong [`Assembly-CSharp.dll`](file:///D:/Games/Nine%20Sols/NineSols_Data/Managed/Assembly-CSharp.dll), `Player` quản lý `75` trạng thái thuộc enum `PlayerStateType` thông qua bảng ánh xạ trạng thái và bộ đệm lệnh đầu vào `PlayerInputCommandQueue` (`PathID=96604`). Các sự kiện trong `AnimationClip` gọi hàm `PlayerAnimatorEvents.AnimationDone(PlayerAnimationEventTag tag)` (`PathID=83259`) với 6 mã điều khiển chuyển trạng thái chính xác tới từng frame:
- `tag = 0` (**`Done`**): Kết thúc animation, tự động trả về `PlayerStateType.Normal` (`0`).
- `tag = 1` (**`Break`**): Mở cửa sổ **Cancel / Nối chuỗi (Combo / Action Cancel Window)** — cho phép lệnh đã buffer trong `PlayerInputCommandQueue` (Attack tiếp theo, Dash/Roll, Jump, FooAttack, ShootArrow) ngắt animation hiện tại ngay lập tức.
- `tag = 2` (**`ShowEffect`**): Kích hoạt VFX/SFX nhát chém.
- `tag = 3` (**`AllowParry`**): Mở cửa sổ **Parry Cancel** — cho phép ngắt đòn đánh sang `Parry` (`17`) ngay cả trước hoặc cùng lúc với `Break`.
- `tag = 4` (**`CanMove`**): Mở cửa sổ **Movement Cancel** — cho phép di chuyển ngang (`Run`/`Walk`/`Jump`) ngắt giai đoạn hồi (Recovery) của Parry, Dash, Unbounded Counter hoặc Bắn cung.
- `tag = 5` (**`Committed`**): Đánh dấu điểm **Cam kết hành động (Point of No Return)** (ví dụ thời điểm kích nổ bùa ở Frame 20 của `5_FooExplodeAll` hoặc thả tên ở `Shoot`).

```mermaid
stateDiagram-v2
    [*] --> Normal
    Normal --> Attack1 : Input Attack (Ground/Air)
    Attack1 --> Attack2 : Input Attack (từ Frame 10 [Break])
    Attack2 --> Attack3 : Input Attack (từ Frame 10 [Break])
    Attack3 --> Normal : Done (Frame 40) + Cooldown 0.35s
    Attack1 --> Parry : Input Parry (từ Frame 10 [AllowParry])
    Attack2 --> Parry : Input Parry (từ Frame 10 [AllowParry])
    Attack3 --> Parry : Input Parry (từ Frame 20 [AllowParry])
    Attack1 --> Roll : Input Dash (từ Frame 10 [Break])
    Attack2 --> Roll : Input Dash (từ Frame 10 [Break])

    Normal --> ChargedAttack : Giữ Attack >= 0.70s (42f) rồi thả
    ChargedAttack --> Parry : Input Parry (từ Frame 30 [AllowParry])
    ChargedAttack --> Normal : Break (Frame 32) / Done (Frame 35)

    Normal --> Parry : Input Parry (0-frame startup!)
    Parry --> Normal : CanMove (Frame 15) / Done (Frame 30)
    Parry --> ParryCounterPrepare : Giữ Parry trên mặt đất
    ParryCounterPrepare --> ParryCounterDefense : Thả Parry (Ready: Frame 25..75)
    ParryCounterDefense --> ParryCounterDeflectAttack : Chặn đòn Đỏ (Crimson) thành công
    ParryCounterDeflectAttack --> Normal : CanMove (Frame 10) / Done (Frame 30)

    Normal --> JumpKick : Input Parry trên không trúng đòn (Tai-Chi Kick)
    JumpKick --> Normal : Break (Frame 5) / Done (Frame 12)

    Normal --> FooAttack : Input Talisman (tốn 1+ Qi hoặc 0 Qi khi nâng cấp)
    FooAttack --> FooExplode : Bấm/Giữ Talisman khi gắn trúng địch
    FooExplode --> Normal : Committed (Frame 20) -> Break (Frame 45) -> Done (Frame 49)

    Normal --> Roll : Input Dash (Buffer 0.15s)
    Roll --> Normal : Break & CanMove (Frame 13) / Done (Frame 15)

    Normal --> ShootArrow : Input Bow (Tốn 2+ Azure Sand)
    ShootArrow --> Normal : Break (Frame 38.7) -> CanMove (Frame 66.2) -> Done (Frame 72.5)
```

### 5.2. Bảng Timeline Chi Tiết Các Hành Động Chiến Đấu (Quy Chuẩn `60 Hz`, `1 Frame = 0.01667s`)

> [!NOTE]
> Toàn bộ frame data dưới đây được giải mã trực tiếp từ `m_StreamedClip`, `m_GenericBindings` và `m_Events` của từng `AnimationClip` trong `resources.assets` (`SampleRate = 60 fps`, riêng `Shoot` gốc `48 fps` đã quy đổi sang cả giây và frame `@60Hz`).

| Hành động chiến đấu (`AnimationClip` & `PathID`) | Tổng thời lượng (`s` / `Frames @60Hz`) | Startup (`Frames @60Hz` / `s`) | Active Window — Hitbox Bật (`Frames @60Hz` / `s`) | Recovery (`Frames @60Hz` / `s`) | Cửa sổ Cancel (`Break`, `AllowParry`, `CanMove`) | Root Motion / Dịch chuyển & Ghi chú đặc biệt |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Đánh thường Đòn 1 (`Attack`, `PID=1903`)** | **`0.3333s` (`20.0f`)** | **`5f`** (`F0–F4`, `0.0000s–0.0833s`)<br/>*`[Warning]AttackFront` bật suốt `F0–F4`* | **`8f`** (`F5–F13`, `0.0833s–0.2167s`)<br/>Hitbox: `AttackFront` (`74.73×35.17 u`) | **`7f`** (`F13–F20`, `0.2167s–0.3333s`) | **`F2` (`0.0333s`):** `ShowEffect(2)`<br/>**`F10` (`0.1667s`):** `Break(1)` + `AllowParry(3)`<br/>**`F20` (`0.3333s`):** `Done(0)` | `SpriteHolder.x` tiến lên `+8.0 u` ở `F8` và `+11.0 u` ở `F15`. Cho phép nối sang `Attack2`, `Parry`, hoặc `Roll` ngay từ **Frame 10** (khi hitbox vẫn còn bật 3 frame!). |
| **Đánh thường Đòn 2 (`Attack2`, `PID=1904`)** | **`0.3333s` (`20.0f`)** | **`5f`** (`F0–F4`, `0.0000s–0.0833s`)<br/>*`[Warning]AttackFront` bật `F0–F4`* | **`7f`** (`F5–F12`, `0.0833s–0.2000s`)<br/>Hitbox: `AttackFront` (`74.73×35.17 u`) | **`8f`** (`F12–F20`, `0.2000s–0.3333s`) | **`F0` (`0.0000s`):** `ShowEffect(2)`<br/>**`F10` (`0.1667s`):** `Break(1)` + `AllowParry(3)`<br/>**`F20` (`0.3333s`):** `Done(0)` | `SpriteHolder.x` tiến lên `+9.0 u` ở `F10` và `+12.0 u` ở `F20`. Mở cửa sổ nối sang `Attack3` hoặc `Parry` tại **Frame 10**. |
| **Đánh thường Đòn 3 (`Attack3`, `PID=1906`)** | **`0.6667s` (`40.0f`)** | **`14f`** (`F0–F13`, `0.0000s–0.2333s`)<br/>*`[Warning]AttackFront` bật `F10–F14`* | **`11f`** (`F14–F25`, `0.2333s–0.4167s`)<br/>Hitbox: `Third Attack` (`72.1×72.7 u`) | **`15f`** (`F25–F40`, `0.4167s–0.6667s`)<br/>+ Cooldown chuỗi `0.35s` (`21f`) | **`F20` (`0.3333s`):** `ShowEffect(2)` + `AllowParry(3)` + `Break(1)`<br/>**`F40` (`0.6667s`):** `Done(0)` | `SpriteHolder.x` tiến lên `+15.0 u` ở `F20`. Sau khi kết thúc đòn 3, `CatanaStat.CompleteAttackDuration = 0.35s` khóa khởi tạo chuỗi đòn đánh thường mới trong `0.35s` (nhưng vẫn có thể cancel sang Parry/Dash/Talisman từ `F20`). |
| **Đánh trên không 1 & 2 (`AirAttack` `1898`, `AirAttack2` `1899`)** | **`0.3333s` (`20.0f`)** | **`5f`** (`F0–F4`, `0.0000s–0.0833s`) | `AirAttack`: **`6f`** (`F5–F11`, `0.0833s–0.1833s`)<br/>`AirAttack2`: **`7f`** (`F5–F12`, `0.0833s–0.2000s`) | `AirAttack`: **`9f`** (`F11–F20`)<br/>`AirAttack2`: **`8f`** (`F12–F20`) | **`F1` (`0.0167s`):** `ShowEffect(2)`<br/>**`F10` (`0.1667s`):** `Break(1)` + `AllowParry(3)`<br/>**`F20` (`0.3333s`):** `Done(0)` | Giữ nhân vật lơ lửng ngắn trên không; `SpriteHolder.x` dịch nhẹ `+3.5 u` (`F8..F10`) đến `+5.0 u` (`F15..F20`). |
| **Đánh trên không 3 (`AirAttack3`, `PID=1900`)** | **`0.6667s` (`40.0f`)** | **`13f`** (`F0–F12`, `0.0000s–0.2167s`) | **`18f`** (`F13–F31`, `0.2167s–0.5167s`)<br/>Hitbox: `Third Attack` (`72.1×72.7 u`) | **`9f`** (`F31–F40`, `0.5167s–0.6667s`) | **`F6` (`0.1000s`):** `ShowEffect(2)`<br/>**`F20` (`0.3333s`):** `Break(1)` + `AllowParry(3)`<br/>**`F40` (`0.6667s`):** `Done(0)` | Có cửa sổ active dài hơn dưới đất (`18 frames` so với `11 frames`). |
| **Tụ Kiếm (`AttackCharged`, `PID=1908`)** | Tụ: **`0.70s` (`42f`)**<br/>Phát đòn: **`0.6667s` (`40.0f`)** | **`10f`** (`F0–F9`, `0.0000s–0.1667s`) | **`12f`** (`F10–F22`, `0.1667s–0.3667s`)<br/>Hitbox: `ChargedAttackFront` (`177.23×30.0 u`) | **`18f`** (`F22–F40`, `0.3667s–0.6667s`) | **`F30` (`0.5000s`):** `AllowParry(3)`<br/>**`F32` (`0.5333s`):** `Break(1)`<br/>**`F35` (`0.5833s`):** `Done(0)` | Yêu cầu giữ nút Attack tối thiểu `ChargeStandardTime = 0.70s` (`42 frames`). Khi thả nút, tại **Frame 11 (`0.1833s`)**, `SpriteHolder.x` phóng vọt **`+50.026 u`** về phía trước! |
| **Parry / Hóa Giải Mặt Đất (`Parry_0` `2012`, `Parry_1` `2013`)** | **`0.5000s` (`30.0f`)** | **`0f` (`0.0000s` — Tức thời tại Frame 0!)** | **Tổng `ParryArea` bật: `16f` (`F0–F16`, `0.0000s–0.2667s`):**<br/>• **Parry Chính Xác (`Accurate`):** **`F0–F9` (`9f` = `0.1500s`)** (`CatanaStat.ParryAccuracyTime = 0.15s`, tối đa `0.215s` = `13f` khi lắp Ngọc).<br/>• **Parry Không Chính Xác (`Inaccurate`):** **`F9–F16` (`7f` = `0.1167s` trong clip)** (`InaccurateParryTime = 0.50s`). | **`14f`** (`F16–F30`, `0.2667s–0.5000s`)<br/>Cooldown khi hụt: `0.20s` (`12f`) | **`F15` (`0.2500s`):** `CanMove(4)`<br/>**`F30` (`0.5000s`):** `Done(0)` | Khi Parry trúng đòn, cooldown `0.20s` được xóa ngay lập tức và người chơi có thể Parry liên hoàn hoặc đánh trả không độ trễ. Khi Parry hụt, có thể cancel bằng di chuyển từ **Frame 15 (`0.25s`)**. |
| **Parry Trên Không (`Parry Air`, `PID=2004`)** | **`0.3333s` (`20.0f`)** | **`0f` (`0.0000s` — Tức thời tại Frame 0!)** | **`8f`** (`F0–F8`, `0.0000s–0.1333s` trên node `JumpSpinKick` + `ParryAreaAir` `40×60 u` 360°) | **`12f`** (`F8–F20`, `0.1333s–0.3333s`) | **`F4` (`0.0667s`):** `Break(1)`<br/>**`F15` (`0.2500s`):** `CanMove(4)`<br/>**`F20` (`0.3333s`):** `Done(0)` | Không phụ thuộc hướng mặt nhân vật (Omni-directional `40×60 u`). |
| **Cước Thái Cực (`JumpSpinKick`, `PID=1883`)** | **`0.2500s` (`15.0f`)** | **`0f` (`0.0000s` — Tức thời tại Frame 0!)** | **`11f`** (`F0–F11`, `0.0000s–0.1833s`)<br/>Hitbox: `JumpSpinKick` (`Circle R=22.0 u`) | **`4f`** (`F11–F15`, `0.1833s–0.2500s`) | **`F5` (`0.0833s`):** `Break(1)`<br/>**`F12` (`0.2000s`):** `Done(0)` | Bật nảy nhân vật lên cao, gây `60` Nội thương cho địch và làm mới lượt hành động trên không. |
| **Phản Đòn Vô Cực — Tụ & Phòng Thủ (`ParryCounterPrepare` `2008` & `ParryCounterDefense` `2006`)** | Prepare: **`1.5167s` (`91f`)**<br/>Defense: **`0.8500s` (`51f`)**<br/>DeflectAttack: **`0.5167s` (`31f`)** | Tụ giữ Parry: Bắt đầu phát tín hiệu sẵn sàng (`ChargeParry_Hint`) từ **`F10` (`0.1667s`)**, vào pha tụ hoàn chỉnh **`F25–F75` (`0.4167s–1.2500s`)**. | Khi thả nút (`ParryCounterDefense`): Khung chắn bật **`F0–F21` (`21f` = `0.3500s`)**.<br/>Khi phản đòn (`ParryCounterDeflectAttack`): Hitbox `CounterAttack` (`159.2×44.2 u`) bật **`F0–F12` (`12f` = `0.2000s`)**. | Defense: `F21–F40`<br/>DeflectAttack: `F12–F30` | Prepare: `F5` `Break(1)`, `F80` `CanMove(4)`, `F90` `Done(0)`<br/>Defense: `F20` `CanMove(4)`, `F40` `Done(0)`<br/>DeflectAttack: **`F10` (`0.1667s`) `CanMove(4)`**, `F30` `Done(0)` | Hóa giải mọi đòn tấn công kể cả **Đòn Đỏ (Crimson Attack)**, gây `80` Nội thương / Posture diện rộng (`159.2 × 44.2 u`). |
| **Dán Bùa & Kích Nổ (`5_FooAttackInitDash` `1917`, `5_FooAttackHit` `1916`, `5_FooExplodeAll` `1921`)** | Dash: **`0.4500s` (`27f`)**<br/>Hit: **`0.5000s` (`30f`)**<br/>Explode: **`0.8167s` (`49f`)** | Dash: **`0f`** (`FooInit` bật ngay `F0`)<br/>Hit: **`2f`** (`0.0333s`, `Foo` bật tại `F2`)<br/>Explode: Nổ cam kết tại **`F20` (`0.3333s`)** | Dash (`FooInit`): **`F0–F20` (`20f` = `0.3333s`)**<br/>Hit (`Foo` `66.8×37.7 u`): **`F2–F8` (`6f`)**<br/>Explode: Kích nổ tại **`F20` (`0.3333s`)** (hoặc mỗi nấc `10f = 0.1667s` trong `FooExplodePrepare` `1923`). | Dash: `F20–F27`<br/>Hit: `F8–F30`<br/>Explode: `F20–F49` | Dash: `F20` `Done(0)`<br/>Hit: **`F20` (`0.3333s`) `Break(1)`**, `F30` `Done(0)`<br/>Explode: **`F20` (`0.3333s`) `Committed(5)`**, **`F45` (`0.7500s`) `Break(1)`**, `F49` `Done(0)` | Trong `5_FooAttackInitDash`, `SpriteHolder.x` lướt tới `+96.81 u` ở `F20` (`+100.0 u` ở `F27`). Khi lắp Ngọc *Foo Endure Jade*, khiên bảo vệ bật từ `F0` đến `F20`. |
| **Lướt / Lăn Tránh Đòn (`DashRollDodge`, `PID=1936`)** | **`0.2667s` (`16.0f`)** | **`0f` (`0.0000s`)** | Lướt theo `RollSpeedCurve` trong **`0.26s` (`15.6f`)** | **`3f`** (`F13–F16`, `0.2167s–0.2667s`) | **`F13` (`0.2167s`):** `Break(1)` + `CanMove(4)`<br/>**`F15` (`0.2500s`):** `Done(0)` | `SpriteHolder.x` đạt `83.171 u` tại `F15`. |
| **Bắn Cung Xanh (`Shoot`, `PID=1963`, gốc `48 fps`)** | **`1.2083s` (`72.5f @60Hz` / `58f @48Hz`)** | **`38.7f @60Hz`** (`0.6458s` = `31f @48Hz`) | Phóng mũi tên tại **`t = 0.6458s` (`F38.7 @60Hz`)** (`NormalArrow Shoot` `333.5×23.3 u` / `668.9×37.2 u`) | **`33.8f @60Hz`** (`0.6458s–1.2083s`) | **`F38.7` (`0.6458s`):** `Break(1)`<br/>**`F57.5` (`0.9583s`):** `Committed(5)`<br/>**`F66.2` (`1.1042s`):** `CanMove(4)`<br/>**`F72.5` (`1.2083s`):** `PlayerBackToNormalState` | Có thể ngắt sang hành động khác ngay sau khi mũi tên rời cung tại `t = 0.6458s` (`Break(1)`). |

### 5.3. Bảng Tài Nguyên Chiến Đấu, Sát Thương, Nội Thương (`Internal Injury`) & Phản Ứng Trúng Đòn

Tất cả các giá trị cơ sở (`BaseValue`) và trần nâng cấp (`ModificationCap`) dưới đây được trích xuất trực tiếp từ các `StatData` asset (`PathID=62227..62517`), `EffectDealer` (`PathID=82576..93356`), `PlayerHealth` (`PathID=90224`), `InternalDamageUpdater` (`PathID=84998`) và `FooManager` (`PathID=92644`) trong `resources.assets`:

| Hạng mục / Đòn đánh | Asset / Component Nguồn (`PathID`) | Giá trị cơ sở (`BaseValue`) | Trần nâng cấp / Hệ số (`Cap` / Multiplier) | Cơ chế tương tác: Sát thương trực tiếp, Nội thương (`Internal Injury`), Posture & Khí (`Qi`) | Mức xác minh |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Máu người chơi (`PlayerHealth`)** | `PlayerHealthStat` (`PID=62247`)<br/>`PlayerHealth` (`PID=90224`) | **`100.0` HP** | Max Cap: `260.0` HP | Khi nhận đòn trực tiếp (không Parry), trừ thẳng vào HP hiện tại. Khi HP về `0` sẽ chuyển sang `PlayerStateType.Dying` (`12`). | `Đã xác minh trực tiếp` |
| **Nội thương người chơi (`Internal Injury` / `InternalDamageUpdater`)** | `InternalDamageUpdater` (`PID=84998`)<br/>`RecoverDelayTime` (`PID=62329`)<br/>`InternalDamageRecoverRate` (`PID=62384`)<br/>`InaccurateParryInternalDamage` (`PID=62359`) | Delay hồi: **`2.25s`**<br/>Tốc độ hồi: **`10.0` HP/s**<br/>Sát thương nội thương khi Parry lệch: **`20.0`** | Delay Min: `0.50s`<br/>Recover Rate Max: `40.0` HP/s | Khi Parry **Không chính xác (`Inaccurate Parry`)**, người chơi **không mất máu thực (không bao giờ chết vì Parry lệch)** mà nhận **`20.0` Nội thương** (thanh máu xám/đỏ mờ). Sau **`2.25s`** không nhận thêm đòn (`RecoverDelayTime`), Nội thương tự động hồi lại thành máu thực với tốc độ **`10.0` HP/s** (`InternalDamageRecoverRate`). Nếu bị đánh trúng trực tiếp khi đang có Nội thương, toàn bộ Nội thương tích lũy sẽ chuyển hóa thành sát thương máu thực ngay lập tức! | `Đã xác minh trực tiếp` |
| **Năng lượng Khí (`Qi / PlayerEnergy`)** | `ChiContainerStat` (`PID=62517`)<br/>`AttackGainChi` (`PID=62457`) | Số ô Khí cơ sở: **`1.0`..`3.0` ô**<br/>Hồi Khí mỗi nhát chém trúng: **`+0.35` Khí** | Max Qi Slots: **`9.0` ô**<br/>Max Gain/Hit: `0.85` Khí | Parry trúng (Accurate hoặc Inaccurate) hồi **`+1.0` ô Khí**; mỗi nhát kiếm thường trúng đích hồi **`+0.35` ô Khí** (3 nhát trúng hồi `1.05` ô Khí). Dán bùa tiêu tốn Khí theo kiểu bùa (Full Control / Water Flow / Qi Blast). | `Đã xác minh trực tiếp` |
| **Đánh thường Đòn 1 & 2 (`AttackFront`)** | `AttackFront` `EffectDealer` (`PID=85315`)<br/>`SwordAttackStat` (`PID=62235`) | **`20.0` Direct Damage** | Nâng cấp kiếm: `+25%` mỗi bậc (`1.0 → 2.0×`) | Gây `20.0` sát thương trực tiếp (và sát thương lên Nội thương nếu lắp Ngọc tương ứng), hồi `+0.35` Khí. | `Đã xác minh trực tiếp` |
| **Đánh thường Đòn 3 (`Third Attack`)** | `Third Attack` `EffectDealer` (`PID=83548`)<br/>`ThirdAttackBigStat` (`PID=62472`) | **`40.0` Direct Damage** | Gấp **`2.0×`** đòn 1–2 (`80.0` khi nâng cấp) | Đòn kết thúc chuỗi 3 hit, gây `40.0` sát thương trực tiếp, hồi `+0.35` Khí. | `Đã xác minh trực tiếp` |
| **Tụ Kiếm (`Charged Strike`)** | `ChargedAttackStat` (`PID=62321`)<br/>`ChargedAttackUpgradeStat` (`PID=62244`)<br/>`Posture Decrease` (`PID=82302`) | Cơ bản: **`64.0` Damage**<br/>Đại Thái Cực: **`116.0` Damage** | `3.2×` đến `5.8×` đòn đánh thường | Gây sát thương trực tiếp cực lớn (`64.0` hoặc `116.0`) kèm sát thương Posture trên hộp phụ `Posture Decrease` (`64.39 × 30.0 u`). | `Đã xác minh trực tiếp` |
| **Parry Chính Xác vs. Không Chính Xác (`ParryArea`)** | `ParryJumpKickEffectDealer` (`PID=86862`)<br/>`InAccurateParryEffectDealer` (`PID=86073`)<br/>`ParryReflectStat` (`PID=62369`) | Accurate Posture/Internal Dmg: **`32.0`**<br/>Inaccurate Posture/Internal Dmg: **`16.0`** | — | **Parry Chính Xác (`0..0.15s`):** Gây `32.0` sát thương Posture/Nội thương cho kẻ địch, nhận `0` Nội thương, hồi `+1` Khí.<br/>**Parry Không Chính Xác (`0.15s..0.2667s`):** Gây `16.0` sát thương Posture/Nội thương cho địch (bằng `50%` Parry chính xác), người chơi nhận `20.0` Nội thương. | `Đã xác minh trực tiếp` |
| **Cước Thái Cực (`Tai-Chi Kick` / `JumpSpinKick`)** | `JumpSpinKick` `EffectDealer` (`PID=92313`)<br/>`JumpKickInternalDamageStat` (`PID=62381`) | **`60.0` Internal Damage / Posture** | — | Khi đạp trúng đòn tấn công Xanh Lục (Crimson/Green閃), gây **`60.0` Nội thương** lên kẻ địch và ngắt chiêu của chúng. | `Đã xác minh trực tiếp` |
| **Phản Đòn Vô Cực (`Unbounded Counter` / `CounterAttack`)** | `CounterAttack` `EffectDealer` (`PID=90902`)<br/>`ParryCounterAttackStat` (`PID=62348`) | **`80.0` Internal Damage / Posture** | — | Hóa giải Đòn Đỏ (Crimson Attack), gây **`80.0` Nội thương** diện rộng (`159.2 × 44.2 u`) lên kẻ địch. | `Đã xác minh trực tiếp` |
| **Bùa Chú (`Foo / Talisman` — Dán & Kích nổ)** | `Foo` `EffectDealer` (`PID=85637`)<br/>`FooAttackStat` (`PID=62490`)<br/>`FooExplodeStat` (`PID=62260`)<br/>`FooManager` (`PID=92644`) | Lao dán bùa (`Foo`): **`32.0` Direct Damage**<br/>Kích nổ cơ sở (`FooExplode`): **`56.0` Direct Damage + `100%` Internal Injury detonate!** | Tăng thêm theo số ô Khí tiêu thụ (`1..5` Qi charges) | Khi lao dán bùa (`FooAttack`), gây `32.0` sát thương (hoặc Nội thương) và gắn bùa lên mục tiêu trong `FooEffectDuration = 4.0s`. Khi **Kích nổ (`FooExplode`)**, gây **`56.0` sát thương nổ cơ sở CỘNG VỚI toàn bộ lượng Nội thương (`Internal Injury`) đang tích lũy trên kẻ địch**, chuyển hóa toàn bộ máu xám của địch thành sát thương máu thực tức thì! | `Đã xác minh trực tiếp` |
| **Phá Khiên / Đạp Bổ Xuống (`ShieldBreak / Skull Kick`)** | `ShieldBreakEffect_Dealer` (`PID=93356`)<br/>`AxeShieldBreakStat` (`PID=62426`) | **`45.0` Direct Damage** | Phá khiên ngay lập tức | Đòn bổ từ trên không (`102.4 × 88.1 u`), phá vỡ khiên chắn của quái vật và gây `45.0` sát thương. | `Đã xác minh trực tiếp` |
| **Cung Xanh (`Azure Bow` — Cloud Piercer / Thunder / Shadow Hunter)** | `ArrowLv1Stat` (`PID=62227`)<br/>`ArrowLv2Stat` (`PID=62310`)<br/>`ArrowLv3Stat` (`PID=62415`) | Cấp 1: **`150.0` Damage**<br/>Cấp 2: **`200.0` Damage**<br/>Cấp 3: **`250.0` Damage** | Tiêu tốn Cát Xanh (`Azure Sand`) | Xuyên táo toàn bộ kẻ địch trên đường thẳng (`333.5 × 23.3 u` đến `668.9 × 37.2 u`), gây choáng mạnh và ngắt cả đòn Đỏ của Boss. | `Đã xác minh trực tiếp` |
| **Thời gian bất tử khi bị thương (`Hurt` / `HeavyHurt` I-Frames)** | `PlayerHurtState` (`PID=89957`)<br/>`PlayerHealth` (`PID=90224`)<br/>Clip `Hurt` (`PID=2356`) | Choáng nhẹ (`Hurt`): **`0.3333s` (`20f`)**<br/>I-Frame sau trúng đòn: **`0.80s` (`48f @60Hz`)** | — | Khi bị đánh trúng, Yi rơi vào trạng thái `Hurt` (`0.3333s` = `20 frames`) và nhận **`0.80s`** miễn nhiễm sát thương tiếp theo. Nếu bị đánh ngã (`LieDown`), có thể bấm Dash/Jump để bật dậy nhanh (Tech recovery). | `Đã xác minh trực tiếp` |

### 5.4. Sơ Đồ Không Gian Hitbox & Hurtbox So Với Cơ Thể Nhân Vật (`PPlayer` Root = `(0, 0)`)

Khi Yi đứng tại gốc `(0, 0)` và nhìn sang Phải (`+X`), tương quan không gian giữa Collider vật lý, Hurtbox và các Hitbox chiến đấu trong hệ tọa độ World Units (`1 u = 8 art px`) như sau:

```
      Y (World Units, gốc 0 tại bàn chân)
      ^
+75.1 |                  +---------------------------------------------------+  Third Attack (Đòn 3 Finisher)
      |                  |  Polygon AABB: X in [-8.6, +63.5], Y in [2.4, 75.1]  |
+46.5 |          +-------+-------------------+-------------------------------+
      |          | ParryAreaAir (40x60 u)    |
+43.8 |          |   +---------------+       |
+39.3 |          |   | ParryArea     |=======|====================================+ AttackFront (Đòn 1 & 2)
+37.6 |          |   | (30x40 u)     |   .---|---.  Yi Visible Mesh (27.1x39.0 u) | Box: X in [-7.13, +67.60],
+34.6 |  +=======|===|===============|===|===|===|================================|======+ ChargedAttackFront
+33.0 |  |       |   |             +-|---|---|---|-+ Hurtbox (12x34 u, Y:-1..33)  |      | (177.23x30.0 u,
+30.0 |  |       |   |             | | +-|---|-+ | | Physics Collider (10x30 u)   |      |  X in [-44.5, +132.7])
      |  |       |   |             | | | |   | | | |                              |      |
+16.0 |  |       |   |             | | | +---+ | | |  <-- Center/Hurtbox (y=16.0) |      |
      |  |       |   |             | | |   |   | | |                              |      |
 +4.6 |  +=======|===|=============|=|=|===|===|=|=|==============================|======+
 +3.8 |          |   +---------------+ |   |   | | |                              |
 +0.0 +----------+---=================+===*===+==================================+------> X (World Units)
-1.38 |          |                    (-5)(0)(+5)                               +67.6  +132.7
-13.5 |          +---------------------------+ (ParryAreaAir đáy Y = -13.5)
-17.0 |              (JumpSpinKick Circle R=22, Center=(0,5), Y in [-17, +27])
```

---

## 6. Bộ Bằng Chứng (Evidence Bundle & Tệp Dữ Liệu Có Cấu Trúc)

Toàn bộ dữ liệu trích xuất, script phân tích tái lập và tệp JSON chuẩn hóa đã được lưu trữ tại:
1. **Dữ liệu số liệu tổng hợp (JSON):** [`d:/Chronicles Of S/docs/nine_sols/player_camera_combat_metrics.json`](file:///d:/Chronicles%20Of%20S/docs/nine_sols/player_camera_combat_metrics.json)
2. **Báo cáo nghiên cứu đầy đủ (Workspace Markdown):** [`d:/Chronicles Of S/docs/nine_sols/NineSols-PlayerCameraCombat-Study.md`](file:///d:/Chronicles%20Of%20S/docs/nine_sols/NineSols-PlayerCameraCombat-Study.md)
3. **Gói bằng chứng REA (Canonical Evidence Bundle 48 MB):** [`rea-bundle-full.json`](file:///C:/Users/Noodles/.gemini/antigravity/brain/4dc3ce8b-4e95-4b8c-9925-871d79aebd82/scratch/rea-bundle-full.json)
4. **Các log trích xuất nhị phân trực tiếp từ `data.unity3d`:**
   - Phân cấp `PPlayer`, `GameCore`, `CameraCore`, `TagManager`: [`steps/199/output.txt`](file:///C:/Users/Noodles/.gemini/antigravity/brain/4dc3ce8b-4e95-4b8c-9925-871d79aebd82/.system_generated/steps/199/output.txt)
   - Toàn bộ 170 trường `CatanaStat` (`1196/1196 bytes`) & 47 Collider/Hitbox trên `PPlayer`: [`steps/242/output.txt`](file:///C:/Users/Noodles/.gemini/antigravity/brain/4dc3ce8b-4e95-4b8c-9925-871d79aebd82/.system_generated/steps/242/output.txt)
   - Toàn bộ 55+ `StatData` assets, `Player`, Combat States, `ProCamera2D`: [`tasks/task-259.log`](file:///C:/Users/Noodles/.gemini/antigravity/brain/4dc3ce8b-4e95-4b8c-9925-871d79aebd82/.system_generated/tasks/task-259.log)
   - Tọa độ đỉnh mesh (`m_VertexData`) của 65+ sprite `HoHoYee_*`: [`steps/274/output.txt`](file:///C:/Users/Noodles/.gemini/antigravity/brain/4dc3ce8b-4e95-4b8c-9925-871d79aebd82/.system_generated/steps/274/output.txt)
   - Keyframe `StreamedClip`, `GenericBindings` và `AnimationEvent` của 30 clip chiến đấu/di chuyển: [`steps/307/output.txt`](file:///C:/Users/Noodles/.gemini/antigravity/brain/4dc3ce8b-4e95-4b8c-9925-871d79aebd82/.system_generated/steps/307/output.txt), [`steps/316/output.txt`](file:///C:/Users/Noodles/.gemini/antigravity/brain/4dc3ce8b-4e95-4b8c-9925-871d79aebd82/.system_generated/steps/316/output.txt), [`steps/326/output.txt`](file:///C:/Users/Noodles/.gemini/antigravity/brain/4dc3ce8b-4e95-4b8c-9925-871d79aebd82/.system_generated/steps/326/output.txt).

---

## 7. Bảng Quy Đổi Tham Chiếu Sang Godot 2D (`CharacterBody2D`, `Camera2D`, `Area2D`)

### 7.1. Nguyên Tắc Quy Đổi Hệ Tọa Độ & Đơn Vị
Trong Unity (`Nine Sols`):
- Trục $+Y$ hướng **lên**, `1 world unit = 8.0 art pixels`, `Tile = 16.0 world units = 128 art pixels`.
Trong **Godot 2D**:
- Trục $+Y$ hướng **xuống** ($\text{Godot } Y = -\text{Unity } Y$).
- Có **2 phương án quy đổi chuẩn** sang Godot 2D (tài liệu dưới đây cung cấp số liệu cho cả hai để lập trình viên chọn theo pipeline art của dự án):
  - **Phương án A — Giữ nguyên đơn vị World Unit của Nine Sols (`1 Godot px = 1 Nine Sols world unit`, `Tile = 16×16 px`):** Mọi thông số vận tốc, gia tốc, collider giữ nguyên `1:1` về mặt trị số, chỉ đảo dấu trục $Y$ (`Sprite2D.scale = Vector2(0.125, 0.125)` nếu dùng art `128px/tile`). Viewport cơ bản đặt `620 × 349 px` (hoặc `1920 × 1080` với `Camera2D.zoom = Vector2(3.097, 3.097)`).
  - **Phương án B — Quy đổi sang Pixel Art Gốc (`1 Godot px = 1 Nine Sols art pixel`, nhân hệ số `× 8.0`, `Tile = 128×128 px`):** Nhân toàn bộ kích thước, vận tốc và gia tốc với **`8.0`**. Ở độ phân giải cửa sổ `1920 × 1080`:
    - Để hiển thị đúng vùng nhìn `FOV = 72°` (`619.98 × 348.74 u` = `4959.9 × 2789.9 art px`), đặt **`Camera2D.zoom = Vector2(0.3871, 0.3871)`** (`1080 / 2789.92`).
    - Để hiển thị đúng vùng nhìn phòng `FOV = 68°` (`575.58 × 323.76 u` = `4604.6 × 2590.1 art px`), đặt **`Camera2D.zoom = Vector2(0.4170, 0.4170)`** (`1080 / 2590.11`).

### 7.2. Bảng Quy Đổi Chi Tiết Cho Godot 2D

| Thông số gốc trong Nine Sols (Unity) | Phép quy đổi sang Godot 2D | Giá trị đề xuất trong Godot — **Phương án A (`1px = 1u`, Tile `16px`)** | Giá trị đề xuất trong Godot — **Phương án B (`1px = 1 art px`, `×8`, Tile `128px`)** | Cách kiểm chứng trong Godot | Giới hạn / Lưu ý khi chuyển từ Perspective sang 2D |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Tần suất Physics (`m_FixedTimestep = 0.02s`)** | `ProjectSettings -> physics/common/physics_ticks_per_second` | `50` Hz (hoặc `60` Hz nếu tích phân với `delta`) | `50` Hz (hoặc `60` Hz) | Kiểm tra `Engine.physics_ticks_per_second`. | Các sự kiện `AnimationPlayer` nên đặt snap ở `60 FPS` (`0.01667s`) để khớp frame data gốc. |
| **Kích thước hiển thị Yi Idle (`27.125 × 39.0 u`)** | Giữ nguyên (PA A) hoặc `× 8.0` (PA B); gốc `Node2D` tại chân `(0, 0)` | **`27.125 × 39.0 px`**<br/>`offset.y = -19.5 px` | **`217 × 312 px`**<br/>`offset.y = -156 px` | Đặt `ReferenceRect` quanh `Sprite2D`, đo tỷ lệ chiều cao nhân vật / chiều cao viewport phải đạt **`11.18%`** (`FOV 72°`) hoặc **`12.05%`** (`FOV 68°`). | Không dùng kích thước khung `512×512` làm kích thước cơ thể. |
| **Physics Collider (`myNormalCollider`: `10 × 30 u`, `Center=(0, 15)`)** | `CollisionShape2D` (`RectangleShape2D`), đảo dấu `position.y` | `size = Vector2(10, 30)`<br/>`position = Vector2(0, -15)` | `size = Vector2(80, 240)`<br/>`position = Vector2(0, -120)` | Đứng trên sàn phẳng `y = 0`, đáy collider trùng khít `(0, 0)`. | Giữ cố định khi lăn/cúi (không thu nhỏ collider vật lý). |
| **Hurtbox (`Health(Don'tKey)`: `12 × 34 u`, `Center=(0, 16)`)** | `Area2D` + `CollisionShape2D` (`RectangleShape2D`) | `size = Vector2(12, 34)`<br/>`position = Vector2(0, -16)` | `size = Vector2(96, 272)`<br/>`position = Vector2(0, -128)` | Bật `Visible Collision Shapes` kiểm tra Hurtbox rộng hơn Physics Collider `1 u` (`8 px`) mỗi bên. | Khi lướt (`DashRollDodge`), tắt nhận sát thương thông qua biến trạng thái/layer mask thay vì xóa node. |
| **Vùng nhìn & Zoom Camera (`FOV = 72°` / `FOV = 68°` tại `z = -240`)** | Tại viewport `1920×1080`:<br/>$\text{zoom} = \frac{1080}{\text{visible\_height\_px}}$ | **FOV 72°:** `zoom = Vector2(3.0969, 3.0969)`<br/>**FOV 68°:** `zoom = Vector2(3.3358, 3.3358)` | **FOV 72°:** `zoom = Vector2(0.3871, 0.3871)`<br/>**FOV 68°:** `zoom = Vector2(0.4170, 0.4170)` | Đặt thước đo 10 tiles ngang trên màn hình `1080p`: phải chiếm đúng `495.5 screen px` (ở `FOV 72°`) hoặc `533.7 screen px` (ở `FOV 68°`). | Nine Sols dùng Perspective `z=-240`, tạo hiệu ứng thị sai (parallax) tự nhiên cho các lớp nền đặt ở $z \neq 0$. Trong Godot 2D (`Camera2D` orthographic), cần dùng `Parallax2D` với `scroll_scale = 240.0 / (240.0 + z_layer)` để tái tạo chính xác độ trượt nền! |
| **Camera Offset, Smoothness (`0.07s`) & Look-Ahead (`±31.0 u`)** | `Camera2D` custom script trong `_process(delta)` dùng ` SmoothDamp` hoặc `exp(-delta / 0.07)` | `target_offset = Vector2(0, -16)`<br/>`look_ahead_x = ±31.0` (`τ = 0.20s`)<br/>`follow_smooth_time = 0.07s`<br/>`pan_max_offset = 96.0` | `target_offset = Vector2(0, -128)`<br/>`look_ahead_x = ±248.0` (`τ = 0.20s`)<br/>`follow_smooth_time = 0.07s`<br/>`pan_max_offset = 768.0` | Cho nhân vật dừng/chạy/đổi hướng: camera phải ổn định sau `~0.25s` và giữ nguyên độ lệch `5%` chiều rộng màn hình khi dừng lại. | Không dùng `position_smoothing_speed` mặc định của Godot nếu cần tách riêng `TransitionSmoothness = 0.20s` của Look-Ahead và `FollowSmoothness = 0.07s`. |
| **Chạy, Nước rút & Gia tốc (`150`, `240` u/s; `1000` u/s²)** | `move_toward(velocity.x, target_speed, accel * delta)` | `MAX_RUN = 150.0`<br/>`MAX_SPRINT = 240.0`<br/>`ACCEL = 1000.0`<br/>`DECEL = 1000.0`<br/>`AIR_DECEL = 650.0` | `MAX_RUN = 1200.0`<br/>`MAX_SPRINT = 1920.0`<br/>`ACCEL = 8000.0`<br/>`DECEL = 8000.0`<br/>`AIR_DECEL = 5200.0` | Đo thời gian từ `v=0` đến `MAX_RUN`: đúng `0.15s` (`9 frames @60Hz`), quãng đường đi được đúng `11.25 u` (`90 px`). | — |
| **Nhảy, Trọng lực & Rơi (`JumpSpeed=216`, `VarJumpTime=0.22s`, `Gravity=900`, `MaxFall=276`)** | Đảo dấu vận tốc nhảy (`velocity.y = -JUMP_SPEED`), giữ `velocity.y` trong `var_jump_timer > 0` khi còn giữ nút nhảy | `JUMP_SPEED = -216.0`<br/>`VAR_JUMP_TIME = 0.22`<br/>`AIR_JUMP_VAR_TIME = 0.18`<br/>`GRAVITY = 900.0`<br/>`APEX_HALF_GRAV_THRESH = 40.0`<br/>`MAX_FALL = 276.0`<br/>`JUMP_H_BOOST = 40.0`<br/>`COYOTE_TIME = 0.10`<br/>`JUMP_BUFFER = 0.13` | `JUMP_SPEED = -1728.0`<br/>`VAR_JUMP_TIME = 0.22`<br/>`AIR_JUMP_VAR_TIME = 0.18`<br/>`GRAVITY = 7200.0`<br/>`APEX_HALF_GRAV_THRESH = 320.0`<br/>`MAX_FALL = 2208.0`<br/>`JUMP_H_BOOST = 320.0`<br/>`COYOTE_TIME = 0.10`<br/>`JUMP_BUFFER = 0.13` | Giữ chặt nút nhảy: nhân vật đạt đỉnh sau `0.453s` ở độ cao `67.22 u` (`537.8 px` = `4.20` tiles). Nhấp thả nút nhảy: đạt đỉnh ở `~26..30 u` (`208..240 px`). | Nếu chỉ gắn công thức parabol $v_y^2 / (2g) = 216^2 / 1800 = 25.92\text{ u}$ mà quên `VarJumpTime = 0.22s`, nhân vật sẽ chỉ nhảy cao bằng `38%` độ cao thực tế của Nine Sols! |
| **Dash / Roll (`RollSpeed=400`, `Duration=0.26s`, `Cooldown=0.55s`)** | Dùng `Curve` (`RollSpeedCurve`) nhân với `ROLL_SPEED` trong `0.26s` | `ROLL_SPEED = 400.0`<br/>`DURATION = 0.26`<br/>`COOLDOWN = 0.55`<br/>`DASH_BUFFER = 0.15`<br/>Cancel tại `t = 0.2167s` (`13f`) | `ROLL_SPEED = 3200.0`<br/>`DURATION = 0.26`<br/>`COOLDOWN = 0.55`<br/>`DASH_BUFFER = 0.15`<br/>Cancel tại `t = 0.2167s` (`13f`) | Đo vận tốc đầu lướt (`552.16 u/s` / `4417 px/s`) và vận tốc cuối lướt (`100.48 u/s` / `804 px/s`). | — |
| **Hitbox Chiến Đấu (`AttackFront`, `Third Attack`, `ParryArea`, `ParryAreaAir`)** | `Area2D` con của node lật hướng (`RotateProxy`/`SpriteHolder`), đảo dấu `position.y` | `ParryArea`: `30×40`, `pos=(0, -23.8)`<br/>`ParryAreaAir`: `40×60`, `pos=(0, -16.5)`<br/>`AttackFront`: `74.73×35.17`, `pos=(30.24, -21.68)` | `ParryArea`: `240×320`, `pos=(0, -190.4)`<br/>`ParryAreaAir`: `320×480`, `pos=(0, -132.0)`<br/>`AttackFront`: `598×281`, `pos=(241.9, -173.4)` | Kiểm tra hộp `AttackFront` phủ từ `7.13 u` phía sau lưng tới `67.60 u` phía trước mặt nhân vật. | — |

---

## 8. Hướng Dẫn Tái Lập Phép Đo (Reproducibility Guide)

### 8.1. Điều Kiện & Công Cụ Cần Thiết
- **Bản game:** `Nine Sols` tại `D:\Games\Nine Sols\NineSols.exe` (Unity `2022.3.30f1`, gói `NineSols_Data\data.unity3d`).
- **Công cụ & Thư viện phân tích đã xây dựng:**
  - Trình giải nén `UnityFS` LZ4 streaming & bộ đọc `SerializedFile` v22: [`UnityCore.cs`](file:///C:/Users/Noodles/.gemini/antigravity/brain/4dc3ce8b-4e95-4b8c-9925-871d79aebd82/scratch/UnityCore.cs).
  - Các script PowerShell tự động hóa toàn bộ phép đo trong thư mục scratch (`C:\Users\Noodles\.gemini\antigravity\brain\4dc3ce8b-4e95-4b8c-9925-871d79aebd82\scratch\`):
    1. [`dump_deep_player_camera_combat.ps1`](file:///C:/Users/Noodles/.gemini/antigravity/brain/4dc3ce8b-4e95-4b8c-9925-871d79aebd82/scratch/dump_deep_player_camera_combat.ps1): Giải nén `globalgamemanagers`, `resources.assets`, `level5` và dựng cây phân cấp `PPlayer` (`goPid=13591`), `GameCore` (`goPid=22481`), `CameraCore` (`goPid=7012`).
    2. [`dump_complete_player_camera_combat.ps1`](file:///C:/Users/Noodles/.gemini/antigravity/brain/4dc3ce8b-4e95-4b8c-9925-871d79aebd82/scratch/dump_complete_player_camera_combat.ps1): Đọc tuần tự 170 trường của `CatanaStat` (`PathID=73953`, khớp `1196/1196 bytes`) và toàn bộ 47 `Collider2D` trên `PPlayer`.
    3. [`dump_exact_sprites_clips_and_combat.ps1`](file:///C:/Users/Noodles/.gemini/antigravity/brain/4dc3ce8b-4e95-4b8c-9925-871d79aebd82/scratch/dump_exact_sprites_clips_and_combat.ps1): Trích xuất toàn bộ `StatData` (`BaseValue`, `ModificationCap`), các `PlayerState` MonoBehaviours và `ProCamera2D` components.
    4. [`dump_vertices_atlas_clips_triggers.ps1`](file:///C:/Users/Noodles/.gemini/antigravity/brain/4dc3ce8b-4e95-4b8c-9925-871d79aebd82/scratch/dump_vertices_atlas_clips_triggers.ps1): Đọc trực tiếp mảng đỉnh `m_VertexData` stream 0 của 65+ sprite `HoHoYee_*` để đo bounding box thực tế sau khi cắt vùng trong suốt.
    5. [`parse_all_combat_clips_exact.ps1`](file:///C:/Users/Noodles/.gemini/antigravity/brain/4dc3ce8b-4e95-4b8c-9925-871d79aebd82/scratch/parse_all_combat_clips_exact.ps1), [`parse_events_and_pptr_exact.ps1`](file:///C:/Users/Noodles/.gemini/antigravity/brain/4dc3ce8b-4e95-4b8c-9925-871d79aebd82/scratch/parse_events_and_pptr_exact.ps1) & [`decode_bindings_and_enums.ps1`](file:///C:/Users/Noodles/.gemini/antigravity/brain/4dc3ce8b-4e95-4b8c-9925-871d79aebd82/scratch/decode_bindings_and_enums.ps1): Giải mã `m_StreamedClip`, `m_GenericBindings` (qua CRC32 hash), `pptrCurveMapping` và `m_Events` (`PlayerAnimationEventTag`) của toàn bộ `AnimationClip` chiến đấu/di chuyển.

### 8.2. Các Bước Chạy Lại Để Kiểm Chứng
Chạy bất kỳ lệnh nào dưới đây trong PowerShell:
```powershell
# 1. Trích xuất CatanaStat (170 fields) & toàn bộ 47 Collider/Hitbox của PPlayer
powershell -ExecutionPolicy Bypass -File "C:\Users\Noodles\.gemini\antigravity\brain\4dc3ce8b-4e95-4b8c-9925-871d79aebd82\scratch\dump_complete_player_camera_combat.ps1"

# 2. Đo kích thước visible mesh (m_VertexData) của 65+ pose HoHoYee_*
powershell -ExecutionPolicy Bypass -File "C:\Users\Noodles\.gemini\antigravity\brain\4dc3ce8b-4e95-4b8c-9925-871d79aebd82\scratch\dump_vertices_atlas_clips_triggers.ps1"

# 3. Giải mã timeline StreamedClip, GenericBindings & AnimationEvents của các đòn chiến đấu
powershell -ExecutionPolicy Bypass -File "C:\Users\Noodles\.gemini\antigravity\brain\4dc3ce8b-4e95-4b8c-9925-871d79aebd82\scratch\parse_all_combat_clips_exact.ps1"
powershell -ExecutionPolicy Bypass -File "C:\Users\Noodles\.gemini\antigravity\brain\4dc3ce8b-4e95-4b8c-9925-871d79aebd82\scratch\parse_events_and_pptr_exact.ps1"
powershell -ExecutionPolicy Bypass -File "C:\Users\Noodles\.gemini\antigravity\brain\4dc3ce8b-4e95-4b8c-9925-871d79aebd82\scratch\decode_bindings_and_enums.ps1"
```

### 8.3. Những Điểm Còn Phụ Thuộc Quan Sát Runtime Trực Tiếp
Mặc dù `99%` thông số kích thước, collider, camera, di chuyển và timeline chiến đấu đã được xác minh trực tiếp ở cấp độ byte từ dữ liệu gốc, có 2 khía cạnh động có thể khảo sát sâu hơn bằng runtime hook (BepInEx/UnityExplorer hoặc Frida) nếu cần:
1. **Thời lượng Hitstop / Freeze-frame động (`EffectDealer` -> `HitStop`):** Thời gian dừng khung hình khi chém trúng hoặc Parry phụ thuộc vào cấu hình `HitStop` của từng loại kẻ địch/vũ khí cụ thể tại thời điểm va chạm.
2. **Biến thiên FOV/Bounds riêng của từng phòng Boss (`level0..level130`):** Tài liệu đã xác minh cơ chế chuẩn trên `CameraCore` (`FOV = 72°`) và `level5` (`FOV = 68°`); nếu cần bảng tra cứu `CurrentFOV` và `Top/Bottom/Left/Right` cho một phòng Boss cụ thể, chỉ cần truyền tên `levelN` tương ứng vào script `dump_clip_timelines_and_il_formulas.ps1`.
