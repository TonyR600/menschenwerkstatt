"""Step 1: read the raw OBJ files once and keep them as npz."""
from common import *
import glob
import concurrent.futures as cf


def main():
    v, vt, f, ft, g, m = read_obj(ICT + "/generic_neutral_mesh.obj")
    names = sorted(os.path.basename(p)[:-4] for p in glob.glob(ICT + "/*.obj"))
    names.remove("generic_neutral_mesh")
    with cf.ProcessPoolExecutor(6) as ex:
        data = list(ex.map(load, names))
    ids = [i for i, n in enumerate(names) if n.startswith("identity")]
    exp = [i for i, n in enumerate(names) if not n.startswith("identity")]
    np.savez(WORK + "/ict.npz", v=v, vt=vt, f=np.array(pad(f)), ft=np.array(pad(ft)), mat=m, group=g,
             identity=np.array([data[i] - v for i in ids], np.float32),
             expr=np.array([data[i] - v for i in exp], np.float32), expr_names=[names[i] for i in exp])
    print("ICT", v.shape, vt.shape, len(f), "bounds", v.min(0), v.max(0), len(ids), [names[i] for i in exp])
    print("materials", np.unique(m, return_counts=True))
    v, vt, f, ft, g, m = read_obj(MH + "/3dobjs/base.obj")
    np.savez(WORK + "/mh.npz", v=v, vt=vt, f=np.array(pad(f)), ft=np.array(pad(ft)), group=g)
    print("MH", v.shape, vt.shape, len(f), v.min(0), v.max(0), np.unique(g).tolist()[:60])


def pad(f):
    return [p + [-1] * (4 - len(p)) for p in f]


def load(n):
    return read_obj(ICT + "/" + n + ".obj", False)


if __name__ == "__main__":
    main()
