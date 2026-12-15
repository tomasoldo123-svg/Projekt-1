"""Explorer animations authored as R15 joint rotations, exported as Roblox KeyframeSequences.

Conventions (Motor6D.Transform, parent-part axes, degrees; verified in rig.py):
  hip / shoulder  +rx  limb swings forward        knee  -rx  shin folds back
  elbow           +rx  forearm folds forward       ankle +rx  toes lift
  waist           -rx  lean forward                neck  -rx  look down, +ry look left
  right arm       +rz  out to the side             left arm  -rz  out to the side

Key poses are smoothed (Catmull-Rom on Euler channels) and baked at 15 keys/s with linear
easing, so playback does not depend on Roblox easing-style token values.

    python anims.py            # writes ../roblox/animations/*.rbxmx
"""

from __future__ import annotations

import math
import os
import sys
import uuid

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

OUT = os.path.normpath(os.path.join(HERE, "..", "roblox", "animations"))

JOINT_TO_PART = {
    "Root": "LowerTorso", "Waist": "UpperTorso", "Neck": "Head",
    "RightShoulder": "RightUpperArm", "RightElbow": "RightLowerArm", "RightWrist": "RightHand",
    "LeftShoulder": "LeftUpperArm", "LeftElbow": "LeftLowerArm", "LeftWrist": "LeftHand",
    "RightHip": "RightUpperLeg", "RightKnee": "RightLowerLeg", "RightAnkle": "RightFoot",
    "LeftHip": "LeftUpperLeg", "LeftKnee": "LeftLowerLeg", "LeftAnkle": "LeftFoot",
}
TREE = {
    "HumanoidRootPart": ["LowerTorso"],
    "LowerTorso": ["UpperTorso", "RightUpperLeg", "LeftUpperLeg"],
    "UpperTorso": ["Head", "RightUpperArm", "LeftUpperArm"],
    "RightUpperArm": ["RightLowerArm"], "RightLowerArm": ["RightHand"],
    "LeftUpperArm": ["LeftLowerArm"], "LeftLowerArm": ["LeftHand"],
    "RightUpperLeg": ["RightLowerLeg"], "RightLowerLeg": ["RightFoot"],
    "LeftUpperLeg": ["LeftLowerLeg"], "LeftLowerLeg": ["LeftFoot"],
}
PART_TO_JOINT = {v: k for k, v in JOINT_TO_PART.items()}
CHANNELS = 6  # rx, ry, rz, tx, ty, tz


def P(**joints):
    """Pose helper: P(RightHip=(25,0,0), Root=(0,0,0, 0,-0.05,0))."""
    return {j: tuple(v) + (0.0,) * (CHANNELS - len(v)) for j, v in joints.items()}


def mirror(pose):
    """Left/right mirror of a pose (for symmetric gait halves)."""
    out = {}
    for j, v in pose.items():
        rx, ry, rz, tx, ty, tz = v
        nj = j.replace("Right", "#").replace("Left", "Right").replace("#", "Left")
        out[nj] = (rx, -ry, -rz, -tx, ty, tz)
    return out


# --------------------------------------------------------------------------
# Animation definitions
# --------------------------------------------------------------------------

ARMS_RELAXED = dict(RightShoulder=(0, 0, 4), LeftShoulder=(0, 0, -4), RightElbow=(10, 0, 0), LeftElbow=(10, 0, 0))


def idle():
    # 4 s breathing loop with a slow weight shift and a glance around
    k0 = P(Waist=(0.8, 0, 0), Neck=(-2, 0, 0), RightShoulder=(1, 0, 4), LeftShoulder=(1, 0, -4),
           RightElbow=(10, 0, 0), LeftElbow=(11, 0, 0), Root=(0, 0, 0.8, 0.02, 0, 0),
           RightHip=(0, 0, 1.5), LeftHip=(0, 0, -1.5), RightKnee=(-2, 0, 0), LeftKnee=(-4, 0, 0))
    k1 = P(Waist=(-0.8, 2, 0), Neck=(-1, 6, 0), RightShoulder=(-1, 0, 5), LeftShoulder=(-1, 0, -5),
           RightElbow=(12, 0, 0), LeftElbow=(12, 0, 0), Root=(0, 0, 0, 0, 0.015, 0),
           RightHip=(0, 0, 1.5), LeftHip=(0, 0, -1.5), RightKnee=(-3, 0, 0), LeftKnee=(-3, 0, 0))
    k2 = P(Waist=(0.8, 0, 0), Neck=(-3, -3, 0), RightShoulder=(1, 0, 4), LeftShoulder=(1, 0, -4),
           RightElbow=(11, 0, 0), LeftElbow=(10, 0, 0), Root=(0, 0, -0.8, -0.02, 0, 0),
           RightHip=(0, 0, 1.5), LeftHip=(0, 0, -1.5), RightKnee=(-4, 0, 0), LeftKnee=(-2, 0, 0))
    k3 = P(Waist=(-0.8, -2, 0), Neck=(-1, -7, 0), RightShoulder=(-1, 0, 5), LeftShoulder=(-1, 0, -5),
           RightElbow=(12, 0, 0), LeftElbow=(12, 0, 0), Root=(0, 0, 0, 0, 0.015, 0),
           RightHip=(0, 0, 1.5), LeftHip=(0, 0, -1.5), RightKnee=(-3, 0, 0), LeftKnee=(-3, 0, 0))
    return dict(name="TV_Idle", loop=True, priority=0, keys=[(0, k0), (1, k1), (2, k2), (3, k3), (4, k0)])


def gait(name, period, hip_f, hip_b, knee_swing, knee_contact, arm, elbow, lean, bob, twist, push_ankle):
    contact = P(
        RightHip=(hip_f, 0, 2), RightKnee=(-knee_contact, 0, 0), RightAnkle=(10, 0, 0),
        LeftHip=(-hip_b, 0, -2), LeftKnee=(-knee_contact * 2.2, 0, 0), LeftAnkle=(-push_ankle, 0, 0),
        RightShoulder=(-arm, 0, 5), LeftShoulder=(arm, 0, -5), RightElbow=(elbow * 0.6, 0, 0), LeftElbow=(elbow, 0, 0),
        Waist=(-lean, -twist, 0), Neck=(lean * 0.6, twist * 0.7, 0), Root=(0, twist * 0.5, 0, 0, -bob, 0),
    )
    passing = P(
        RightHip=(-4, 0, 2), RightKnee=(-knee_contact * 0.8, 0, 0), RightAnkle=(2, 0, 0),
        LeftHip=(hip_f * 0.45, 0, -2), LeftKnee=(-knee_swing, 0, 0), LeftAnkle=(8, 0, 0),
        RightShoulder=(-arm * 0.1, 0, 5), LeftShoulder=(arm * 0.1, 0, -5), RightElbow=(elbow * 0.7, 0, 0),
        LeftElbow=(elbow * 0.7, 0, 0), Waist=(-lean, 0, 0), Neck=(lean * 0.6, 0, 0), Root=(0, 0, 0, 0, bob, 0),
    )
    t = period
    keys = [(0, contact), (t * 0.25, passing), (t * 0.5, mirror(contact)), (t * 0.75, mirror(passing)), (t, contact)]
    return dict(name=name, loop=True, priority=1, keys=keys)


def walk():
    return gait("TV_Walk", 1.0, hip_f=24, hip_b=16, knee_swing=48, knee_contact=6, arm=17, elbow=20, lean=3,
                bob=0.06, twist=5, push_ankle=14)


def run():
    return gait("TV_Run", 0.66, hip_f=42, hip_b=26, knee_swing=100, knee_contact=14, arm=40, elbow=78, lean=9,
                bob=0.13, twist=9, push_ankle=24)


def wrist_check():
    # Arm poses solved numerically against rig.py: left forearm across the chest with the
    # screen facing the visor; right fingertip hovers over / taps the screen.
    rest = P(**{k: v for k, v in ARMS_RELAXED.items()})
    raise_ = P(LeftShoulder=(70, -45, 45), LeftElbow=(70, -20, 0), RightShoulder=(20, 0, -10), RightElbow=(40, 0, 0),
               Neck=(-12, 8, 0), Waist=(-2, 4, 0))
    read = P(LeftShoulder=(90, -60, 60), LeftElbow=(60, -30, 0), LeftWrist=(0, 0, -5),
             RightShoulder=(25, 10, -8), RightElbow=(55, 0, 0), RightWrist=(-10, 0, 0),
             Neck=(-26, 14, 0), Waist=(-4, 6, 0))
    tap = P(LeftShoulder=(90, -60, 60), LeftElbow=(60, -30, 0), LeftWrist=(0, 0, -5),
            RightShoulder=(110, 30, -70), RightElbow=(35, 0, 0), RightWrist=(-30, 0, 0),
            Neck=(-27, 14, 0), Waist=(-4, 6, 0))
    return dict(name="TV_WristCheck", loop=False, priority=2,
                keys=[(0, rest), (0.3, raise_), (0.55, read), (0.95, read), (1.2, tap), (1.35, tap), (1.6, read), (1.95, read),
                      (2.4, rest)])


def visor_toggle():
    rest = P(**{k: v for k, v in ARMS_RELAXED.items()})
    reach = P(RightShoulder=(70, 0, 48), RightElbow=(118, 0, 0), RightWrist=(0, 0, -10), Neck=(-4, -6, 0), Waist=(0, -4, 0))
    push = P(RightShoulder=(78, 0, 50), RightElbow=(128, 0, 0), RightWrist=(-12, 0, -10), Neck=(4, -6, 0), Waist=(0, -4, 0))
    return dict(name="TV_VisorToggle", loop=False, priority=2,
                keys=[(0, rest), (0.3, reach), (0.5, push), (0.62, push), (0.95, rest)])


ANIMATIONS = [idle, walk, run, wrist_check, visor_toggle]


# --------------------------------------------------------------------------
# Sampling
# --------------------------------------------------------------------------

def _chan(pose, j):
    return pose.get(j, (0.0,) * CHANNELS)


def sample(anim, t):
    """Pose at time t (Catmull-Rom through the key poses; wraps for looping clips)."""
    keys = anim["keys"]
    times = [k[0] for k in keys]
    dur = times[-1]
    if anim["loop"]:
        t = t % dur
    t = max(0.0, min(dur, t))
    i = 0
    while i < len(keys) - 2 and t > times[i + 1]:
        i += 1
    t0, t1 = times[i], times[i + 1]
    u = 0.0 if t1 == t0 else (t - t0) / (t1 - t0)
    def get(k):
        if anim["loop"]:
            n = len(keys) - 1  # last key duplicates the first
            return keys[k % n][1]
        return keys[max(0, min(len(keys) - 1, k))][1]
    p0, p1, p2, p3 = get(i - 1), get(i), get(i + 1), get(i + 2)
    joints = set()
    for p in (p0, p1, p2, p3):
        joints |= set(p)
    out = {}
    u2, u3 = u * u, u * u * u
    for j in joints:
        a, b, c, d = _chan(p0, j), _chan(p1, j), _chan(p2, j), _chan(p3, j)
        out[j] = tuple(0.5 * (2 * b[k] + (-a[k] + c[k]) * u + (2 * a[k] - 5 * b[k] + 4 * c[k] - d[k]) * u2 +
                              (-a[k] + 3 * b[k] - 3 * c[k] + d[k]) * u3) for k in range(CHANNELS))
    return out


# --------------------------------------------------------------------------
# rbxmx writer
# --------------------------------------------------------------------------

def _rot(rx, ry, rz):
    """Rx @ Ry @ Rz (== CFrame.Angles) as a 3x3 list, degrees in."""
    rx, ry, rz = map(math.radians, (rx, ry, rz))
    cx, sx, cy, sy, cz, sz = math.cos(rx), math.sin(rx), math.cos(ry), math.sin(ry), math.cos(rz), math.sin(rz)
    Rx = [[1, 0, 0], [0, cx, -sx], [0, sx, cx]]
    Ry = [[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]
    Rz = [[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]]
    mul = lambda A, B: [[sum(A[i][k] * B[k][j] for k in range(3)) for j in range(3)] for i in range(3)]
    return mul(mul(Rx, Ry), Rz)


def _ref():
    return "RBX" + uuid.uuid4().hex.upper()


def _pose_xml(part, pose, indent):
    j = PART_TO_JOINT.get(part)
    v = pose.get(j, (0.0,) * CHANNELS) if j else (0.0,) * CHANNELS
    R = _rot(*v[:3])
    cf = "".join(f"<{n}>{x:.6f}</{n}>" for n, x in zip(("X", "Y", "Z"), v[3:6]))
    cf += "".join(f"<R{i}{k}>{R[i][k]:.6f}</R{i}{k}>" for i in range(3) for k in range(3))
    pad = "\t" * indent
    s = (f'{pad}<Item class="Pose" referent="{_ref()}"><Properties>'
         f'<CoordinateFrame name="CFrame">{cf}</CoordinateFrame>'
         f'<token name="EasingDirection">0</token><token name="EasingStyle">0</token>'
         f'<string name="Name">{part}</string><float name="Weight">{1 if j else 0}</float>'
         f'</Properties>\n')
    for child in TREE.get(part, []):
        s += _pose_xml(child, pose, indent + 1)
    s += f"{pad}</Item>\n"
    return s


def write_rbxmx(anim, fps=15):
    dur = anim["keys"][-1][0]
    n = max(2, int(round(dur * fps)))
    s = ('<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
         'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
         'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">\n')
    s += (f'<Item class="KeyframeSequence" referent="{_ref()}"><Properties>'
          f'<bool name="Loop">{"true" if anim["loop"] else "false"}</bool>'
          f'<string name="Name">{anim["name"]}</string>'
          f'<token name="Priority">{anim["priority"]}</token></Properties>\n')
    for i in range(n + 1):
        t = dur * i / n
        pose = sample(anim, t)
        s += (f'\t<Item class="Keyframe" referent="{_ref()}"><Properties>'
              f'<string name="Name">Keyframe</string><float name="Time">{t:.4f}</float></Properties>\n')
        s += _pose_xml("HumanoidRootPart", pose, 2)
        s += "\t</Item>\n"
    s += "</Item>\n</roblox>\n"
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, anim["name"] + ".rbxmx")
    with open(path, "w") as f:
        f.write(s)
    return path, n + 1


if __name__ == "__main__":
    for fn in ANIMATIONS:
        a = fn()
        path, k = write_rbxmx(a)
        print(f"{a['name']:16s} {a['keys'][-1][0]:.2f}s  {k} keyframes  -> {os.path.relpath(path)}")
