import hashlib
import json
from pathlib import Path
import runpy
import statistics
import unittest

ROOT = Path(__file__).resolve().parents[2]
HERE = ROOT / "benchmarks/attribution"
blocks = runpy.run_path(str(HERE/"blocks.py"))


class Counters(unittest.TestCase):
    def test_branches_and_scratch(self):
        instrument = blocks["instrument"]
        asm = "Lfn7:\nmov x0, x9\nb.eq LX\nbne LY\nbl f\nret\nLX:\nLY:\nret\n"
        output, plan = instrument(asm, {"7":"f"})
        self.assertEqual([len(ops) for _, ops in plan], [2,1,1,1,1])
        self.assertEqual(output.count("adrp x16, hits"), 5)
        result = blocks["summarize"](plan, [10,7,1,1,9])
        self.assertEqual(result["functions"]["f"]["instructions"], 38)
        self.assertEqual(result["calls"]["f"], 1)
        with self.assertRaises(ValueError):
            blocks["summarize"](plan, [1])
        for reg in ("w16","x16","w17","x17"):
            with self.assertRaises(ValueError):
                instrument("mov x2, "+reg+"\n", {})

    def test_placement_uses_dispersion_only(self):
        api=runpy.run_path(str(HERE/"placement.py"))
        rows=[]
        for i,cpu,lane in api["order"](8):
            count=5000*api["CASES"][lane]
            # The slowest CPU is stable. Other CPUs complete the reference
            # faster but differ by a factor of two within each pair.
            times=(100,100) if cpu==4 else (1,2)
            if not i:
                times=(10000,1)
            rows.append(dict(block=i,cpu=cpu,lane=lane,
                             pair=[dict(ns=t,work=count,peak_kib=840) for t in times]))
        self.assertEqual(len(rows),104)
        result=api["score"](8,rows)
        self.assertEqual(result["chosen"],4)
        self.assertEqual(result["dispersion"],{"0":[2,2],"1":[2,2],"4":[1,1],"7":[2,2]})
        for invalid in [rows[:-1],rows[::-1],rows+[rows[-1]]]:
            with self.assertRaises(ValueError):
                api["score"](8,invalid)
        rows[0]["pair"][0]["work"]-=1
        with self.assertRaises(ValueError):
            api["score"](8,rows)

    def test_measured_work(self):
        from itertools import permutations
        import random
        data = json.loads((ROOT/"verification/solo5-speed/prover.json").read_bytes())
        for path in (HERE/"blocks.py", HERE/"timed.c", HERE/"linux.sh", HERE/"prover.py"):
            raw = path.read_bytes()
            if path.name == "prover.py":
                # The baseline predates region selection. Require the single
                # explicit opt-out and authenticate every other byte at 8af510b.
                current = b'FENRIR_NATIVE_BACKEND="shen", FENRIR_REGION="ordinary")'
                self.assertEqual(raw.count(current), 1)
                raw = raw.replace(current, b'FENRIR_NATIVE_BACKEND="shen")')
            self.assertEqual(data["sources"][str(path.relative_to(ROOT))], hashlib.sha256(raw).hexdigest())
        modes = ("rc","gc","c")
        for lane, cases in (("search",10), ("check",6)):
            info = data["builds"][lane]
            for mode in modes:
                counts = info["counts"][mode]
                self.assertEqual(sum(counts["opcodes"].values()), counts["instructions"])
                self.assertEqual(sum(row["instructions"] for row in counts["functions"].values()), counts["instructions"])
            for target in ("mac","linux","spt"):
                row = data["measurements"][lane+"/"+target]
                observations = row["observations"]
                self.assertEqual(len(observations), 42)
                self.assertEqual(len(row["wall_ns"]), 42 if target == "mac" else 0)
                pairs = []
                for i, order in enumerate([modes,modes,*list(permutations(modes))*2]):
                    group = observations[3*i:3*i+3]
                    self.assertEqual(tuple(r["name"] for r in group),order)
                    for r in group:
                        self.assertEqual(r["rounds"],5000 if i else int(lane=="search"))
                        self.assertEqual(r["result"],cases*(r["rounds"] or 3))
                        self.assertGreater(r["ns"],0)
                    if i >= 2:
                        pairs.append({r["name"]:r["ns"] for r in group})
                for mode in modes:
                    self.assertEqual(row["median_ns"][mode],statistics.median(p[mode] for p in pairs))
                    if mode != "c":
                        vals = [p[mode]/p["c"] for p in pairs]
                        rng = random.Random(1147)
                        boot = sorted(statistics.median(rng.choices(vals,k=12)) for _ in range(10000))
                        self.assertEqual(row["ratios"][mode],[statistics.median(vals),boot[249],boot[9749]])


if __name__ == "__main__":
    unittest.main()
