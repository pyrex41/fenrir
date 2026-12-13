"""Exercise each failure against a fresh copy of a real kernel log."""
from pathlib import Path
import shutil
import tempfile
import unittest
from unittest.mock import patch

from audit import HERE, read, stage
from request_controls import CASES, check_failure
import word_controls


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


class MemoryTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.d = Path(tmp.name)

    def baseline(self, name):
        source = BASE/name
        shutil.copyfile(source/(name+".json"), self.d/(name+".json"))
        for module in read(HERE/(name+".json"))["files"]:
            for suffix in (".v", ".audit"):
                shutil.copyfile(source/(module+suffix), self.d/(module+suffix))
        stage(self.d, name)

    def test_changed_write_value(self):
        self.baseline("word_memory")
        path = self.d/"SailPosted.v"
        path.write_text(path.read_text().replace("WriteReq.value r = v", "WriteReq.value r = zeros 64"))
        with self.assertRaisesRegex(ValueError, "changed input .*SailPosted.v"):
            stage(self.d, "word_memory")

    def test_missing_proof_source(self):
        self.baseline("translation_setup")
        # Simulate an incomplete checkout while leaving the build intact.
        checkout = self.d/"checkout"
        data = read(HERE/"translation_setup.json")
        files = ["translation_setup.json", *data["tools"],
                 *(name+".json" for name in data["prior"]),
                 *(name+".v" for name in data["files"] if name != "SailWidth")]
        for name in files:
            (checkout/name).parent.mkdir(exist_ok=True, parents=True)
            shutil.copyfile(HERE/name, checkout/name)
        with patch("audit.HERE", checkout):
            with self.assertRaisesRegex(ValueError, "missing proof source SailWidth$"):
                stage(self.d, "translation_setup")
            shutil.copyfile(HERE/"SailWidth.v", checkout/"SailWidth.v")
            stage(self.d, "translation_setup")

    def test_substituted_width_audit(self):
        self.baseline("translation_setup")
        shutil.copyfile(self.d/"SailInitWidth.audit", self.d/"SailWidth.audit")
        with self.assertRaisesRegex(ValueError, "unexpected assumptions .*SailWidth.audit"):
            stage(self.d, "translation_setup")

    def test_reordered_save_audit(self):
        self.baseline("first_save")
        path = self.d/"SailCandidate.audit"
        closed = "Closed under the global context\n"
        path.write_text(path.read_text().removeprefix(closed)+closed)
        with self.assertRaisesRegex(ValueError, "unexpected assumptions .*SailCandidate.audit"):
            stage(self.d, "first_save")

    def test_wrong_countervalue(self):
        tag = "raw_width"
        case = self.d/tag
        case.mkdir()
        module = word_controls.CASES[tag][1]+".v"
        for name in (module, "failure.log"):
            shutil.copyfile(BASE/"word_controls"/tag/name, case/name)
        word_controls.check_failure(self.d, tag)
        path = case/"failure.log"
        path.write_text(path.read_text().replace('with "1".', 'with "2".'))
        with self.assertRaisesRegex(ValueError, "unexpected proof failure"):
            word_controls.check_failure(self.d, tag)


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
