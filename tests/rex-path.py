"""Rex's inherited helper directory survives shell initialization exactly once."""

import os
from pathlib import Path
import shlex
import shutil
import subprocess
import sys
import unittest


ROOT = Path(sys.argv.pop(1)).resolve() if len(sys.argv) > 1 else Path(__file__).resolve().parents[1]


class RexPath(unittest.TestCase):
    def test_each_shell_prepends_and_deduplicates_rex(self):
        rex_bin = "/Applications/Rex Beta.app/Contents/Helpers/bin"
        for shell, args in (("zsh", ["-f"]), ("bash", ["--noprofile", "--norc"]), ("fish", ["--no-config"])):
            with self.subTest(shell=shell):
                source = shlex.quote(str(ROOT / f"rex/path.{shell}"))
                env = dict(os.environ, REX_BIN_DIR=rex_bin, PATH=f"/usr/bin:{rex_bin}:/bin:{rex_bin}")
                result = subprocess.run([shutil.which(shell), *args, "-c", f"source {source}; source {source}; printf '%s\\n' \"$PATH\""],
                                        env=env, text=True, capture_output=True)
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertFalse(result.stderr)
                paths = result.stdout.strip().split(":")
                self.assertEqual(paths[0], rex_bin)
                self.assertEqual(paths.count(rex_bin), 1)

    def test_empty_rex_directory_leaves_path_unchanged(self):
        for shell, args in (("zsh", ["-f"]), ("bash", ["--noprofile", "--norc"]), ("fish", ["--no-config"])):
            with self.subTest(shell=shell):
                source = shlex.quote(str(ROOT / f"rex/path.{shell}"))
                env = dict(os.environ, REX_BIN_DIR="")
                result = subprocess.run([shell, *args, "-c", f"printf '%s\\n' \"$PATH\"; source {source}; printf '%s\\n' \"$PATH\""],
                                        env=env, text=True, capture_output=True)
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertFalse(result.stderr)
                before, after = result.stdout.splitlines()
                self.assertEqual(before, after)


if __name__ == "__main__":
    unittest.main()
