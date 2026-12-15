"""R15 joint layout + forward kinematics in Roblox space.

The joint attachment positions are the classic R15 rig values (scale 1). They
are used for (a) Blender preview renders and (b) authoring animation poses, so
both agree with how Motor6D.Transform behaves in Roblox:

    Part1.CFrame = Part0.CFrame * C0 * Transform * C1:Inverse()

All R15 C0/C1 rotations are identity, so a pose rotation is expressed in the
parent part's axes (X right, Y up, Z back).
"""

from __future__ import annotations

import math

from mathutils import Matrix, Vector

# joint name: (parent part, child part, C0 position in parent, C1 position in child)
JOINTS = {
    "Root": ("HumanoidRootPart", "LowerTorso", (0.0, -0.873, 0.0), (0.0, 0.0, 0.0)),
    "Waist": ("LowerTorso", "UpperTorso", (0.0, 0.2, 0.0), (0.0, -0.78, 0.0)),
    "Neck": ("UpperTorso", "Head", (0.0, 0.8, 0.0), (0.0, -0.5, 0.0)),
    "RightShoulder": ("UpperTorso", "RightUpperArm", (1.0, 0.563, 0.0), (-0.5, 0.394, 0.0)),
    "RightElbow": ("RightUpperArm", "RightLowerArm", (0.0, -0.334, 0.0), (0.0, 0.256, 0.0)),
    "RightWrist": ("RightLowerArm", "RightHand", (0.0, -0.501, 0.0), (0.0, 0.125, 0.0)),
    "LeftShoulder": ("UpperTorso", "LeftUpperArm", (-1.0, 0.563, 0.0), (0.5, 0.394, 0.0)),
    "LeftElbow": ("LeftUpperArm", "LeftLowerArm", (0.0, -0.334, 0.0), (0.0, 0.256, 0.0)),
    "LeftWrist": ("LeftLowerArm", "LeftHand", (0.0, -0.501, 0.0), (0.0, 0.125, 0.0)),
    "RightHip": ("LowerTorso", "RightUpperLeg", (0.5, -0.2, 0.0), (0.0, 0.421, 0.0)),
    "RightKnee": ("RightUpperLeg", "RightLowerLeg", (0.0, -0.414, 0.0), (0.0, 0.294, 0.0)),
    "RightAnkle": ("RightLowerLeg", "RightFoot", (0.0, -0.547, 0.0), (0.0, 0.101, 0.0)),
    "LeftHip": ("LowerTorso", "LeftUpperLeg", (-0.5, -0.2, 0.0), (0.0, 0.421, 0.0)),
    "LeftKnee": ("LeftUpperLeg", "LeftLowerLeg", (0.0, -0.414, 0.0), (0.0, 0.294, 0.0)),
    "LeftAnkle": ("LeftLowerLeg", "LeftFoot", (0.0, -0.547, 0.0), (0.0, 0.101, 0.0)),
}
ORDER = ["Root", "Waist", "Neck", "RightShoulder", "RightElbow", "RightWrist", "LeftShoulder", "LeftElbow",
         "LeftWrist", "RightHip", "RightKnee", "RightAnkle", "LeftHip", "LeftKnee", "LeftAnkle"]
HRP_HEIGHT = 3.0  # HumanoidRootPart centre above the ground (HipHeight 2 + half of the 2-stud root)


def angles(rx=0.0, ry=0.0, rz=0.0):
    """Equivalent of Roblox CFrame.Angles(rx, ry, rz) in degrees."""
    return (Matrix.Rotation(math.radians(rx), 4, 'X') @ Matrix.Rotation(math.radians(ry), 4, 'Y') @
            Matrix.Rotation(math.radians(rz), 4, 'Z'))


def pose_matrix(p):
    """p = (rx, ry, rz) degrees or (rx, ry, rz, tx, ty, tz)."""
    m = angles(p[0], p[1], p[2])
    if len(p) > 3:
        m = Matrix.Translation(Vector(p[3:6])) @ m
    return m


def solve(pose=None, root=None):
    """Return {part: 4x4 world matrix (Roblox space)}. pose: {joint: (rx, ry, rz[, tx, ty, tz])}."""
    pose = pose or {}
    world = {"HumanoidRootPart": root if root is not None else Matrix.Translation((0, HRP_HEIGHT, 0))}
    for j in ORDER:
        parent, child, c0, c1 = JOINTS[j]
        t = pose_matrix(pose[j]) if j in pose else Matrix.Identity(4)
        world[child] = world[parent] @ Matrix.Translation(c0) @ t @ Matrix.Translation(c1).inverted()
    return world
