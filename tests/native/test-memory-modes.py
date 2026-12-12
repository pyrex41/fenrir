"""Negative controls for native memory-mode comparison."""
import importlib.util
from pathlib import Path
import subprocess
import unittest
from unittest.mock import patch

path = Path(__file__).resolve().parents[2] / "tools/aarch64/compare-memory-modes.py"
spec = importlib.util.spec_from_file_location("modes", path)
modes = importlib.util.module_from_spec(spec)
spec.loader.exec_module(modes)


def result(status=0, output=b""):
    return subprocess.CompletedProcess([], status, output)


class Comparison(unittest.TestCase):
    def check_pair(self, rc, gc, expected):
        with patch.object(subprocess, "run", side_effect=rc + gc):
            verdict, details = modes.compare("test.fen", "macos-arm64")
        self.assertEqual(verdict, expected, details)
        return details

    def test_equal_failures(self):
        timeout = subprocess.TimeoutExpired([], 1)
        for steps, reason in [
                ([timeout], "build timeout"),
                ([result(), timeout], "run timeout"),
                ([result(1, b"bad")], "build failed"),
                ([FileNotFoundError("missing tool")], "build unavailable"),
                ([result(), result(99, b"leak")], "run failed"),
                ([result(), result(1, b"missing tender")], "run failed"),
                ([result(), result(-11)], "run failed"),
                ([result(), result()], "run failed")]:
            with self.subTest(reason=reason):
                self.assertIn(reason, self.check_pair(steps, steps, "FAIL"))

    def test_completed_runs(self):
        ok = [result(), result(0, b"22\n")]
        self.check_pair(ok, ok, "PASS")
        self.check_pair([result(), result(0, b"11\n")], ok, "FAIL")
        self.check_pair(ok, [result(2)], "FAIL")
        for outcome in (b"trap: Overflow\ntrap at: t.fen:1:1\n", b"deadlock: task 0 joining 1\n"):
            steps = [result(), result(1, outcome)]
            self.check_pair(steps, steps, "PASS")

    def test_inventory(self):
        names = modes.suite(modes.ROOT)
        self.assertIn("tests/native/channel-isolation.fen", names)
        with patch.object(modes, "LIBRARIES", set()), self.assertRaises(ValueError):
            modes.suite(modes.ROOT)


if __name__ == "__main__":
    unittest.main()
