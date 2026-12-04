# Builds the one-shot "dash" animation of scenes/actors/sam/sam_dash_v4_rig.tscn from the Run V4 cycle
# ("run_v4", tools/make_run_v4_anim.py in the Running project), and syncs run_v4 into the rig.
#   python tools/make_dash_anim.py        (from the Godot_Dash_Project folder; plain Python 3, no packages)
#
# DASH_STYLE = 'hold' (default, 01/12/2026): the dash is the run pose held still while Sam slides forward.
#   - the run frame at the run exit phase (near leg straight back, far knee forward; same frame the dash always
#     started from) is lowered so the boot stands exactly on the ground and kept for the whole 0.25 s:
#     no floating on the first frame, no dip, no bob, nothing pushed under the ground.
#   - BOTH_FEET: the rear (near) leg is swung down at the hip, keeping the run's knee/ankle bend, so both boots
#     skim the ground.
#   - only the hair streams back and flutters in the jet wind (HOLD_HAIR = False -> fully still).
#   - the run resumes at the next touch-down of the far boot (meta run_after_dash_t) with a 0.1 s blend
#     (meta dash_exit_blend), so the body only rises the little the straightening leg lifts it.
#   - not looped (the saved rig had loop_mode = 1, so animation_finished never fired and the run never resumed).
#   - jet markers keep their spot on the bones; their +X (exhaust) is re-aimed straight back for the held pose.
#   - boot sprites keep the Run V4 values (the hand-tuned dash boot angles, DASH_BOOT_V3, are only used by the
#     'lunge' style, as animated holder tracks, so the run in this rig is never affected).
# DASH_STYLE = 'lunge': the earlier low-stride dash (both boots planted), still available.
# Root metadata written: run_anim, run_after_dash_t, dash_pose_t, dash_exit_blend, dash_style, dash_key_lunge,
# dash_key_glide (read by viewer/dash_viewer.gd).
import math, os, re

PROJ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RIG = os.path.join(PROJ, 'scenes', 'actors', 'sam', 'sam_dash_v4_rig.tscn')
RUN_SRC = os.path.join(PROJ, 'assets', 'characters', 'sam', 'run_v4', 'sam_run_v4.tscn')
RUN_ANIM = 'run_v4'
DASH_ANIM = 'dash'

LENGTH = 0.25          # = sam.gd dash_duration
KEY_LUNGE = 0.06       # both boots planted, jets at full strength from here...
KEY_GLIDE = 0.18       # ...to here
RATE = 120             # baked keys per second

# DASH_STYLE:
#   'hold'  (default, 01/12/2026 request): Sam keeps ONE run pose (the run exit frame: near leg straight back, far
#           knee forward) for the whole dash, lowered so the boot stands on the ground. No dip, no bob: only the hair
#           streams back in the jet wind. The run resumes at the next touch-down of the far foot (RESUME_AT_TOUCHDOWN)
#           with a short blend (meta dash_exit_blend), so the body barely moves when the dash ends.
#   'lunge' : the earlier low-stride dash (both boots planted, hips dropped), kept for reference.
DASH_STYLE = 'hold'
BOTH_FEET = True            # rear (near) leg swung down at the hip, same knee/ankle bend, until its boot touches too
HOLD_HAIR = True            # hair streams back + flutters during the held dash (False = completely still pose)
RESUME_AT_TOUCHDOWN = True  # run resumes when the far boot lands (else at the held frame itself)
DASH_EXIT_BLEND = 0.10      # s, dash -> run crossfade used by the viewer / game when resuming
JET_DIR = {'thigh': 174.0, 'heel': 180.0}   # world exhaust directions (deg) of the jet markers in the held pose

# ---- approved pose (same numbers as build_sam_dash_v4.gd) ----------------------------------------------
# Upper-body deltas (local radians) on top of the run exit frame.
UPPER = {
    'lunge': {'torso': 0.16, 'torso/head': -0.12, 'torso/arm_B_upper': -0.35, 'torso/arm_B_upper/arm_B_lower': 0.15},
    'glide': {'torso': 0.13, 'torso/head': -0.10, 'torso/arm_B_upper': -0.25, 'torso/arm_B_upper/arm_B_lower': 0.10},
}
# Legs, absolute screen directions in degrees (0 = forward, 90 = down, 180 = back):
# near thigh, shin, foot (F) | far thigh (solved so the far boot touches the ground), shin, foot (B)
LEGS = {
    'lunge': [126.0, 150.0, 118.0, 40.0, 100.0, 80.0],
    'glide': [130.0, 154.0, 122.0, 38.0, 104.0, 84.0],
}

# Sword arm chain in WORLD degrees (global rotation of arm_F_upper, arm_F_lower, hand_sword) = the approved v2
# dash: sword trailing almost level behind. Needed because run_v4 swings the sword arm in sync with the legs,
# so at the run exit frame the sword points down-forward; the dash brings it to this streamlined trail.
SWORD_WORLD = {'lunge': (7.42, 17.20, 14.88), 'glide': (3.99, 13.77, 11.44)}

# ---- motion tuning --------------------------------------------------------------------------------------
UPPER_DELAY = 0.012    # s: torso/head start after the legs
ARM_DELAY = 0.020      # s: arms start after the torso
HAIR_DELAY = 0.030     # s: hair reacts last
SWORD_TRAIL = 0.065    # rad: sword arm swings back on the push (peak ~0.07 s), settles to SWORD_HOLD
SWORD_HOLD = 0.035
SWORD_BRAKE = 0.06     # rad: swings forward when the dash brakes (~0.21 s)
TORSO_LAND = 0.03      # rad: extra forward lean when the boots land, settles during the glide
TORSO_BRAKE = 0.012    # rad: body tips forward on the brake
HAIR_STREAM = (0.10, 0.13, 0.16)   # hair_0/1/2 blown back during the dash (+ = tip lifts, tail points back)
HAIR_FLUTTER = (0.025, 0.04, 0.06) # flutter amplitude in the jet wind
HAIR_FLUTTER_HZ = 16.0

# Boot sprites as they were hand-tuned for the dash in the editor (spr_foot_*/v3 node values, 01/12/2026).
# They used to be set on the sprite nodes themselves, which also tilted the boots during the RUN in this rig.
# Now the v3 sprites keep the Run V4 values and the dash animates the spr_foot_* holders to this look instead.
DASH_BOOT_V3 = {'F': ((54.71668, -9.785414), 0.35617363), 'B': ((64.3989, -21.1435), 0.67562836)}

SK = 'Skeleton2D/root/'
# jet marker positions on their bones (from build_sam_dash_v4.gd: thigh patch centre / back of the heel)
JET_POS = {'JetThigh_F': (-2.388977, -15.447296), 'JetHeel_F': (-55.987534, 5.969303),
           'JetThigh_B': (-1.0611877, -12.9247055), 'JetHeel_B': (-55.98752, 5.969322)}
SWORD_CHAIN = ('arm_F_upper', 'arm_F_upper/arm_F_lower', 'arm_F_upper/arm_F_lower/hand_sword')
BONE = {'hips': 'hips', 'thigh_F': 'hips/thigh_F', 'shin_F': 'hips/thigh_F/shin_F', 'foot_F': 'hips/thigh_F/shin_F/foot_F',
        'thigh_B': 'hips/thigh_B', 'shin_B': 'hips/thigh_B/shin_B', 'foot_B': 'hips/thigh_B/shin_B/foot_B'}
SPR_FOOT = {'F': 'hips/thigh_F/shin_F/foot_F/spr_foot_front', 'B': 'hips/thigh_B/shin_B/foot_B/spr_foot_back'}
# convex hull of the opaque pixels of art/v4/boot.png (texture px) -> lowest boot point without loading the PNG
BOOT_HULL = [(2, 70), (6, 21), (11, 14), (12, 13), (60, 1), (66, 0), (70, 0), (85, 1), (91, 7), (96, 13),
             (152, 93), (152, 111), (151, 124), (68, 124), (2, 119)]

# ---------------------------------------------------------------------------------------------------------
NUM = r'-?\d+(?:\.\d+)?(?:e-?\d+)?'

def parse_value(s):
    s = s.strip()
    if s.startswith('Vector2('):
        a = re.findall(NUM, s[8:]); return (float(a[0]), float(a[1]))
    return float(s)

def split_values(s):
    out, depth, cur = [], 0, ''
    for ch in s:
        if ch == '(' : depth += 1
        if ch == ')': depth -= 1
        if ch == ',' and depth == 0:
            out.append(cur); cur = ''
        else:
            cur += ch
    if cur.strip(): out.append(cur)
    return [parse_value(x) for x in out]

def anim_block(src, name):
    rid = re.search(r'&"%s": SubResource\("([^"]+)"\)' % re.escape(name), src).group(1)
    i = src.index('[sub_resource type="Animation" id="%s"]' % rid)
    j = src.index('\n[', i + 5)
    return rid, i, j

def tracks_of(block):
    out = []
    for k in sorted(set(int(x) for x in re.findall(r'tracks/(\d+)/type', block))):
        g = lambda f: re.search(r'tracks/%d/%s = (.*)' % (k, f), block).group(1)
        if g('type').strip('"') != 'value':
            continue
        path = re.search(r'NodePath\("(.*)"\)', g('path')).group(1)
        kb = re.search(r'tracks/%d/keys = \{(.*?)\n\}' % k, block, re.S).group(1)
        times = [float(x) for x in re.search(r'"times": PackedFloat32Array\((.*?)\)', kb).group(1).split(',')]
        vals = split_values(re.search(r'"values": \[(.*?)\]', kb, re.S).group(1))
        upd = int(re.search(r'"update": (\d)', kb).group(1))
        out.append(dict(path=path, interp=int(g('interp')), times=times, vals=vals, update=upd))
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
    """run_v4 value at time t (looping, Godot cubic / cubic-angle)."""
    ts, vs, n = tr['times'], tr['vals'], len(tr['times'])
    if n == 1 or tr['interp'] == 0:
        return vs[0]
    t %= length
    i = max(k for k in range(n) if ts[k] <= t)
    j = (i + 1) % n
    t0 = ts[i]; t1 = ts[j] if j > i else ts[j] + length
    pi_ = (i - 1) % n; pt = ts[pi_] - (length if i == 0 else 0.0)
    ni = (j + 1) % n; nt = ts[ni] + (length if ni <= i else 0.0)
    w = (t - t0) / (t1 - t0)
    def one(a, b, c, d):
        if tr['interp'] in (3, 4):
            a = b + math.remainder(a - b, math.tau); c = b + math.remainder(c - b, math.tau); d = c + math.remainder(d - c, math.tau)
        if tr['interp'] in (1, 3):
            return lerp(b, c, w)
        return cubic_in_time(b, c, a, d, w, t1 - t0, pt - t0, nt - t0)
    a, b, c, d = vs[pi_], vs[i], vs[j], vs[ni]
    if isinstance(b, tuple):
        return tuple(one(a[k], b[k], c[k], d[k]) for k in (0, 1))
    return one(a, b, c, d)

# ---- rig geometry (read from the rig file) ---------------------------------------------------------------
def node_props(src, path):
    """Properties of the node at `path` (relative to the scene root, e.g. Skeleton2D/root/hips)."""
    name = path.split('/')[-1]; parent = '/'.join(path.split('/')[:-1]) or '.'
    m = re.search(r'\[node name="%s" type="\w+" parent="%s"[^\]]*\]\n(.*?)(?=\n\[|\Z)' % (re.escape(name), re.escape(parent)), src, re.S)
    props = {}
    for line in m.group(1).split('\n'):
        if ' = ' in line:
            k, v = line.split(' = ', 1); props[k] = v
    return props

def M(rot=0.0, pos=(0.0, 0.0), s=1.0):
    c, si = math.cos(rot) * s, math.sin(rot) * s
    return (c, -si, pos[0], si, c, pos[1])

def mul(a, b):
    return (a[0] * b[0] + a[1] * b[3], a[0] * b[1] + a[1] * b[4], a[0] * b[2] + a[1] * b[5] + a[2],
            a[3] * b[0] + a[4] * b[3], a[3] * b[1] + a[4] * b[4], a[3] * b[2] + a[4] * b[5] + a[5])

def inv(m):
    det = m[0] * m[4] - m[1] * m[3]
    a, b, c, d = m[4] / det, -m[1] / det, -m[3] / det, m[0] / det
    return (a, b, -(a * m[2] + b * m[5]), c, d, -(c * m[2] + d * m[5]))

def apply(m, p): return (m[0] * p[0] + m[1] * p[1] + m[2], m[3] * p[0] + m[4] * p[1] + m[5])

class Rig:
    def __init__(self, src, boot_src=None):
        self.angle = {}; self.pos = {}
        for b, p in BONE.items():
            pr = node_props(src, SK + p)
            self.angle[b] = math.radians(float(pr.get('bone_angle', 0.0)))
            self.pos[b] = parse_value(pr['position']) if 'position' in pr else (0.0, 0.0)
        self.boot = {}
        for leg in 'FB':
            pr = node_props(boot_src or src, SK + SPR_FOOT[leg] + '/v3')
            sc = parse_value(pr['scale'])[0] if 'scale' in pr else 1.0
            self.boot[leg] = M(float(pr.get('rotation', 0.0)), parse_value(pr['position']), sc)

    def lowest(self, leg, pose):
        """Lowest boot point (rig y, ground = 0, + = under the ground) for a pose dict of track values."""
        def get(path, default): return pose.get(SK + path, default)
        m = M(get('hips:rotation', 0.0), get('hips:position', self.pos['hips']))
        for b in ('thigh_', 'shin_', 'foot_'):
            bn = b + leg
            m = mul(m, M(get(BONE[bn] + ':rotation', 0.0), get(BONE[bn] + ':position', self.pos[bn])))
        m = mul(m, M(get(SPR_FOOT[leg] + ':rotation', 0.0), get(SPR_FOOT[leg] + ':position', (-73.0, -25.0))))
        m = mul(m, self.boot[leg])
        return max(apply(m, p)[1] for p in BOOT_HULL)

# ---- pose helpers ----------------------------------------------------------------------------------------
LEG_ORDER = ['thigh_F', 'shin_F', 'foot_F', 'thigh_B', 'shin_B', 'foot_B']

def leg_abs(rig, pose):
    """Absolute directions (deg) of the 6 leg bones in a pose."""
    hr = pose.get(SK + 'hips:rotation', 0.0); out = []
    for leg in 'FB':
        g = hr
        for b in ('thigh_', 'shin_', 'foot_'):
            g += pose[SK + BONE[b + leg] + ':rotation']
            out.append(math.degrees(g + rig.angle[b + leg]))
    return out

def set_leg_abs(rig, pose, absdeg, ref):
    """Write local rotations for absolute leg directions, on the same 2*pi branch as `ref`."""
    hr = pose.get(SK + 'hips:rotation', 0.0)
    for k, leg in enumerate('FB'):
        prev_g = hr
        for j, b in enumerate(('thigh_', 'shin_', 'foot_')):
            g = math.radians(absdeg[k * 3 + j]) - rig.angle[b + leg]
            key = SK + BONE[b + leg] + ':rotation'
            loc = g - prev_g
            pose[key] = ref[key] + math.remainder(loc - ref[key], math.tau)
            prev_g = g

def plant_near(rig, pose):
    hx, hy = pose[SK + 'hips:position']
    pose[SK + 'hips:position'] = (hx, hy - rig.lowest('F', pose))

def solve_far(rig, pose, absdeg, ref, lo_hi=45.0):
    """Far thigh direction so the far boot just touches the ground (bisection like build_sam_dash_v4.gd)."""
    lo, hi = absdeg[3] - lo_hi, absdeg[3] + lo_hi
    for _ in range(40):
        absdeg[3] = (lo + hi) * 0.5
        set_leg_abs(rig, pose, absdeg, ref)
        if rig.lowest('B', pose) > 0.0: hi = absdeg[3]
        else: lo = absdeg[3]
    absdeg[3] = (lo + hi) * 0.5
    set_leg_abs(rig, pose, absdeg, ref)
    return absdeg[3]

# ---- easing ----------------------------------------------------------------------------------------------
def clamp01(x): return min(1.0, max(0.0, x))
def smooth(x): x = clamp01(x); return x * x * (3 - 2 * x)
def ease_in_quick(x):
    """Entry curve: starts at a moderate speed (slope 1, no first-frame snap), arrives with zero speed."""
    x = clamp01(x); return 0.5 * smooth(x) + 0.5 * (1 - (1 - x) ** 2)

def envelope(t, delay):
    """0 -> 1 by KEY_LUNGE (+delay), held, back to 0 exactly at LENGTH (out window shortened by delay)."""
    if t < KEY_GLIDE:
        return ease_in_quick((t - delay) / KEY_LUNGE)
    return 1.0 - smooth((t - KEY_GLIDE - delay) / (LENGTH - KEY_GLIDE - delay))

def wh_hips(t): return envelope(t, 0.0)

def bump(t, a, peak, b):
    """Smooth 0 -> 1 -> 0 hill: starts at a, peaks at `peak`, ends at b."""
    if t <= a or t >= b: return 0.0
    return smooth((t - a) / (peak - a)) if t < peak else 1.0 - smooth((t - peak) / (b - peak))

# ---- build -----------------------------------------------------------------------------------------------
def build():
    rig_src = open(RIG, encoding='utf-8').read()
    run_src = open(RUN_SRC, encoding='utf-8').read()
    # 1) sync run_v4 from the Running project's copy into the rig
    rid, i, j = anim_block(run_src, RUN_ANIM)
    run_text = run_src[i:j].rstrip('\n')
    try:
        _, ri, rj = anim_block(rig_src, RUN_ANIM)
        rig_src = rig_src[:ri] + run_text + '\n' + rig_src[rj:]
    except AttributeError:
        rig_src = rig_src.replace('[sub_resource type="AnimationLibrary"', run_text + '\n\n[sub_resource type="AnimationLibrary"', 1)
        rig_src = re.sub(r'(&"run_v3": SubResource\("[^"]+"\))', r'\1,\n&"%s": SubResource("%s")' % (RUN_ANIM, rid), rig_src, count=1)
    run_tracks = tracks_of(run_text)
    run_len = float(re.search(r'\nlength = (' + NUM + ')', run_text).group(1))
    # boot sprites back to the Run V4 values (see DASH_BOOT_V3)
    for leg in 'FB':
        rp = node_props(run_src, SK + SPR_FOOT[leg] + '/v3')
        name = 'v3'; parent = SK + SPR_FOOT[leg]
        def fix(m):
            body = m.group(2)
            for k in ('position', 'rotation'):
                body = re.sub(r'^%s = .*$' % k, '%s = %s' % (k, rp[k]), body, flags=re.M)
            return m.group(1) + body
        rig_src = re.sub(r'(\[node name="%s" type="Sprite2D" parent="%s"[^\]]*\]\n)(.*?)(?=\n\[)' % (name, re.escape(parent)),
                         fix, rig_src, count=1, flags=re.S)
    rig = Rig(rig_src, run_src)
    boot_hold = {}
    for leg in 'FB':
        (bx, by), br = DASH_BOOT_V3[leg]
        x = mul(mul(M(0.0, (-73.0, -25.0)), M(br, (bx, by), rig.boot[leg][0] / math.cos(math.atan2(rig.boot[leg][3], rig.boot[leg][0])))), inv(rig.boot[leg]))
        boot_hold[leg] = (math.atan2(x[3], x[0]), (x[2], x[5]))
        print('dash boot %s: holder rotation %.4f, position (%.2f, %.2f)' % (leg, boot_hold[leg][0], x[2], x[5]))

    def run_pose(t): return {tr['path']: sample_loop(tr, t, run_len) for tr in run_tracks}

    # 2) run exit frame: near leg back / far knee forward (max near-thigh dir - far-thigh dir), like v4 builder
    best = None
    for k in range(168):
        t = run_len * k / 168
        a = leg_abs(rig, run_pose(t)); sc = a[0] - a[3]
        if best is None or sc > best[0]: best = (sc, t)
    exit_t = best[1]
    exit_pose = run_pose(exit_t)
    exit_abs = leg_abs(rig, exit_pose)

    if DASH_STYLE == 'hold':
        return build_hold(rig_src, run_tracks, run_len, rig, exit_t, exit_pose, run_pose)

    # 3) key poses (hips lowered until the near boot stands on the ground, far thigh solved)
    keys = {}
    for name in ('lunge', 'glide'):
        p = dict(exit_pose)
        for b, d in UPPER[name].items():
            p[SK + 'hips/' + b + ':rotation'] += d
        a = list(LEGS[name])
        for leg in 'FB':
            p[SK + SPR_FOOT[leg] + ':rotation'], p[SK + SPR_FOOT[leg] + ':position'] = boot_hold[leg]
        set_leg_abs(rig, p, a, exit_pose); plant_near(rig, p)
        a[3] = solve_far(rig, p, a, exit_pose)
        keys[name] = (p, a)
        print('%s: hips y %.1f, far thigh %.1f deg, boots F %.2f B %.2f' % (name, p[SK + 'hips:position'][1], a[3],
              rig.lowest('F', p), rig.lowest('B', p)))

    # 4) bake
    n = int(round(LENGTH * RATE))
    frames = []
    for f in range(n + 1):
        t = f / RATE
        wl = envelope(t, 0.0)                         # legs / hips
        wu = envelope(t, UPPER_DELAY)                 # torso / head
        wa = envelope(t, ARM_DELAY)                   # arms
        wh = envelope(t, HAIR_DELAY)                  # hair
        g = smooth((t - KEY_LUNGE) / (KEY_GLIDE - KEY_LUNGE))   # lunge -> glide
        p = dict(exit_pose)
        # upper body
        for b in set(UPPER['lunge']) | set(UPPER['glide']):
            d = lerp(UPPER['lunge'].get(b, 0.0), UPPER['glide'].get(b, 0.0), g)
            w = wa if 'arm' in b else wu
            p[SK + 'hips/' + b + ':rotation'] += d * w
        land = TORSO_LAND * bump(t, 0.03, 0.07, 0.13) + TORSO_BRAKE * bump(t, 0.17, 0.195, 0.235)
        p[SK + 'hips/torso:rotation'] += land
        p[SK + 'hips/torso/head:rotation'] -= 0.8 * land                  # face stays level
        # sword chain: blend each bone from its run exit world angle to the approved dash world angle
        gprev_exit = exit_pose.get(SK + 'hips:rotation', 0.0) + exit_pose[SK + 'hips/torso:rotation']
        gprev_now = p.get(SK + 'hips:rotation', 0.0) + p[SK + 'hips/torso:rotation']
        for k, bp in enumerate(SWORD_CHAIN):
            key = SK + 'hips/torso/' + bp + ':rotation'
            g_exit = gprev_exit + exit_pose[key]
            tgt = math.radians(lerp(SWORD_WORLD['lunge'][k], SWORD_WORLD['glide'][k], g))
            tgt = g_exit + math.remainder(tgt - g_exit, math.tau)
            g_now = lerp(g_exit, tgt, envelope(t, ARM_DELAY + 0.006 * k))     # each bone a bit later
            p[key] = exit_pose[key] + math.remainder((g_now - gprev_now) - exit_pose[key], math.tau)
            gprev_exit, gprev_now = g_exit, g_now
        sword = SWORD_HOLD * wa + (SWORD_TRAIL - SWORD_HOLD) * bump(t, 0.02, 0.07, 0.13) - SWORD_BRAKE * bump(t, 0.185, 0.215, 0.25)
        hand = 0.9 * SWORD_HOLD * wa + 0.07 * bump(t, 0.035, 0.09, 0.15) - 0.07 * bump(t, 0.195, 0.225, 0.25)
        p[SK + 'hips/torso/arm_F_upper:rotation'] += sword
        p[SK + 'hips/torso/arm_F_upper/arm_F_lower:rotation'] += 0.5 * hand
        p[SK + 'hips/torso/arm_F_upper/arm_F_lower/hand_sword:rotation'] += hand
        # hair: streams back + flutters in the jet wind
        for k, hp in enumerate(('hair_0', 'hair_0/hair_1', 'hair_0/hair_1/hair_2')):
            key = SK + 'hips/torso/head/' + hp + ':rotation'
            fl = HAIR_FLUTTER[k] * math.sin(2 * math.pi * HAIR_FLUTTER_HZ * t - 0.9 * k)
            p[key] = p.get(key, 0.0) + wh * (HAIR_STREAM[k] + fl)
        # legs: absolute directions, exit -> lunge/glide
        tgt = [lerp(keys['lunge'][1][k], keys['glide'][1][k], g) for k in range(6)]
        a = [lerp(exit_abs[k], tgt[k], wl) for k in range(6)]
        set_leg_abs(rig, p, a, exit_pose)
        for leg in 'FB':                                  # boots blend to their hand-tuned dash angle
            r0 = exit_pose[SK + SPR_FOOT[leg] + ':rotation']; p0 = exit_pose[SK + SPR_FOOT[leg] + ':position']
            r1, p1 = boot_hold[leg]
            p[SK + SPR_FOOT[leg] + ':rotation'] = lerp(r0, r1, wl)
            p[SK + SPR_FOOT[leg] + ':position'] = (lerp(p0[0], p1[0], wl), lerp(p0[1], p1[1], wl))
        # hips: from the run height down to "near boot on the ground"; never let a boot go under the floor
        hx, hy_exit = exit_pose[SK + 'hips:position']
        hy_key = lerp(keys['lunge'][0][SK + 'hips:position'][1], keys['glide'][0][SK + 'hips:position'][1], g)
        p[SK + 'hips:position'] = (hx, lerp(hy_exit, hy_key, wh_hips(t)))
        if wl >= 0.999 or rig.lowest('F', p) > 0.0:      # planted (or would sink): near boot exactly on the ground
            plant_near(rig, p)
        if wl >= 0.999:
            solve_far(rig, p, a, exit_pose, 20.0)          # held glide: far boot exactly on the ground
        elif rig.lowest('B', p) > 0.0:
            lo, hi = a[3] - 45.0, a[3]                      # swing the far thigh forward just enough
            for _ in range(40):                             # (a larger direction angle = boot lower)
                a[3] = (lo + hi) * 0.5; set_leg_abs(rig, p, a, exit_pose)
                if rig.lowest('B', p) > 0.0: hi = a[3]
                else: lo = a[3]
            a[3] = lo; set_leg_abs(rig, p, a, exit_pose)
        sx = lerp(0.9, 1.05, wl)                              # shadow widens while skimming the ground
        if SK + 'Shadow:scale' in p or 'Shadow:scale' in p:
            p['Shadow:scale'] = (exit_pose['Shadow:scale'][0] * (1 - wl) + sx * wl, exit_pose['Shadow:scale'][1])
        frames.append((t, p))
    # the last frame must be the exact run frame (run_v4 resumes there)
    frames[-1] = (LENGTH, dict(exit_pose))
    for t, p in frames:
        lf, lb = rig.lowest('F', p), rig.lowest('B', p)
        if lf > 0.5 or lb > 0.5:
            print('warning: boot under the ground at t=%.3f (F %.1f, B %.1f)' % (t, lf, lb))

    write_rig(rig_src, run_tracks, frames, exit_t, exit_t)

def write_rig(rig_src, run_tracks, frames, held_t, resume_t, extra_meta=None, markers=None):
    # write the animation (same track order / interpolation family as run_v4)
    def f5(x): return ('%.5f' % x).rstrip('0').rstrip('.') if abs(x) > 5e-6 else '0'
    def fv(v):
        if isinstance(v, tuple): return 'Vector2(%s, %s)' % (f5(v[0]), f5(v[1]))
        return f5(v)
    dash_rid, di, dj = anim_block(rig_src, DASH_ANIM)
    lines = ['[sub_resource type="Animation" id="%s"]' % dash_rid, 'resource_name = "%s"' % DASH_ANIM,
             'length = %s' % f5(LENGTH), 'step = %s' % f5(1.0 / RATE)]
    times_all = ', '.join(f5(t) for t, _ in frames)
    for k, tr in enumerate(run_tracks):
        path = tr['path']
        vals = [p[path] for _, p in frames]
        const = all((abs(v[0] - vals[0][0]) < 1e-6 and abs(v[1] - vals[0][1]) < 1e-6) if isinstance(v, tuple)
                    else abs(v - vals[0]) < 1e-7 for v in vals)
        if const or tr['update'] == 1:
            interp, times, vv = tr['interp'], '0', [vals[0]]
        else:
            angle = tr['interp'] in (3, 4)
            interp, times, vv = (4 if angle else 2), times_all, vals
            if angle:                                   # continuous unwrap from the run branch
                out = [vv[0]]
                for v in vv[1:]: out.append(out[-1] + math.remainder(v - out[-1], math.tau))
                vv = out
        if tr['update'] == 1:
            vstr = [str(int(round(vals[0])))]
        else:
            vstr = [fv(v) for v in vv]
        lines += ['tracks/%d/type = "value"' % k, 'tracks/%d/imported = false' % k, 'tracks/%d/enabled = true' % k,
                  'tracks/%d/path = NodePath("%s")' % (k, path), 'tracks/%d/interp = %d' % (k, interp),
                  'tracks/%d/loop_wrap = true' % k, 'tracks/%d/keys = {' % k,
                  '"times": PackedFloat32Array(%s),' % times,
                  '"transitions": PackedFloat32Array(%s),' % ', '.join(['1'] * len(vstr)),
                  '"update": %d,' % tr['update'], '"values": [%s]' % ', '.join(vstr), '}']
    rig_src = rig_src[:di] + '\n'.join(lines) + rig_src[dj:]

    # 6) root metadata + autoplay
    def set_meta(src, key, val):
        line = 'metadata/%s = %s' % (key, val)
        if re.search(r'^metadata/%s = .*$' % key, src, re.M):
            return re.sub(r'^metadata/%s = .*$' % key, line, src, count=1, flags=re.M)
        return re.sub(r'(\[node name="SamRun" type="Node2D"[^\]]*\]\n)', r'\1' + line + '\n', src, count=1)
    rig_src = set_meta(rig_src, 'run_after_dash_t', f5(resume_t))
    rig_src = set_meta(rig_src, 'dash_pose_t', f5(held_t))
    for k, v in (extra_meta or {}).items():
        rig_src = set_meta(rig_src, k, v)
    for name, (pos, rot) in (markers or {}).items():
        def fixm(m):
            body = re.sub(r'^position = .*$', 'position = Vector2(%s, %s)' % (f5(pos[0]), f5(pos[1])), m.group(2), flags=re.M)
            body = re.sub(r'^rotation = .*$', 'rotation = %s' % f5(rot), body, flags=re.M)
            return m.group(1) + body
        rig_src = re.sub(r'(\[node name="%s" type="Marker2D"[^\]]*\]\n)(.*?)(?=\n\[)' % name, fixm, rig_src, count=1, flags=re.S)
    rig_src = set_meta(rig_src, 'dash_key_lunge', f5(KEY_LUNGE))
    rig_src = set_meta(rig_src, 'dash_key_glide', f5(KEY_GLIDE))
    rig_src = set_meta(rig_src, 'run_anim', '"%s"' % RUN_ANIM)
    rig_src = re.sub(r'autoplay = &"[^"]*"', 'autoplay = &"%s"' % RUN_ANIM, rig_src)
    rig_src = re.sub(r'\n{3,}', '\n\n', rig_src)
    open(RIG, 'w', encoding='utf-8', newline='\n').write(rig_src)
    print('%s held frame t=%.4f, run resumes at t=%.4f; dash %d keys, saved %s' % (RUN_ANIM, held_t, resume_t, len(frames), RIG))


def build_hold(rig_src, run_tracks, run_len, rig, exit_t, exit_pose, run_pose):
    """Held run pose, grounded, for the whole dash (DASH_STYLE = 'hold')."""
    pose = dict(exit_pose)
    hx, hy = pose[SK + 'hips:position']
    low = max(rig.lowest('F', pose), rig.lowest('B', pose))
    pose[SK + 'hips:position'] = (hx, hy - low)                  # lowest boot exactly on the ground
    if BOTH_FEET and rig.lowest('F', pose) < -0.5:
        a = leg_abs(rig, pose); knee, ankle = a[1] - a[0], a[2] - a[1]
        lo, hi = a[0] - 60.0, a[0]                 # smaller thigh direction = leg swung further down
        for _ in range(50):
            th = (lo + hi) * 0.5
            b = list(a); b[0], b[1], b[2] = th, th + knee, th + knee + ankle
            set_leg_abs(rig, pose, b, exit_pose)
            if rig.lowest('F', pose) > 0.0: lo = th
            else: hi = th
        b = list(a); b[0], b[1], b[2] = hi, hi + knee, hi + knee + ankle
        set_leg_abs(rig, pose, b, exit_pose)
        print('rear leg swung down: thigh %.1f -> %.1f deg' % (a[0], hi))
    print('held pose: run frame t=%.4f lowered %.1f px (boots F %.2f, B %.2f)' % (exit_t, -low,
          rig.lowest('F', pose), rig.lowest('B', pose)))
    # where the run picks up: the far boot's next touch-down
    resume_t = exit_t
    if RESUME_AT_TOUCHDOWN:
        steps = 280
        for k in range(1, steps):
            t = exit_t + run_len * 0.5 * k / steps
            if rig.lowest('B', run_pose(t)) >= -0.5:
                resume_t = t % run_len; break
        rp = run_pose(resume_t)
        print('run resumes at t=%.4f (far boot lands), hips %.1f -> %.1f px' % (resume_t,
              pose[SK + 'hips:position'][1], rp[SK + 'hips:position'][1]))
    frames = []
    n = int(round(LENGTH * RATE))
    for f in range(n + 1):
        t = f / RATE
        p = dict(pose)
        if HOLD_HAIR:
            wh = smooth(t / 0.05) * (1.0 - smooth((t - (LENGTH - 0.06)) / 0.06))   # in over 0.05 s, out by the end
            for k, hp in enumerate(('hair_0', 'hair_0/hair_1', 'hair_0/hair_1/hair_2')):
                key = SK + 'hips/torso/head/' + hp + ':rotation'
                fl = HAIR_FLUTTER[k] * math.sin(2 * math.pi * HAIR_FLUTTER_HZ * t - 0.9 * k)
                p[key] = p.get(key, 0.0) + wh * (HAIR_STREAM[k] + fl)
        frames.append((t, p))
    # jet markers: same positions on their bones, exhaust re-aimed for the held pose
    hr = pose.get(SK + 'hips:rotation', 0.0)
    markers = {}
    for leg in 'FB':
        g_thigh = hr + pose[SK + BONE['thigh_' + leg] + ':rotation']
        g_foot = g_thigh + pose[SK + BONE['shin_' + leg] + ':rotation'] + pose[SK + BONE['foot_' + leg] + ':rotation']
        markers['JetThigh_' + leg] = (JET_POS['JetThigh_' + leg], math.remainder(math.radians(JET_DIR['thigh']) - g_thigh, math.tau))
        markers['JetHeel_' + leg] = (JET_POS['JetHeel_' + leg], math.remainder(math.radians(JET_DIR['heel']) - g_foot, math.tau))
    write_rig(rig_src, run_tracks, frames, exit_t, resume_t,
              {'dash_exit_blend': ('%.3f' % DASH_EXIT_BLEND).rstrip('0').rstrip('.'), 'dash_style': '"hold"'}, markers)

if __name__ == '__main__':
    build()
