# Builds Sam's jump on the Run V4 rig (same bones, parts and proportions as run_v4 / dash) -> sam_jump_v4.tscn
#   python tools/make_jump_anim.py        (from the Jump_Godot_20261130 folder; plain Python 3, no packages)
#
# Source rig: assets/run_v4/sam_run_v4.tscn (copy of Running/V4-2711/Godot_Run_V4/scenes/sam_run_v4.tscn with
# its art under assets/run_v4/art). Output: sam_jump_v4.tscn = that rig + animations
#   run_v4       the run cycle (unchanged)
#   run_to_jump  whole jump: run -> takeoff -> flight -> landing -> run (not looped)
#   jump_start / jump_air / jump_land   the same, cut at takeoff and touch-down (for the game state machine)
#
# How the jump is made (01/12/2026), same beats as the old Jump_20261130 clip:
#   - it starts ON a run_v4 frame (JUMP_FROM_U, the reference pose) and ends ON a run_v4 frame: the run resumes
#     there (root meta run_after_jump_t), no pose pop and no size pop between run / dash / jump.
#   - takeoff = the near (F) foot's run stance, loaded deeper (DIP) and pushed off with real upward speed (V0).
#   - flight: the pelvis follows a true parabola (constant gravity) from toe-off to touch-down, so the launch
#     speed is exactly the speed at toe-off (no hitch) and the landing speed is what gravity gives.
#     The legs keep running through the air in slow motion and tuck up at the apex (TUCK).
#   - landing on the far (B) foot = its run stance, with a weighty crouch (CROUCH) that decays into the run.
#   - planted feet are pinned with 2-bone IK and slide back at the run ground speed (1760 px/s), exactly like
#     run_v4, so the in-place convention is the same for run, dash and jump.
#   - arms swing up on the jump, the torso straightens in the air and folds on landing; hair and sword follow
#     the pelvis acceleration with damped springs.
import math, os, re

PROJ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(PROJ, 'assets', 'run_v4', 'sam_run_v4.tscn')
DST = os.path.join(PROJ, 'sam_jump_v4.tscn')
RUN_ANIM = 'run_v4'
RATE = 60.0

# ---- timing (run phase u in 0..1, run cycle = 0.7 s) ---------------------------------------------------
JUMP_FROM_U = 0.0      # jump starts on this run frame (reference pose: near knee up, far leg back)
TAKEOFF_TD_U = 0.175   # near foot touch-down in run_v4
TAKEOFF_U = 0.36       # near toe-off in run_v4 -> leaves the ground
LAND_U = 0.675         # far foot touch-down in run_v4
AIRTIME = 0.62         # s in the air (run_v4: 0.22 s between those two phases)
LAND_RECOVER = 0.40    # s from touch-down until the run takes over completely
# ---- shape --------------------------------------------------------------------------------------------
V0 = -1450.0           # px/s vertical pelvis speed at toe-off (negative = up)
DIP = 38.0             # px extra pelvis drop while loading on the takeoff foot
CROUCH = 58.0          # px extra pelvis drop after touch-down
CROUCH_AT = 0.08       # s after touch-down, deepest point
TUCK = {'F': (62.0, 176.0, 1.15), 'B': (28.0, 132.0, 0.75)}   # apex leg pose: thigh dir, shin dir (deg), sole (rad)
TUCK_W = 0.85
ARM_UP = 0.75          # rad: inner arm swings forward/up during the jump
SWORD_BACK = 0.08      # rad: sword arm lifts back a little more in the air (on top of the reference trail)
TORSO_AIR = -0.08      # rad: torso a bit more upright in the air
TORSO_LOAD = 0.06      # rad: extra fold while loading
TORSO_LAND = 0.13      # rad: extra fold on landing
# damped springs driven by the pelvis vertical acceleration: [omega, zeta, gain]  (+ = tip up)
SPRINGS = {   # gain = rad per px/s2 of steady acceleration (old jump tool: 0.18..0.65 per 20000 px/s2)
    'hips/torso/head/hair_0:rotation': (11.0, 0.32, 1.5e-5),
    'hips/torso/head/hair_0/hair_1:rotation': (10.0, 0.28, 2.2e-5),
    'hips/torso/head/hair_0/hair_1/hair_2:rotation': (9.0, 0.25, 3.0e-5),
    'hips/torso/arm_F_upper/arm_F_lower/hand_sword:rotation': (9.0, 0.35, 0.8e-5),
    'hips/torso/arm_F_upper/arm_F_lower:rotation': (11.0, 0.40, 0.4e-5),
}
SPRING_FADE = 0.15     # s: springs eased to 0 before the run takes over

SK = 'Skeleton2D/root/'
SWORD_CHAIN = ('arm_F_upper', 'arm_F_upper/arm_F_lower', 'arm_F_upper/arm_F_lower/hand_sword')
D = math.radians
NUM = r'-?\d+(?:\.\d+)?(?:e-?\d+)?'

# ---- rig geometry (same as Running/tools/make_run_v4_anim.py) -------------------------------------------
LEGS = {
    'F': dict(hip=(-5.0, -5.0), knee=(140.0, 55.0), ankle=(-93.0, 58.0),
              thigh='hips/thigh_F', shin='hips/thigh_F/shin_F', foot='hips/thigh_F/shin_F/foot_F'),
    'B': dict(hip=(-15.0, 10.0), knee=(-83.63714, 82.73347), ankle=(-116.0, 53.0),
              thigh='hips/thigh_B', shin='hips/thigh_B/shin_B', foot='hips/thigh_B/shin_B/foot_B'),
}
SPR_FOOT_POS = (-73.0, -25.0)
BOOT_POS, BOOT_ROT, BOOT_S = (64.3989, -21.1435), 0.8198, 0.72
HEEL_TEX, TOE_TEX = (72.0, 125.0), (152.0, 124.0)
BOOT_HULL = [(2, 70), (6, 21), (11, 14), (12, 13), (60, 1), (66, 0), (70, 0), (85, 1), (91, 7), (96, 13),
             (152, 93), (152, 111), (151, 124), (68, 124), (2, 119)]

def add(a, b): return (a[0] + b[0], a[1] + b[1])
def sub(a, b): return (a[0] - b[0], a[1] - b[1])
def mul(a, k): return (a[0] * k, a[1] * k)
def rot(v, t): c, s = math.cos(t), math.sin(t); return (c * v[0] - s * v[1], s * v[0] + c * v[1])
def ang(v): return math.atan2(v[1], v[0])
def norm(v): return math.hypot(v[0], v[1])
def boot_local(p): return add(add(SPR_FOOT_POS, BOOT_POS), rot(mul(p, BOOT_S), BOOT_ROT))
HEEL, TOE = boot_local(HEEL_TEX), boot_local(TOE_TEX)
SOLE_L = ang(sub(TOE, HEEL))
HULL_L = [boot_local(p) for p in BOOT_HULL]
# sword arm chain (torso space) and the blade outline (convex hull of art/v4/hand_sword.png in the sprite)
ARM_F = [(20.0, -104.0), (-85.7611, 22.2756), (-76.6586, 27.2564)]      # arm_F_upper, arm_F_lower, hand_sword positions
SWORD_SPR = ((-367.5246, 82.5616), -0.2879, 0.72)
SWORD_HULL = [(1, 134), (23, 124), (39, 119), (478, 3), (489, 3), (496, 4), (507, 7), (523, 12), (525, 13), (528, 16),
              (530, 20), (531, 23), (532, 27), (532, 36), (531, 44), (529, 48), (491, 65), (412, 82), (65, 150),
              (59, 151), (38, 151), (7, 142), (1, 136)]
SWORD_CLEAR = 10.0     # px the blade keeps above the ground (the arm lifts if needed)

def sword_lowest(pose):
    hips = pose[SK + 'hips:position']; g = pose.get(SK + 'hips:rotation', 0.0) + pose[SK + 'hips/torso:rotation']
    p = hips
    for k, bp in enumerate(SWORD_CHAIN):
        p = add(p, rot(ARM_F[k], g))
        g += pose[SK + 'hips/torso/' + bp + ':rotation']
    (sx, sy), sr, ss = SWORD_SPR
    o = add(p, rot((sx, sy), g))
    return max(add(o, rot(mul(q, ss), g + sr))[1] for q in SWORD_HULL)

def hip_joint(leg, hips, hr): return add(hips, rot(LEGS[leg]['hip'], hr))

def leg_fk(leg, hips, hr, a):
    """a = (thigh dir deg, shin dir deg, sole rad) -> ankle, toe, lowest boot y."""
    L = LEGS[leg]
    knee = add(hip_joint(leg, hips, hr), rot((norm(L['knee']), 0), D(a[0])))
    ankle = add(knee, rot((norm(L['ankle']), 0), D(a[1])))
    fw = a[2] - SOLE_L
    return ankle, add(ankle, rot(TOE, fw)), max(add(ankle, rot(p, fw))[1] for p in HULL_L)

def ik_leg(leg, hip, ankle):
    L = LEGS[leg]; l1 = norm(L['knee']); l2 = norm(L['ankle'])
    d = sub(ankle, hip); dist = min(norm(d), (l1 + l2) * 0.9995)
    a = ang(d)
    alpha = math.acos(max(-1.0, min(1.0, (l1 * l1 + dist * dist - l2 * l2) / (2 * l1 * dist))))
    t = a - alpha
    knee = add(hip, rot((l1, 0), t))
    return math.degrees(t), math.degrees(ang(sub(add(hip, rot((dist, 0), a)), knee)))

def get_abs(pose, leg):
    L = LEGS[leg]; hr = pose.get(SK + 'hips:rotation', 0.0)
    tw = hr + pose[SK + L['thigh'] + ':rotation']
    sw = tw + pose[SK + L['shin'] + ':rotation']
    fw = sw + pose[SK + L['foot'] + ':rotation']
    return (math.degrees(tw + ang(L['knee'])), math.degrees(sw + ang(L['ankle'])), fw + SOLE_L)

def set_abs(pose, leg, a, ref):
    L = LEGS[leg]; hr = pose.get(SK + 'hips:rotation', 0.0)
    tw = D(a[0]) - ang(L['knee']); sw = D(a[1]) - ang(L['ankle']); fw = a[2] - SOLE_L
    for key, v in ((L['thigh'], tw - hr), (L['shin'], sw - tw), (L['foot'], fw - sw)):
        k = SK + key + ':rotation'
        pose[k] = ref[k] + math.remainder(v - ref[k], math.tau)

# ---- scene / track helpers ---------------------------------------------------------------------------------
def parse_value(s):
    s = s.strip()
    if s.startswith('Vector2('):
        a = re.findall(NUM, s[8:]); return (float(a[0]), float(a[1]))
    return float(s)

def split_values(s):
    out, depth, cur = [], 0, ''
    for ch in s:
        if ch == '(': depth += 1
        if ch == ')': depth -= 1
        if ch == ',' and depth == 0: out.append(cur); cur = ''
        else: cur += ch
    if cur.strip(): out.append(cur)
    return [parse_value(x) for x in out]

def anim_block(src, name):
    rid = re.search(r'&"%s": SubResource\("([^"]+)"\)' % re.escape(name), src).group(1)
    i = src.index('[sub_resource type="Animation" id="%s"]' % rid)
    return rid, i, src.index('\n[', i + 5)

def tracks_of(block):
    out = []
    for k in sorted(set(int(x) for x in re.findall(r'tracks/(\d+)/type', block))):
        g = lambda f: re.search(r'tracks/%d/%s = (.*)' % (k, f), block).group(1)
        path = re.search(r'NodePath\("(.*)"\)', g('path')).group(1)
        kb = re.search(r'tracks/%d/keys = \{(.*?)\n\}' % k, block, re.S).group(1)
        times = [float(x) for x in re.search(r'"times": PackedFloat32Array\((.*?)\)', kb).group(1).split(',')]
        vals = split_values(re.search(r'"values": \[(.*?)\]', kb, re.S).group(1))
        out.append(dict(path=path, interp=int(g('interp')), times=times, vals=vals,
                        update=int(re.search(r'"update": (\d)', kb).group(1))))
    return out

def lerp(a, b, t): return a + (b - a) * t

def cubic_in_time(frm, to, pre, post, w, to_t, pre_t, post_t):   # = Godot Math::cubic_interpolate_in_time
    t = lerp(0.0, to_t, w)
    a1 = lerp(pre, frm, 0.0 if pre_t == 0 else (t - pre_t) / -pre_t)
    a2 = lerp(frm, to, 0.5 if to_t == 0 else t / to_t)
    a3 = lerp(to, post, 1.0 if post_t - to_t == 0 else (t - to_t) / (post_t - to_t))
    b1 = lerp(a1, a2, 0.0 if to_t - pre_t == 0 else (t - pre_t) / (to_t - pre_t))
    b2 = lerp(a2, a3, 1.0 if post_t == 0 else t / post_t)
    return lerp(b1, b2, 0.5 if to_t == 0 else t / to_t)

def sample_loop(tr, t, length):
    ts, vs, n = tr['times'], tr['vals'], len(tr['times'])
    if n == 1 or tr['interp'] == 0: return vs[0]
    t %= length
    i = max(k for k in range(n) if ts[k] <= t); j = (i + 1) % n
    t0 = ts[i]; t1 = ts[j] if j > i else ts[j] + length
    pi_ = (i - 1) % n; pt = ts[pi_] - (length if i == 0 else 0.0)
    ni = (j + 1) % n; nt = ts[ni] + (length if ni <= i else 0.0)
    w = (t - t0) / (t1 - t0)
    def one(a, b, c, d):
        if tr['interp'] in (3, 4):
            a = b + math.remainder(a - b, math.tau); c = b + math.remainder(c - b, math.tau); d = c + math.remainder(d - c, math.tau)
        if tr['interp'] in (1, 3): return lerp(b, c, w)
        return cubic_in_time(b, c, a, d, w, t1 - t0, pt - t0, nt - t0)
    a, b, c, d = vs[pi_], vs[i], vs[j], vs[ni]
    if isinstance(b, tuple): return tuple(one(a[k], b[k], c[k], d[k]) for k in (0, 1))
    return one(a, b, c, d)

# ---- curves ------------------------------------------------------------------------------------------------
def clamp01(x): return min(1.0, max(0.0, x))
def smooth(x): x = clamp01(x); return x * x * (3 - 2 * x)

def bump(t, a, peak, b):
    if t <= a or t >= b: return 0.0
    return smooth((t - a) / (peak - a)) if t < peak else 1.0 - smooth((t - peak) / (b - peak))

def hermite(t, pts):
    """pts = [(time, value, slope), ...] sorted; cubic Hermite, constant outside."""
    if t <= pts[0][0]: return pts[0][1]
    if t >= pts[-1][0]: return pts[-1][1]
    for (t0, y0, m0), (t1, y1, m1) in zip(pts, pts[1:]):
        if t0 <= t <= t1:
            h = t1 - t0; s = (t - t0) / h
            return ((2 * s ** 3 - 3 * s ** 2 + 1) * y0 + (s ** 3 - 2 * s ** 2 + s) * h * m0
                    + (-2 * s ** 3 + 3 * s ** 2) * y1 + (s ** 3 - s ** 2) * h * m1)

# ---- build -------------------------------------------------------------------------------------------------
def build():
    src = open(SRC, encoding='utf-8').read()
    rid, i, j = anim_block(src, RUN_ANIM)
    run_text = src[i:j].rstrip('\n')
    run_tracks = tracks_of(run_text)
    T = float(re.search(r'\nlength = (' + NUM + ')', run_text).group(1))
    run_at = lambda u: {tr['path']: sample_loop(tr, (u % 1.0) * T, T) for tr in run_tracks}
    hy_run = lambda u: run_at(u)[SK + 'hips:position'][1]
    def hv_run(u, e=1e-4): return (hy_run(u + e) - hy_run(u - e)) / (2 * e * T)

    ref = run_at(JUMP_FROM_U); g = ref.get(SK + 'hips:rotation', 0.0) + ref[SK + 'hips/torso:rotation']; sword_ref = []
    for bp in SWORD_CHAIN:
        g += ref[SK + 'hips/torso/' + bp + ':rotation']; sword_ref.append(g)
    t1 = (TAKEOFF_TD_U - JUMP_FROM_U) * T
    t2 = (TAKEOFF_U - JUMP_FROM_U) * T
    t3 = t2 + AIRTIME
    t_end = t3 + LAND_RECOVER
    u_end = LAND_U + LAND_RECOVER / T
    du_air = LAND_U - TAKEOFF_U

    def phase(t):
        if t <= t2: return JUMP_FROM_U + t / T
        if t >= t3: return LAND_U + (t - t3) / T
        tau = (t - t2) / AIRTIME
        return TAKEOFF_U + du_air * (tau + math.sin(2 * math.pi * tau) / (2 * math.pi))   # slow motion at apex

    # pelvis height: run + load dip, parabola in the air, run + landing crouch
    y_b = hy_run(TAKEOFF_U) - 6.0
    y_c = hy_run(LAND_U)
    g = 2.0 * (y_c - y_b - V0 * AIRTIME) / AIRTIME ** 2
    apex = V0 * V0 / (2 * g)
    v_land = V0 + g * AIRTIME
    tm = t1 + 0.55 * (t2 - t1)
    def sword_env(t):   # 0 at the start (already the ref pose), 1 through the jump, eased back to the run swing at the end
        return 1.0 - smooth((t - (t_end - 0.22)) / 0.2)
    dip = [(t1, 0.0, 0.0), (tm, DIP, 0.0), (t2, y_b - hy_run(TAKEOFF_U), V0 - hv_run(TAKEOFF_U))]
    crouch = [(t3, 0.0, v_land - hv_run(LAND_U)), (t3 + CROUCH_AT, CROUCH, 0.0), (t_end - 0.02, 0.0, 0.0)]
    def hips_y(t):
        if t < t1: return hy_run(phase(t))
        if t <= t2: return hy_run(phase(t)) + hermite(t, dip)
        if t < t3:
            s = t - t2; return y_b + V0 * s + 0.5 * g * s * s
        return hy_run(phase(t)) + hermite(t, crouch)
    print('jump: takeoff %.3f s, touch-down %.3f s, back in the run %.3f s (run_v4 t=%.3f)' % (t2, t3, t_end, (u_end % 1) * T))
    print('      toe-off speed %.0f px/s up, gravity %.0f px/s2, apex %.0f px above toe-off, landing speed %.0f px/s'
          % (-V0, g, apex, v_land))

    times = sorted(set([round(k / RATE, 6) for k in range(int(t_end * RATE) + 1)] + [round(t2, 6), round(t3, 6), round(t_end, 6)]))
    frames = []
    for t in times:
        u = phase(t)
        base = run_at(u)
        p = dict(base)
        hr = p.get(SK + 'hips:rotation', 0.0)
        hx = base[SK + 'hips:position'][0]
        hy = hips_y(t)
        p[SK + 'hips:position'] = (hx, hy)
        air = t2 < t < t3
        tau = (t - t2) / AIRTIME if air else 0.0
        wt = TUCK_W * math.sin(math.pi * tau) ** 2 if air else 0.0
        for leg in 'FB':
            a_run = get_abs(base, leg)
            a = tuple(lerp(a_run[k], TUCK[leg][k], wt) for k in range(3))
            set_abs(p, leg, a, base)
            # where the run has this foot on (or at) the ground, keep the boot exactly where the run has it
            _, toe_run, low_run = leg_fk(leg, base[SK + 'hips:position'], hr, a_run)
            ankle, toe, low = leg_fk(leg, (hx, hy), hr, a)
            if not air and (low_run > -1.0 or low > 0.0):
                target_toe = toe_run if low_run > -1.0 else (toe[0], toe[1] - low)
                fw = a[2] - SOLE_L
                ank = sub(target_toe, rot(TOE, fw))
                td, sd = ik_leg(leg, hip_joint(leg, (hx, hy), hr), ank)
                set_abs(p, leg, (td, sd, a[2]), base)
        # upper body offsets
        load = bump(t, t1, tm, t2 + 0.04)
        in_air = bump(t, t2 - 0.04, t2 + 0.5 * AIRTIME, t3 + 0.04)
        landing = bump(t, t3, t3 + CROUCH_AT + 0.02, t_end)
        jump_env = bump(t, t1, t2 + 0.15, t3 + 0.2)
        torso_off = TORSO_LOAD * load + TORSO_AIR * in_air + TORSO_LAND * landing
        p[SK + 'hips/torso:rotation'] += torso_off
        p[SK + 'hips/torso/head:rotation'] -= 0.8 * torso_off
        p[SK + 'hips/torso/arm_B_upper:rotation'] -= ARM_UP * jump_env
        p[SK + 'hips/torso/arm_B_upper/arm_B_lower:rotation'] -= 0.25 * ARM_UP * jump_env
        # sword chain: trail behind like the reference pose (world angles of run frame JUMP_FROM_U), so the long
        # blade never swings down into the floor while crouching; back to the run's own swing at the end
        ws = sword_env(t)
        g_now = hr + p[SK + 'hips/torso:rotation']
        g_base = base.get(SK + 'hips:rotation', 0.0) + base[SK + 'hips/torso:rotation']
        for k, bp in enumerate(SWORD_CHAIN):
            key = SK + 'hips/torso/' + bp + ':rotation'
            g_base += base[key]
            tgt = sword_ref[k] + (SWORD_BACK * in_air if k == 0 else 0.0)
            g_want = g_base + math.remainder(tgt - g_base, math.tau) * ws
            p[key] = base[key] + math.remainder((g_want - g_now) - base[key], math.tau)
            g_now = g_want
        # shadow shrinks with height
        sx, sy = base['Shadow:scale']
        h = max(0.0, hy_run(u) - hy)
        p['Shadow:scale'] = (sx * (1.0 - 0.45 * min(1.0, h / max(apex, 1.0))), sy)
        frames.append([t, p])

    # secondary motion: damped springs driven by the pelvis vertical acceleration
    ys = [f[1][SK + 'hips:position'][1] for f in frames]
    ts = [f[0] for f in frames]
    acc = [0.0] * len(ys)
    for k in range(1, len(ys) - 1):
        d1 = (ys[k + 1] - ys[k]) / (ts[k + 1] - ts[k]); d0 = (ys[k] - ys[k - 1]) / (ts[k] - ts[k - 1])
        acc[k] = (d1 - d0) / (0.5 * (ts[k + 1] - ts[k - 1]))
    for path, (om, ze, gain) in SPRINGS.items():
        th, v = 0.0, 0.0
        key = SK + path
        for k in range(len(frames)):
            dt = ts[k] - ts[k - 1] if k else 0.0
            for _ in range(8):
                a_ = -om * om * th - 2 * ze * om * v + gain * om * om * acc[k]
                v += a_ * dt / 8; th += v * dt / 8
            fade = 1.0 - smooth((ts[k] - (t_end - SPRING_FADE)) / SPRING_FADE)
            frames[k][1][key] += max(-0.6, min(0.6, th)) * fade

    # blade clearance: lift the sword arm (+ rotation = blade up) just enough, smoothed over time
    need = []
    key_up = SK + 'hips/torso/arm_F_upper:rotation'
    for t, p in frames:
        lo, hi = 0.0, 1.2
        if sword_lowest(p) <= -SWORD_CLEAR: need.append(0.0); continue
        for _ in range(30):
            mid = (lo + hi) * 0.5; q = dict(p); q[key_up] += mid
            if sword_lowest(q) > -SWORD_CLEAR: lo = mid
            else: hi = mid
        need.append(hi)
    sm = []
    for k in range(len(need)):            # widen (max over +-6 frames) then smooth, so the lift eases in/out
        w = [need[j] * (1.0 - abs(j - k) / 7.0) for j in range(max(0, k - 6), min(len(need), k + 7))]
        sm.append(max(w))
    sm = [sum(sm[max(0, k - 3):k + 4]) / len(sm[max(0, k - 3):k + 4]) for k in range(len(sm))]
    for k, (t, p) in enumerate(frames):
        p[key_up] += max(sm[k], need[k])
    print('      sword lifted at most %.2f rad to clear the ground' % max(need))


    # the jump must start and end exactly on run frames
    frames[0][1] = dict(run_at(JUMP_FROM_U))
    frames[-1][1] = dict(run_at(u_end))

    # checks
    worst = 0.0
    for t, p in frames:
        hr = p.get(SK + 'hips:rotation', 0.0)
        for leg in 'FB':
            worst = max(worst, leg_fk(leg, p[SK + 'hips:position'], hr, get_abs(p, leg))[2])
    print('      deepest boot under the ground over the whole jump: %.2f px' % worst)

    # ---- write scene ----
    out = src
    # rig only: no demo script, no hidden reference sprites
    out = re.sub(r'\nscript = ExtResource\("[^"]+"\)\nanim_name = &"[^"]*"', '', out, count=1)
    for node in ('Run', 'spr_hair_strand'):
        out = re.sub(r'\n\[node name="%s" type="Sprite2D"[^\]]*\]\n.*?(?=\n\[|\Z)' % node, '', out, count=1, flags=re.S)
    for ext in ('sam_run.gd', 'Run.png', 'hair_strand.png'):
        out = re.sub(r'\[ext_resource [^\]]*path="[^"]*/%s"[^\]]*\]\n' % re.escape(ext), '', out)
    # animation library: run_v4 + jump clips only
    out = re.sub(r'\[sub_resource type="Animation" id="[^"]+"\].*?(?=\n\[)', '', out, flags=re.S)
    def f5(x): return ('%.5f' % x).rstrip('0').rstrip('.') if abs(x) > 5e-6 else '0'
    def fv(v): return 'Vector2(%s, %s)' % (f5(v[0]), f5(v[1])) if isinstance(v, tuple) else f5(v)
    def anim_text(aid, name, fr):
        t0 = fr[0][0]; length = fr[-1][0] - t0
        lines = ['[sub_resource type="Animation" id="%s"]' % aid, 'resource_name = "%s"' % name,
                 'length = %s' % f5(length), 'step = %s' % f5(1.0 / RATE)]
        tstr = ', '.join(f5(t - t0) for t, _ in fr)
        for k, tr in enumerate(run_tracks):
            path = tr['path']; vals = [p[path] for _, p in fr]
            const = all((abs(v[0] - vals[0][0]) < 1e-6 and abs(v[1] - vals[0][1]) < 1e-6) if isinstance(v, tuple)
                        else abs(v - vals[0]) < 1e-7 for v in vals)
            if const or tr['update'] == 1:
                interp, tt, vv = tr['interp'], '0', [vals[0]]
            else:
                angle = tr['interp'] in (3, 4)
                interp, tt, vv = (4 if angle else 2), tstr, vals
                if angle:
                    o = [vv[0]]
                    for v in vv[1:]: o.append(o[-1] + math.remainder(v - o[-1], math.tau))
                    vv = o
            vstr = [str(int(round(vals[0])))] if tr['update'] == 1 else [fv(v) for v in vv]
            lines += ['tracks/%d/type = "value"' % k, 'tracks/%d/imported = false' % k, 'tracks/%d/enabled = true' % k,
                      'tracks/%d/path = NodePath("%s")' % (k, path), 'tracks/%d/interp = %d' % (k, interp),
                      'tracks/%d/loop_wrap = true' % k, 'tracks/%d/keys = {' % k,
                      '"times": PackedFloat32Array(%s),' % tt,
                      '"transitions": PackedFloat32Array(%s),' % ', '.join(['1'] * len(vstr)),
                      '"update": %d,' % tr['update'], '"values": [%s]' % ', '.join(vstr), '}']
        return '\n'.join(lines)
    def cut(a, b): return [f for f in frames if a - 1e-6 <= f[0] <= b + 1e-6]
    clips = [('anim_run_to_jump', 'run_to_jump', frames), ('anim_jump_start', 'jump_start', cut(0.0, t2)),
             ('anim_jump_air', 'jump_air', cut(t2, t3)), ('anim_jump_land', 'jump_land', cut(t3, t_end))]
    anims = run_text + '\n\n' + '\n\n'.join(anim_text(a, n, fr) for a, n, fr in clips) + '\n\n'
    lib = ('[sub_resource type="AnimationLibrary" id="lib"]\n_data = {\n'
           + ',\n'.join('&"%s": SubResource("%s")' % (n, a) for a, n in [(rid, RUN_ANIM)] + [(c[0], c[1]) for c in clips])
           + '\n}\n')
    out = re.sub(r'\[sub_resource type="AnimationLibrary" id="lib"\]\n_data = \{.*?\n\}\n', lambda m: anims + lib, out, count=1, flags=re.S)
    meta = {'run_anim': '"%s"' % RUN_ANIM, 'jump_from_run_t': f5(JUMP_FROM_U * T), 'jump_takeoff_t': f5(t2),
            'jump_land_t': f5(t3), 'run_after_jump_t': f5((u_end % 1.0) * T), 'jump_apex_px': f5(apex)}
    out = re.sub(r'(\[node name="SamRun" type="Node2D"[^\]]*\]\n)',
                 lambda m: m.group(1) + ''.join('metadata/%s = %s\n' % kv for kv in meta.items()), out, count=1)
    out = out.replace('[node name="SamRun" type="Node2D"', '[node name="SamJumpV4" type="Node2D"', 1)
    out = re.sub(r'autoplay = &"[^"]*"', 'autoplay = &"%s"' % RUN_ANIM, out)
    out = re.sub(r'^\[gd_scene format=3[^\]]*\]', '[gd_scene format=3]', out, count=1)
    out = re.sub(r'\n{3,}', '\n\n', out)
    open(DST, 'w', encoding='utf-8', newline='\n').write(out)
    print('saved %s (%d frames)' % (DST, len(frames)))

if __name__ == '__main__':
    build()
