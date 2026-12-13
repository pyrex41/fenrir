"""Exercise each failure against a fresh copy of a real kernel log."""
from pathlib import Path
import shutil
import tempfile
import unittest

from audit import HERE, read, stage
from request_controls import CASES, check_failure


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


class RequestControlTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.d = Path(tmp.name)
        self.tag = "pointer"
        case = self.d/self.tag
        case.mkdir()
        self.module = CASES[self.tag][0]+".v"
        for name in [self.module, "failure.log"]:
            shutil.copyfile(BASE/"request_controls"/self.tag/name, case/name)
        self.record = check_failure(self.d, self.tag)
        self.log = case/"failure.log"

    def test_unmutated_statement(self):
        shutil.copyfile(HERE/self.module, self.d/self.tag/self.module)
        with self.assertRaisesRegex(ValueError, "different mutation"):
            check_failure(self.d, self.tag)

    def test_unrelated_failure(self):
        line = self.record["line"]
        self.log.write_text(self.log.read_text().replace(f"line {line},", f"line {line+1},"))
        with self.assertRaisesRegex(ValueError, "unexpected proof failure"):
            check_failure(self.d, self.tag)

    def test_swapped_diagnostic(self):
        shutil.copyfile(BASE/"request_controls/value/failure.log", self.log)
        with self.assertRaisesRegex(ValueError, "unexpected proof failure"):
            check_failure(self.d, self.tag)

    def test_wrong_reason(self):
        self.log.write_text(self.log.read_text().replace(self.record["kind"], "missing import"))
        with self.assertRaisesRegex(ValueError, "unexpected proof failure"):
            check_failure(self.d, self.tag)


if __name__ == "__main__":
    import sys
    BASE = Path(sys.argv.pop(1))
    unittest.main()
