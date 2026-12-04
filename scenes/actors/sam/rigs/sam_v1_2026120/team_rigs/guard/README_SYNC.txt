Sam Guard (Do don) - cap nhat 01/12/2026

1. Dong bo kich thuoc voi Idle / Run V5 / Dash / Jump
   - display_scale = 0.5 giu nguyen: than (boot, dui, nguc) da cung co voi Idle da dong bo (~679 px khi dung thang).
   - Them head_scale = 1.12 (bone Head, gom ca toc): dau Guard bang dung co dau Idle / Run
     (cac animate kia deu dung dau to hon anh ve goc: Run lay dau V3, Idle x1.15).
   - Goc (0,0) van o giua hai ban chan, sat mat dat - giong cac animate khac.

2. Sua chuyen dong guard_impact
   - Ban cu: node Recoil day CA NGUOI (ke ca ban chan) lui ~24 px roi truot ve -> chan truot qua lai.
   - Ban moi: recoil_slide_ratio = 0 -> ban chan bam dat; luc giat lui don vao hong (recoil_hip_share 0.55)
     va goi (recoil_knee_share 0.3). Dich chuyen that van do knockback (CharacterBody2D) lo.
     Muon kieu cu: dat recoil_slide_ratio = 1.
   - Cac thong so khac giu nguyen. Animation duoc dung lai tu dong khi mo scene / chay game
     (auto_rebuild_on_ready), hoac bam "Dung lai animation" trong Inspector cua SamGuard.

Ban cu: scripts/sam_guard.gd.bak_before_sync_0112
