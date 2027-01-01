"""Step 18: recordings of real people that came in later, chosen by eye like the motions of Kimodo (docs/recherche/04_bewegung.md):
pieces of the CMU database and walks and runs of Microsoft Rocketbox. They lie behind the other recordings in app/data/motion.mwd and before those of Kimodo.

python s18_later.py                 puts them into app/data/motion.mwd (s17_kimodo.py keep and s15_library.py pack do it, too)
"""
from common import *
import s09_motion as M
import s13_cmu as S13
import s14_people as P
import s17_kimodo as K
from s15_library import NEUTRAL

# name: recording in $MW_CACHE/roh/cmu, from, to (seconds), on the ground or not, tag
PIECES = {"ladder": ("14_33", 0.6, 11.0, False, "other"), "ladder2": ("14_35", 0.5, 11.8, False, "other"), "avoid": ("76_03", 1.0, 5.6, True, "fight")}
# name: animation in $MW_CACHE/roh/rocketbox, tag
GAITS = {"run_hurt_m": ("m_run_injured", "run"), "run_hurt_w": ("f_run_injured", "run"), "walk_hurt_w": ("f_walk_injured", "walk"), "walk_bruised_m": ("m_walk_bruised", "walk"),
         "sprint2": ("m_run_fast_01", "run")}
NAMES = {*PIECES, *GAITS}
# The shoulders of these walks and runs (see SHOULDERS in s14_people.py), measured once in seven of them
SHOULDERS = {"Rocketbox": np.array([[-2.0, 33.2, -10.0], [-0.8, 11.4, 12.3]])}


def piece(rec, a, b, ground, tag):
    """Part of a recording. Not on the ground: the steps of a ladder are where they were, only the first sole is ours."""
    fps = M.FPS = S13.FPS = 60
    r, pos, _ = S13.convert(rec)
    s = slice(int(a * fps), int(b * fps) + 1)
    if ground:
        r = S13.flat_feet(r[s], pos[s])
        r, pos = M.straighten(r, pos[s], "look")
        r, pos, ank, con = S13.plant(r, pos)
    else:
        r, pos = M.straighten(r[s], pos[s], "look")
        pos, ank, con = M.feet(r, pos - pos[0] * [1, 0, 1], ground=False)
    c = dict(r=r, pos=pos, ank=ank, con=con, vel=np.zeros(3), loop=False, fps=fps, src="CMU " + rec, lic="CMU", tag=tag)
    if not ground:
        c = P.human_joints(c)
    c["r"] = P.settle(c["r"], fps)
    return c


def gait(n, tag):
    """A walk or run as a loop. Most of them are one round already, which then is laid behind itself so that every step has one before and after."""
    o, mid, _, fps = P.rocketbox(n)
    fps = M.FPS = S13.FPS = int(round(fps))
    r, pos = P.body(o, mid, P.quiet(*[P.rocketbox(k)[0] for k in NEUTRAL[n[0]]]))
    r, pos = M.straighten(P.hands_at_rest(r), pos)
    round_ = np.degrees(2 * np.arccos(np.abs((r[0] * r[-1]).sum(-1)).clip(0, 1))).max() < 12
    if round_:
        d = (pos[-1] - pos[0]) * [1, 0, 1]
        r = M.smooth_signs(np.concatenate([r[:-1]] * 3 + [r[:1]]))
        pos = np.concatenate([pos[:-1] + d * i for i in range(3)] + [pos[:1] + d * 3])
    r = S13.flat_feet(r, pos)
    s = K.strides(r, pos, 1 if round_ else 4)
    r, pos, vel = M.close_cut(r, pos, s[0], s[-1])
    r, pos, ank, con = S13.plant(r, pos, vel, True)
    c = dict(r=r, pos=pos, ank=ank, con=con, vel=vel, loop=True, fps=fps, src="Rocketbox " + n, lic="MIT", tag=tag, strides=[int(k - s[0]) for k in s])
    return P.human_joints(P.own_legs(c, fps))


def make():
    return {**{n: piece(*v) for n, v in PIECES.items()}, **P.own_shoulders({n: gait(*v) for n, v in GAITS.items()}, SHOULDERS)}


if __name__ == "__main__":
    K.keep()
    import s15_library
    s15_library.write_list()
