"""Lays side by side what each game believed at the same moment: python net_compare.py <folder>. The host (or the server's first client) is right."""
import glob, json, math, os, sys

folder = sys.argv[1]
labels = {}
for f in sorted(glob.glob(os.path.join(folder, "*_*.json"))):
    label, who = os.path.basename(f)[:-5].rsplit("_", 1)
    labels.setdefault(label, {})[who] = json.load(open(f, encoding="utf8"))
bad = 0
for label, all_ in sorted(labels.items(), key=lambda x: min(s["at"] for s in x[1].values())):
    right = "host" if "host" in all_ else sorted(all_)[0]
    a = all_[right]
    wrong = []
    far = 0.0
    for who, b in all_.items():
        if who == right:
            continue
        def differ(what, x, y):
            if x != y:
                wrong.append(f"{who}: {what}: {right} {x} / here {y}")
        for x, y in zip(a["fighters"], b["fighters"]):
            n = f"fighter {x['id']}"
            for k in ["team", "power", "out", "used", "place", "knockouts", "holds", "outfit", "flight", "model", "seen", "under", "camel", "thorns", "beard", "looks"]:
                if x["out"] and k in ("seen", "holds", "outfit", "flight", "model"):
                    continue
                differ(f"{n} {k}", x.get(k), y.get(k))
            if not x["out"] and not a["over"][0]:  # at the end every game lines up the winners for its own camera
                d = math.dist(x["pos"], y["pos"])
                far = max(far, d)
                if d > 0.35 + x["fast"] * (b["behind"] + 0.06):  # the others are seen a moment later
                    wrong.append(f"{who}: {n} is {d:.2f} m away: {x['pos']} / {y['pos']}")
                if abs(x["health"] - y["health"]) > 1.0:
                    differ(f"{n} health", x["health"], y["health"])
        for k in b["bags"]:
            if k in a["bags"]:
                differ(f"bag of {k}", a["bags"][k], b["bags"][k])
        A = {g[0]: g for g in a["lying"]}
        B = {g[0]: g for g in b["lying"]}
        for nr in sorted(set(A) | set(B)):
            if nr not in A or nr not in B:
                differ(f"thing {nr}", A.get(nr), B.get(nr))
            elif A[nr][1:3] != B[nr][1:3] or math.dist(A[nr][4], B[nr][4]) > 0.3 or abs(A[nr][3] - B[nr][3]) > 1:
                differ(f"thing {nr}", A[nr], B[nr])
        for i, (x, y) in enumerate(zip(a["spots"], b["spots"])):
            differ(f"chest {i}", x, y)
        A = {g[0]: g for g in a["breaks"]}
        B = {g[0]: g for g in b["breaks"]}
        for i in sorted(set(A) | set(B)):
            differ(f"broken {i}", A.get(i), B.get(i))
        for i, name in enumerate(["step", "moving", "left", "radius", "x", "y"]):
            x, y = a["storm"][i], b["storm"][i]
            if x != y and not (isinstance(x, float) and abs(x - y) <= 1.5):
                differ(f"storm {name}", x, y)
        differ("powers left behind", a["powers"], b["powers"])
        differ("the end", a["over"], b["over"])
    print(f"SAME {label}: {len(all_)} games, " if not wrong else f"DIFFERENT {label}: {len(all_)} games, {len(wrong)} differences, ", end="")
    print(f"people at most {far:.2f} m apart, {len(a['lying'])} things on the floor, {len(a['breaks'])} broken, late {[round(s['behind'], 2) for s in all_.values()]}")
    for w in wrong[:25]:
        print("   ", w)
    bad += len(wrong)
print("COMPARED", len(labels), "moments,", bad, "differences")
