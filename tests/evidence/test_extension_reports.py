"""Local consistency controls. The kernel rebuild is a separate check."""
from pathlib import Path
import runpy
import shutil
import tempfile
import unittest

HERE = Path(__file__).resolve().parents[2]/"verification/extensions"
retained = runpy.run_path(str(HERE/"replay.py"))["retained"]


class ReportTests(unittest.TestCase):
    def test_hash_chain_and_replay_inputs(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp).resolve()
            for name in ("carry", "checked-add", "preservation"):
                shutil.copytree(HERE/name, root/name)
            retained(root)
            for name in ("carry/report.json", "checked-add/checked-add.json",
                         "carry/real.json", "checked-add/limit/Terms.v",
                         "preservation/managed.s", "preservation/invert/failure.log"):
                with self.subTest(name=name):
                    path = root/name
                    original = path.read_bytes()
                    path.write_bytes(original + b" ")
                    with self.assertRaises(ValueError):
                        retained(root)
                    path.write_bytes(original)


if __name__ == "__main__":
    unittest.main()
