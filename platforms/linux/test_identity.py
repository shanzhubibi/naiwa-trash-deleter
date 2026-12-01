import os
import tempfile
import unittest
from pathlib import Path

from file_identity import identity


class IdentityTests(unittest.TestCase):
    def test_replaced_selection(self):
        with tempfile.TemporaryDirectory() as root:
            path = Path(root) / "测试.txt"
            path.touch()
            original = identity(str(path))
            path.rename(Path(root) / "old")
            path.touch()
            self.assertNotEqual(identity(str(path)), original)

    def test_refuses_relative_and_root(self):
        for path in ("/", "../sample", "/tmp/../sample"):
            with self.subTest(path=path), self.assertRaises(ValueError):
                identity(path)

    def test_identifies_link_itself(self):
        with tempfile.TemporaryDirectory() as root:
            target = Path(root) / "target"
            target.touch()
            link = Path(root) / "link"
            os.symlink(target, link)
            self.assertNotEqual(identity(str(target)), identity(str(link)))


if __name__ == "__main__":
    unittest.main()
