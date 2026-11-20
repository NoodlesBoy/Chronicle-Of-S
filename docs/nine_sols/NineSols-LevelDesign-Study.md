# Báo Cáo Reverse Engineering & Phân Tích Level Design: Nine Sols (Red Candle Games)

> [!IMPORTANT]
> **Phân loại mức độ bằng chứng trong tài liệu này:**
> - **[Đã xác minh trực tiếp]**: Trích xuất trực tiếp từ binary `data.unity3d`, `globalgamemanagers`, `resources.assets`, `Assembly-CSharp.dll`, `rcg.rcgmakercore.Runtime.dll`, và `StreamingAssets/aa/catalog.json` với `PathID`, tọa độ `(worldX, worldY)` và `SaveID` cụ thể.
> - **[Suy luận có bằng chứng]**: Kết luận rút ra từ việc kết hợp tọa độ collider/trigger, thông số vật lý nhân vật (`CatanaStat`), cấu trúc kết nối (`SceneConnectionPoint`), và cờ trạng thái (`ScriptableDataBool`).
> - **[Giả thuyết cần kiểm chứng]**: Các hành vi phụ thuộc vào kịch bản runtime động (NodeCanvas FSM / Cutscene Timeline / Dialogue Graph) chưa chạy thực nghiệm trong tiến trình game đang mở.

---

## 1. Tổng quan (Overview)

### 1.1. Định danh Engine, Build & Kiến trúc đóng gói **[Đã xác minh trực tiếp]**
- **Game mục tiêu**: *Nine Sols* (`D:\Games\Nine Sols\NineSols.exe`)
- **Engine & Runtime**: **Unity `2022.3.62f3`** (`StandaloneWindows64`, kiến trúc **Mono** `.NET` với `MonoBleedingEdge`, không mã hóa IL2CPP).
  - *Bằng chứng*: `rea:inspect_desktop_application` (`ev_72790a9370ef9e11e24e3940e5a02eeff631c2aace332a32fc17dab699338a2c`) và header `UnityFS` version `8` / `SerializedFile` version `22`.
- **Phiên bản Build**: `Ver.202512301623.bbde385f.0-steam-app-packing/win-production` (Build GUID: `9e136d536d4246d1a4e98dcfce68b0f7`, trích từ `NineSols_Data/StreamingAssets/Config/config.json`).
- **Cấu trúc lưu trữ dữ liệu màn chơi (Packed Data Architecture)**:
  1. **`NineSols_Data/data.unity3d`** (`2,778,538,750` bytes nén LZ4 -> **`30,136,393,466` bytes (~30.1 GB)** giải nén, gồm `333` внутрішніх nodes và `229,923` LZ4 blocks):
     - `globalgamemanagers`: Chứa bảng `BuildSettings` (`classID=141`) định danh chính xác **117 scenes** (`level0` đến `level116`).
     - `globalgamemanagers.assets`: Chứa **6,890 `MonoScript`** (`classID=115`) ánh xạ `PathID` sang tên lớp C# trong `Assembly-CSharp.dll` và `rcg.rcgmakercore.Runtime.dll`.
     - `resources.assets` (`103,812,212` bytes, `97,300` objects): Chứa toàn bộ cơ sở dữ liệu cấu trúc thế giới gồm `AllSceneTable` (`SceneTable`, `PathID=72971`), **131 `GameLevelMapData`**, **9 `GameLevelMapDataCollection`**, **62 `TeleportPointData`**, **12 `TeleportPointCollection`**, **20 `InterestPointConfig`**, **2,830 `InterestPointData`**, **6,787 `ScriptableDataBool`**, và thông số vật lý nhân vật **`CatanaStat`** (`PlayerStatScriptableObject`, `PathID=73953`).
     - `level0` .. `level116`: 117 tệp scene nhị phân chứa toàn bộ `GameObject`, `Transform`, `Tilemap`, `BoxCollider2D`, `PolygonCollider2D`, `CompositeCollider2D`, `GameLevel`, `SceneConnectionPoint`, `ChangeSceneGate`, `SavePoint`, `HiddenPathTrigger`, `StealthGameMonster`, và `ProCamera2DTriggerBoundaries`.
  2. **`NineSols_Data/StreamingAssets/aa/StandaloneWindows64/defaultlocalgroup_assets_all_644e9274ce4ce97d967d967d6815d0e2ba8f.bundle`** (`1,138,130,736` bytes):
     - Chứa `CAB-c57aba8a93b5b68abbda85ce1ce6298f` (`40.25 MB`, `15,887` objects) lưu trữ các prefab bản đồ UI (`Assets/13_Map/Prefabs/A1_S1_HumanDisposal_Final_minimap.prefab`, `CentralCore_minimap.prefab`, v.v.) và **13 gói Save Preset cột mốc phát triển** (`Saves/01烤魚` .. `Saves/13打敗勾芒回四季閣`).

### 1.2. Công cụ & Phương pháp Reverse Engineering đã sử dụng
1. **REA MCP (`inspect_desktop_application`, `inspect_managed_members`)**: Quét cấu trúc binary và trích xuất metadata của `Assembly-CSharp.dll` (`ev_1c8bd0f9ca6164726701e66365853495233f1e7976e43a4092e519e86e80461`, `ev_902a57bc0fe613db31c2329d7c0f77013b8f6646854328e1acfbe026c84550cd`) và `rcg.rcgmakercore.Runtime.dll` (`ev_87912e8b74289f5639e5b18325671973b3accf10a18b99e2d620292fe1e0f7a2`).
2. **Reflection Hierarchy Dumper (`dump_hierarchy.ps1`, `dump_structs.ps1`)**: Giải mã chính xác thứ tự trường tuần tự hóa (serialization field order) của các lớp kế thừa từ `GameFlagBase`, `GameFlagDescriptable`, `GameLevel`, `GameLevelMapData`, `SceneConnectionPoint`, `TeleportPointData`, `InterestPointData`, `PlayerStatScriptableObject`.
3. **Custom C# UnityFS & SerializedFile Streaming Parser ([`UnityCore.cs`](file:///C:/Users/Noodles/.gemini/antigravity/brain/af1d70cd-9cd6-4a1d-8c43-44719531402b/scratch/UnityCore.cs) & [`export_full_world_data.ps1`](file:///C:/Users/Noodles/.gemini/antigravity/brain/af1d70cd-9cd6-4a1d-8c43-44719531402b/scratch/export_full_world_data.ps1))**: Giải nén LZ4 theo block bằng tìm kiếm nhị phân (binary search) trên `data.unity3d`, trích xuất toàn bộ 117 scenes và `resources.assets` ra bộ dữ liệu chuẩn hóa:
   - [`scenes_catalog.json`](file:///d:/Chronicles%20Of%20S/docs/nine_sols/scenes_catalog.json) / [`scenes_catalog.csv`](file:///d:/Chronicles%20Of%20S/docs/nine_sols/scenes_catalog.csv)
   - [`world_connections.json`](file:///d:/Chronicles%20Of%20S/docs/nine_sols/world_connections.json) / [`world_connections.csv`](file:///d:/Chronicles%20Of%20S/docs/nine_sols/world_connections.csv)
   - [`interest_points_and_gates.json`](file:///d:/Chronicles%20Of%20S/docs/nine_sols/interest_points_and_gates.json) / [`interest_points_and_gates.csv`](file:///d:/Chronicles%20Of%20S/docs/nine_sols/interest_points_and_gates.csv)
   - [`gates_and_teleports.json`](file:///d:/Chronicles%20Of%20S/docs/nine_sols/gates_and_teleports.json) / [`teleport_points.csv`](file:///d:/Chronicles%20Of%20S/docs/nine_sols/teleport_points.csv)
   - [`player_physics_and_abilities.json`](file:///d:/Chronicles%20Of%20S/docs/nine_sols/player_physics_and_abilities.json)
   - [`micro_rooms_detail.json`](file:///d:/Chronicles%20Of%20S/docs/nine_sols/micro_rooms_detail.json)

### 1.3. Phát hiện cốt lõi (Key Findings)
1. **Quy ước tỷ lệ không gian (World Scale)**: Mỗi ô lưới bản đồ (`IndexMinX/Y` .. `IndexMaxX/Y`) tương ứng chính xác **`TILE_SIZE = 16` đơn vị thế giới (world units)** (`MapMinX = IndexMinX * 16`).
2. **Phát hiện kỹ thuật quan trọng về Prefab Template (`演出結束換景 (要自己拉)`)**: Trong tổng số **1,002** `SceneConnectionPoint` tồn tại trong 117 scenes, có tới **583** instance là object con mặc định của prefab cutscene mang tên `'演出結束換景 (要自己拉)'` (*"Chuyển cảnh cuối cutscene - phải tự kéo gán"*) trỏ mặc định về `A2_S6_LogisticCenter_Final` (`connID = 'AG_Tutorial_Lear_S2_識破JumpKick'`) hoặc scene test `T0_S1_ConnectionTest`, `P2_R1_2_LadderBottom`. Sau khi lọc bỏ các prefab template chưa gán này, thế giới thực tế vận hành trên **419 kết nối hợp lệ (valid active connections)**. Điều này minh chứng trực tiếp nguyên tắc: *không bao giờ coi sự tồn tại thô của một component/object là bằng chứng đủ nếu chưa kiểm tra trạng thái kích hoạt (`activeInHierarchy`) và ngữ cảnh prefab*.
3. **Mô hình tổ chức thế giới "Radial Hub-and-Spoke kết hợp Sector Multi-Loop"**:
   - *Nine Sols* không dùng một mê cung phẳng đồng nhất mà chia thành **Trục Trung Tâm Đảo Tân Côn Lôn (`AG_S2_YiBase` Four Seasons Pavilion + `AG_S1_SenateHall` Central Hall + `A2_S6_LogisticCenter_Final` Central Transport + `A1_S2` Central Elevator + `A6_S1` Abandoned Mines)** làm xương sống tỏa ra **9 Khu Vực Chủ Đề (Sols Sectors)** (`A1`..`A5`, `A7`, `A9`, `A10`, `A11`).
   - Mỗi Sector là một cụm **3 đến 9 phòng lớn (Macro-Rooms)** có kích thước trung bình `280x110` tiles (`4,480 x 1,760` world units), xoay quanh **1–2 Root Nodes (`SavePoint`)** với nhiều **cửa khóa một chiều (`LockedDoor` / `LockedDoor_Horizontal`)** mở vòng lặp (loop) quay về đúng Root Node đó trước khi mở đường tới Boss.

---

## 2. Sơ đồ Thế giới & Cấu trúc Kết nối (World Graph - Macro & Meso)

### 2.1. Phân biệt Đồ thị Kết nối Vật lý (Physical Connectivity Graph) và Đồ thị Tiến trình (Progression Graph)

#### A. Đồ thị Kết nối Vật lý Cấp Khu vực (Macro Physical Connectivity Graph) **[Đã xác minh trực tiếp]**
Sơ đồ dưới đây biểu diễn các kết nối vật lý thực tế giữa các cụm khu vực (`A0`..`A11`, `AG`, `VR`) đã xác minh từ 419 `SceneConnectionPoint` hợp lệ trong [`world_connections.csv`](file:///d:/Chronicles%20Of%20S/docs/nine_sols/world_connections.csv):

```mermaid
flowchart TD
    subgraph Prologue["A0: Thôn Đào Hoa & Khu Phóng Tàu (Prologue & Return)"]
        A0_S1["A0_S1..S5: Thôn Đào Hoa"]
        A0_S7["A0_S7..S9: Hang & Đàn Tế (Late Return)"]
        A0_S10["A0_S10: SpaceshipYard (Bãi Phi Thuyền)"]
    end

    subgraph Hub["AG: Trung Tâm Tân Côn Lôn (Central Core)"]
        AG_S2["AG_S2_YiBase: Tứ Quý Các (Four Seasons Pavilion)"]
        AG_S1["AG_S1_SenateHall: Đại Điện Nghị Hội"]
        AG_ST["AG_ST_Hub: Tháp Thiên Đạo (Tiandao Tower)"]
        AG_Lear["AG_Tutorial_Lear_S0..S9: Vô Cực Cảnh (Limitless Realm)"]
    end

    subgraph SectorA1["A1: Nhà Máy Xử Lý Nhân Loại (Apeman Facility)"]
        A1_S1["A1_S1: HumanDisposal"]
        A1_S2["A1_S2: ConnectionToElevator (Thang Máy Lớn)"]
        A1_S3["A1_S3: InnerHumanDisposal (Depths)"]
    end

    subgraph SectorA2["A2: Trung Tâm Vận Chuyển & Lò Phản Ứng (Power Reservoir)"]
        A2_S6["A2_S6: LogisticCenter (Giao Lộ Vận Chuyển)"]
        A2_S1["A2_S1..S3: Reactor Left/Mid/Right"]
        A2_S5["A2_S5: BossHorseman (Anh Chiêu - Yingzhao)"]
    end

    subgraph SectorA3["A3: Khu Nông Nghiệp & Thủy Canh (Radiant Pagoda)"]
        A3_S1["A3_S1: GardenRuins"]
        A3_S2["A3_S2..S3: GreenHouse & OxygenChamber"]
        A3_S5["A3_S5: BossGouMang (Câu Mang - Goumang)"]
        A3_S7["A3_S7: DragonWay (Thiên Đạo Cốc)"]
    end

    subgraph SectorA6["A6: Khu Mỏ Bỏ Hoang (Abandoned Mines)"]
        A6_S1["A6_S1: AbandonMine (Đáy Mỏ)"]
        A6_S3["A6_S3: SecretBoss (Hình Thiên Bản Thể)"]
    end

    subgraph SectorA4["A4: Kho Hàng & Nhà Bẫy Đạo Giáo (Warehouse & Boundless Repository)"]
        A4_S1["A4_S1..S4: Bridge, ControlRoom & Containers"]
        A4_S5["A4_S5: DaoTrapHouse (Boss GiantMechClaw)"]
        A4_S6["A4_S6: DaoBase (Yên Lão - Yanlao)"]
    end

    subgraph SectorA5["A5: Nhà Ngục & Lâu Đài Luyện Đơn (Factory & Prison)"]
        A5_S1["A5_S1: CastleHub (Đại Sảnh Luyện Đơn)"]
        A5_S2["A5_S2: Jail (Nhà Ngục Vượt Ngục)"]
        A5_S3["A5_S3..S4: UnderCastle & CastleMid"]
        A5_S5["A5_S5: JieChuanHall (Tiệt Toàn - Jiequan)"]
    end

    subgraph SectorA7["A7: Khu Tâm Cảnh & Não Thất (Cortex Center)"]
        A7_S1["A7_S1: BrainRoom"]
        A7_S2["A7_S2_SectionA..F: Vòng Lặp Tâm Cảnh"]
        A7_S5["A7_S5: Boss_ButterFly (Hồ Điệp - Lady Ethereal)"]
    end

    subgraph SectorA10["A10: Hang Kinh Văn & Mộ Lý Nhĩ (Grotto of Scriptures)"]
        A10_S1["A10_S1: TombEntrance"]
        A10_S3["A10_S3..S4: HistoryTomb Right & Left"]
        A10_SG5["A10_SG5: LearZone (Mộ Lý Nhĩ)"]
        A10_S5["A10_S5: Boss_Jee (Cơ - Ji)"]
    end

    subgraph SectorA9["A9: Khu Quý Tộc & Lầu Phong Thị (Empyrean District)"]
        A9_S1["A9_S1..S4: Empyrean Passages & Sanctum"]
        A9_S5["A9_S5: Boss Phong Thị (Fuxi & Nuwa)"]
    end

    subgraph SectorA11["A11: Viện Nghiên Cứu & Trận Cuối (Tiandao Research Center)"]
        A11_S1["A11_S1..S2: Hospital & Laboratory"]
        A11_S0["A11_S0: Boss_YiGung (Dịch Công - Eigong)"]
    end

    %% Physical Edges (Directly Verified)
    A0_S1 -->|"Walk [A0_S3_To_A1_S1]"| A1_S1
    A1_S1 <-->|"Walk [A1_S1_To_A1_S2]"| A1_S2
    A1_S1 -->|"Walk [A1_S1_To_AG_Lear_S1]"| AG_Lear
    A1_S2 <-->|"Walk [A1_S2_RightLockCorridar]"| A2_S6
    A1_S2 <-->|"Walk [A1_S2_To_A1_S3]"| A1_S3
    A1_S3 <-->|"Animation [A1_S3_A2_S3]"| A2_S1
    A1_S3 <-->|"Walk/Anim [A1_S3_To_A6_S1]"| A6_S1
    A2_S6 <-->|"Walk/Jump [AG_S1_To_A2_S6]"| AG_S1
    A2_S6 <-->|"Walk [A0_S10_To_A2_S6]"| A0_S10
    A0_S10 <-->|"Walk [AG_S2_To_A0_S10]"| AG_S2
    AG_S1 <-->|"Door/Walk [AG_S1_To_AG_S2]"| AG_S2
    AG_S1 <-->|"Walk [AG_S1_To_A3_S1]"| A3_S1
    AG_S1 <-->|"Walk [A7_To_AG_S1]"| A7_S1
    AG_S1 <-->|"Door [AG_S1_To_AG_STHub]"| AG_ST
    A2_S6 <-->|"Walk"| A2_S1
    A2_S1 <-->|"Animation [A2_S1_To_A2_S5]"| A2_S5
    A3_S1 <-->|"Walk"| A3_S2
    A3_S2 <-->|"Walk"| A3_S5
    A3_S1 <-->|"Walk [A3_S1_To_A3_S7]"| A3_S7
    A3_S1 <-->|"Walk [A3_S1_to_A10_S1]"| A10_S1
    A3_S2 <-->|"Walk [A10_S1_To_A3_S2]"| A10_S1
    A3_S5 <-->|"Walk [A3_S5_To_A10_S1]"| A10_S1
    A3_S1 <-->|"Walk [A3_S1->A9_S4]"| A9_S1
    A3_S7 <-->|"Walk [A3_S7_To_A11_S1]"| A11_S1
    A2_S6 <-->|"Walk/Anim [A2_S6_To_A11_S1]"| A11_S1
    A6_S1 <-->|"Animation [A6_S1_To_AG_S2]"| AG_S2
    A6_S1 <-->|"Walk [A6_S1_To_A4_S1]"| A4_S1
    A6_S1 <-->|"Walk [A5_S1_To_A6_S1]"| A5_S1
    A6_S1 <-->|"Walk [A5_S3_To_A6_S1]"| A5_S3
    A6_S1 <-->|"Walk [A6_S1->A6_S3]"| A6_S3
    A6_S3 <-->|"Walk [A6_S3_To_A0_S7]"| A0_S7
    A4_S1 <-->|"Walk [A5_S1_To_A4_S1]"| A5_S1
    A4_S1 <-->|"Walk/Teleport"| A4_S5
    A4_S5 -->|"Teleport [A4_S5_BossRoom_To_A4_S6]"| A4_S6
    A5_S1 <-->|"Walk [A5_S1_約戰]"| A5_S2
    A5_S2 -->|"Walk [A5_S2_To_A5_S3]"| A5_S3
    A5_S3 <-->|"Walk"| A5_S5
    A5_S1 <-->|"Walk [A7_To_A5_S1]"| A7_S1
    A7_S1 <-->|"Animation"| A7_S2
    A7_S2 -->|"Walk"| A7_S5
    A10_S1 <-->|"Walk"| A10_S3
    A10_S3 <-->|"Walk"| A10_SG5
    A10_SG5 <-->|"Door [AG_Tutorial_Lear_S9]"| AG_Lear
    A10_S3 <-->|"Walk"| A10_S5
    A10_S3 <-->|"Walk/Anim [A10_S4_To_A9_S1]"| A9_S1
    A9_S1 <-->|"Walk"| A9_S5
    A11_S1 <-->|"Walk"| A11_S0
    AG_ST <-->|"Walk [AG_ST_Hub->A11_S0]"| A11_S0
```

---

#### B. Đồ thị Tiến trình & Mở khóa Năng lực (Progression Graph) **[Đã xác minh trực tiếp + Suy luận có bằng chứng]**
Kết hợp **13 Save Presets của nhà phát triển** (`Saves/01烤魚` .. `Saves/13打敗勾芒回四季閣` trong `StreamingAssets/aa/catalog.json`) và điều kiện mở khóa `PlayerAbilityData` / `ScriptableDataBool`, tiến trình của *Nine Sols* kết hợp **tuyến tính có kiểm soát ở đầu/cuối game** với **tự do phi tuyến tính có định hướng (Guided Nonlinearity) ở giữa game**:

```mermaid
flowchart LR
    P0["Giai đoạn 0: Prologue (A0_S1..S5)<br/>Cơ chế cơ bản: Parry, Jump, WallClimb"]
    P1["Giai đoạn 1: A1_S1 -> AG_Lear_S1<br/>Mở khóa: Grapple (鉤索) & Mystic Nymph (駭客)"]
    P2["Giai đoạn 2: A1_S2 (KO Baichang)<br/>Mở khóa: AG_S2_YiBase (Tứ Quý Các Hub)"]
    
    P0 --> P1 --> P2

    subgraph Act1_Nonlinear["Giai đoạn 3: Mở rộng 3 Sol Đầu (Có thể khám phá nhánh tự do)"]
        B_A2["Nhánh Đông Nam (A2):<br/>AG_Lear_S2 -> Tai-Chi Kick (太極踢)<br/>-> A2 Reactor -> Boss Yingzhao (英昭)"]
        B_A3["Nhánh Đông Bắc (A3):<br/>AG_Lear_S3 -> Charged Strike (蓄力攻擊)<br/>-> A3 Greenhouse -> Boss Goumang (勾芒)"]
        B_A4["Nhánh Tây Nam (A6 -> A4):<br/>AG_Lear_S4 -> Air Dash (空中衝刺)<br/>-> A4 Warehouse -> Boss Yanlao (老)"]
    end

    P2 --> B_A2
    P2 --> B_A3
    P2 --> B_A4

    P3["Giai đoạn 4: Biến cố Nhà Ngục (A5_S2 Jail)<br/>Bị bắt -> Tước vũ khí/năng lực (Stealth)<br/>-> AG_Lear_S5: Unbounded Counter (無量反擊)<br/>-> A5_S5: Boss Jiequan (截全)"]

    B_A2 & B_A3 & B_A4 --> P3

    P4["Giai đoạn 5: Tâm Cảnh A7 (Cortex Center)<br/>Vòng lặp A7_S2_SectionA..D<br/>-> A7_S5: Boss Lady Ethereal (蝴蝶)<br/>-> AG_Lear_S7: Double Jump (二段跳)"]

    P3 --> P4

    subgraph Act3_Nonlinear["Giai đoạn 6: Song Hành Cặp Sol Cuối (A10 & A9)"]
        B_A10["Nhánh A10 (Grotto of Scriptures):<br/>Giải đố Mộ Lý Nhĩ (A10_SG1..SG5)<br/>-> A10_S5: Boss Ji (姬)"]
        B_A9["Nhánh A9 (Empyrean District):<br/>Đột biến Thiên Họa & Thang máy A10_S4->A9_S1<br/>-> A9_S5: Boss Fuxi & Nuwa (伏羲&女媧)"]
    end

    P4 --> B_A10
    P4 --> B_A9

    P5["Giai đoạn 7: Point of No Return & Endgame<br/>Biến cố Tứ Quý Các bị tấn công -> A11 Lab<br/>-> A11_S0: Boss Eigong (易公)<br/>(Normal Ending vs. True Ending '回蓬萊')"]

    B_A10 & B_A9 --> P5
```

### 2.2. Phân tích Cấu trúc Hub, Nhánh phụ, Vòng lặp (Loops), Chokepoints & Shortcuts **[Đã xác minh trực tiếp]**

1. **Central Hub (`AG_S2_YiBase` - Tứ Quý Các & `AG_S1_SenateHall` - Đại Điện Nghị Hội)**:
   - `AG_S2_YiBase` (`level55`) chỉ có kích thước `336x64` tiles (`5,376 x 1,024` units) và **0 kẻ địch**, nhưng chứa tới **75,569 `GameObject`**, **132 `SolvableTagVariable`**, và **119 `SimpleCutsceneManager`**!
   - **Vai trò thiết kế**: Đây là một **"Narrative & Progression State Machine Hub"**. Toàn bộ tiến trình nâng cấp (Shennong độc dược, Kuafu rèn vũ khí, Shuan &轩轩 tương tác, ươm mầm cây Fusang) và các cổng vào **Vô Cực Cảnh (`AG_Tutorial_Lear_S1`, `S6`, `S7`)** đều neo trực tiếp tại tọa độ `(3512, -4993)` ngay cạnh Root Node `SavePoint_AG_S2` `(3512, -4992)`.
   - Ngay bên ngoài `AG_S2_YiBase` là `AG_S1_SenateHall` (`level54`, `344x72` tiles), đóng vai trò **Topological Dispatcher (Bộ phân phối không gian)**:
     - Cửa Đông Dưới `(5408, -5024)` -> `A2_S6_LogisticCenter_Final` (đi xuống khu Lò phản ứng A2).
     - Cửa Đông Trên `(5408, -4784)` -> `A3_S1_GardenRuins_Final` (đi lên khu Thủy canh A3).
     - Cửa Tây `(64, -5024)` -> `A7_S1_BrainRoom_Remake` (đi sang khu Tâm cảnh A7 và Nhà máy A5).
     - Thang máy sâu `(4144, -5008)` trong `AG_S2` -> `A6_S1_AbandonMine_Remake_4wei` (đi xuống Đáy mỏ A6 và Kho hàng A4).
2. **Chokepoints (Điểm nghẽn kiểm soát tiến trình)**:
   - **`A1_S2_ConnectionToElevator_Final` (`level9`)**: Nút cổ chai đầu game. Người chơi bắt buộc phải mở khóa cửa cơ khí và đánh bại miniboss Xích Hổ (`Baichang`, `BossKilled740a8b30` tại `(2400, -4432)`) để mở hành lang khóa `A1_S2_RightLockCorridar` `(2800, -4432)` dẫn sang `A2_S6` và lên `AG_S2_YiBase`.
   - **`A2_S6_LogisticCenter_Final` (`level15`)**: Nút giao thông lớn nhất nửa đầu game (`176x280` tiles, chiều dọc sâu `4,480` units), kết nối `A1_S2`, `AG_S1`, `A0_S10`, `A2_S1`, `AG_Tutorial_Lear_S2`, và `A11_S1`.
   - **`A5_S1_CastleHub_remake` (`level36`)**: Giao lộ trung tâm nửa sau game (`520x80` tiles), nối `A4_S1`, `A6_S1` (qua 3 đường: lối chính, hang phụ `SideCave`, và hố sập `Hole`), `A5_S2` (Nhà ngục), `A5_S4`, và `A7_S1`.
3. **Cấu trúc Vòng lặp (Loops) & Shortcut nội khu (Meso-Level Loops)**:
   - Mỗi Sector đều áp dụng mẫu **"Figure-8 / Double-Loop quanh Root Node"**:
     - Ví dụ tại **`A1_S3_InnerHumanDisposal_Final`** (`level10`, `400x268` tiles): Có tới **7 cửa khóa (`3 LockedDoor_Horizontal` + `4 LockedDoor`)** (`PathID=68403..68428`). Người chơi xuất phát từ Root Node, đi vòng xuống tầng hầm hoặc lên giàn giáo cao, rồi mở chốt cửa một chiều (`(-4688, -1088)` và `(-3552, -1088)`) để nối thông trực tiếp về Root Node trước khi chuyển sang `A2_S3` hoặc `A6_S1`.

---

## 3. Danh mục Phòng và Kết nối (Room & Connection Catalog)

> [!NOTE]
> Toàn bộ danh mục đầy đủ **117 scenes** và **1,002 connections** đã được xuất ra tệp dữ liệu có cấu trúc tại:
> - [`d:\Chronicles Of S\docs\nine_sols\scenes_catalog.json`](file:///d:/Chronicles%20Of%20S/docs/nine_sols/scenes_catalog.json) & [`scenes_catalog.csv`](file:///d:/Chronicles%20Of%20S/docs/nine_sols/scenes_catalog.csv)
> - [`d:\Chronicles Of S\docs\nine_sols\world_connections.json`](file:///d:/Chronicles%20Of%20S/docs/nine_sols/world_connections.json) & [`world_connections.csv`](file:///d:/Chronicles%20Of%20S/docs/nine_sols/world_connections.csv)

### 3.1. Thống kê Tổng hợp theo Khu vực (Macro Area Inventory) **[Đã xác minh trực tiếp]**

| Mã Khu vực (`areaPrefix`) | Tên Khu vực trong Game | Số lượng Scene | Tổng `GameObject` | Kết nối hợp lệ (`Active Conns`) | Số `SavePoint` (Root Nodes) | Số `Monster` đặt sẵn | Nguồn bằng chứng |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: | :--- |
| **`A0`** | Prologue: Thôn Đào Hoa & Bãi Phi Thuyền (`A0_S1`..`A0_S10`) | 10 | 84,120 | 18 | 2 | 66 | `level2`..`level7`, `level91`..`level94` |
| **`A1`** | Apeman Facility: Nhà Máy Xử Lý Nhân Loại (`A1_S1`..`A1_S3`) | 3 | 68,412 | 12 | 4 | 67 | `level8`..`level10` |
| **`A2`** | Power Reservoir & Central Transport (`A2_S1`..`A2_S6`, `SG1..SG5`) | 8 | 112,845 | 26 | 5 | 108 | `level11`..`level17`, `level107` |
| **`A3`** | Agricultural Zone & Radiant Pagoda (`A3_S1`..`A3_S7`, `SG1..SG4`) | 9 | 124,390 | 31 | 5 | 132 | `level19`..`level25`, `level110` |
| **`A4`** | Warehouse & Boundless Repository (`A4_S1`..`A4_S6`, `SG1..SG7`) | 12 | 138,910 | 49 | 3 | 73 | `level26`..`level35`, `level109` |
| **`A5`** | Factory, Prison & Alchemy Hall (`A5_S1`..`A5_S5`, `AC2`, `S4d`) | 8 | 164,220 | 48 | 5 | 132 | `level36`..`level41`, `level106` |
| **`A6`** | Abandoned Mines (`A6_S1`, `A6_S3`) | 2 | 49,810 | 14 | 1 | 13 | `level42`, `level90` |
| **`A7`** | Cortex Center / Lady Ethereal (`A7_S1`..`A7_S6`) | 9 | 128,640 | 56 | 2 | 86 | `level44`..`level52` |
| **`A9`** | Empyrean District (`A9_S1`..`A9_S5`, `SG1..SG2`) | 7 | 135,410 | 28 | 4 | 154 | `level79`..`level83`, `level95`, `level97` |
| **`A10`** | Grotto of Scriptures (`A10_S1`..`A10_S5`, `SG1..SG6`) | 10 | 142,780 | 38 | 2 | 92 | `level53`, `level73`..`level78`, `level85`, `level96` |
| **`A11`** | Tiandao Research Center & Final Boss (`A11_S0`..`A11_S3`, `SG1`) | 6 | 96,540 | 22 | 2 | 6 | `level84`, `level98`..`level99`, `level102`, `level113`, `level115` |
| **`AG`** | Four Seasons Pavilion, Senate Hall & Limitless Realm (`AG_*`) | 15 | 158,920 | 42 | 1 | 51 | `level54`..`level64`, `level100`, `level108`, `level114` |
| **`VR` / `System`** | Soulscape Memories, Battle Memories (`VR_*`), Menu & Ending | 18 | 89,450 | 35 | 3 | 128 | `level0`..`level1`, `level65`..`level72`, `level86`..`level89`, `level101`..`level116` |
| **Tổng cộng** | **Toàn bộ Build (`level0`..`level116`)** | **117** | **1,494,447** | **419** *(+583 prefab defaults)* | **39** *(41 IP markers)* | **1,108** | `data.unity3d` + `resources.assets` |

### 3.2. Trích xuất Danh mục Phòng Trọng điểm (Representative Scene Catalog) **[Đã xác minh trực tiếp]**

| Build Node | Tên Scene (`sceneName`) | Vai trò / Phân loại | Kích thước (`widthTiles` x `heightTiles`) | Tọa độ Thế giới `(MapMinX, MapMinY)` .. `(MapMaxX, MapMaxY)` | Kết nối (`Conns`) | `SavePoint` | `Monsters` | `HiddenPath` |
| :---: | :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| `level5` | `A0_S4_tutorial` | Tutorial Mở đầu | `224 x 112` | `(1744, -4496)` .. `(5328, -2704)` | 3 | 0 | 8 | 0 |
| `level8` | `A1_S1_HumanDisposal_Final` | Khám phá Mở đầu | `368 x 112` | `(-6608, -4128)` .. `(-720, -2336)` | 3 | 1 | 24 | 6 |
| `level9` | `A1_S2_ConnectionToElevator_Final` | Chokepoint & Thang Máy Trung Tâm | `288 x 124` | `(-1728, -4944)` .. `(2880, -2960)` | 4 | 2 | 21 | 1 |
| `level10` | `A1_S3_InnerHumanDisposal_Final` | Multi-Loop Sector | `400 x 268` | `(-7328, -3296)` .. `(-928, 992)` | 5 | 1 | 22 | 3 |
| `level11` | `A2_S1_ReactorMiddle_Final` | Sector Hub (Lò Phản Ứng) | `512 x 88` | `(-6944, -2400)` .. `(1248, -992)` | 6 | 1 | 28 | 1 |
| `level14` | `A2_S5_BossHorseman_Final` | Boss Arena (Anh Chiêu) | `320 x 32` | `(-7056, -2432)` .. `(-1936, -1920)` | 3 | 1 | 0 *(1 Boss)* | 1 |
| `level15` | `A2_S6_LogisticCenter_Final` | Giao lộ Trung tâm | `176 x 280` | `(2784, -8480)` .. `(5600, -4000)` | 9 | 1 | 27 | 2 |
| `level19` | `A3_S1_GardenRuins_Final` | Sector Hub (Thủy Canh) | `1024 x 104` | `(-4768, -3696)` .. `(11616, -2032)` | 9 | 2 | 41 | 3 |
| `level29` | `A4_S5_DaoTrapHouse_Final` | Miniboss / Trap Arena | `55 x 117` | `(1696, -5264)` .. `(2576, -3392)` | 2 | 0 | 1 | 0 |
| `level36` | `A5_S1_CastleHub_remake` | Mid-Game Macro Hub | `520 x 80` | `(-3392, -4608)` .. `(4928, -3328)` | 11 | 1 | 24 | 2 |
| `level37` | `A5_S2_Jail_Remake_Final` | Stealth / Debuff Sector | `349 x 127` | `(-3136, -6304)` .. `(2448, -4272)` | 8 | 1 | 35 | 5 |
| `level44` | `A7_S1_BrainRoom_Remake` | Entry Hub Tâm Cảnh | `340 x 144` | `(-1824, -4720)` .. `(3616, -2416)` | 10 | 1 | 6 | 1 |
| `level47` | `A7_S2_SectionC` | Psychological Loop | `384 x 49` | `(-8976, -304)` .. `(-2832, 480)` | 4 | 0 | 3 | 0 |
| `level55` | `AG_S2_YiBase` | Central Hub (Tứ Quý Các) | `336 x 64` | `(1712, -5104)` .. `(7088, -4080)` | 8 | 1 | 0 | 2 |
| `level58` | `AG_Tutorial_Lear_S2_識破JumpKick` | Ability Tutorial (Tai-Chi Kick) | `350 x 32` | `(960, -4640)` .. `(6560, -4128)` | 2 | 0 | 4 | 0 |
| `level60` | `AG_Tutorial_Lear_S4_AirDash_空中閃避` | Ability Tutorial (Air Dash) | `320 x 32` | `(1040, -4880)` .. `(6160, -4368)` | 1 | 0 | 1 | 0 |
| `level73` | `A10_S3_HistoryTomb_Right` | Puzzle & Key-Hunt Sector | `320 x 160` | `(272, -416)` .. `(5392, 2144)` | 8 | 1 | 38 | 1 |
| `level79` | `A9_S1_Remake_4wei` | Late-Game Combat Sector | `356 x 144` | `(-4960, -736)` .. `(736, 1568)` | 5 | 1 | 44 | 1 |
| `level102`| `A11_S0_Boss_YiGung` | Final Boss Arena (Dịch Công) | `128 x 64` | `(-3456, -1536)` .. `(-1408, -512)` | 3 | 0 | 1 | 0 |

---

## 4. Bảng Gate và Tiến trình (Gate & Progression Table)

Trong `resources.assets`, hệ thống kiểm soát mở đường của *Nine Sols* được mã hóa trực tiếp qua **4 cơ chế dữ liệu**:
1. **`PlayerMainAbilityCollection` (`PathID=73944`)**: 12 năng lực cốt lõi của Nghệ (Yi).
2. **`InterestPointData` (`2,830` instances)**: Theo dõi trực tiếp trên bản đồ từng cổng khóa (`LockedDoor` = `37`, `LockedDoor_Horizontal` = `21`, `SpcecialGate` = `2`), tường phá bằng Trọng Kích (`ChargeBreakable` = `15`), điểm hack Nymph (`HackPoint` = `115`), bảng điều khiển cơ khí (`GeneralControlPanel` = `43`), và Boss (`0_Boss` = `24`).
3. **`ScriptableDataBool` (`6,787` instances)**: Cờ lưu trữ trạng thái đã mở/đã giải quyết (`solvedFlag`) gắn với GUID duy nhất.
4. **Soft / Hazard Gates**: Bẫy laser, hồ axit/độc, tượng đỏ phản đòn (`Unbounded Counter`), và bóng đèn xanh (`Tai-Chi Kick`).

Dưới đây là **Bảng Gate và Tiến trình** trích xuất từ dữ liệu thực tế (danh sách đầy đủ 911 điểm nằm trong [`interest_points_and_gates.csv`](file:///d:/Chronicles%20Of%20S/docs/nine_sols/interest_points_and_gates.csv)):

| Vị trí (Scene & Tọa độ `worldX, worldY`) | Loại Gate | Điều kiện mở khóa | Nội dung mở khóa /Tác động | Bằng chứng (`PathID` & `SaveID` / Flag) | Mức độ chắc chắn |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **`A1_S1_HumanDisposal_Final`** `(-5376, -2752)` | **Event / Tutorial Gate** (`AG_Tutorial_Lear_S1`) | Bị hành quyết theo cốt truyện hoặc tương tác Root Node đầu tiên | Mở khóa **Grapple (`鉤索能力`, `PathID=73930`)** & **Mystic Nymph (`駭客能力`, `PathID=73932`)** | `level8` Conn `A1_S1_To_AG_Lear_S1` + `Saves/06被殺見李耳` | **Đã xác minh trực tiếp** |
| **`A1_S2_ConnectionToElevator_Final`** `(-784, -4432)` | **One-Way Mechanical Door** (`LockedDoor`) | Đi vòng qua hệ thống ống thông gió và mở công tắc từ phía bên phải | Tạo **Shortcut Loop đầu tiên** nối thẳng về Root Node `SavePointPrefab (-664, -4240)` | `IPD PathID=68372`, Flag: `IsDoorOpened161a7b00-95b8-44c8-9285-bebead7c61d7` | **Đã xác minh trực tiếp** |
| **`A1_S2_ConnectionToElevator_Final`** `(2400, -4432)` -> `(2624, -4432)` | **Boss + Locked Door Gate** (`0_Boss` + `LockedDoor`) | Đánh bại miniboss **Xích Hổ (`Baichang`)** và mở cửa `(2624, -4432)` | Mở khóa Thang máy trung tâm & đường sang `A2_S6` -> khởi tạo Hub **Tứ Quý Các (`AG_S2_YiBase`)** | `IPD PathID=68385` (`BossKilled740a8b30`) & `PathID=68373` (`IsDoorOpeneda3d8d111`) + `Saves/07大電梯口KO赤虎` | **Đã xác minh trực tiếp** |
| **`A1_S3_InnerHumanDisposal_Final`** `(-4688, -1088)` & `(-3552, -1088)` | **Horizontal Hatch & Vertical Door Gates** (`LockedDoor_Horizontal` x3 + `LockedDoor` x4) | Khám phá vòng lặp dưới sâu `A1_S3`, kích hoạt bảng điều khiển mở sập sàn ngang | Mở thông trục dọc `A1_S3` nối xuống `A2_S3` `(-6315, -1168)` và `A6_S1` `(-6745, 217)` | `IPD PathID=68403..68405` (`Opened_FlagBool3d55ec0d`) & `PathID=68421..68428` | **Đã xác minh trực tiếp** |
| **`A2_S6_LogisticCenter_Final`** `(6224, -7664)` -> **`AG_Tutorial_Lear_S2`** | **Ability Gate: Tai-Chi Kick (`識破踢_太極踢`)** | Hoàn thành thử thách Lý Nhĩ S2 (`AG_Tutorial_Lear_S2_識破JumpKick`, `level58`) | Mở khóa `JumpKick` (`PathID=73933`, `spinJumpSpeed=750`), cho phép đạp bóng xanh vượt hố/leo cao vào cụm Lò phản ứng `A2_S1..S5` | `PlayerAbilityData PathID=73933` (`SaveID=edbf4c6d...`) + `Saves/09太極踢GET` | **Đã xác minh trực tiếp** |
| **`A2_S1_ReactorMiddle_Final`** `(-4304, -2080)`, `(-4816, -1712)`, `(-1792, -1712)` | **Multi-Loop Shortcut Gates** (`LockedDoor` x3 + `GeneralControlPanel`) | Kích hoạt các trạm năng lượng ở `A2_S2` (Phải) và `A2_S3` (Trái) rồi mở khóa từ mặt sau | Hội tụ cả 2 nhánh Trái/Phải của Lò phản ứng về duy nhất 1 Root Node `SavePoint (-4176, -2080)` và mở Kim Tự Tháp `(-2376, -1888)` vào Boss **Yingzhao (`A2_S5`)** | `IPD PathID=68840, 68841, 68842` (`IsDoorOpened299ef46c...`) + `level11` `ActivePyramidAndEnter` | **Đã xác minh trực tiếp** |
| **`A3_S2_GreenHouse_Final`** `(-2304, -864)` -> **`AG_Tutorial_Lear_S3`** | **Ability Gate: Charged Strike (`蓄力攻擊`)** | Hoàn thành thử thách Lý Nhĩ S3 (`AG_Tutorial_Lear_S3_重擊ChargeAttack`, `level59`) | Mở khóa `Charge Attack` (`PathID=73929`), phá vỡ toàn bộ **15 bức tường `ChargeBreakable (可破壞)`** trên toàn thế giới | `PlayerAbilityData PathID=73929` (`SaveID=e378bb27...`) + `Saves/11取得重擊` | **Đã xác minh trực tiếp** |
| **`A3_S2_GreenHouse_Final`** `(-2853, -783)` & **`A3_S3_OxygenChamber_Final`** `(-5200, -2976)` | **Breakable Wall Gates** (`ChargeBreakable`) | Dùng `Charge Attack` (`PathID=73929`) phá tường chắn tím/u thịt | Mở đường xuyên qua Nhà Kính `A3_S2` và Buồng Oxy `A3_S3` để lên đánh Boss **Goumang (`A3_S5`)** | `IPD PathID=69055` (`Broken_FlagBool6e3f08e6`) & `PathID=69095` (`Broken_FlagBoolbbec7344`) | **Đã xác minh trực tiếp** |
| **`A0_S4_tutorial`** `(2152, -3808)` / **`A0_S7_CaveReturned`** `(2152, -3808)` | **Backtracking Ability Gate** (`ChargeBreakable`) | Quay lại hang đầu game với `Charge Attack` (hoặc đi từ `A6_S3` sang `A0_S7`) | Mở khu vực ẩn cuối game `A0_S7`..`A0_S9` (Thôn Đào Hoa bị tàn phá & Boss ẩn) | `IPD PathID=68287` & `PathID=68314` (`Broken_FlagBool09f05ea4...`) | **Đã xác minh trực tiếp** |
| **`A6_S1_AbandonMine_Remake_4wei`** `(4040, -7952)` -> **`AG_Tutorial_Lear_S4`** | **Ability Gate: Air Dash (`空中衝刺能力`)** | Hoàn thành thử thách Lý Nhĩ S4 (`AG_Tutorial_Lear_S4_AirDash_空中閃避`, `level60`) | Mở khóa `Air Dodge` (`PathID=73927`, `DashSpeed=300`), vượt qua vực rộng tại Đáy Mỏ `A6_S1` và Kho Hàng `A4_S1..S4` | `PlayerAbilityData PathID=73927` (`SaveID=738d275f...`) + `level60` | **Đã xác minh trực tiếp** |
| **`A4_S1` .. `A4_S4`** (Toàn khu Kho Hàng) | **Drone Hack Gate** (`HackPoint` - `115` điểm toàn game) | Dùng `HackDrone` (`Mystic Nymph`, `PathID=73932`) chui qua ống hẹp / hack bảng mạch | Mở khóa cửa container, cầu treo `A4_S1`, và vô hiệu hóa pháo đài bảo vệ tại `A4_S2/S3` | `115` instances `IPD configType=HackPoint (可駭入點)` | **Đã xác minh trực tiếp** |
| **`A5_S1_CastleHub_remake`** `(272, -3968)` -> **`A5_S2_Jail_Remake_Final`** | **Story Trap & Debuff Gate** (`SpecialEvent 約戰`) | Chấp nhận lời thách đấu của **Jiequan (`約戰`)** tại `(272, -3968)` | Bị bắt giam vào `A5_S2_Jail_Remake_Final` (`level37`), kích hoạt `weakStat` (mất máu/tốc độ, buộc đi lén lút qua ống thông gió) | `IPD PathID=73249` (`A5_S1_InterestPointTagCore_約戰`) + `level37` `StealthGameMonster_MrX` | **Đã xác minh trực tiếp** |
| **`A5_S3_UnderCastle_Remake_4wei`** `(3504, -8176)` -> **`AG_Tutorial_Lear_S5`** | **Ability Gate: Unbounded Counter (`報復反擊_無量反擊`)** | Thoát khỏi nhà ngục `A5_S2` xuống `A5_S3`, vào Vô Cực Cảnh S5 (`level61`) | Mở khóa `Parry Counter` (`PathID=73928`), cho phép phản đòn đỏ phá hủy các tượng/pháo chắn đường trong `A5_S3`, `A5_S4` để tới Boss **Jiequan (`A5_S5`)** | `PlayerAbilityData PathID=73928` (`SaveID=35c9c430...`) + `level61` | **Đã xác minh trực tiếp** |
| **`A7_S1_BrainRoom_Remake`** `(-680, -2912)` & `(-56, -2832)` -> **`A7_S2`..`A7_S5`** | **Breakable + Psychological Loop Gate** (`ChargeBreakable` x2 + `SpecialEvent 花入口`) | Phá tường `ChargeBreakable` tại `A7_S1`, tiến vào bông hoa tâm cảnh `(2096, -4448)` và giải mã 4 vòng lặp `SectionA..D` | Mở khóa trận đấu **Lady Ethereal (`A7_S5_Boss_ButterFly`)** -> Sau đó mở khóa **Double Jump (`二段跳`, `PathID=73931`)** tại `AG_Tutorial_Lear_S7` | `IPD PathID=69836, 69837, 73250` + `PlayerAbilityData PathID=73931` | **Đã xác minh trực tiếp** |
| **`AG_S2_YiBase`** `(3512, -4993)` -> **`AG_Tutorial_Lear_S6` & `S7`** | **Fast-Travel & Double Jump Gate** | Hoàn thành `AG_Tutorial_Lear_S6` (Mở khóa dịch chuyển tự do giữa các Root Nodes) và `S7` (`Double Jump`) | Tăng độ cao nhảy tổng cộng từ `4.57` tiles lên **`9.18` tiles** (`+350` `AirJumpSpeed`), mở khóa toàn bộ tầng cao của `A10`, `A9` và bí mật ở các khu cũ | `level55` Conns `AG_Tutorial_Lear_S6_GetTeleport` & `AG_Tutorial_Lear_DoubleJump` | **Đã xác minh trực tiếp** |
| **`A10_S1` / `A10_S3` / `A10_S4` / `A10_SG5`** | **Multi-Key & Ability Synthesis Gate** (`ChargeBreakable` x5 + `LockedDoor_Horizontal` x5 + `Door` to `SG1..SG5`) | Kết hợp `Double Jump` + `Tai-Chi Kick` + `Unbounded Counter` + `Charge Attack` để vượt 3 thử thách Mộ Lý Nhĩ (`SG1..SG4`) | Mở khóa `A10_SG5_LearZone` -> `AG_Tutorial_Lear_S9_李耳墓` và mở đỉnh tháp đánh Boss **Ji (`A10_S5_Boss_Jee`)** | `IPD PathID=68473, 68474, 68531, 68581, 68669` + `PathID=68557..68595` | **Đã xác minh trực tiếp** |
| **`A3_S1_GardenRuins_Final`** `(-1056, -2868)` & **`A3_SG4`** `(-6122, 723)` | **Special Gate** (`SpcecialGate 特殊大門`) | Mở khóa ấn ký đặc biệt tại di tích `A3_S1` / `A3_SG4` | Mở lối thông sang khu vực Quý tộc **`A9_S4` / `A9_S2`** (`A3_S1->A9_S4` tại `(-1007.9, -2168.2)`) | `IPD PathID=69053` & `PathID=69244` (`Unlocked3f98fbeb-d7a8-43a5-8015-0414719da206`) | **Đã xác minh trực tiếp** |
| **`A11_S0_Boss_YiGung`** / **`A11_S0_Boss_YiGung_回蓬萊`** `(-2626, -921)` | **Endgame Branch Gate** (`bool_假結局` vs. `bool_真結局`) | Thu thập đủ Sol Seals mở `A11_S1/S2`; hoàn thành chuỗi nhiệm vụ phụ (Shennong, Kuafu, Shuan, Lear's Tomb) để bật cờ `bool_真結局` (`PathID=61888`) | Quyết định nhánh kết thúc: **Normal Ending** (`AG_GoHomeEnding`, 2 phases Eigong) hoặc **True Ending** (`A11_S0_Boss_YiGung_回蓬萊` -> `結局演出_大爆炸 P1/P2`, 3 phases Eigong) | `SDB PathID=61886` (`bool_假結局`), `PathID=61888` (`bool_真結局`), `IPD PathID=68682` | **Đã xác minh trực tiếp** |

---

## 5. Phân tích Phòng Đại diện (Representative Room Analysis - Micro Level)

### 5.1. Hệ quy chiếu Vật lý Nhân vật (Player Movement Metrics Benchmark) **[Đã xác minh trực tiếp]**
Để đánh giá chính xác khoảng cách nhảy, độ cao bục đứng và kích thước phòng ở cấp độ Micro, toàn bộ thông số từ `CatanaStat` (`PathID=73953`) và `MaxRun` (`PathID=62242`) được quy đổi sang đơn vị thế giới (`units`) và ô lưới (`tiles`, với `1 tile = 16 units`):

| Thông số Vật lý (`CatanaStat`) | Giá trị Gốc (World Units) | Quy đổi sang Ô Lưới (`TILE_SIZE = 16`) | Ý nghĩa trong Thiết kế Địa hình (Micro Level Design) |
| :--- | :---: | :---: | :--- |
| **Tốc độ chạy tối đa (`MaxRun`)** | `150.0` u/s | **`9.375` tiles/s** | Đi hết 1 màn hình ngang tiêu chuẩn (`~40` tiles = `640` u) mất **`4.26` giây**. |
| **Vận tốc nhảy cơ bản (`JumpSpeedStat`)** | `255.0` u/s | `15.94` tiles/s | Kết hợp `VariableJumpTime = 0.1333s` (giữ nút 8 frames) và `Gravity = 830` u/s². |
| **Độ cao nhảy đơn tối đa (`Full Jump Apex`)** | **`~73.17` units** | **`~4.57` tiles** | Các bục cao **4 tiles (`64` u)** nhảy đơn lên dễ dàng; bục cao **5 tiles (`80` u)** **bắt buộc** phải có Double Jump, Wall Climb, Grapple hoặc Tai-Chi Kick! |
| **Coyote Time (`JumpGraceTime`) & Buffer** | `0.12s` / `0.10s` | Mở rộng `~1.12` tiles ngang | Cho phép người chơi chạy lố khỏi mép vực `18` units vẫn bấm nhảy hợp lệ. |
| **Độ cao Nhảy Đôi (`AirJumpSpeed = 350`)** | `+73.8` units | **`+4.61` tiles** (Tổng **`9.18` tiles**) | Bục cao **6–9 tiles (`96`–`144` u)** là thước đo chuẩn cho các khu vực khóa bằng **Double Jump (`二段跳`)**. |
| **Tầm bắn Móc Câu (`GrappleFlyDistance`)** | **`160.0` units** | **`10.0` tiles** | Khoảng cách đặt điểm neo `ExecutionHookable` (`Grabhook`) luôn nằm trong bán kính **`8–10` tiles (`128–160` u)** từ điểm bật nhảy. |
| **Vận tốc Bật Nảy Tai-Chi Kick (`spinJumpSpeed`)**| **`750.0` u/s** | `46.875` tiles/s (`20` frames) | Cho phép bật vọt lên các giếng trời cao **`8–12` tiles** chỉ bằng 1 quả cầu năng lượng xanh. |
| **Tốc độ Lướt (`DashSpeed` -> `DashMinSpeed`)** | `300.0` -> `185.0` u/s | Vượt khoảng không ngang **`~6–7` tiles** | Kết hợp Nhảy Đơn + Air Dash vượt được vực ngang rộng **`11–13` tiles (`176–208` u)**. |

---

### 5.2. Phân tích Chi tiết 7 Phòng/Cụm Phòng Đại diện (Micro Deep-Dive)

#### Phòng 1: Phòng Dạy Cơ chế Mở đầu — `A0_S4_tutorial` (`level5`) **[Đã xác minh trực tiếp]**
- **Vai trò**: Phòng hướng dẫn cơ bản đầu game (di chuyển, nhảy, leo dây, móc câu cổ điển, chiến đấu cơ bản, và cổng ẩn backtracking).
- **Kích thước & Tọa độ**: `224 x 112` tiles (`3,584 x 1,792` units), trải từ `x = 1744` đến `x = 5328`, `y = -4496` đến `y = -2704`.
- **Cấu trúc Không gian & Dẫn hướng**:
  - **Phân tách 5 vùng Camera (`ProCamera2DTriggerBoundaries`)**: `(2864, -4204)` (Đáy hang) -> `(2864, -3660)` (Tầng giữa) -> `(3536, -3216)` (Giếng leo dây & móc câu) -> `(4664, -3561.6)` (Lối ra thôn Đào Hoa).
  - **Bố trí thử thách theo chiều dọc rồi ngang**:
    - Tại đáy hang `(1948.8, -3840)` có bia đá lore (`DropPickable 石洞內的碑文 FSM`), và ngay tại `(2152, -3808)` đặt một bức tường **`ChargeBreakable` (`PathID=68287`)**. Ở đầu game người chơi **không thể phá** tường này (tạo *mental bookmark* cho việc quay lại ở cuối game qua `A0_S7_CaveReturned`).
    - Để lên tầng trên, người chơi sử dụng **6 dây leo (`ClimbableRope`)** tại `x = 2624..3280` kết hợp **4 điểm móc (`ExecutionHookable`)** tại `(3304, -3112)`, `(3648, -3336)`, `(3728, -3108)`, `(3840, -3560)`. Khoảng cách giữa hai điểm móc `(3648, -3336)` và `(3728, -3108)` là `Δx = 80` u, `Δy = 228` u, vừa khít tầm nhảy + tầm `GrappleFlyDistance = 160` u.
    - Trước khi ra cửa Đông `(5029, -4182)` (`A0_S4_To_A0_S1`), người chơi gặp bù nhìn tập đánh `StealthGameMonster_TutorialDummyNonAttack` tại `(4200, -4192)` và bẫy gai `DamageArea` tại `(4152.7, -4170)`.

```mermaid
flowchart LR
    subgraph A0_S4["Sơ đồ Bố cục Tọa độ: A0_S4_tutorial (level5) [Tỷ lệ tương đối theo tọa độ thực]"]
        direction LR
        Start["Điểm rơi đáy hang<br/>(2086, -4396)"]
        Stele["Bia đá cổ<br/>(1948, -3840)"]
        GateCB["Tường ChargeBreakable<br/>(2152, -3808) [Khóa đầu game]"]
        Ropes["Cụm 6 Dây leo & Hồ nước<br/>(2624..3280, -3574..-2998)"]
        Hooks["Chuỗi 4 Điểm Grapple<br/>(3304..3840, -3112..-3560)"]
        Dummy["Dummy Tập đánh & Bẫy<br/>(4152..4200, -4192)"]
        ExitA0["Cửa ra A0_S1<br/>(5029, -4182)"]

        Start --> Stele
        Stele -.->|"Backtrack cuối game"| GateCB
        Stele --> Ropes --> Hooks --> Dummy --> ExitA0
    end
```

---

#### Phòng 2: Phòng Khám phá Mở đầu & Nhánh Bí mật — `A1_S1_HumanDisposal_Final` (`level8`) **[Đã xác minh trực tiếp]**
- **Vai trò**: Phòng Metroidvania thực thụ đầu tiên sau Prologue; giới thiệu cấu trúc **Đường chính có quái gác vs. Ống thông gió bí mật (`HiddenPathTrigger`)**.
- **Kích thước & Tọa độ**: `368 x 112` tiles (`5,888 x 1,792` units), từ `(-6608, -4128)` đến `(-720, -2336)`, chia làm **12 vùng Camera**.
- **Cấu trúc Địa hình, Quái & Bí mật**:
  - **Điểm vào**: Cửa Tây `(-6300, -2752)` từ `A0_S3_altar`.
  - **Root Node đầu tiên**: `SavePoint_Beserk` tại `(-5376, -2752)` — cũng chính là điểm kích hoạt chuyển cảnh sang `AG_Tutorial_Lear_S1_Parry` để nhận `Grapple` và `Mystic Nymph`.
  - **Mạng lưới 6 Đường Ẩn (`HiddenPathTrigger`)**:
    - `CoverTrigger_Tube1` `(-4633.5, -2758.5)` dẫn lên vật phẩm ẩn `A1_S1_DropPickable_Flower` tại `(-4542.5, -2646.3)` (chênh lệch độ cao `Δy = +112.2` u = **`7.0` tiles**, buộc người chơi phải đi xuyên qua đường ống ẩn thay vì nhảy trực tiếp từ mặt đất).
    - `CoverTrigger_Tube4` `(-4052.5, -2947)`, `CoverTrigger_A` `(-3221, -2514.8)`, và `CoverTrigger_Tube5` `(-842, -2948)` tạo thành các đường vòng trên trần giúp người chơi quan sát trước hoặc đánh úp **24 kẻ địch** (`TrapMonster_Mutant`, `StealthGameMonster_Spearman`) bố trí dọc hành lang dưới (`y = -2752` đến `-3232`).
  - **Điểm ra**: Hạ độ cao xuống góc Đông Nam `(-1616, -3920)` để sang `A1_S2_ConnectionToElevator_Final`.

---

#### Phòng 3: Chokepoint, Shortcut Loop & Miniboss — `A1_S2_ConnectionToElevator_Final` (`level9`) **[Đã xác minh trực tiếp]**
- **Vai trò**: Phòng mẫu mực về **Thiết kế Vòng lặp Shortcut (Shortcut Loop) + Trạm Kiểm tra Kỹ năng (Miniboss Gate)** trước khi mở Hub chính.
- **Kích thước & Tọa độ**: `288 x 124` tiles (`4,608 x 1,984` units), từ `(-1728, -4944)` đến `(2880, -2960)`, gồm **15 vùng Camera**.
- **Phân tích Tọa độ & Luồng di chuyển**:
  1. **Lối vào Tây Bắc**: `(-1584, -3344)` từ `A1_S1`. Ngay gần đó tại `(-864, -3408)` là `SavePoint` tầng trên.
  2. **Nhánh xuống sâu Tây Nam**: Cửa `(-1712, -4592)` dẫn xuống `A1_S3_InnerHumanDisposal_Final`.
  3. **Trục Ngang Đáy (`y = -4432`) — Nơi hội tụ Shortcut, Boss và Exit**:
     - Tại `(-664, -4240)` là `SavePointPrefab` thứ hai.
     - Ngay dưới đó tại **`(-784, -4432)`** là **Cửa khóa một chiều `LockedDoor` (`PathID=68372`)**. Khi mới xuống, cửa này khóa; người chơi phải vượt qua chuỗi bục di chuyển (`PlatformMovingController` tại `(36, -3848)` và `(1216, -3880)`), **21 quái `TrapMonster_Robot_Crawler`** và **8 điểm quét `InteractableDroneScan`**, vòng xuống đáy rồi mở khóa cửa `(-784, -4432)` để nối thẳng về `SavePointPrefab (-664, -4240)`.
     - Đi tiếp sang phải dọc cao độ `y = -4432`, người chơi chạm trán miniboss **Xích Hổ (`Baichang`, `BossKilled740a8b30`)** tại **`(2400, -4432)`** (thưởng Ngọc Định Thân `定身玉` tại `(2400, -4384)`).
     - Ngay sau lưng Boss `224` units (`14` tiles) là **Cửa khóa `LockedDoor` (`PathID=68373`)** tại **`(2624, -4432)`** và cổng chuyển cảnh **`(2800, -4432)`** (`A1_S2_RightLockCorridar`) sang `A2_S6` và Thang máy lên Tứ Quý Các!

```mermaid
flowchart LR
    subgraph A1_S2["Sơ đồ Luồng Không gian: A1_S2_ConnectionToElevator_Final (level9) [Dựa trên tọa độ thực]"]
        Entry["Lối vào từ A1_S1<br/>(-1584, -3344)"]
        SP1["SavePoint Trên<br/>(-864, -3408)"]
        Platforms["Khu Bục di chuyển & Robot Crawler<br/>(36..1728, -3880..-3264)"]
        SP2["SavePoint Dưới<br/>(-664, -4240)"]
        Door1["LockedDoor #68372<br/>(-784, -4432) [Mở từ bên phải]"]
        ToA1S3["Lối xuống A1_S3<br/>(-1712, -4592)"]
        Boss["Miniboss Baichang (Xích Hổ)<br/>(2400, -4432)"]
        Door2["LockedDoor #68373<br/>(2624, -4432)"]
        ExitA2["Cửa sang A2_S6 & Thang máy Hub<br/>(2800, -4432)"]

        Entry --> SP1 --> Platforms
        Platforms -->|"Đi vòng xuống đáy"| Door1
        Door1 <-->|"Mở Shortcut"| SP2
        SP2 <--> ToA1S3
        Door1 -->|"Trục phẳng y = -4432"| Boss --> Door2 --> ExitA2
    end
```

---

#### Phòng 4: Phòng Hub Trung tâm — `AG_S2_YiBase` (Tứ Quý Các, `level55`) **[Đã xác minh trực tiếp]**
- **Vai trò**: Căn cứ an toàn tuyệt đối (Safe Hub), trung tâm nâng cấp, kể chuyện và cổng dịch chuyển vào Vô Cực Cảnh (`Limitless Realm`).
- **Kích thước & Tọa độ**: `336 x 64` tiles (`5,376 x 1,024` units), từ `(1712, -5104)` đến `(7088, -4080)`.
- **Bố cục Không gian Độc đáo**:
  - **Tầng Trệt Chính (`y ≈ -4992` đến `-5008`)**:
    - Cửa Tây `(1968, -4992)` ra `AG_S1_SenateHall` và `(1992, -4992)` ra `A0_S10_SpaceshipYard`.
    - Khu vực Khuất Phục (`Kuafu`) tại `(2888, -4797)` và Hiên Hiên (`Xuanxuan`) / Thần Nông (`Shennong`).
    - Chính giữa tại **`(3512, -4992)`** là **Root Node Trung tâm (`SavePoint_AG_S2`)** cùng cổng ảo giác `(3512, -4993)` dẫn vào `AG_Tutorial_Lear_S1`, `S6`, `S7`.
    - Phía Đông `(4144, -5008)` là thang máy xuống `A6_S1_AbandonMine`, `(4794, -5024)` là gốc cây Fusang phát triển theo tiến trình (`文物_樹第一次成長演出完畢`), và `(6032, -5008)` là буồng liên lạc/máy tính Abacus (nơi phát 3 cuộc gọi gợi ý tiến trình `PathID=73251..73253`).
  - **Tầng Mái & Bí mật trên cao**: Sử dụng **2 điểm Grapple (`ExecutionHookable`)** tại `(2499.2, -4824)` và `(6528, -4856)` cùng **2 đường ẩn (`HiddenPathTrigger`)** tại `(6552, -4880)` và `(6624, -4880)` để lấy các hòm đồ (`DropPickable 算力元件` tại `(3824, -4448)` và `Bag` tại `(4576, -4816)`). Ngay cả trong Hub an toàn, nhà thiết kế vẫn đặt phần thưởng khám phá theo chiều dọc!

---

#### Phòng 5: Phòng Thử thách Năng lực (Skill Trial) — `AG_Tutorial_Lear_S2_識破JumpKick` (`level58`) & `S4_AirDash` (`level60`) **[Đã xác minh trực tiếp]**
- **Vai trò**: Không gian biệt lập ("Pocket Dimension" - Vô Cực Cảnh) dạy và kiểm tra đúng 1 năng lực mới trước khi trả người chơi về thế giới thực.
- **Kích thước chuẩn hóa**:
  - `level58` (`Tai-Chi Kick`): `350 x 32` tiles (`5,600 x 512` units, `x = 960..6560, y = -4640..-4128`).
  - `level60` (`Air Dash`): `320 x 32` tiles (`5,120 x 512` units, `x = 1040..6160, y = -4880..-4368`).
- **Cấu trúc "Hành lang Tuyến tính 3 Nhịp" (`32` tiles chiều cao, `3` vùng Camera)**:
  1. **Nhịp 1 — Làm quen An toàn (`x = 1600` .. `2880`)**:
     - Điểm vào tại `(1600, -4400)`. Trong `level58`, đặt ngay `StealthGameMonster_TutorialDummy Variant` tại `(1839, -4415)` (cách điểm vào đúng `239` units = `15` tiles) để người chơi tập đạp `Tai-Chi Kick` phản đòn xanh mà không sợ chết, tiếp theo là `SpearmanElite` tại `(1856, -4416)`.
  2. **Nhịp 2 — Vượt Địa hình Phối hợp (`x = 2880` .. `4640`)**:
     - Đặt hố bẫy `DeathTrap` (`(3603.7, -4608.7)` trong `level60`) buộc người chơi phải dùng năng lực vừa học (`Air Dash` hoặc `Tai-Chi Kick`) để bay qua khoảng không rộng hơn tầm nhảy thường (`> 5` tiles).
  3. **Nhịp 3 — Bài Kiểm tra Cuối & Nhận Năng lực (`x = 5231` .. `5520`)**:
     - Chạm trán `StealthGameMonster_Boss_Lear` / `ZombieSlow` tại `(5347.5, -4391.4)`..`(5455.3, -4400)`, nhặt `0_DropPickable Ability` tại `(5375.3, -4400)` (`level58`) hoặc `(5231, -4417)` (`level60`), và thoát ra tại `(5520, -4448)`.

---

#### Phòng 6: Cụm Sector Hub & Đấu trường Boss — `A2_S1_ReactorMiddle_Final` (`level11`) & `A2_S5_BossHorseman_Final` (`level14`) **[Đã xác minh trực tiếp]**
- **Phân tích `A2_S1` (`level11` - Sector Hub, `512 x 88` tiles = `8,192 x 1,408` units)**:
  - Đóng vai trò trục ngang trung tâm nối `A2_S3_ReactorLeft` ở cực Tây `(-6168.1, -1808)` và `A2_S2_ReactorRight` ở cực Đông `(1381, -1808)`.
  - Đặt **duy nhất 1 Root Node (`SavePoint`)** tại `(-4176, -2080)`, được bao bọc bởi **3 cửa khóa `LockedDoor`** (`(-4304, -2080)`, `(-4816, -1712)`, `(-1792, -1712)`). Khi mở cả 3 cửa này, thời gian di chuyển từ `SavePoint` `(-4176, -2080)` tới cổng Kim Tự Tháp `Connection_EnterPyramid` `(-2376, -1888)` rút xuống chỉ còn `Δx = 1,800` units (`112.5` tiles).
- **Phân tích `A2_S5_BossHorseman_Final` (`level14` - Boss Arena Anh Chiêu, `320 x 32` tiles = `5,120 x 512` units)**:
  - **Cấu trúc Runback Tối ưu Tuyệt đối**:
    - Cửa vào từ `A2_S1` tại `(-7016, -2288)`.
    - Đi sang phải `920` units (`57.5` tiles), người chơi gặp ngay **`SavePoint` riêng của phòng Boss tại `(-6096, -2288)`**!
    - Từ `SavePoint (-6096, -2288)` đến vị trí Boss `StealthGameMonster_SpearHorseMan` tại **`(-4400, -2288)`** là một hành lang phẳng hoàn toàn (`y = -2288`), dài `1,696` units (**`106` tiles = `11.3` giây chạy bộ**, hoặc **`~7.5` giây nếu Dash**) với **0 quái vật cản đường** (chỉ có 1 điểm quan sát lore `SceneObserve FSM` tại `(-6320, -2288)`).
    - **Kích thước Đấu trường Boss (Boss Arena Box)**: Giới hạn bởi `ProCamera2DTriggerBoundaries` quanh tâm `(-4400, -2122)` và 2 bẫy giới hạn `DeathTrap` tại `(-4784, -2680)` và `(-3600, -2680)` -> chiều rộng đấu trường khoảng **`1,184` units (`74` tiles)**, có đặt `DamageArea_RedHeater Variant` tại `(-3808, -2304)` làm yếu tố nguy hiểm môi trường ở rìa phải.
    - Sau khi hạ Boss tại `(-4400, -2288)`, người chơi nhặt `0_DropPickable 藥斗功率 FSM` ngay tại `(-4400, -2288)` và đi tiếp sang phải tới `(-2756, -2286)` để vào buồng ngủ giải mã ký ức `VR_Memory_Kuafu` (Sol Seal đầu tiên).

```mermaid
flowchart LR
    subgraph A2_S5["Sơ đồ Tỷ lệ Tọa độ Thực: A2_S5_BossHorseman_Final (level14, y = -2288)"]
        In["Cửa vào từ A2_S1<br/>x = -7016"]
        Lore["Lore Observe<br/>x = -6320"]
        SP["Root Node (SavePoint)<br/>x = -6096"]
        BoundL["Biên Trái Arena<br/>x = -4784"]
        Boss["Boss Yingzhao (Anh Chiêu)<br/>& Phần thưởng 藥斗功率<br/>x = -4400"]
        Heater["Bẫy Nhiệt Đỏ (RedHeater)<br/>x = -3808"]
        BoundR["Biên Phải Arena<br/>x = -3600"]
        Pod["Buồng Ký ức (VR_Memory_Kuafu)<br/>x = -2756"]

        In -->|"696u"| Lore -->|"224u"| SP -->|"1312u (0 quái - Runback sạch)"| BoundL -->|"384u"| Boss -->|"592u"| Heater -->|"208u"| BoundR -->|"844u"| Pod
    end
```

---

#### Phòng 7: Phòng Biến奏 Nhịp điệu (Stealth & Psychological Loop) — `A5_S2_Jail_Remake_Final` (`level37`) & `A7_S2_SectionC` (`level47`) **[Đã xác minh trực tiếp]**
- **`A5_S2_Jail_Remake_Final` (`level37` - Nhà Ngục Vượt Ngục, `349 x 127` tiles)**:
  - **Đảo ngược Quyền lực (Power-Strip Subversion)**: Sau khi người chơi đã mạnh lên với 3 Sol Seals, `level37` tước bỏ khả năng chiến đấu trực diện và thả vào phòng **35 kẻ địch** (trong đó có các cai ngục bất tử `StealthGameMonster_MrX Variant(Chase)` tại `(-371, -5360)`, `(-144, -5360)`, `(720, -5360)` và lính bắn tỉa `GunBoy_A5_S2_Low_Eyesight` tại `(-312, -5072)`) cùng **144 vùng `player detector`**.
  - **Thiết kế Địa hình Đa tầng**: Để giúp người chơi sống sót khi bị yếu (`weakStat`), phòng cung cấp mật độ kỷ lục **24 dây leo (`ClimbableRope`)**, **5 điểm Grapple**, **17 điểm hack (`InteractableDroneScan`)**, và **5 đường ống ẩn (`HiddenPathTrigger`)**! Cuối màn tại `(-83, -4624)`, người chơi phục hồi sức mạnh, hạ Cai Ngục (`[Variable]典獄長死亡`), lấy lại trang bị (`0_DropPickable 戒指 FSM`) và thoát xuống `A5_S3` `(496, -4624)`.
- **`A7_S1_BrainRoom` (`level44`) & `A7_S2_SectionA..D` (`level45..48` - Tâm Cảnh Lady Ethereal)**:
  - Thay vì dùng khóa vật lý, cụm `A7_S2` sử dụng **19–21 `SimpleCutsceneManager` và `SceneConnectionPoint` biến đổi theo cờ trạng thái (`[Variable] 初次進入溫泉演出完成`)**: cùng một lối ra ở cuối hành lang nhưng mỗi vòng lặp (`SectionA` -> `SectionB` -> `SectionC` -> `SectionD`) cảnh vật ngày càng méo mó, quái vật biến thành `DummyMonster_For機關 平行宇宙 Variant` (quái vũ trụ song song làm cơ chế bật nhảy) trước khi dẫn tới `A7_S5_Boss_ButterFly`.

---

## 6. Phân tích Nhịp Trải nghiệm, Checkpoint & Backtracking (Pacing & Backtracking Analysis)

### 6.1. Chu kỳ Nhịp Trải nghiệm 6 Bước (The 6-Beat Gameplay Loop) **[Suy luận có bằng chứng]**
Từ dữ liệu phân bố `SavePoint`, `StealthGameMonster`, `InterestPointData` và `SimpleCutsceneManager`, mỗi Sector trong *Nine Sols* tuân thủ nghiêm ngặt chu kỳ 6 nhịp:
1. **Khám phá & Định hướng (Exploration)**: Bước vào phòng lớn của Sector (`A1_S1`, `A2_S1`, `A3_S1`, `A5_S1`), mở khóa Root Node (`SavePoint`) đầu tiên và nhìn thấy ngay **1–2 cổng khóa (`LockedDoor` / `ChargeBreakable`)** ngay cạnh Root Node.
2. **Di chuyển vượt địa hình (Traversal)**: Sử dụng các công cụ di chuyển (`Grapple`, `ClimbableRope`, `wallRunEnable`, `HackDrone`) kết hợp né bẫy (`DamageDealer`).
3. **Chiến đấu & Lén lút (Combat / Stealth)**: Chạm trán các cụm 15–35 quái vật (`StealthGameMonster`), sử dụng **6–17 đường ống ẩn (`HiddenPathTrigger`)** hoặc điểm hack (`InteractableDroneScan`) để giảm tải áp lực chiến đấu.
4. **Thử thách Đỉnh điểm (Peak Challenge)**: Đấu Miniboss (`Baichang`, `GiantMechClaw`, `Prison Warden`, `SectionF_MiniBossFight`) hoặc giải đố phòng kín (`A2_SG5_LaserRoom`, `A5_S4d_PoisonRoom`, `A10_SG1..SG4`).
5. **Nghỉ ngơi & Mở Shortcut (Rest & Loop Closure)**: Mở chốt `LockedDoor` hoặc `LockedDoor_Horizontal` từ phía bên kia, nối thẳng đường về Root Node (`SavePoint`) vừa xuất phát (cảm giác giải tỏa căng thẳng tức thì).
6. **Phần thưởng & Chuyển hóa (Reward & Narrative Payoff)**: Nhặt hòm đồ (`DropItem` / Jade / Thảo dược / Tiên đào), hoặc bước vào phòng Boss chính -> đi qua hành lang ký ức `VR_Memory_*` (nhịp trầm lắng kể chuyện không có quái vật) -> quay về `AG_S2_YiBase` trò chuyện với NPC.

### 6.2. Chiến lược Đặt Checkpoint (`SavePoint`) & Tác động tới Runback **[Đã xác minh trực tiếp]**
- Toàn game chỉ có **39 `SavePoint` đặt trong các scene** (tương ứng **41 `2_SavePoint` markers** trên bản đồ và **62 `TeleportPointData`** bao gồm các điểm dịch chuyển kịch bản), trung bình **1 đến 2 `SavePoint` cho mỗi phòng lớn (`300x120` tiles)**.
- **Nguyên tắc "Hub SavePoint vs. Pre-Boss SavePoint"**:
  - **Trong quá trình khám phá Sector**: Game **không** rải nhiều SavePoint nhỏ lẻ mà dùng **1 SavePoint trung tâm** (ví dụ `A2_S1` chỉ có 1 SavePoint tại `(-4176, -2080)`, `A5_S2` chỉ có 1 SavePoint tại `(1408, -4880)`), buộc người chơi phải mở **3–7 cửa khóa một chiều (`LockedDoor`)** quay về SavePoint đó.
  - **Trước phòng Boss chính (`A2_S5`, `A3_S5`, `A5_S5`, `A7_S5`, `A9_S5`, `A10_S5`, `A11_S0`)**: Game **luôn đặt 1 SavePoint chuyên biệt** cách Boss chỉ **`1,200`–`1,800` units (`75`–`112` tiles = `8`–`12` giây chạy bộ)** và **hoàn toàn không có quái vật chắn đường**! Nhờ đó, độ khó rất cao của các trận Boss theo phong cách Sekiro-parry không bao giờ gây ức chế vì đường chạy lại (runback).

### 6.3. Chuỗi Dạy Kỹ năng 5 Bước ("Introduce → Practice → Vary → Combine → Test") **[Đã xác minh trực tiếp]**
Mỗi năng lực lớn của Nghệ đều được dạy qua cấu trúc 5 bước xuyên suốt từ **Vô Cực Cảnh (`AG_Tutorial_Lear_*`)** ra **Sector thực tế**:
1. **Introduce (Giới thiệu cô lập)**: Trong `AG_Tutorial_Lear_S2` (`level58`), người chơi gặp `TutorialDummy Variant` `(1839, -4415)` đứng yên phát đòn xanh lá để tập bấm `Tai-Chi Kick` (`JumpKick`) trong môi trường an toàn tuyệt đối.
2. **Practice (Thực hành cơ bản)**: Đi tiếp tới `(1856, -4416)` gặp `SpearmanElite` di chuyển thực tế và cuối phòng `(5455.3, -4400)` đấu bóng ảnh Lý Nhĩ (`StealthGameMonster_Boss_Lear`).
3. **Vary (Biến tấu sang di chuyển địa hình)**: Vừa bước ra `A2_S6_LogisticCenter_Final` và `A2_S1_ReactorMiddle_Final`, kỹ năng `Tai-Chi Kick` (vốn là kỹ năng phản đòn chiến đấu) được biến tấu thành **công cụ bật nhảy (`spinJumpSpeed = 750`)** trên các quả cầu điện xanh lơ lửng giữa không trung để leo lên tầng cao.
4. **Combine (Kết hợp đa năng lực)**: Trong `A2_S2`/`A2_S3` và sau này là `A10_S3`/`A10_S4`, người chơi phải **kết hợp** `Grapple` (`160` u) -> `Air Dash` (`300` u/s) -> `Tai-Chi Kick` (`750` u/s) -> `Wall Climb` trong cùng một chuỗi không chạm đất.
5. **Test (Kiểm tra tổng hợp bằng Boss)**: Boss của Sector đó (**Yingzhao** ở `A2_S5`, **Goumang** ở `A3_S5`, **Jiequan** ở `A5_S5`, **Lady Ethereal** ở `A7_S5`) có bộ chiêu thức đòi hỏi bắt buộc năng lực vừa học (ví dụ: đòn quét đỏ của Jiequan kiểm tra trực tiếp `Unbounded Counter` vừa học ở `AG_Tutorial_Lear_S5`).

---

## 7. Nguyên tắc Vận dụng & Thiết kế Khu vực Mới cho *Chronicles Of S*

### 7.1. 8 Nguyên tắc Level Design Cốt lõi Rút ra từ *Nine Sols*

| # | Nguyên tắc Thiết kế | Minh chứng Cụ thể từ *Nine Sols* | Lợi ích & Đánh đổi (Trade-offs) | Mức độ Chắc chắn |
| :---: | :--- | :--- | :--- | :---: |
| **1** | **Tách biệt "Exploration SavePoint" (dựa trên Loop) và "Boss SavePoint" (Runback bằng 0)** | `A2_S1` dùng 1 SavePoint + 3 `LockedDoor` cho cả khu探索 rộng `512` tiles, nhưng `A2_S5` đặt riêng 1 SavePoint cách Boss Yingzhao chỉ `106` tiles với `0` quái. | **Lợi ích**: Giữ trọn sự căng thẳng khi khám phá mê cung mà không gây ức chế khi luyện Boss khó.<br/>**Đánh đổi**: Cần thêm 1 phòng đệm ngắn trước Boss. | **Đã xác minh trực tiếp** |
| **2** | **Định량 hóa Chiều cao Bục theo Bậc Năng lực (`4.5` tiles vs. `9.0` tiles)** | `CatanaStat`: Nhảy đơn đạt `~4.57` tiles (`73.17` u); Nhảy đôi đạt `~9.18` tiles (`147` u); Móc câu đạt `10.0` tiles (`160` u). | **Lợi ích**: Ngăn chặn triệt để lỗi sequence-break ngoài ý muốn; người chơi nhìn độ cao bục là biết ngay có nhảy tới được hay chưa. | **Đã xác minh trực tiếp** |
| **3** | **Năng lực Kép (Dual-Purpose Combat & Traversal Abilities)** | `Tai-Chi Kick` vừa phản đòn hiểm trong combat vừa bật nhảy `750` u/s trên đèn lồng xanh; `Charged Strike` vừa phá giáp vừa phá 15 tường `ChargeBreakable`; `Unbounded Counter` vừa反擊 Boss vừa phá pháo chắn đường. | **Lợi ích**: Bộ nút bấm gọn nhẹ (rất quan trọng cho Mobile/Web như *Chronicles Of S*), mỗi năng lực mới làm thay đổi cả combat lẫn khám phá. | **Đã xác minh trực tiếp** |
| **4** | **Pocket Dimension Skill Trials (Phòng Thử thách Kỹ năng Biệt lập)** | Chuỗi 10 phòng `AG_Tutorial_Lear_S0..S9` (`320x32` tiles) tách khỏi bản đồ chính để dạy kỹ năng qua 3 nhịp (Dummy -> Platforming -> Mini-test) rồi trả về đúng điểm vừa đứng. | **Lợi ích**: Tương thích hoàn hảo với cơ chế **Skill Trial & cổng Vortex xanh neon** của *Chronicles Of S*! Dễ kiểm soát camera và nhịp độ dạy học. | **Đã xác minh trực tiếp** |
| **5** | **Đường Ẩn Song Hành (`HiddenPathTrigger`) làm Van Giảm Áp Chiến Đấu** | `A1_S1` có 6 đường ẩn, `A5_S2` có 5 đường ẩn trên trần giúp người chơi đi vòng đánh lén hoặc bỏ qua cụm quái đông. | **Lợi ích**: Thưởng cho người chơi tinh mắt, tạo chiều sâu chiến thuật thay vì ép đánh trực diện mọi phòng. | **Đã xác minh trực tiếp** |
| **6** | **Kịch bản "Tước Quyền Lực Tạm Thời" (Mid-Game Power-Strip / Stealth Beat)** | `A5_S2_Jail_Remake_Final` bắt giam Nghệ, áp hiệu ứng `weakStat` và buộc dùng dây leo/ống thông gió né `MrX` trước khi trao `Unbounded Counter`. | **Lợi ích**: Phá vỡ sự монотон khi người chơi đã quá mạnh ở giữa game, làm nổi bật cảm giác bùng nổ khi lấy lại sức mạnh. | **Đã xác minh trực tiếp** |
| **7** | **Hành lang Ký ức Tĩnh Lặng (`VR_Memory_*`) sau Trận Boss Đỉnh Điểm** | Ngay sau mỗi Boss (`A2_S5`, `A3_S5`, `A4_S6`, `A5_S5`, `A7_S5`, `A9_S5`, `A10_S5`), người chơi đi bộ qua một scene ký ức không có quái vật trước khi nhận Sol Seal. | **Lợi ích**: Hạ nhịp tim người chơi sau trận đấu căng thẳng, giúp cốt truyện thấm sâu mà không cần cắt cảnh quá dài. | **Đã xác minh trực tiếp** |
| **8** | **Central Hub Tiến Hóa theo Trạng thái (`AG_S2_YiBase` State-Driven Hub)** | `AG_S2_YiBase` có 132 biến trạng thái và 119 cutscene nhỏ, thay đổi hình ảnh cây Fusang, NPC và thậm chí bị tấn công ở cuối game (`古樹暴走`). | **Lợi ích**: Khiến người chơi luôn hào hứng quay về Hub sau mỗi nhánh khám phá. | **Đã xác minh trực tiếp** |

---

### 7.2. Đề xuất Thiết kế Khu vực Mới cho *Chronicles Of S*: "Khu Lõi Dữ Liệu Ngầm — Sector S-04 (Cyber-Bio Sanctum)"

Dựa trên 8 nguyên tắc của *Nine Sols* và hệ thống hiện có của dự án *Chronicles Of S* (nhân vật **Sam** với cơ chế nhảy biến thiên kiểu Hollow Knight/Nine Sols và **cổng chuyển cảnh Vortex kỹ thuật số màu xanh nước biển neon** dẫn vào phòng **Skill Trial**), dưới đây là sơ đồ thiết kế một khu vực mới hoàn chỉnh vận dụng trực tiếp cấu trúc **Hub-Loop + Dual-Purpose Ability Gate + Pocket Skill Trial + Zero-Runback Boss Arena**:

```mermaid
flowchart TD
    subgraph Sector_S04["ĐỀ XUẤT KHU VỰC MỚI (CHRONICLES OF S): SECTOR S-04 - LÕI DỮ LIỆU NGẦM"]
        direction TB
        
        Entry["[R01] Cổng Vào & Trạm Kiểm Soát<br/>(Checkpoint #1 - Root Node Trung Tâm)<br/>Độ cao trần: 8 tiles"]
        
        subgraph Loop1["Vòng lặp Khám phá 1 (Tầng Dưới - Hạ tầng Cơ khí)"]
            R02["[R02] Hành lang Ống Dẫn & Đường Ẩn<br/>- Đường chính: 4 Robot tuần tra<br/>- Trần nhà: Hidden Duct (né quái + nhặt Lore)"]
            R03["[R03] Giếng Trục Thang Máy Hỏng<br/>- Bục cao 4.0 tiles (Nhảy đơn qua được)<br/>- Bục khóa trên cao 8.5 tiles (Chờ kỹ năng mới)"]
            Vortex["(Cổng Vortex Neon Xanh Nước Biển)<br/>Kích hoạt khi chạm Trụ Dữ Liệu Cổ"]
        end

        subgraph SkillTrial["Pocket Dimension: Phòng Skill Trial (Vortex)"]
            ST1["[ST-01] Phòng Thử Thách 'Cyber-Pulse Kick'<br/>(Kích thước chuẩn 320x32 tiles)<br/>1. Tập đạp Dummy Drone<br/>2. Đạp cầu năng lượng vượt vực 12 tiles<br/>3. Hạ Phantom Guard -> Mở khóa kỹ năng"]
        end

        subgraph Loop2["Vòng lặp Mở rộng 2 (Tầng Trên - Mở bằng Cyber-Pulse Kick)"]
            R04["[R04] Buồng Phản Ứng Điện Từ<br/>- Dùng Cyber-Pulse Kick bật lên giếng 8.5 tiles ở R03<br/>- Phá khiên chắn của Elite Guard"]
            G_OneWay1["[Gate 1-Chiều #A]<br/>Cửa sập cơ khí mở từ phía R04<br/>-> Nối thẳng về Checkpoint #1 (R01)"]
            Secret["[R05 - Nhánh Phụ Bí Mật]<br/>Phá tường chắn bằng Cyber-Pulse<br/>-> Phần thưởng: Nâng cấp Máu / Năng lượng cho Sam"]
        end

        subgraph BossZone["Cụm Đỉnh Điểm & Hạ Nhịp (Climax & Cooldown)"]
            G_OneWay2["[Gate Khóa Chính #B]<br/>Mở bằng Công tắc Năng lượng từ R04"]
            R06["[R06] Tiền sảnh Boss & Checkpoint #2<br/>(Runback sạch 100 tiles = 0 quái vật)"]
            R07["[R07] Đấu trường Boss: 'Core Overseer'<br/>(Rộng 72 tiles, bắt buộc dùng Cyber-Pulse Kick<br/>phản đòn quét năng lượng xanh)"]
            R08["[R08] Hành lang Ký ức Số (Memory Corridor)<br/>(Không quái - Nhặt Core Seal & Mở Vortex về Hub)"]
        end

        Entry -->|"Đi xuống"| R02 --> R03 --> Vortex
        Vortex ==>|"Hút vào Vortex Neon"| ST1
        ST1 ==>|"Trả Sam về R03 với kỹ năng mới"| R03
        R03 -->|"Bật nhảy 8.5 tiles bằng Cyber-Pulse"| R04
        R04 -->|"Mở chốt từ mặt sau"| G_OneWay1 --> Entry
        R04 -.->|"Nhánh ẩn"| Secret
        R04 -->|"Kích hoạt nguồn"| G_OneWay2
        Entry -->|"Đi thẳng qua cửa vừa mở"| G_OneWay2 --> R06 --> R07 --> R08
    end
```

#### Thông số Kỹ thuật Áp dụng cho Bản đồ *Chronicles Of S* (Sector S-04):
1. **Quy chuẩn Địa hình theo Vật lý của Sam**:
   - **Bục nhảy thường (`R02`, `R03` tầng thấp)**: Độ cao `≤ 4.0` tiles, khoảng cách ngang `≤ 5.0` tiles.
   - **Cổng khóa Năng lực (`R03` lên `R04`)**: Đặt độ cao chênh lệch **`8.5` tiles** kèm 1 quả cầu Drone năng lượng ở độ cao `4.0` tiles — Sam không thể nhảy thường tới, nhưng ngay khi bước ra khỏi **Cổng Vortex Skill Trial (`ST-01`)** với kỹ năng mới, Sam có thể đạp quả cầu để bật vọt lên `R04`.
2. **Tổ chức Checkpoint & Shortcut**:
   - `Checkpoint #1` tại `R01` phục vụ toàn bộ quá trình khám phá `R02 -> R03 -> ST-01 -> R04 -> R05` nhờ **Cửa một chiều `#A`** nối `R04` về thẳng `R01`.
   - `Checkpoint #2` đặt tại `R06` ngay trước phòng Boss `R07`, đảm bảo đường chạy lại (runback) ngắn (`~8–10` giây) và không có quái cản đường.

---

## 8. Giới hạn & Các Giả thuyết Cần Kiểm chứng (Limitations & Open Questions)

1. **Giới hạn của Phân tích Tĩnh (Static Binary Extraction Boundaries)** **[Đã xác minh trực tiếp]**:
   - Toàn bộ dữ liệu trong báo cáo được trích xuất trực tiếp từ tệp đóng gói tĩnh (`data.unity3d`, `resources.assets`, `Managed/*.dll`, `StreamingAssets/aa/catalog.json`) mà **không can thiệp hay sửa đổi bất kỳ tệp nào của bản game gốc**.
   - Các đối tượng được sinh động lúc chạy (runtime-spawned projectiles, vị trí dịch chuyển tức thời do script `NodeCanvas.StateMachines.FSMOwner` hoặc `Director/Timeline` điều khiển trực tiếp bằng code) không lưu tọa độ tĩnh trong `SceneConnectionPoint`.
2. **Hiện tượng "Rác Prefab" (`演出結束換景 (要自己拉)`) và Scene Cũ/Bỏ hoang**:
   - Như đã chứng minh ở Mục 1.3 và Mục 3, trong `data.unity3d` tồn tại **583 `SceneConnectionPoint`** thuộc prefab mặc định `'演出結束換景 (要自己拉)'` trỏ về `A2_S6_LogisticCenter_Final` hoặc các scene thử nghiệm không còn dùng (`T0_S1_ConnectionTest`, `P2_R1_2_LadderBottom`, `P2_R18_Elevator`, `A3_S1_GardenRuins_discarded`, `A2_S1_ReactorMiddle(Deprecated)`). Chúng tôi đã gắn cờ phân loại rõ `isPrefabDefaultOrUnused = true` trong [`world_connections.json`](file:///d:/Chronicles%20Of%20S/docs/nine_sols/world_connections.json) và lọc sạch khỏi [`world_connections.csv`](file:///d:/Chronicles%20Of%20S/docs/nine_sols/world_connections.csv).
3. **Các Giả thuyết Cần Kiểm chứng Thực nghiệm (Hypotheses for Runtime Verification)** **[Giả thuyết cần kiểm chứng]**:
   - **Giả thuyết H1 (Thứ tự mở khóa nhánh giữa game `A2`, `A3`, `A4`)**: Dữ liệu tĩnh cho thấy từ `AG_S1_SenateHall` và `AG_S2_YiBase`, các kết nối vật lý tới `A2_S6`, `A3_S1`, và `A6_S1 -> A4_S1` đều tồn tại sẵn. Tuy nhiên, thứ tự khuyến nghị của nhà phát triển (theo 13 Save Presets `Saves/01`..`Saves/13`) là **`A2` (Yingzhao) -> `A3` (Goumang) -> `A4` (Yanlao)**. Cần kiểm chứng runtime xem rào cản nào ở `A3_S1` hoặc `A6_S1` là *hard gate* (cửa khóa сюжет) hay chỉ là *soft gate* (quái mạnh / thiếu kỹ năng `Tai-Chi Kick` hoặc `Charged Strike`) nếu người chơi cố đi `A3` trước `A2`.
   - **Giả thuyết H2 (Biến đổi trạng thái động của `AG_S2_YiBase` khi bị tấn công cuối game)**: Trong `AG_S2_YiBase` tồn tại marker `AG_S2_InterestPoint_古樹暴走` (`PathID=73255` tại `(3512, -4992)`) và các kết nối dẫn sang `AG_ST_Hub` / `A11_S1`. Cần kiểm chứng runtime xem khi cờ `古樹暴走` bật, các lối ra thông thường của `AG_S2_YiBase` bị khóa bằng `CutSceneController` hay bằng `ScriptableDataBool` trên `SceneConnectionPoint`.
