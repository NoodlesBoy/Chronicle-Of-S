# Bộ VFX Map 1 Textured & Shader (Không Vector Thô) — 02/12/2026

Toàn bộ VFX trong **Map 1 (`Hanoi_R01 → R06`, `MiniBoss1`, `HTC One M7`, `Neo Hornet` & dàn quái V1.7)** đã được nâng cấp sang kiến trúc **Sprite Vẽ Tay RGBA + Flipbook 48 Frame + Shader Nhiễu Đa Tầng `512×512` + `GPUParticles2D` + `Line2D` Ribbon**.

## 1. Các Thay Đổi Chính

1. **Xóa sổ hoàn toàn các đoạn vẽ Vector thô (`draw_line` / `draw_circle` / `draw_polygon`):**
   - **Điện giật tê liệt (`scenes/actors/sam/paralysis_vfx.gd`):** Thay 5 đoạn thẳng cũ bằng hồ quang phân nhánh vẽ tay (`taopunk_lightning_arc_512.png`), flipbook sét 48 frame (`cyber_arc.png`), vòng xung EMP (`emp_shock_ring_512.png`) và hạt tia lửa Kenney.
   - **Tia bắn của `Watcher Turret` (`scenes/monster/watcher_turret.gd`):** Thay 3 vạch thẳng cũ bằng Shader lõi plasma cuộn nhiễu (`plasma_beam.gdshader` + `vfx_multi_noise_512.png`), chớp nòng & chớp nổ tường vẽ tay (`plasma_muzzle_blast_512.png`) và flare ngắm quang học lúc gồng.
   - **Đạn của `Phantom Moth` (`scenes/monster/phantom_moth_shot.gd`):** Thêm dải lụa `Line2D` gắn texture `tapered_energy_ribbon_256x64.png`, quầng sáng ma thuật Kenney và chùm tia lửa tím khi chạm mục tiêu.
   - **Khung xương đòn đánh, trúng đòn & nổ quái (`combat_actor_vfx.gd` & `event_vfx.gd`):** Chuyển toàn bộ sang chớp kiếm *Nine Sols* (`parry_katana_flare_512.png`), vòng EMP (`emp_shock_ring_512.png`), chớp nổ plasma (`plasma_muzzle_blast_512.png`) và khói/xung vẽ tay (`medusam_approved_vfx.png`).
   - **Bẫy Laser / Điện cao thế (`laser_beam_vfx.gd`, `laser_warning_vfx.gd`), 3 Drone (`mini_boss_1_drone.gd`, `mini_boss_1.gd`), Cửa nứt `R01` (`r01_cracked_door.gd`), vật phẩm (`antenna_pickup.gd`, `htc_camera_pickup.gd`), và toàn bộ bộ chiêu Boss `HTC One M7` (`htc_boss_room.gd`) & `Neo Hornet` (`neo_hornet_boss.gd`, `boss_contact_art.gd`):** Toàn bộ đấm đất, sóng xung âm, cột sét Focus, phóng S-Pen, lốc Storm, bẫy gai và phản đòn đều chuyển sang dải năng lượng vát biên, tia sét phân nhánh vẽ tay, vòng xung EMP và `GPUParticles2D` tia lửa thật.

2. **VFX Môi Trường Có Chủ Đích (Không có bong bóng trôi ngẫu nhiên):**
   - **Buồng Cryo vỡ (`Hanoi_R01`):** Khói nitơ lạnh `GPUParticles2D` (`cryo_mist_puff_256.png`) tràn thấp sát sàn ngay dưới chân các buồng ngủ đông vỡ kính.
   - **Mái đèn trần & Giếng thông gió (`R01 → R04`):** Luồng sáng `volumetric_godrays.gdshader` dùng nhiễu đa tầng `512×512` đi kèm hạt bụi sao lấp lánh bên trong vùng chiếu sáng.
   - **Sàn thép phòng sạch (`R01`, `R02`, `R04`, `R05`):** Phản chiếu gương mờ của Sam qua `planar_floor_reflection.gdshader` có vân xước kim loại ngang.
   - **Galaxy S1, Terminal Hologram, Checkpoint, Cổng R03, Lò phế liệu HTC & Cổng ra Thành Phố:** Sóng khúc xạ nhiễu `chromatic_shockwave.gdshader`, màn hình `hologram_projection.gdshader`, hơi nước thủy lực `GPUParticles2D`, tàn lửa lò nung HTC và ánh neon ấm tràn từ `Portal_To_City`.

3. **Các Cụm Set-Piece, Quiz Hologram & Đạo Cụ Map 1 (Ngoài Phòng Boss Neo):**
   - **Giao diện Câu Hỏi Trắc Nghiệm (`quiz_panel.tscn`, `quiz_panel.gd`, `quiz_feedback.gd` + 4 shader `scenes/vfx/quiz/shaders/`):** Nền mờ trường năng lượng, khung hologram viền động, thẻ đáp án phát sáng theo chọn/đúng/sai và con dấu trạng thái (`fx_time` chạy mượt cả khi game pause).
   - **Mở màn & Hồi Máu (`r01_opening_intro.gd`, `r01_hightech_chamber.gd`, `sam_heal_vfx.gd`, `data_pillar.gd`, `r02_secret_well.gd`):** Quả cầu linh hồn sao chổi, volumetric godrays + nitơ lạnh buồng thức tỉnh, hào quang hồi máu Qi của Sam, lu hồi máu nano và giếng khí nén R02.
   - **Cổng Năng Lượng & Bảo Mật (`plasma_barrier_shield.gdshader`, `r03_energy_chamber_gate.gd`, `r03_secret_side_door.gd`, `r03_data_gate.gd`, `r04_left_boot_flow.gd`, `breakable_gate.gd`, `interactive_door.gd`):** Màng chắn plasma FBM/Voronoi đa tầng (xanh ngọc / đỏ rực / cam kiểm định), laser quét sinh trắc, khóa 3 thẻ từ bay có đuôi sao chổi, tủ kính Giày Trái KCD và tia lửa vỡ cổng.
   - **Di Chuyển, Trạm & Đạo Cụ Lab (`lab_shortcut_pipe.gd`, `dash_narrow_passage.gd`, `data_terminal.gd`, `climb_ladder.gd`, `r03_elevator_reception.gd`, `r04_elevator_reception.gd`, `elevator_platform.gd`, `kcd_station_alcove.gd`, `r02_dash_station_alcove.gd`, `htc_vault_bay.gd`, `checkpoint.gd`, `upgrade_station.gd`, `transient_cue.gd`, `timed_laser.gd`, `r04_sky_views_signboard.gd`, `r01_tool_vault_decor.gd`, `r03_storage_sign.gd`, `r01_lab_playground_props.gd`):** Ống khí áp xả tại vòi khi Sam đi qua, khe Dash luồng khí trượt, thang nâng tuần hoàn nhiều cabin + luồng đẩy đôi, giếng R06 có ánh sáng từ hai cửa chuyển phòng, đèn vòm thể tích, thang máy phản lực từ tính, hào quang Checkpoint/Trạm kỹ năng và đầu phát tinh thể laser.
   - **Quái Map 1, Mini-Boss 1, Đỡ Đòn Sam, NPC & HUD (`volt_mantis.gd`, `phantom_moth.gd`, `patrol_bot.gd`, `mini_boss_1_drone_visual.gd`, `guard_vfx.gd`, `npc_kien.gd`, `boss_bar.gd`, `region_title_banner.gd`):** Bọ Ngựa Điện có hồ quang bọc càng & vệt lướt plasma, Bướm Ảo Ảnh có tia phân thân & vòng sạc cánh, Robot Tuần Tra có đèn quét radar & chập mạch khi bị đánh văng, 3 Drone Mini-Boss 1 có hồ quang nối tinh thể, Parry của Sam có lõi sao anamorphic chuẩn Nine Sols, NPC Kiên Cún Con có vòng tương tác dịu, thanh máu Boss vát góc Phase 2 rực nhiệt và biển báo tên phòng có flare PCB & dải quét hologram.

## 2. Tinh Chỉnh Trong Godot Inspector

Mở `res://assets/vfx/world/map1_ultra_style.tres` trong Inspector để chỉnh độ mạnh từng nhóm (`0.0 → 2.0`) hoặc bật/tắt nhanh.

## 3. Bộ Công Cụ Đã Cài Đặt Ở `v1.7/tools/`

- **Addons trong `Nine Sols Sam/addons/`:** `godot_mcp_toolkit`, `kenney_particle_pack` (80 texture CC0), `vfx_library` (35+ hiệu ứng & 17+ shader), `trail_2d`, `mcp-server-godot-editor`.
- **Chụp & đối chiếu hình ảnh thật `1280×720`:** `python v1.7/tools/vfx-studio/capture_map1_live.py` xuất ảnh chụp OpenGL thật vào `v1.7/tools/vfx-studio/captures/`.
