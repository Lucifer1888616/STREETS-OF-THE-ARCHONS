#!/usr/bin/env python3
"""Turn MakeHuman's CC0 base mesh into the game's low-polygon bodies (data/bodies/*.bin).

Needs numpy, scipy, fast-simplification and a checkout of github.com/makehumancommunity/makehuman
(only its data files are read; none of its AGPL code is used).

    python3 -I tools/make_bodies.py <makehuman checkout> data/bodies
"""
import json, struct, sys
from pathlib import Path
import numpy as np
from scipy.spatial import cKDTree
import fast_simplification

SRC = Path(sys.argv[1]) / "makehuman" / "data"
OUT = Path(sys.argv[2])

BONES = ["hips", "torso", "head", "arm_l", "fore_l", "arm_r", "fore_r", "leg_l", "shin_l", "leg_r", "shin_r"]
# atlas rectangles painted by gfx/skin_paint.gd (x, y, w, h in a 256 sheet)
HEAD, TORSO, LEG, ARM, SKIN = (0, 0, 128, 96), (128, 0, 128, 128), (0, 96, 128, 160), (128, 128, 64, 128), (192, 192, 32, 32)

def load_obj():
    verts, faces, group = [], {}, None
    for line in open(SRC / "3dobjs" / "base.obj"):
        if line.startswith("v "):
            verts.append([float(x) for x in line.split()[1:4]])
        elif line.startswith("g "):
            group = line.split()[1]
        elif line.startswith("f "):
            ids = [int(p.split("/")[0]) - 1 for p in line.split()[1:]]
            faces.setdefault(group, []).extend([[ids[0], ids[i], ids[i + 1]] for i in range(1, len(ids) - 1)])
    return np.array(verts), {k: np.array(v) for k, v in faces.items()}

BASE, FACES = load_obj()

def target(name, v, strength=1.0):
    for line in open(SRC / "targets" / "macrodetails" / f"{name}.target"):
        if line.startswith("#") or not line.strip():
            continue
        p = line.split()
        v[int(p[0])] += strength * np.array([float(p[1]), float(p[2]), float(p[3])])

RIG = json.load(open(SRC / "rigs" / "default.mhskel"))
WEIGHTS = json.load(open(SRC / "rigs" / "default_weights.mhw"))["weights"]

def game_bone(name):
    side = "r" if name.endswith(".R") else "l"
    n = name.split(".")[0]
    if n.startswith(("upperarm", "shoulder01")):
        return f"arm_{side}"
    if n.startswith(("lowerarm", "wrist", "finger", "metacarpal")):
        return f"fore_{side}"
    if n.startswith("upperleg"):
        return f"leg_{side}"
    if n.startswith(("lowerleg", "foot", "toe")):
        return f"shin_{side}"
    if n.startswith(("spine05", "spine04", "pelvis", "root")):
        return "hips"
    if n.startswith(("spine", "clavicle", "breast")):
        return "torso"
    return "head"   # neck, skull, jaw and the face muscles

W = np.zeros((len(BASE), len(BONES)))
for bone, pairs in WEIGHTS.items():
    j = BONES.index(game_bone(bone))
    for vi, w in pairs:
        W[vi, j] += w
W[W.sum(1) == 0, 1] = 1.0
W /= W.sum(1, keepdims=True)

def joint(v, name):
    ids = np.unique(FACES[name])
    return v[ids].mean(0)

def rotation_to(a, b):
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    k, c = np.cross(a, b), float(a @ b)
    K = np.array([[0, -k[2], k[1]], [k[2], 0, -k[0]], [-k[1], k[0], 0]])
    return np.eye(3) + K + K @ K / (1 + c)

def curl_fingers(v, J, sides):
    """Relax the hands: bend each finger joint a little toward the palm."""
    weight_of = {}
    for bone, pairs in WEIGHTS.items():
        if bone.startswith("finger"):
            w = np.zeros(len(v))
            for vi, x in pairs:
                w[vi] = x
            weight_of[bone] = w
    out = v.copy()
    for side, key in (("L", "l"), ("R", "r")):
        shoulder, elbow, R1, e2, R2 = sides[key]
        down = np.array([0.0, -1.0, 0.0])
        inward = np.array([-np.sign(shoulder[0]), 0.0, 0.0])
        axis = np.cross(down, inward)
        axis /= np.linalg.norm(axis)
        for finger in range(2, 6):
            for seg in (3, 2, 1):                       # tip first, so joints stay put
                names = [f"finger{finger}-{s}.{side}" for s in range(seg, 4)]
                w = np.clip(sum(weight_of[n] for n in names if n in weight_of), 0, 1)
                head = RIG["bones"][f"finger{finger}-{seg}.{side}"]["head"]
                pivot = out[RIG["joints"][head]].mean(0)
                a = np.radians(16.0 if seg > 1 else 10.0)
                K = np.array([[0, -axis[2], axis[1]], [axis[2], 0, -axis[0]], [-axis[1], axis[0], 0]])
                R = np.eye(3) + np.sin(a) * K + (1 - np.cos(a)) * K @ K
                out = out + w[:, None] * (((out - pivot) @ R.T + pivot) - out)
    return out

def clip(p, t, w, normal, offset):
    """Split triangles along a plane so that clothing edges are straight lines, not saw teeth."""
    pts, weights = list(p), list(w)
    cut = {}
    d = p @ normal - offset
    def between(a, b):
        key = (min(a, b), max(a, b))
        if key not in cut:
            k = d[a] / (d[a] - d[b])
            cut[key] = len(pts)
            pts.append(p[a] + (p[b] - p[a]) * k)
            weights.append(w[a] + (w[b] - w[a]) * k)
        return cut[key]
    tris = []
    for tri in t:
        side = d[tri] > 1e-6
        if side.all() or not side.any():
            tris.append(tri)
            continue
        odd = int(np.argmax(side)) if side.sum() == 1 else int(np.argmin(side))
        a, b, c = tri[odd], tri[(odd + 1) % 3], tri[(odd + 2) % 3]
        ab, ac = between(a, b), between(a, c)
        tris += [[a, ab, ac], [ab, b, c], [ab, c, ac]]
    return np.array(pts), np.array(tris), np.array(weights)

def build(sex, shape, face):
    v = BASE.copy()
    muscle, weight = {"mid": ("average", "average"), "fit": ("max", "average"), "big": ("average", "max")}[shape]
    target(f"universal-{sex}-young-{muscle}muscle-{weight}weight", v, 1.0 if shape == "mid" else 0.85)
    if shape != "mid":
        target(f"universal-{sex}-young-averagemuscle-averageweight", v, 0.15)
    target(f"{face}-{sex}-young", v)
    J = {n: joint(v, n) for n in FACES if n.startswith("joint-")}

    # MakeHuman faces +z with arms held out; the game faces -z with arms hanging
    sides = {}
    for s, mh in (("l", "l"), ("r", "r")):
        shoulder, elbow, wrist = J[f"joint-{mh}-shoulder"], J[f"joint-{mh}-elbow"], J[f"joint-{mh}-hand"]
        out = 1.0 if shoulder[0] > 0 else -1.0
        R1 = rotation_to(elbow - shoulder, np.array([out * 0.10, -1.0, 0.0]))
        e2 = shoulder + R1 @ (elbow - shoulder)
        R2 = rotation_to(R1 @ (wrist - elbow), np.array([out * 0.02, -1.0, 0.03]))
        sides[s] = (shoulder, elbow, R1, e2, R2)
    posed = v.copy()
    for s, (shoulder, elbow, R1, e2, R2) in sides.items():
        a, f = BONES.index(f"arm_{s}"), BONES.index(f"fore_{s}")
        upper = (v - shoulder) @ R1.T + shoulder
        fore = (upper - e2) @ R2.T + e2
        posed += W[:, [a]] * (upper - v) + W[:, [f]] * (fore - v)
        J[f"joint-{s}-elbow"] = e2
        J[f"joint-{s}-hand"] = e2 + R2 @ (R1 @ (J[f"joint-{s}-hand"] - elbow))
    v = curl_fingers(posed, J, sides)

    body_ids = np.unique(FACES["body"])
    floor, top = v[body_ids, 1].min(), v[body_ids, 1].max()
    height = {"male": 1.82, "female": 1.72}[sex]
    scale = height / (top - floor)
    turn = np.array([-scale, scale, -scale])
    v = (v - [0, floor, 0]) * turn
    J = {k: (p - [0, floor, 0]) * turn for k, p in J.items()}
    return v, J

def normals_of(v, f):
    n = np.zeros_like(v)
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    for i in range(3):
        np.add.at(n, f[:, i], fn)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)

def neighbours(n, f):
    out = [set() for _ in range(n)]
    for a, b, c in f:
        out[a] |= {b, c}
        out[b] |= {a, c}
        out[c] |= {a, b}
    return out

def clothe(v, f, w):
    """Smooth away anatomy where cloth goes and give it some looseness."""
    amount = np.zeros(len(v))   # smoothing strength
    loose = np.zeros(len(v))    # outward offset in metres
    for bone, smooth, grow in (("hips", 1.0, 0.014), ("torso", 0.85, 0.008), ("leg_l", 0.8, 0.012), ("leg_r", 0.8, 0.012),
                               ("shin_l", 0.6, 0.014), ("shin_r", 0.6, 0.014), ("arm_l", 0.3, 0.004), ("arm_r", 0.3, 0.004)):
        part = w[:, BONES.index(bone)]
        amount += part * smooth
        loose += part * grow
    nb = neighbours(len(v), f)
    lists = [np.fromiter(s, int) if s else np.array([i]) for i, s in enumerate(nb)]
    cur = v.copy()
    for _ in range(14):
        avg = np.array([cur[l].mean(0) for l in lists])
        cur = cur + (avg - cur) * (amount * 0.6)[:, None]
    return cur + normals_of(cur, f) * loose[:, None]

def decimate(v, f, keep):
    used = np.unique(f)
    remap = -np.ones(len(v), int)
    remap[used] = np.arange(len(used))
    pts, tris = v[used], remap[f]
    if len(tris) <= keep:
        return pts, tris
    p, t = fast_simplification.simplify(pts.astype(np.float32), tris.astype(np.int32), target_count=keep, agg=4)
    return p.astype(float), t

def lerp_table(x, xs, ys):
    return np.interp(x, xs, ys)

def make(sex, shape, face):
    v, J = build(sex, shape, face)
    body = FACES["body"]
    body_ids = np.unique(body)
    cloth = clothe(v, body, W)

    dom = W.argmax(1)
    head_i = BONES.index("head")
    neck_y = J["joint-neck"][1]
    ankle_y = J["joint-l-ankle"][1]
    wrist_y = J["joint-l-hand"][1]

    def face_part(tri):
        c = v[tri].mean(0)
        d = np.bincount(dom[tri], minlength=len(BONES)).argmax()
        name = BONES[d]
        if name == "head" and c[1] > neck_y + 0.035:
            return "head"
        if name == "head":
            return "neck"
        if name.startswith("shin") and c[1] < ankle_y + 0.015:
            return "foot"         # covered by a modelled shoe
        if name.startswith("fore") and c[1] < wrist_y - 0.005:
            return "hand"
        if name.startswith(("arm", "fore")):
            return "arm_" + name[-1]
        if name.startswith(("leg", "shin")):
            return "leg_" + name[-1]
        return "torso" if c[1] > J["joint-pelvis"][1] + 0.09 else "pelvis"

    parts = np.array([face_part(t) for t in body])
    # the head reaches down over the neck so no slit can open where the two parts meet
    low = np.array([v[t_][:, 1].mean() for t_ in body]) > neck_y - 0.005
    groups = {"head": (parts == "head") | ((parts == "neck") & low), "hand": parts == "hand",
              "rest": ~np.isin(parts, ["head", "hand", "foot"])}
    budget = {"head": 1150, "hand": 420, "rest": 1900}
    meshes = []
    for key, mask in groups.items():
        src = body[mask]
        points = v if key != "rest" else cloth
        p, t = decimate(points, src, budget[key])
        # carry weights and part labels over from the nearest original vertex
        src_ids = np.unique(src)
        tree = cKDTree(points[src_ids])
        ids = src_ids[tree.query(p)[1]]
        centres = np.array([points[s].mean(0) for s in src])
        labels = parts[mask][cKDTree(centres).query(p[t].mean(1))[1]]
        weight = W[ids]
        if key == "rest":
            hip_line = J["joint-pelvis"][1] + 0.09
            shoulder = abs(J["joint-l-shoulder"][0]) - 0.012
            for normal, offset in ((np.array([0.0, 1.0, 0.0]), hip_line),
                                   (np.array([1.0, 0.0, 0.0]), shoulder), (np.array([1.0, 0.0, 0.0]), -shoulder)):
                p, t, weight = clip(p, t, weight, normal, offset)
            names = np.array(BONES)[weight.argmax(1)]
            labels = []
            for tri in t:
                c = p[tri].mean(0)
                d = np.array(BONES)[weight[tri].sum(0).argmax()]
                if d == "head":
                    labels.append("neck")
                elif (abs(c[0]) > shoulder or c[1] < J["joint-l-shoulder"][1] - 0.2) and d.startswith(("arm", "fore")) \
                        or (abs(c[0]) > shoulder and c[1] > J["joint-l-shoulder"][1] - 0.2):
                    labels.append("arm_l" if c[0] < 0 else "arm_r")
                elif d.startswith(("leg", "shin")) and c[1] < hip_line:
                    labels.append("leg_l" if c[0] < 0 else "leg_r")
                else:
                    labels.append("torso" if c[1] > hip_line else "pelvis")
            labels = np.array(labels)
        meshes.append((p, t, weight, labels))
    for eye in ("helper-l-eye", "helper-r-eye"):
        p, t = decimate(v, FACES[eye], 40)
        weight = np.zeros((len(p), len(BONES)))
        weight[:, head_i] = 1.0
        meshes.append((p, t, weight, np.array(["eye"] * len(t))))

    # landmarks for the painted face
    head_ids = body_ids[(dom[body_ids] == head_i) & (v[body_ids, 1] > neck_y + 0.035)]
    crown = v[head_ids, 1].max()
    eye = J["joint-l-eye"]
    eye_y = eye[1]
    head_c = np.array([0.0, eye_y, (v[head_ids, 2].max() + v[head_ids, 2].min()) * 0.5])
    front = head_ids[(np.abs(v[head_ids, 0]) < 0.02) & (v[head_ids, 2] < head_c[2] - 0.04)]
    chin = v[front, 1].min()
    mouth = eye_y - (eye_y - chin) * 0.62
    eye_angle = abs(np.arctan2(abs(eye[0]), head_c[2] - eye[2]))

    axes = {
        "torso": lambda p: (np.zeros(len(p)), np.full(len(p), J["joint-spine-2"][2])),
        "pelvis": lambda p: (np.zeros(len(p)), np.full(len(p), J["joint-pelvis"][2])),
    }
    for s in "lr":
        a, b, c = J[f"joint-{s}-shoulder"], J[f"joint-{s}-elbow"], J[f"joint-{s}-hand"]
        axes[f"arm_{s}"] = (lambda a, b, c: lambda p: (np.interp(p[:, 1], [c[1], b[1], a[1]], [c[0], b[0], a[0]]),
                                                        np.interp(p[:, 1], [c[1], b[1], a[1]], [c[2], b[2], a[2]])))(a, b, c)
        h, k, n = J[f"joint-{s}-upper-leg"], J[f"joint-{s}-knee"], J[f"joint-{s}-ankle"]
        axes[f"leg_{s}"] = (lambda h, k, n: lambda p: (np.interp(p[:, 1], [n[1], k[1], h[1]], [n[0], k[0], h[0]]),
                                                        np.interp(p[:, 1], [n[1], k[1], h[1]], [n[2], k[2], h[2]])))(h, k, n)

    shoulder_y = J["joint-l-shoulder"][1]
    hip_y = J["joint-pelvis"][1] + 0.09

    def around(x, z, cx, cz, tri_u=True):
        # 0..1 with the front (-z) at 0.5 and the seam at the back; u grows to the viewer's right
        return 0.5 - np.arctan2(x - cx, -(z - cz)) / (2 * np.pi)

    def unwrap(u):
        if u.max() - u.min() > 0.5:
            u = np.where(u < 0.5, u + 1.0, u)
            u = np.minimum(u, 1.0) if u.mean() < 1.0 else u - 1.0
        return np.clip(u, 0.0, 1.0)

    def atlas(rect, u, t):
        x, y, wd, ht = rect
        return np.stack([x + 0.5 + u * (wd - 1), y + np.clip(t, 0.01, 0.99) * ht], 1) / 256.0

    out_pos, out_nrm, out_uv, out_bone, out_weight = [], [], [], [], []
    for p, t, weight, labels in meshes:
        n = normals_of(p, t)
        for tri, label in zip(t, labels):
            q = p[tri]
            if label in ("head", "eye"):
                ang = np.arctan2(q[:, 0] - head_c[0], -(q[:, 2] - head_c[2]))
                if label == "eye":      # project straight on so the painted iris sits on the eyeball
                    px = 64.0 + np.sign(q[:, 0]) * 10.5 + (np.abs(q[:, 0]) - abs(eye[0])) * np.sign(q[:, 0]) / 0.0022
                    u = px / 128.0
                    row = 48.0 + (eye_y - q[:, 1]) / 0.0030
                else:
                    if ang.max() - ang.min() > np.pi:
                        ang = np.where(ang < 0, ang + 2 * np.pi, ang)
                        if ang.mean() > np.pi:
                            ang = ang - 2 * np.pi
                    px = np.sign(ang) * lerp_table(np.abs(ang), [0, eye_angle, np.pi], [0, 10.5, 64.0])
                    u = np.clip((64.0 + px) / 128.0, 0, 1)
                    row = lerp_table(q[:, 1], [chin - 0.02, chin, mouth, eye_y, crown], [96, 90, 73, 48, 2])
                uv = atlas(HEAD, u, row / 96.0)
            elif label in ("torso", "pelvis"):
                cx, cz = axes[label](q)
                u = unwrap(around(q[:, 0], q[:, 2], cx, cz))
                if label == "torso":
                    uv = atlas(TORSO, u, (shoulder_y + 0.07 - q[:, 1]) / (shoulder_y + 0.07 - hip_y))
                else:
                    uv = atlas(LEG, u, (hip_y - q[:, 1]) / (hip_y - ankle_y))
            elif label.startswith("arm_"):
                cx, cz = axes[label](q)
                u = unwrap(around(q[:, 0], q[:, 2], cx, cz))
                uv = atlas(ARM, u, (shoulder_y + 0.04 - q[:, 1]) / (shoulder_y + 0.04 - wrist_y))
            elif label.startswith("leg_"):
                cx, cz = axes[label](q)
                u = unwrap(around(q[:, 0], q[:, 2], cx, cz))
                uv = atlas(LEG, u, (hip_y - q[:, 1]) / (hip_y - ankle_y))
            else:                       # hands and neck: plain skin
                uv = atlas(SKIN, np.full(3, 0.5), np.full(3, 0.5))
            for i in (0, 2, 1):          # OBJ is counter-clockwise, Godot clockwise
                vi = tri[i]
                order = np.argsort(weight[vi])[::-1][:2]
                pair = weight[vi][order]
                out_pos.append(p[vi])
                out_nrm.append(n[vi])
                out_uv.append(uv[i])
                out_bone.append(order)
                out_weight.append(pair / pair.sum())

    # skeleton joints in the game's bone order
    mid = lambda a, b: (J[a] + J[b]) * 0.5
    spine_z = J["joint-spine-2"][2]
    joints = [np.array([0, J["joint-pelvis"][1] + 0.05, J["joint-pelvis"][2]]), np.array([0, J["joint-spine-3"][1], spine_z]),
              np.array([0, neck_y, J["joint-neck"][2]]),
              J["joint-l-shoulder"], J["joint-l-elbow"], J["joint-r-shoulder"], J["joint-r-elbow"],
              J["joint-l-upper-leg"], J["joint-l-knee"], J["joint-r-upper-leg"], J["joint-r-knee"]]

    # measurements that hair, hats, shoes, chains and skirts are fitted to
    skull = v[head_ids][v[head_ids, 1] > eye_y]
    chest = v[body_ids][(np.abs(v[body_ids, 1] - (shoulder_y - 0.1)) < 0.03) & (np.abs(v[body_ids, 0]) < 0.08)]
    hips_ring = v[body_ids][(np.abs(v[body_ids, 1] - J["joint-pelvis"][1]) < 0.03) & (dom[body_ids] != BONES.index("fore_l")) & (dom[body_ids] != BONES.index("fore_r"))]
    ankle = J["joint-l-ankle"]
    fit = [crown, eye_y, chin, head_c[2], np.abs(skull[:, 0]).max(), (skull[:, 2].max() - skull[:, 2].min()) * 0.5,
           chest[:, 2].min(), np.abs(hips_ring[:, 0]).max(), (hips_ring[:, 2].max() - hips_ring[:, 2].min()) * 0.5,
           abs(ankle[0]), ankle[1], ankle[2]]

    # corners that agree on everything are one vertex: a third as much skinning work
    seen, keep, index = {}, [], []
    for i in range(len(out_pos)):
        key = (tuple(np.round(out_pos[i], 4)), tuple(np.round(out_nrm[i], 2)), tuple(np.round(out_uv[i], 4)), tuple(out_bone[i]))
        if key not in seen:
            seen[key] = len(keep)
            keep.append(i)
        index.append(seen[key])
    out_pos, out_nrm, out_uv, out_bone, out_weight = ([a[i] for i in keep] for a in (out_pos, out_nrm, out_uv, out_bone, out_weight))

    count = len(out_pos)
    blob = struct.pack("<4sII", b"BODY", count, len(index))
    blob += np.array(joints, "<f4").tobytes() + np.array(fit, "<f4").tobytes()
    blob += np.array(out_pos, "<f4").tobytes() + np.array(out_nrm, "<f4").tobytes() + np.array(out_uv, "<f4").tobytes()
    blob += np.array(out_bone, "u1").tobytes() + np.array(out_weight, "<f4").tobytes()
    blob += np.array(index, "<u2").tobytes()
    name = f"{sex}_{shape}_{face}"
    (OUT / f"{name}.bin").write_bytes(blob)
    print(f"{name}: {len(index) // 3} triangles, {count} vertices, height {v[body_ids, 1].max():.2f} m, {len(blob) // 1024} KB")

OUT.mkdir(parents=True, exist_ok=True)
for sex in ("male", "female"):
    for shape in ("mid", "fit", "big"):
        for face in ("african", "asian", "caucasian"):
            make(sex, shape, face)
