# -*- coding: utf-8 -*-
"""
Dựng rig Mesh Deformation cho tư thế Đỡ đòn (Guard) của Sam.

Đầu vào : ../../Tư thế đỡ đòn.png   (ảnh gốc, KHÔNG bị sửa)
Đầu ra  : assets/sam_guard.png           (ảnh đã làm sạch viền / nhiễu alpha)
          assets/sam_guard_blade_flash.png  (lớp phát sáng lưỡi kiếm)
          scenes/sam_guard.tscn          (Skeleton2D + Polygon2D có weight + VFX + AnimationPlayer)
          tools/debug_weights.png        (ảnh kiểm tra vùng weight)

Chạy:  python tools/build_guard_rig.py   (trong thư mục Godot_Guard_Project)

Ý tưởng: KHÔNG tách part. Cả nhân vật là 1 ảnh trên 1 lưới Polygon2D (ô 8 px).
Mỗi đỉnh lưới có weight theo 9 xương nhỏ. Mặt, tai nghe, lưỡi kiếm + chuôi + găng
được gán weight CỨNG (100% một xương) nên không bao giờ bị méo; phần co giãn chỉ nằm
ở eo, cổ, đùi, cẳng chân và gốc tóc.
"""
import json
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
PROJ = os.path.dirname(HERE)
SRC = os.path.join(os.path.dirname(PROJ), "Tư thế đỡ đòn.png")

CELL = 8                      # kích thước ô lưới (px ảnh gốc)
ROOT = (606, 1237)            # gốc toạ độ: giữa hai bàn chân, sát mặt đất

# ---- Vị trí xương (toạ độ ảnh gốc) --------------------------------------
BONES = [  # name, parent, global pos
    ("Root", None, ROOT),
    ("Hips", "Root", (645, 760)),
    ("Chest", "Hips", (650, 700)),      # trục eo – ngực ngả quanh điểm này
    ("Head", "Chest", (655, 485)),      # cổ
    ("Ahoge", "Head", (680, 235)),      # gốc chỏm tóc
    ("HairBack", "Head", (585, 330)),   # gốc mảng tóc sau
    ("Arms", "Chest", (800, 440)),      # tay cầm + kiếm (trục ở chuôi)
    ("KneeF", "Root", (440, 955)),      # gối chân trước (bên trái ảnh)
    ("KneeB", "Root", (865, 880)),      # gối chân sau (bên phải ảnh)
]
BONE_NAMES = [b[0] for b in BONES]
BONE_POS = {b[0]: b[2] for b in BONES}

# Lưỡi kiếm: từ chắn kiếm tới mũi kiếm
BLADE_BASE = (738, 515)
BLADE_TIP = (298, 882)
LEG_F = [(575, 800), (440, 955), (255, 1105)]   # hông -> gối -> cổ chân
LEG_B = [(735, 790), (865, 880), (905, 1085)]


def load_clean():
    im = Image.open(SRC).convert("RGBA")
    a = np.array(im)
    alpha = a[:, :, 3]
    solid = (alpha >= 128)
    # giữ lại mảng liền chính + các mảng lớn (bỏ nhiễu viền AI)
    # mảng liền chính: flood fill 1 lần từ giữa thân
    tmp = Image.fromarray((solid * 255).astype(np.uint8))
    ImageDraw.floodfill(tmp, (650, 620), 128)
    keep = np.array(tmp) == 128
    # phần còn lại (ít): BFS bằng Python, giữ mảng >= 300 px, bỏ nhiễu nhỏ
    rest = solid & ~keep
    H, W = solid.shape
    seen = np.zeros(solid.shape, bool)
    removed = 0
    for y0, x0 in zip(*np.nonzero(rest)):
        if seen[y0, x0]:
            continue
        stack = [(y0, x0)]
        seen[y0, x0] = True
        comp = []
        while stack:
            y, x = stack.pop()
            comp.append((y, x))
            for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                ny, nx = y + dy, x + dx
                if 0 <= ny < H and 0 <= nx < W and rest[ny, nx] and not seen[ny, nx]:
                    seen[ny, nx] = True
                    stack.append((ny, nx))
        if len(comp) >= 300:
            for y, x in comp:
                keep[y, x] = True
        else:
            removed += len(comp)
    out = a.copy()
    out[:, :, 3] = np.where(keep, 255, 0)
    out[~keep, :3] = 0
    print("clean: removed", removed, "noise px; kept", int(keep.sum()))
    return out, keep


def poly_mask(shape, pts):
    m = Image.new("L", (shape[1], shape[0]), 0)
    ImageDraw.Draw(m).polygon(pts, fill=255)
    return np.array(m) > 0


def line_mask(shape, p0, p1, width):
    m = Image.new("L", (shape[1], shape[0]), 0)
    ImageDraw.Draw(m).line([p0, p1], fill=255, width=width)
    d = ImageDraw.Draw(m)
    r = width // 2
    for p in (p0, p1):
        d.ellipse([p[0] - r, p[1] - r, p[0] + r, p[1] + r], fill=255)
    return np.array(m) > 0


def circle_mask(shape, c, r):
    m = Image.new("L", (shape[1], shape[0]), 0)
    ImageDraw.Draw(m).ellipse([c[0] - r, c[1] - r, c[0] + r, c[1] + r], fill=255)
    return np.array(m) > 0


def dilate(m, r):
    img = Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(2 * r + 1))
    return np.array(img) > 0


def blur(f, sigma):
    r = int(sigma * 3)
    k = np.exp(-0.5 * (np.arange(-r, r + 1) / sigma) ** 2)
    k /= k.sum()
    out = f.astype(np.float32)
    for axis in (0, 1):
        pad = [(0, 0), (0, 0)]
        pad[axis] = (r, r)
        p = np.pad(out, pad, mode="edge")
        acc = np.zeros_like(out)
        n = out.shape[axis]
        for i, w in enumerate(k):
            acc += w * (p[i:i + n, :] if axis == 0 else p[:, i:i + n])
        out = acc
    return out


def smooth(x):
    x = np.clip(x, 0.0, 1.0)
    return x * x * (3 - 2 * x)


def leg_param(xx, yy, pts):
    """t: 0 = hông, 1 = gối, 2 = cổ chân (chiếu lên đường gấp khúc)."""
    best_d = None
    best_t = None
    for i in range(2):
        ax, ay = pts[i]
        bx, by = pts[i + 1]
        vx, vy = bx - ax, by - ay
        L2 = vx * vx + vy * vy
        s = ((xx - ax) * vx + (yy - ay) * vy) / L2
        sc = np.clip(s, 0, 1)
        d = (xx - (ax + sc * vx)) ** 2 + (yy - (ay + sc * vy)) ** 2
        t = i + s
        if best_d is None:
            best_d, best_t = d, t
        else:
            sel = d < best_d
            best_d = np.where(sel, d, best_d)
            best_t = np.where(sel, t, best_t)
    return np.clip(best_t, 0, 2)


def build_weights(shape):
    H, W = shape
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    ch = {n: np.zeros(shape, np.float32) for n in BONE_NAMES}

    # --- vùng cứng ---------------------------------------------------------
    blade = line_mask(shape, BLADE_BASE, BLADE_TIP, 42)
    hilt = poly_mask(shape, [(722, 522), (745, 445), (795, 328), (880, 298), (948, 286),
                             (955, 345), (912, 368), (978, 380), (982, 505), (862, 512),
                             (832, 560), (822, 602), (738, 602)])
    arms_rigid = blade | hilt
    headset = poly_mask(shape, [(428, 172), (468, 146), (618, 298), (604, 338), (556, 332)]) \
        | circle_mask(shape, (550, 372), 47)
    face = poly_mask(shape, [(598, 318), (782, 296), (792, 384), (762, 482), (642, 492), (598, 440)])
    head_rigid = headset | face
    shoulder_pad = poly_mask(shape, [(498, 486), (612, 478), (612, 572), (498, 572)])

    # --- nhãn vùng mềm -----------------------------------------------------
    label_head = (yy < 482)
    label_chest = (yy >= 482) & (yy < 706)
    label_hips = (yy >= 706)

    # chỏm tóc
    ahoge = (yy < 242) & (xx > 520) & ~headset
    d_ah = np.hypot(xx - BONE_POS["Ahoge"][0], yy - BONE_POS["Ahoge"][1])
    w_ah = np.where(ahoge, smooth((d_ah - 15) / 95.0), 0)
    # tóc sau
    hairb = (xx < 578) & (yy >= 242) & (yy < 532) & ~headset & ~shoulder_pad
    w_hb = np.where(hairb, smooth((BONE_POS["HairBack"][0] - 8 - xx) / 120.0), 0)

    ch["Ahoge"] += w_ah
    ch["HairBack"] += w_hb
    ch["Head"] += np.where(label_head, 1.0 - w_ah - w_hb, 0)
    ch["Chest"] += np.where(label_chest, 1.0, 0)

    # chân: hông -> gối -> gốc (bàn chân cố định)
    legs = label_hips.copy()
    side_f = xx < 640
    tF = leg_param(xx, yy, LEG_F)
    tB = leg_param(xx, yy, LEG_B)
    t = np.where(side_f, tF, tB)
    # chỉ coi là chân khi đã xuống dưới đường hông
    hip_line = 790
    t = np.where(yy < hip_line, 0.0, t)
    w_hip = np.where(t <= 1, 1 - smooth(t / 0.85), 0)
    w_knee = np.where(t <= 1, smooth(t / 0.85), 1 - smooth((t - 1.12) / 0.6))
    w_root = np.where(t <= 1, 0, smooth((t - 1.12) / 0.6))
    ch["Hips"] += np.where(legs, w_hip, 0)
    ch["KneeF"] += np.where(legs & side_f, w_knee, 0)
    ch["KneeB"] += np.where(legs & ~side_f, w_knee, 0)
    ch["Root"] += np.where(legs, w_root, 0)

    # tay + kiếm cũng là vùng mềm ở ngoài lõi cứng một chút
    arms_soft = dilate(arms_rigid, 6)
    for n in BONE_NAMES:
        ch[n] = np.where(arms_soft, 0, ch[n])
    ch["Arms"] = np.where(arms_soft, 1.0, 0).astype(np.float32)

    # --- làm mềm ranh giới -------------------------------------------------
    for n in BONE_NAMES:
        ch[n] = blur(ch[n], 11)

    # --- ép vùng cứng (nở thêm 1 ô để mọi tam giác chạm vào đều cứng) ------
    pad = CELL + 2
    ar = dilate(arms_rigid, pad)
    hr = dilate(head_rigid, pad) & ~ar
    for n in BONE_NAMES:
        ch[n] = np.where(ar, 1.0 if n == "Arms" else 0.0, ch[n])
        ch[n] = np.where(hr, 1.0 if n == "Head" else 0.0, ch[n])
    # bàn chân: dưới cổ chân luôn đứng yên
    feet = yy > 1100
    for n in BONE_NAMES:
        ch[n] = np.where(feet & ~ar, 1.0 if n == "Root" else 0.0, ch[n])

    tot = sum(ch[n] for n in BONE_NAMES)
    tot = np.where(tot < 1e-5, 1, tot)
    for n in BONE_NAMES:
        ch[n] = ch[n] / tot
    masks = dict(blade=blade, hilt=hilt, head_rigid=head_rigid)
    return ch, masks


def build_mesh(keep):
    H, W = keep.shape
    nx, ny = (W + CELL - 1) // CELL, (H + CELL - 1) // CELL
    cells = []
    for cy in range(ny):
        for cx in range(nx):
            blk = keep[cy * CELL:(cy + 1) * CELL, cx * CELL:(cx + 1) * CELL]
            if blk.any():
                cells.append((cx, cy))
    vid = {}
    verts = []
    quads = []
    for cx, cy in cells:
        idx = []
        for (gx, gy) in ((cx, cy), (cx + 1, cy), (cx + 1, cy + 1), (cx, cy + 1)):
            if (gx, gy) not in vid:
                vid[(gx, gy)] = len(verts)
                verts.append((gx * CELL, gy * CELL))
            idx.append(vid[(gx, gy)])
        quads.append(idx)
    return verts, quads


def fmt(v):
    s = f"{v:.4f}".rstrip("0").rstrip(".")
    return s if s not in ("-0", "") else "0"


def main():
    os.makedirs(os.path.join(PROJ, "assets"), exist_ok=True)
    os.makedirs(os.path.join(PROJ, "scenes"), exist_ok=True)
    rgba, keep = load_clean()
    Image.fromarray(rgba).save(os.path.join(PROJ, "assets", "sam_guard.png"))
    H, W = keep.shape

    ch, masks = build_weights(keep.shape)

    # --- lớp flash lưỡi kiếm -----------------------------------------------
    r, g, b = rgba[:, :, 0].astype(int), rgba[:, :, 1].astype(int), rgba[:, :, 2].astype(int)
    blade_px = masks["blade"] & keep & (b > 170) & (b > r + 20)
    core = blade_px & (r > 150) & (g > 200)
    halo = dilate(blade_px, 6) & ~blade_px
    ys, xs = np.nonzero(blade_px | halo)
    x0, y0, x1, y1 = xs.min(), ys.min(), xs.max() + 1, ys.max() + 1
    fl = np.zeros((y1 - y0, x1 - x0, 4), np.uint8)
    sub = lambda m: m[y0:y1, x0:x1]
    fl[sub(halo)] = (60, 170, 255, 120)
    fl[sub(blade_px)] = (140, 225, 255, 255)
    fl[sub(core)] = (255, 255, 255, 255)
    Image.fromarray(fl).save(os.path.join(PROJ, "assets", "sam_guard_blade_flash.png"))
    flash_off = (int(x0), int(y0))

    # --- lưới -----------------------------------------------------------------
    verts, quads = build_mesh(keep)
    weights = {n: [] for n in BONE_NAMES}
    for (vx, vy) in verts:
        sx, sy = min(max(vx, 0), W - 1), min(max(vy, 0), H - 1)
        for n in BONE_NAMES:
            weights[n].append(float(ch[n][sy, sx]))
    print("mesh:", len(verts), "verts,", len(quads), "quads")

    # --- debug weights --------------------------------------------------------
    cols = {"Root": (90, 90, 90), "Hips": (230, 160, 40), "Chest": (60, 200, 90), "Head": (240, 60, 60),
            "Ahoge": (255, 120, 220), "HairBack": (180, 80, 255), "Arms": (40, 160, 255),
            "KneeF": (255, 255, 60), "KneeB": (60, 255, 255)}
    dbg = np.zeros((H, W, 3), np.float32)
    for n in BONE_NAMES:
        dbg += ch[n][:, :, None] * np.array(cols[n], np.float32)
    base = rgba[:, :, :3].astype(np.float32)
    mix = np.where(keep[:, :, None], 0.45 * base + 0.55 * dbg, dbg * 0.25)
    dimg = Image.fromarray(np.clip(mix, 0, 255).astype(np.uint8))
    d = ImageDraw.Draw(dimg)
    for n, p, pos in BONES:
        d.ellipse([pos[0] - 7, pos[1] - 7, pos[0] + 7, pos[1] + 7], outline=(255, 255, 255), width=3)
        d.text((pos[0] + 9, pos[1] - 6), n, fill=(255, 255, 255))
        if p:
            d.line([BONE_POS[p], pos], fill=(255, 255, 255), width=1)
    dimg.save(os.path.join(HERE, "debug_weights.png"))

    # --- ghi scene -------------------------------------------------------------
    write_scene(verts, quads, weights, flash_off)
    json.dump({"root": ROOT, "bones": {b[0]: b[2] for b in BONES}, "blade_base": BLADE_BASE,
               "blade_tip": BLADE_TIP, "cell": CELL}, open(os.path.join(HERE, "rig_layout.json"), "w"), indent=1)


def write_scene(verts, quads, weights, flash_off):
    L = []
    L.append('[gd_scene load_steps=8 format=3]\n')
    L.append('[ext_resource type="Script" path="res://scripts/sam_guard.gd" id="1_guard"]')
    L.append('[ext_resource type="Texture2D" path="res://assets/sam_guard.png" id="2_tex"]')
    L.append('[ext_resource type="Texture2D" path="res://assets/sam_guard_blade_flash.png" id="3_flash"]')
    L.append('[ext_resource type="Script" path="res://scripts/guard_vfx.gd" id="4_vfx"]\n')
    L.append('[sub_resource type="CanvasItemMaterial" id="mat_add"]\nblend_mode = 1\n')
    L.append('[node name="SamGuard" type="Node2D"]\nscript = ExtResource("1_guard")\n')
    L.append('[node name="Visual" type="Node2D" parent="."]\nscale = Vector2(0.5, 0.5)\n')
    L.append('[node name="Recoil" type="Node2D" parent="Visual"]\n')
    L.append(f'[node name="Rig" type="Node2D" parent="Visual/Recoil"]\nposition = Vector2({-ROOT[0]}, {-ROOT[1]})\n')
    L.append('[node name="Skeleton2D" type="Skeleton2D" parent="Visual/Recoil/Rig"]\n')
    paths = {}
    for name, parent, pos in BONES:
        if parent is None:
            local = pos
            ppath = "Visual/Recoil/Rig/Skeleton2D"
            paths[name] = name
        else:
            pp = BONE_POS[parent]
            local = (pos[0] - pp[0], pos[1] - pp[1])
            ppath = "Visual/Recoil/Rig/Skeleton2D/" + paths[parent]
            paths[name] = paths[parent] + "/" + name
        L.append(f'[node name="{name}" type="Bone2D" parent="{ppath}"]')
        L.append(f'position = Vector2({local[0]}, {local[1]})')
        L.append(f'rest = Transform2D(1, 0, 0, 1, {local[0]}, {local[1]})')
        L.append('auto_calculate_length_and_angle = false\nlength = 40.0\nbone_angle = -1.5708\n')
    arms_path = "Visual/Recoil/Rig/Skeleton2D/" + paths["Arms"]
    ap = BONE_POS["Arms"]
    L.append(f'[node name="SwordFlash" type="Sprite2D" parent="{arms_path}"]')
    L.append('visible = false\nz_index = 1\nmaterial = SubResource("mat_add")\ntexture = ExtResource("3_flash")\ncentered = false')
    L.append(f'position = Vector2({flash_off[0] - ap[0]}, {flash_off[1] - ap[1]})\n')
    for nm, p in (("BladeBase", BLADE_BASE), ("BladeTip", BLADE_TIP)):
        L.append(f'[node name="{nm}" type="Marker2D" parent="{arms_path}"]')
        L.append(f'position = Vector2({p[0] - ap[0]}, {p[1] - ap[1]})\n')

    L.append('[node name="Body" type="Polygon2D" parent="Visual/Recoil/Rig"]')
    L.append('texture_filter = 1\ntexture = ExtResource("2_tex")\nskeleton = NodePath("../Skeleton2D")')
    flat = ", ".join(f"{x}, {y}" for x, y in verts)
    L.append(f'polygon = PackedVector2Array({flat})')
    L.append(f'uv = PackedVector2Array({flat})')
    L.append('polygons = [' + ", ".join(f"PackedInt32Array({q[0]}, {q[1]}, {q[2]}, {q[3]})" for q in quads) + ']')
    bl = []
    for n in BONE_NAMES:
        bl.append(f'"{paths[n]}", PackedFloat32Array(' + ", ".join(fmt(w) for w in weights[n]) + ')')
    L.append('bones = [' + ", ".join(bl) + ']\n')

    L.append(f'[node name="VFX" type="Node2D" parent="Visual"]\nz_index = 5\nposition = Vector2({-ROOT[0]}, {-ROOT[1]})\nscript = ExtResource("4_vfx")\n')
    L.append('[node name="AnimationPlayer" type="AnimationPlayer" parent="."]\n')
    with open(os.path.join(PROJ, "scenes", "sam_guard.tscn"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(L))
    print("wrote scenes/sam_guard.tscn")


if __name__ == "__main__":
    main()
