"""Exercise each failure against a fresh copy of a real kernel log."""
from pathlib import Path
import shutil
import tempfile
import unittest

from audit import HERE, read, stage


class ReceiptTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.d = Path(tmp.name)
        shutil.copyfile(HERE/"normal.json", self.d/"normal.json")
        for name in read(HERE/"normal.json")["files"]:
            shutil.copyfile(HERE/(name+".v"), self.d/(name+".v"))
            shutil.copyfile(BASE/"sail"/(name+".audit"), self.d/(name+".audit"))
        stage(self.d, "normal")

    def test_changed_receipt(self):
        (self.d/"normal.json").write_text("{}")
        with self.assertRaisesRegex(ValueError, "changed input .*normal.json"):
            stage(self.d, "normal")

    def test_changed_input(self):
        path = self.d/"SailLegal.v"
        path.write_bytes(path.read_bytes()+b"\n")
        with self.assertRaisesRegex(ValueError, "changed input .*SailLegal.v"):
            stage(self.d, "normal")

    def test_missing_statement(self):
        path = self.d/"SailLegal.audit"
        path.write_text(path.read_text().replace("Closed under the global context", "", 1))
        with self.assertRaisesRegex(ValueError, "unexpected assumptions"):
            stage(self.d, "normal")

    def test_extra_assumption(self):
        path = self.d/"SailInvoke.audit"
        path.write_text(path.read_text().replace("Axioms:", "Axioms:\nExtra : False", 1))
        with self.assertRaisesRegex(ValueError, "unexpected assumptions"):
            stage(self.d, "normal")


if __name__ == "__main__":
    import sys
    BASE = Path(sys.argv.pop(1))
    unittest.main()
