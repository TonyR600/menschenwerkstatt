"""Step 15: the library of motions from all sources.
python s15_library.py base|walk0..3|run|rocket0..3|beat0..3|o3de     one part, kept in the work folder
python s15_library.py pack                                      app/data/motion.mwd
"""
from common import *
import json
import pickle
import sys
from pathlib import Path
import numpy as np
import s09_motion as M
from s09_motion import IX, qinv, qmean, qmul
from s12_walk import quat, slerp, unit

# ---- who walks. Schreiber & Moissenet: person, name, sex, age; four speeds each
WALKERS = [("2014034", "m1", 1, 21), ("2015002", "m2", 1, 40), ("2014052", "m3", 1, 25), ("2014024", "m4", 1, 34), ("2014006", "m5", 1, 0), ("2015041", "m6", 1, 0), ("2014009", "m7", 1, 58), ("2015042", "m8", 1, 67),
           ("2014019", "w1", 0, 26), ("2014050", "w2", 0, 38), ("2014003", "w3", 0, 29), ("2015021", "w4", 0, 30), ("2015015", "w5", 0, 51), ("2014030", "w6", 0, 62)]
SPEED = {"C2": "slow", "C3": "easy", "C4": "", "C5": "brisk"}

# ---- who runs. CMU: name, recording, lean of the trunk
RUNS = [("jog_m", "16_35", 5), ("jog_m2", "35_17", 6), ("run_m", "35_20", 7), ("run_m2", "09_05", 8), ("run_fast_m", "16_45", 7), ("sprint", "16_46", 9)]
# recordings as they are: name, recording, from, to, tag. Number of the person: how far trunk and head are turned back
LEAN = {"16": (5, 5), "104": (6, 2)}
WAYS = [("start_walk_m", "16_31", 0, None, "walk"), ("start_walk_m2", "16_32", 0, None, "walk"), ("stop_walk_m", "16_33", 0, None, "walk"), ("stop_walk_m2", "16_34", 0, None, "walk"),
        ("walk_turn_left_m", "16_17", 0, None, "walk"), ("walk_turn_right_m", "16_19", 0, None, "walk"), ("walk_curve_left_m", "16_12", 0, None, "walk"), ("walk_curve_right_m", "16_14", 0, None, "walk"),
        ("start_run_m", "104_06", 0, None, "run"), ("stop_run_m", "104_09", 0, None, "run"), ("start_sprint_m", "104_53", 0, None, "run"), ("stop_sprint_m", "104_56", 0, None, "run"),
        ("run_turn_left_m", "16_41", 0, None, "run"), ("run_turn_right_m", "16_43", 0, None, "run"), ("walk_stand_m", "104_19", 0, None, "walk")]

# recordings of the women that turn the head faster than anybody would who has a look around: stretched by so much
LOOKS = ("look_around", "look_around2", "sit_look_around")

# ---- Rocketbox: our name, theirs (without m_ or f_), tag, loops
BOTH = [("stand", "idle_neutral_04", "idle", 1), ("stand2", "idle_neutral_06", "idle", 1), ("stand3", "idle_neutral_07", "idle", 1), ("breathe", "idle_breathe_03", "idle", 1), ("look_around", "idle_look_around_01", "idle", 0),
        ("look_around2", "idle_look_around_03", "idle", 0), ("wait", "idle_waiting_01", "idle", 1), ("scratch_head", "idle_scratch_head_01", "idle", 0), ("touch_face", "idle_touch_face_01", "idle", 0),
        ("touch_hair", "idle_touch_hair_01", "idle", 0), ("stretch", "idle_stretch_arms_01", "idle", 0), ("roll_head", "idle_roll_head_01", "idle", 0),
        ("talk", "gestic_talk_neutral_01", "talk", 1), ("talk2", "gestic_talk_neutral_02", "talk", 1), ("talk3", "gestic_talk_neutral_03", "talk", 1), ("talk4", "gestic_talk_neutral_04", "talk", 0), ("talk5", "gestic_talk_neutral_05", "talk", 0),
        ("talk_relaxed", "gestic_talk_relaxed_01", "talk", 1), ("talk_excited", "gestic_talk_excited_01", "talk", 1), ("talk_nervous", "gestic_talk_nervous_01", "talk", 1), ("talk_sad", "gestic_talk_sad_01", "talk", 1),
        ("talk_angry", "gestic_talk_angry_02", "talk", 0), ("listen", "gestic_listen_neutral_01", "talk", 1), ("listen2", "gestic_listen_neutral_03", "talk", 1), ("listen_relaxed", "gestic_listen_relaxed_01", "talk", 1),
        ("agree", "gestic_listen_accept_01", "talk", 0), ("agree2", "gestic_listen_accept_04", "talk", 0), ("disagree", "gestic_listen_deny_01", "talk", 0), ("disagree2", "gestic_listen_deny_04", "talk", 0),
        ("shrug", "gestic_shrug_01", "talk", 0), ("shrug2", "gestic_shrug_02", "talk", 0), ("think", "gestic_thoughtful_01", "talk", 0), ("laugh", "gestic_laugh_loud", "talk", 0), ("wave", "wave_01", "talk", 0), ("wave2", "wave_02", "talk", 0),
        ("clap", "claphands_01", "talk", 0), ("present_left", "gestic_presentation_left_01", "talk", 0), ("present_right", "gestic_presentation_right_01", "talk", 0), ("moderate", "moderate_01", "talk", 1), ("phone", "cell_phone_talk_01", "talk", 1),
        ("invite_sit", "invite_sit", "talk", 0),
        ("sit", "sit_chair_idle_neutral_01", "sit", 1), ("sit_relaxed", "sit_chair_idle_relaxed_01", "sit", 1), ("sit_wait", "sit_chair_idle_waiting_01", "sit", 1), ("sit_look_around", "sit_chair_idle_look_around", "sit", 0),
        ("sit_shrug", "sit_chair_gestic_shrug_02", "sit", 0), ("sit_think", "sit_chair_gestic_thoughtful", "sit", 0), ("sit_down", "sit_down_chair_01", "sit", 0), ("stand_up", "sit_stand_up_chair_01", "sit", 0),
        ("turn_left_90", "turn_left_90", "walk", 0), ("turn_right_90", "turn_right_90", "walk", 0), ("turn_left_180", "turn_left_180", "walk", 0), ("turn_right_180", "turn_right_180", "walk", 0),
        ("turn_left_walk", "turn_left_120_to_walk", "walk", 0), ("turn_right_walk", "turn_right_120_to_walk", "walk", 0)]
NEUTRAL = {s: ["%s_idle_neutral_0%d" % (s, k) for k in (1, 2, 3)] for s in "mf"}

# ---- BEAT: whole recordings, one speaker each time with own habits
TALKS = [("speech_m1", "1_wayne_0_5_5"), ("speech_m2", "2_scott_0_1_1"), ("speech_m3", "2_scott_0_12_12"), ("speech_m4", "4_lawrence_0_20_20"), ("speech_m5", "1_wayne_0_20_20"), ("speech_m6", "2_scott_0_30_30"),
         ("speech_w1", "9_miranda_0_1_1"), ("speech_w2", "6_carla_0_5_5"), ("speech_w3", "7_sophie_0_5_5"), ("speech_w4", "8_catherine_0_5_5"), ("speech_w5", "9_miranda_0_12_12"), ("speech_w6", "6_carla_0_20_20"),
         ("speech_m7", "1_wayne_0_55_55"), ("speech_m8", "1_wayne_0_28_28"), ("speech_m9", "11_nidal_0_20_20"), ("speech_m10", "1_wayne_0_12_12"), ("speech_m11", "3_solomon_0_40_40"), ("speech_m12", "1_wayne_0_41_41"),
         ("speech_m13", "1_wayne_0_9_9"), ("speech_w7", "23_hailing_0_4_4"), ("speech_w8", "30_katya_0_10_10"), ("speech_w9", "10_kieks_0_6_6"), ("speech_w10", "10_kieks_0_4_4"), ("speech_w11", "30_katya_0_3_3"),
         ("speech_w12", "21_ayana_0_9_9"), ("speech_w13", "6_carla_0_41_41"), ("speech_w14", "29_hanieh_0_4_4")]

# what the older sources did worse
GONE = {"walk_easy", "walk_formal", "walk_m", "walk_m2", "walk_w", "start_walk_w", "stop_walk_w", "walk_turn_left_w", "walk_turn_right_w", "walk_turn_left_m2", "start_walk_m", "start_walk_m2", "stop_walk_m", "stop_walk_m2",
        "walk_turn_left_m", "walk_turn_right_m", "jog", "sprint", "run_w", "run_m", "run_m2", "run_stop_w", "run_stop_m2", "start_run_m", "stop_run_m", "run_turn_left_m", "run_turn_right_m", "idle", "talk", "sit_talk", "phone",
        "shake_head", "nod", "gestures_w", "stand_w", "sway_w", "look_around_w", "wait_w", "stand_m", "sway_m", "look_around_m", "stand_m2", "look_around_m2", "sit", "sit_down", "stand_up"}


# names of earlier versions, and short ones
ALIAS = {"idle": "stand_m", "walk_m": "walk_m1", "walk_w": "walk_w1", "walk_easy": "walk_w2", "walk_formal": "walk_m3", "stop_walk_w": "stop_walk_m", "walk_turn_left_w": "walk_turn_left_m",
         "walk_turn_right_w": "walk_turn_right_m", "walk_turn_left_m2": "walk_turn_left_m", "jog": "jog_m", "run_w": "jog_m2", "run_stop_w": "stop_run_m", "run_stop_m2": "stop_run_m", "talk": "talk_m", "sit_talk": "sit_talk_m",
         "phone": "phone_w", "shake_head": "disagree_m", "nod": "agree_m", "gestures_w": "talk_excited_w", "sway_w": "stand2_w", "look_around_w": "look_around2_w", "sway_m": "stand2_m", "stand_m2": "stand3_m", "look_around_m2": "look_around2_m",
         "sit": "sit_m", "sit_down": "sit_down_m", "stand_up": "stand_up_m"}


# how little a recording suits any words, seen by eye: stiff trunk, one arm hangs, big theatre, hand at the throat
PLAIN = {"talk_m": 0.9, "talk2_m": 0.3, "talk3_m": 0.5, "talk4_m": 1.0, "talk5_m": 0.4, "talk_relaxed_m": 0.1, "moderate_m": 0.2, "talk_w": 1.3, "talk2_w": 1.5, "talk3_w": 2.2, "talk4_w": 0.2,
         "talk5_w": 0.4, "talk_relaxed_w": 0.4, "speech_m2": 1.0, "speech_m3": 0.2, "speech_m4": 1.0, "speech_m6": 0.2, "speech_w1": 0.6, "speech_w2": 0.0, "speech_w5": 1.1, "speech_w6": 0.6, "moderate_w": 0.6, "speech_w4": 0.5, "speech_m5": 1.0}
# what somebody does in these recordings that does not suit any words: hands on the hips for long, head held, looks at something
ODD = {"talk_m": [(11.8, 15.6), (21.5, 23.2)], "talk3_m": [(32.8, 43.6), (50.6, 53.4), (59.0, 62.0)], "talk4_m": [(5.4, 6.8), (13.2, 16.0), (18.3, 19.4), (42.0, 45.0)],
       "talk3_w": [(12.8, 15.8)], "talk4_w": [(6.4, 7.6), (13.0, 14.8)], "talk_relaxed_w": [(23.8, 25.8)], "talk_excited_m": [(4.35, 6.0)]}


def base():
    return {k: c for k, c in M.collect().items() if k not in GONE}


def walks(k):
    M.FPS = 60
    import s12_walk as W
    import zipfile
    z = zipfile.ZipFile(RAW + "/schreiber/gait.zip")
    out = {}
    for who, n, _, _ in WALKERS[k::4]:
        p = W.Person(z, who)
        for cond, word in SPEED.items():
            try:
                c = W.clip(p, cond, 4)
            except Exception as e:
                print("left out", who, cond, e)
                continue
            out["walk_%s%s" % (n, "_" + word if word else "")] = dict(c, tag="gait" if word else "walk")
    return out


def runs():
    M.FPS = 60
    import s13_cmu as S
    out = {n: dict(S.loop(rec, trunk=lean), tag="run") for n, rec, lean in RUNS}
    for n, rec, a, b, tag in WAYS:
        out[n] = dict(S.take(rec, a, b, lean=LEAN.get(rec.split("_")[0], (0, 0))), tag=tag)
    return out


def rocket(k):
    import s14_people as P
    calm = {s: P.quiet(*[P.rocketbox(n)[0] for n in NEUTRAL[s]]) for s in "mf"}
    out = {}
    todo = [(s, q) for q in BOTH for s in "mf"]
    for s, (name, src, tag, loop) in todo[k::4]:
        import os
        if not os.path.exists(P.ROCKET + "%s_%s.fbx" % (s, src)):
            print("missing", s, src)
            continue
        o, mid, _, fps = P.rocketbox("%s_%s" % (s, src))
        r, pos = P.body(o, mid, calm[s])
        if tag == "walk":
            r = P.hands_at_rest(r)
        if name in LOOKS:
            r, pos = P.unhurried(r, pos, fps)
        out["%s_%s" % (name, "m" if s == "m" else "w")] = P.finish(r, pos, fps, "Rocketbox %s_%s" % (s, src), "MIT", tag=tag, loop=bool(loop))
    return out


def o3de():
    import s16_o3de as O
    return O.all_()


def beat(k):
    import s14_people as P
    out = {}
    for n, src in TALKS[k::4]:
        o, mid, _, fps = P.beat(src, 0.3)
        r, pos = P.body(o, mid, P.quiet(o))
        r, pos = P.go_along(P.soft_wrists(P.lively(P.calm_wrists(r))), pos, fps, much=1.4)
        c = P.finish(r, pos, fps, "BEAT " + src, "Apache-2.0", tag="talk")
        c["strokes"], c["said"], c["high"], c["frozen"], c["away"] = P.strokes(c["r"], c["pos"], fps), P.words(src, 0.3), P.heights(c["r"], c["pos"], fps), P.frozen(c["r"], c["pos"], fps), P.away(c["r"], c["pos"], fps)
        out[n] = c
    return out


def upper(legs, top, lean=0.0):
    """Hips and legs of one recording, everything above of another one (same frame rate, same front)."""
    n = min(len(legs["r"]), len(top))
    r = legs["r"][:n].copy()
    for b, name in enumerate(M.BONES):
        if name != "Hips" and not any(x in name for x in ("Leg", "Foot", "Toes")):
            r[:, b] = top[:n, b]
    e = qmul(qinv(r[:, 0]), qmul(np.broadcast_to(quat(np.radians([lean, 0, 0])), (n, 4)), top[:n, 0]))      # the lower back takes up how differently the hips are held
    sp, ch = r[:, IX["Spine"]], r[:, IX["Chest"]]
    half = qmul(slerp(np.broadcast_to([0, 0, 0, 1.0], e.shape), e, np.full((n, 1), 0.5)), sp)
    r[:, IX["Chest"]] = qmul(qinv(half), qmul(e, qmul(sp, ch)))
    r[:, IX["Spine"]] = half
    return dict(legs, r=r, **{k: legs[k][:n] for k in ("pos", "ank", "con")}, loop=False)


# Marks 0-10 for every two seconds of every take, the mean of two independent reviews of the rendered takes. Whoever talks gets
# the parts that looked good; the parts that looked like a mistake are left out.
CASTING = json.loads((Path(__file__).parent / "casting.json").read_text())


def cast(name, c):
    import s14_people as P
    d, l = P.doubts(c), CASTING.get(name, [])
    if l:
        mark = [l[min(i // 4, len(l) - 1)] for i in range(len(d))]
        d = [int(round(min(max(0.6 * q + (8.6 - m) * 2.0, 0), 12))) for q, m in zip(d, mark)]
        c["away"] = sorted(list(c["away"]) + [[2.0 * i, 2.0 * i + 2.0] for i, m in enumerate(l) if m < 3.8])
    c["doubt"] = d


SWING, OUT, AHEAD, DROP = 44.0, 8.0, 16.0, 11.0      # degrees: forearm to each side, how far it leans out and to the front, how far the elbow hangs lower than in the recording


def greeting(base, up, down, beats=4, tempo=1.95, high=0.62, slow=1.0, sinks=1.0, stand=None):
    """Somebody waves hello. The stance and the time the arm takes to go up from the Rocketbox greeting, the wave from a person who
    greets in passing (CMU 141_16), slower, dying away. Measured there: the forearm swings by 40 degrees, the upper
    arm by 10 up and down, chest and pelvis by no more than 2, although he walks. Forearm and hand are 2 percent of the body:
    nothing that could rock the trunk. So the body leans against the raised arm once and then holds.
    up, down: seconds (first, last) in which the arm rises and sinks in the first recording, slow: these take so much longer."""
    import s13_cmu as S
    M.FPS = S.FPS = 120
    w = S.take("141_16")["r"]
    M.FPS = S.FPS = 30
    fps = base["fps"]
    # the time in which the arm is up grows to what the beats need
    keep = beats / tempo - 0.30
    n = len(base["r"])
    a = up[0] + (up[1] - up[0]) * slow
    end = a + keep + (down[1] - down[0]) * sinks
    T = np.arange(int((end + (n - 1) / fps - down[1]) * fps) + 1) / fps
    # eased, so that nothing changes its speed at once
    knots = np.array([0, up[0], a, a + keep, end, end + 99])
    src = np.array([0, up[0], up[1], down[0], down[1], down[1] + 99])
    x = np.interp(T, knots, src)
    x = np.convolve(np.pad(x, 6, mode="reflect", reflect_type="odd"), np.hanning(15)[1:-1] / np.hanning(15).sum(), "valid") * fps
    i = np.clip(x.astype(int), 0, n - 2)
    f = np.clip(x - i, 0, 1)[:, None]
    r = M.smooth_signs(base["r"])
    lerp = lambda q: q[i] + (q[i + 1] - q[i]) * f.reshape((-1,) + (1,) * (q.ndim - 1))
    o = dict(base, r=slerp(r[i], r[i + 1], f[:, None]), pos=lerp(base["pos"]), ank=lerp(base["ank"]), con=np.minimum(base["con"][i], base["con"][i + 1]))
    # mean of the waving arm and what moves about it: 120 frames per second, 5 beats per second in the recording
    s0, s1 = int(0.52 * 120), int(1.62 * 120)
    # nobody waves like a clock: quick at first, slower as it dies away, and no beat as long as the one before
    late = np.clip((T - a + 0.12) / keep, 0, 1)
    pace = tempo / 5.0 * (1.16 - 0.24 * late + 0.20 * np.sin(T * 4.3 + 0.6)) * (T > a - 0.12)
    t = np.cumsum(pace) / fps      # seconds in the recording
    env = np.clip((T - a + 0.12) / 0.28, 0, 1) * np.clip((a + keep + 0.16 - T) / 0.40, 0, 1)
    env = env * env * (3 - 2 * env) * (1.10 - 0.28 * np.clip((T - a) / keep, 0, 1) ** 1.2 + 0.12 * np.sin(T * 3.7))
    seg = w[s0:s1 + 1]
    z = np.clip(t * 120, 0, s1 - s0 - 1.001)
    p = lambda q, m: np.clip((q - m[0]) / (m[1] - m[0]), 0, 1)
    def there(first=0.0, last=0.0):
        q = p(T, (up[0] + 0.12 - first, a - first)) * (1 - p(T, (a + keep + last, a + keep + last + (end - a - keep) * 0.85)))
        return q * q * (3 - 2 * q)
    wt = there()
    import s14_people as P
    # the body of whoever greets stands: what the recorded one does with trunk and pelvis is only hinted at
    up_ = P.smooth(there(-0.05, 0.25)[:, None], 0.5, fps)[:, 0]
    for name, k in (("Hips", 0.92), ("Spine", 0.9), ("Chest", 0.9), ("UpperChest", 0.9), ("Neck", 0.7), ("Head", 0.6), ("LeftShoulder", 0.8), ("LeftUpperArm", 0.7), ("LeftLowerArm", 0.7), ("LeftHand", 0.7)):
        j = IX[name]
        o["r"][:, j] = slerp(o["r"][:, j], np.broadcast_to(o["r"][0, j], (len(T), 4)), np.full((len(T), 1), k))
    for q in ("pos", "ank", "con"):      # and the feet stay where they are
        o[q] = np.broadcast_to(o[q][0], o[q].shape).copy()
    for j, name in enumerate(M.BONES):
        if any(q in name for q in ("Leg", "Foot", "Toes")):
            o["r"][:, j] = o["r"][0, j]
    # the arm comes from hanging and goes back to hanging, not by way of the stretched arm of that recording
    back = np.clip((T - a) / keep, 0, 1)
    back = back * back * (3 - 2 * back)
    for name in ("RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand"):
        j = IX[name]
        o["r"][:, j] = slerp(np.broadcast_to(o["r"][0, j], (len(T), 4)), np.broadcast_to(o["r"][-1, j], (len(T), 4)), back[:, None])
    # how the forearm swings to the side in the recording, -1 to 1
    gw, _ = M.fk(seg, np.zeros((len(seg), 3)))
    fore = P.qrot(qmul(qinv(gw[:, IX["UpperChest"]]), gw[:, IX["RightLowerArm"]]), np.broadcast_to(M.E_(0, 1, 0), (len(seg), 3)))
    fore = np.degrees(np.arctan2(-fore[:, 0], fore[:, 1]))
    fore = fore - np.polyval(np.polyfit(np.arange(len(fore)), fore, 1), np.arange(len(fore)))
    fore = fore / np.quantile(np.abs(fore), 0.95)
    side = lambda late: np.interp(np.clip(np.interp(T - late, T, z), 0, s1 - s0 - 1.001), np.arange(len(fore)), fore) * np.interp(T - late, T, env)
    for name in ("RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand"):
        j = IX[name]
        q = M.smooth_signs(seg[:, j:j + 1])[:, 0]
        m = qmean(q)
        d = P.rv(qmul(np.broadcast_to(qinv(m), q.shape), q))
        d = d - d.mean(0)
        # the wrist is loose: the hand comes after the forearm
        y = np.clip(np.interp(T - 0.07, T, z), 0, s1 - s0 - 1.001) if name == "RightHand" else z
        c = y.astype(int)
        u = d[c] + (d[c + 1] - d[c]) * (y - c)[:, None]
        big = {"RightShoulder": 0.4, "RightUpperArm": 0.45, "RightLowerArm": 0.0, "RightHand": 0.0}[name]
        if name != "RightShoulder":      # the palm stays towards the other person: the arm swings, it does not twist
            u = u * np.array([1.0, 0.22, 1.0])
        arm = qmul(np.broadcast_to(m, (len(T), 4)), quat(u * big * env[:, None]))
        # the elbow bends before the upper arm is up, and is the last to open again
        go = there(0.16, -0.10) if name in ("RightLowerArm", "RightHand") else there(-0.04, -0.04)
        o["r"][:, j] = slerp(o["r"][:, j], arm, go[:, None] * (high if name == "RightShoulder" else 1.0))
    g, _ = M.fk(o["r"], o["pos"])
    j = IX["RightLowerArm"]
    front = qmul(g[:, IX["UpperChest"]], np.broadcast_to(qinv(M.GREST[IX["UpperChest"]]), (len(T), 4)))
    ax = P.qrot(front, np.broadcast_to(M.E_(0, 0, 1), (len(T), 3)))
    # and the elbow beside the body, not before it
    u = IX["RightUpperArm"]
    aside = qmul(quat(np.broadcast_to(M.E_(0, 1, 0), (len(T), 3)) * (np.radians(-10.0) * wt)[:, None]), g[:, u])
    aside = qmul(quat(ax * (np.radians(DROP) * wt)[:, None]), aside)      # below the shoulder: held up for somebody, not stretched out
    o["r"][:, u] = qmul(qinv(g[:, IX["RightShoulder"]]), aside)
    # the forearm stands nearly upright over the elbow, not in front of the face, and swings about it
    lean = np.radians(OUT + SWING * side(0.0))
    to = unit(np.stack([-np.tan(lean), 1 + 0 * T, np.tan(np.radians(AHEAD)) + 0 * T], 1))
    e = P.arc(P.qrot(g[:, j], np.broadcast_to(M.E_(0, 1, 0), (len(T), 3))), P.qrot(front, to))
    o["r"][:, j] = qmul(qinv(aside), qmul(slerp(np.broadcast_to([0, 0, 0, 1.0], e.shape), e, there(0.0, -0.12)[:, None]), g[:, j]))
    j = IX["RightHand"]      # and the palm looks at the other person, not at the ground
    o["r"][:, j] = qmul(o["r"][:, j], quat(np.stack([np.radians(-6.0) * wt, 0 * wt, 0 * wt], 1)))
    # the wrist is loose: the hand comes a moment after the forearm and goes further
    g, _ = M.fk(o["r"], o["pos"])
    o["r"][:, j] = qmul(qinv(g[:, IX["RightLowerArm"]]), qmul(quat(ax * np.radians(SWING * (1.22 * side(0.055) - side(0.0)))[:, None]), g[:, j]))
    beat = np.sin(t * 5.0 * 2 * np.pi - 0.9) * env
    # the raised arm is 5 percent of the body a forearm further out: the pelvis goes a centimetre the other way, once, and the
    # trunk leans against it by a degree or two; the head tilts to the person greeted
    slow_ = P.smooth(wt[:, None], 0.35, fps)[:, 0]
    o["shift"] = np.stack([0.012 * up_, 0 * up_, 0.004 * up_], 1)
    for name, v in (("Hips", (0, 0, -0.5 * up_)), ("Spine", (0, 0.8 * up_, 0.9 * up_)), ("Chest", (0, 1.6 * up_, 0.9 * up_)),
                    ("Neck", (1.5 * slow_, 0, -1.2 * slow_)), ("Head", (3.5 * slow_, -1.0 * slow_, -2.4 * slow_)), ("LeftLowerArm", (2.0 * slow_, 0, 0))):
        j = IX[name]
        e = np.radians(np.stack([np.broadcast_to(q, (len(T),)) for q in v], 1))
        o["r"][:, j] = qmul(o["r"][:, j], quat(e))
    flat = P.open_hands(o["r"])
    for name in M.BONES:
        if name.startswith("Right") and any(q in name for q in ("Thumb", "Index", "Middle", "Ring", "Little")):
            j = IX[name]
            o["r"][:, j] = slerp(o["r"][:, j], flat[:, j], np.clip(there(0.0, -0.10), 0, 1)[:, None])
    # the open hand is no board: every finger bent a little more than the one before, and they come after the hand
    for q, (f, x, y, sp) in enumerate((("Index", 6, 9, 5), ("Middle", 9, 13, 1), ("Ring", 13, 18, -3), ("Little", 15, 21, -8))):
        lag = np.interp(T - 0.10 - 0.02 * q, T, beat)
        for part, v in (("Proximal", x + 4.0 * lag), ("Intermediate", y + 4.0 * lag)):
            v = np.radians(v * np.clip(there(0.0, -0.10), 0, 1))
            z = np.radians(-sp * 0.3 * there(0.0, -0.10)) if part == "Proximal" else 0 * v
            o["r"][:, IX["Right" + f + part]] = qmul(o["r"][:, IX["Right" + f + part]], quat(np.stack([v, 0 * v, z], 1)))
    # on the way down the hand has gone limp: it hangs back behind the forearm and swings out below
    x = np.clip((T - a - keep + 0.05) / ((end - a - keep) * 1.15), 0, 1)
    drop = P.smooth((np.sin(np.pi * x ** 0.8) ** 1.5)[:, None], 0.12, fps)[:, 0]
    for b, e in (("RightLowerArm", 10.0), ("RightHand", 20.0), ("RightIndexProximal", 9.0), ("RightMiddleProximal", 12.0), ("RightRingProximal", 15.0), ("RightLittleProximal", 17.0), ("RightIndexIntermediate", 8.0), ("RightMiddleIntermediate", 11.0), ("RightRingIntermediate", 13.0), ("RightLittleIntermediate", 14.0)):
        v = np.radians(e * 1.25 * drop)
        o["r"][:, IX[b]] = qmul(o["r"][:, IX[b]], quat(np.stack([v, 0 * v, 0 * v], 1)))
    v = np.radians(-42.0 * drop)      # and it turns its edge down while it falls, nobody lowers a tray
    j = IX["RightLowerArm"]
    o["r"][:, j] = qmul(o["r"][:, j], quat(np.stack([0 * v, v, 0 * v], 1)))
    if stand is not None:
        o["tall"] = (stand, P.smooth(there(-0.05, 0.25)[:, None], 0.7, fps)[:, 0])
    return dict(o, r=M.smooth_signs(o["r"]), src="CMU 141_16, " + base["src"], lic="CMU, MIT", tag="talk")


def pack():
    out = {}
    better = set(pickle.load(open(WORK + "/lib_o3de.pkl", "rb")))
    turns = {}
    for p in ["base", "run", "o3de"] + ["%s%d" % (a, k) for a in ("walk", "rocket", "beat") for k in range(4)]:
        new = pickle.load(open(WORK + "/lib_%s.pkl" % p, "rb"))
        out.update({k: c for k, c in new.items() if p == "o3de" or k not in better})
        turns.update({k: c for k, c in new.items() if p != "o3de" and k.startswith(("turn_left_90", "turn_right_90"))})
    import s14_people as P
    # a quarter turn: these people did it without a mark on the floor and each in another way; one actor turned to both sides alike
    for k, k2 in (("turn_left_90_m", "turn_left_90_w"), ("turn_left_90_w", "turn_left_90_m"), ("turn_right_90_m", "turn_right_90_m"), ("turn_right_90_w", "turn_right_90_w")):
        out[k + "2"] = out[k]
        out[k] = turns[k2]
    for k, c in out.items():
        if c["src"].startswith("Schreiber"):
            c["r"] = P.easy_arms(c["r"])
            c["r"] = P.straight_feet(c, 0.3)
            c.update(P.chest_against(c))
            c["r"] = P.even_swing(c, 2.0, 0.8)
            c["r"] = P.near_body(c)
            c.update(P.loose_arms(c, k))
        elif c["src"].startswith("CMU") and c["tag"] == "run" and c["loop"] and np.linalg.norm(c["vel"]) > 2.0:
            c.update(P.one_back(dict(c, r=P.drive_arms(c["r"])), k))
            c["r"] = P.trailing(dict(c, r=P.straight_feet(c, 0.6)), 0.03, 7.0)
        elif c["src"].startswith("CMU") and c["tag"] == "run":
            c.update(P.one_back(c, k))
        elif c["src"].startswith("Rocketbox") and c["tag"] == "talk" and not k.startswith("phone"):
            c["r"] = P.soft_hands(P.settle(P.soft_wrists(c["r"]), c.get("fps", 30)), c.get("fps", 30))
            if not k.startswith(("clap", "wave")):
                c["r"] = P.firm_wrists(P.free_elbows(c["r"], c["pos"], c.get("fps", 30)), c["pos"], c.get("fps", 30))
                c["r"] = P.straight_wrists(c["r"], c["pos"], c.get("fps", 30))
                if k not in ODD and "angry" not in k:      # (their odd places are marked in the time of the recording)
                    c.update(P.no_haste(c))
        elif c["src"].startswith("BEAT"):
            c["r"] = P.soft_hands(P.firm_wrists(P.settle(c["r"], c.get("fps", 30)), c["pos"], c.get("fps", 30)), c.get("fps", 30))
            c["r"] = P.straight_wrists(c["r"], c["pos"], c.get("fps", 30))
            c.update(P.no_haste(c))
            c["high"], c["frozen"], c["away"] = (f(c["r"], c["pos"], c["fps"]) for f in (P.heights, P.frozen, P.away))
            print("  %s frozen %d s away %d s" % (k, sum(b - a for a, b in c["frozen"]), sum(b - a for a, b in c["away"])), c["away"])
        elif not c["src"].startswith("Quaternius") and not c.get("loop"):
            c["r"] = P.settle(c["r"], c.get("fps", 30))
    import s14_people as P
    for k, c in out.items():
        rocket_ = c["src"].startswith("Rocketbox")
        if rocket_ and c.get("tag") in ("idle", "talk") or k.startswith("turn_") and "walk" not in k:
            out[k] = P.toes_in(out[k])
        if rocket_ and c.get("tag") in ("idle", "sit") and not c["loop"] and not k.startswith(("sit_down", "stand_up", "roll_head", "stretch")):
            out[k] = P.follow_look(out[k])
        if k.startswith("sit_down"):
            out[k] = P.onto_the_seat(out[k])
    hangs = {}
    for s in "mw":
        hangs[s] = out["stand_" + s]["r"].mean(0)
        hangs[s] /= np.linalg.norm(hangs[s], axis=1, keepdims=True)
    for n, off, land in (("start_walk_m", 0.78, 1.18), ("start_walk_w", 1.27, 1.68)):
        out[n] = P.steady_trunk(P.first_step(out[n], off, land))
    for n in ("start_walk_m", "start_walk_w", "stop_walk_m"):
        out[n]["r"] = P.soft_elbows(out[n]["r"], out[n]["pos"], 16.0)
        out[n]["r"] = P.trailing(out[n])
    for s in "mw":
        out["touch_hair_" + s] = P.fall_free(P.opens(P.comb(P.no_haste(P.elbow_leads(out["touch_hair_" + s]), 1.15, 1.15))))
    for k, c in out.items():
        if c.get("tag") == "sit" or k.startswith(("sit_down", "stand_up")):
            out[k] = P.eyes_up(c, 22.0 if "down" in k else 18.0 if k.startswith("stand") else 12.0)
        elif c["src"].startswith("BEAT"):
            still = hangs[k.rstrip("0123456789")[-1]]
            c = out[k] = P.earns(P.other_hand(P.opens(P.falls_in(P.unfold(P.uneven(P.tires(c, still), still)))), still), still, k)
            c["high"], c["frozen"], c["away"] = (f(c["r"], c["pos"], c["fps"]) for f in (P.heights, P.frozen, P.away))
            c["strokes"] = P.strokes(c["r"], c["pos"], c["fps"])
            c["away"] = c["away"] + P.rocks(c) + P.aimless(c)
            up = np.maximum(*(P._raised(c["r"], c["pos"], S)[0] for S in ("Left", "Right")))      # and wherever the hands are down
            more = [q for q in P.begins(c["r"], c["pos"], c["fps"]) if min(abs(q[0] - w[0]) for w in c["said"]) > 1.2 and up[int(q[0] * c["fps"])] < 0.12]
            c["said"] = sorted(c["said"] + more)
            cast(k, c)
            out[k] = P.nods(P.finger_life(P.living_holds(P.sympathy(P.lands(P.hang_down(P.no_loiter(P.ready(c, still), still, k), still))))))
            print("  %s rocks" % k, P.rocks(c), "aimless", P.aimless(c))
        elif c.get("tag") == "idle" and any(q[0].startswith("hip") for q in P.held(c) or []):
            out[k] = P.low_shoulders(P.apart(c, "Left" if "2" in k else "Right", 0.52), hangs["m" if k.rstrip("0123456789").endswith("_m") else "w"])
            print("  %s hips" % k, P.held(out[k]))
    c = out["talk_excited_m"]      # a fist in the air while the other arm already rests
    c["r"] = P.let_go(c["r"], c["pos"], c["fps"], "Right", 7.75, 9.35, hangs["m"])
    for k, c in out.items():
        if k.startswith("turn_") and "walk" not in k:
            still = hangs["m" if "_m" in k else "w"]
            if k == "turn_right_90_m":      # he hurries: nobody waits for him
                c = P.slower(c, np.full(len(c["r"]), 1.28))
            out[k] = P.near_arms(P.chest_first(c), still, (0.40, 0.62) if "left" in k else (0.55, 0.36))
    c = out["stop_walk_m"]      # whoever stops takes more time for the last step
    a, b, _ = P.last_step(c)
    need = np.ones(len(c["r"]))
    need[max(a - 2, 0):b + 2] = 1.32
    c = out["stop_walk_m"] = P.slower(c, P.smooth(need[:, None], 0.25, c.get("fps", 30))[:, 0])
    out["stop_walk_m"] = P.comes_to_rest(out["stop_walk_m"], hangs["m"])
    for s in "mw":
        out["sit_down_" + s] = P.limp(out["sit_down_" + s], hangs[s], 0.15, 0.6)      # soft fingers on the way to the thighs
        out["stand_up_" + s] = P.let_fall(P.limp(out["stand_up_" + s], hangs[s]), hangs[s])
    for n in ("talk", "talk2", "talk3", "talk4", "talk5", "talk_relaxed", "talk_excited", "moderate"):      # good for talking to any words
        for s in "mw":
            c = out["%s_%s" % (n, s)] = P.condense(out["%s_%s" % (n, s)], ODD.get("%s_%s" % (n, s), ()), name="%s_%s" % (n, s))
            if n == "talk_relaxed" and s == "m":      # the hand stays folded at the shoulder while the other one speaks
                c["r"] = P.let_go(c["r"], c["pos"], c["fps"], "Left", 5.95, 8.3, hangs["m"], 0.9, 0.7)
            c.update(P.earns(P.other_hand(P.opens(P.falls_in(P.unfold(P.uneven(P.tires(c, hangs[s]), hangs[s])))), hangs[s]), hangs[s], n + "_" + s))
            c["strokes"], c["said"], c["high"], c["frozen"], c["away"] = P.strokes(c["r"], c["pos"], c["fps"]), P.begins(c["r"], c["pos"], c["fps"]), P.heights(c["r"], c["pos"], c["fps"]), P.frozen(c["r"], c["pos"], c["fps"]), P.away(c["r"], c["pos"], c["fps"], c.pop("odd")) + P.aimless(c)
            cast("%s_%s" % (n, s), c)
            c.update(P.nods(P.finger_life(P.living_holds(P.sympathy(P.lands(P.hang_down(P.no_loiter(P.ready(c, hangs[s]), hangs[s], n + "_" + s), hangs[s]))))), 0.6))
            print("  %s_%s %.1f s strokes %d begins %s frozen %s away %s" % (n, s, len(c["r"]) / c["fps"], len(c["strokes"]), [q[0] for q in c["said"]], c["frozen"], c["away"]))
    for n, d in PLAIN.items():
        out[n]["plain"] = 0.0 if n in CASTING else d
    for k in CASTING:      # short acted loops: in the independent reviews of finished scenes they came out as schematic
        if out[k]["src"].startswith("Rocketbox"):
            out[k]["plain"] = 1.1
    gaits = {}
    for who, n, sex, age in WALKERS:
        l = sorted((k for k in out if k == "walk_" + n or k.startswith("walk_" + n + "_")), key=lambda k: np.linalg.norm(out[k]["vel"]))
        gaits[n] = dict(walk=l, run=["jog_m", "run_m", "run_fast_m", "sprint"] if n[1] in "1357" else ["jog_m2", "run_m2", "run_fast_m", "sprint"], sex=sex, age=age)
    M.FPS = 30
    for s in "mw":      # nobody was recorded talking on a chair: the legs of someone sitting, the rest of someone talking
        sit, say = out["sit_" + s], out["speech_%s1" % s]
        a = int(say["said"][0][0] * 30)
        n = min(len(sit["r"]) - 1, 22 * 30)
        out["sit_talk_" + s] = dict(upper({**sit, **{k: sit[k][:n] for k in ("r", "pos", "ank", "con")}}, say["r"][a:a + n]), src="%s, %s" % (sit["src"], say["src"]), lic="MIT, Apache-2.0", tag="talk")
    for s, up, down, slow in (("m", (0.15, 0.8), (1.6, 2.4), 1.55), ("w", (0.6, 1.3), (2.0, 2.9), 1.35)):
        out["wave_high_" + s] = out["wave_" + s]
        out["wave_" + s] = greeting(out["wave_" + s], up, down, slow=slow, sinks=1.12, stand=out["stand_" + s])
    for s in "mw":
        out["cheer_" + s] = out.pop("wave2_" + s)
    out["sit_down2_w"], out["sit_down_w"] = out["sit_down_w"], dict(out["sit_down_m"])
    c = out["stand_up_w"]      # she uncrosses the ankles first: starts when both feet are on the ground
    a = int(0.78 * c.get("fps", 30))
    out["stand_up_w"] = dict(c, **{q: c[q][a:] for q in ("r", "pos", "ank", "con")})
    for k, c in out.items():
        if c["src"].split()[0] not in ("Quaternius",):
            c = out[k] = P.own_legs(c, c.get("fps", 30))
        if k.startswith("turn_") and "walk" not in k:
            c = out[k] = P.over_the_leg(P.feet_hold(c), 0.6)
        if k.startswith(("stop_walk", "start_walk")):
            c = out[k] = P.even_pace(c)
        if k == "stop_walk_m":
            c = out[k] = P.low_close(c)
        if "tall" in c:
            c = out[k] = P.stand_tall(c, *c.pop("tall"))
        if "shift" in c:
            c["pos"] = c["pos"] + c.pop("shift")
        elif c.get("tag") == "talk" and c["src"].startswith(("Rocketbox", "BEAT")) and not k.startswith(("sit", "phone")):
            out[k] = P.less_rocking(P.weight_moves(c))
        if c.get("tag") == "run" and c["loop"] and np.linalg.norm(c["vel"]) > 2.0:
            out[k]["pos"] = P.even(out[k])
        if c["loop"] and len(c.get("strides", ())) > 1:
            out[k] = P.same_ground(out[k])
        if c.get("tag") in ("idle", "talk") and c["src"].startswith(("Rocketbox", "BEAT", "CMU 141_16")) and not k.startswith("sit"):
            out[k] = P.soles_down(out[k], k)
            out[k] = P.carry(P.stand_firm(out[k]), c)
            if c["tag"] == "idle":
                out[k] = P.within_reach(P.slow_shift(out[k]))
        if c.get("tag") in ("idle", "talk", "sit") and not k.startswith("clap"):
            h = P.held(out[k])
            if h:
                out[k]["held"] = h
                print("  %s held" % k, h)
    for k, c in out.items():
        if c.get("tag") == "talk" and len(c.get("said", ())) and "doubt" in c:
            c["again"] = P.again(c)
            print("  %s again %.0f %%" % (k, 100 * np.mean(np.array(c["again"]) > 0)))
    for k, c in out.items():
        if c.get("tag") in ("idle", "talk") and c["src"].startswith(("Rocketbox", "BEAT", "CMU 141_16")) and not k.startswith("sit"):
            c = P.balance(c, k)
            if c["tag"] == "talk":      # what still rocks now that everybody stands on one leg or the other
                c = P.less_rocking(c)
                c = P.no_lurch(dict(c, r=M.smooth_signs(P.legs_to(c["r"], c["pos"], c["ank"]))), k)
            c = P.lift_feet(c, k)
        elif c.get("tag") == "run" and c["loop"] and np.linalg.norm(c["vel"]) > 2.0:
            c = P.long_push(c, k)
        elif k.startswith("turn_") and "walk" not in k:
            c = P.ends_in_balance(P.narrow_turn(c, k), k)
        elif k.startswith(("start_walk", "sit_down")):
            c = P.ends_in_balance(c, k, last=False)
            if k in ("start_walk_m", "start_walk_w"):
                c = P.no_lunge(c, k)
        elif k.startswith(("stop_", "stand_up")):
            c = P.ends_in_balance(c, k, first=False)
        out[k] = P.human_joints(c, k)
    P.own_shoulders(out)
    order = ["stand", "breathe", "look", "wait", "listen", "speech", "talk", "walk_m", "walk_w", "jog", "run", "sprint", "sit"]
    M.pack(dict(sorted(out.items(), key=lambda q: (next((i for i, o in enumerate(order) if q[0].startswith(o)), 99), q[0][-1] != "m" and q[0].rfind("_w") > 0, q[0]))), gaits, {a: b for a, b in ALIAS.items() if b in out and a not in out})


KIND = {"idle": "stehen", "talk": "reden", "sit": "sitzen", "walk": "gehen", "gait": "Gangarten nach Mensch und Tempo", "run": "laufen", "grasp": "greifen", "ground": "am Boden", "fight": "kämpfen", "fall": "getroffen, fallen", "other": "sonstiges"}


def write_list():
    """docs/bewegungen.md, from the finished file"""
    import json
    import struct
    b = open(M.OUT + "/motion.mwd", "rb").read()
    head = json.loads(b[8:8 + struct.unpack("<I", b[4:8])[0]])
    clips = head["clips"]
    who = {}
    for c in clips.values():
        k = (c["source"].split()[0], c["licence"])
        who[k] = who.get(k, 0) + 1
    o = ["# Bewegungen", "", "Diese Liste schreibt `pipeline/s15_library.py pack` aus `app/data/motion.mwd`: %d Clips, zusammen %d Minuten." % (len(clips), sum(c["frames"] / c.get("fps", head["fps"]) for c in clips.values()) / 60),
         "Was bei welcher Quelle zu nennen ist, steht in [SOURCES.md](../SOURCES.md).", "",
         "`@walk`, `@talk`, `@stand` und `@sit` sind keine Clips, sondern eine Wahl: Der Mensch geht, redet, steht oder sitzt auf die eigene Art.",
         "Bei `@stand` bleiben Fußstellung, tragendes Bein und Haltung einer Person in jeder Szene gleich. Manche falten dabei die Hände oder stützen eine auf die Hüfte.",
         "`_m` und `_w` am Ende heißen: von einem Mann oder einer Frau aufgenommen. Beides passt auf jeden Körper.", "", "| Quelle | Lizenz | Clips |", "|---|---|---|"]
    o += ["| %s | %s | %d |" % (k[0], k[1], n) for k, n in sorted(who.items(), key=lambda q: -q[1])]
    for t, name in KIND.items():
        l = sorted((n, c) for n, c in clips.items() if c["tag"] == t)
        if l:
            o += ["", "## " + name[0].upper() + name[1:], "", "| Name | Dauer | Schleife | Quelle | Lizenz |", "|---|---|---|---|---|"]
            o += ["| `%s` | %s s | %s | %s | %s |" % (n, ("%.1f" % (c["frames"] / c.get("fps", head["fps"]))).replace(".", ","), "ja" if c["loop"] else "", c["source"], c["licence"]) for n, c in l]
    if head.get("alias"):
        o += ["", "## Frühere Namen", "", "Alte Szenen laufen weiter:", "", "| Alt | Jetzt |", "|---|---|"] + ["| `%s` | `%s` |" % q for q in sorted(head["alias"].items())]
    open(M.OUT + "/../../docs/bewegungen.md", "w", encoding="utf8", newline="\n").write("\n".join(o) + "\n")


if __name__ == "__main__":
    p = sys.argv[1]
    if p == "pack":
        pack()
        write_list()
    elif p == "list":
        write_list()
    else:
        d = {"base": base, "run": runs, "o3de": o3de}.get(p) or (lambda: {"walk": walks, "rocket": rocket, "beat": beat}[p[:-1]](int(p[-1])))
        o = d()
        pickle.dump(o, open(WORK + "/lib_%s.pkl" % p, "wb"))
        print(p, len(o), "clips")
