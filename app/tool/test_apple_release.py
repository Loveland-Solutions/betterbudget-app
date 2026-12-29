"""Run with /usr/bin/python3 -B tool/test_apple_release.py. No signing or upload."""

from contextlib import redirect_stdout
from io import StringIO
from pathlib import Path
import plistlib
import subprocess
import tempfile
import unittest

import verify_mac

TOOLS = Path(__file__).resolve().parent


class SignedAppTest(unittest.TestCase):
    team = "TESTTEAM"
    app_id = f"{team}.{verify_mac.BUNDLE}"

    def check(self, signer="Apple Distribution", development=False, **changes):
        details = (f"Identifier={verify_mac.BUNDLE}\nTeamIdentifier={self.team}\n"
                   f"Authority={signer}: Example\nAuthority=Apple Root CA\n")
        rights = {
            "com.apple.application-identifier": self.app_id,
            "keychain-access-groups": [self.app_id],
            "com.apple.security.app-sandbox": True,
            "com.apple.security.files.bookmarks.app-scope": True,
            "com.apple.security.files.user-selected.read-write": True,
        }
        rights.update(changes)
        with redirect_stdout(StringIO()):
            verify_mac.check_slice("arm64", details, rights, self.team, development)

    def test_framework_minimum(self):
        commands = "cmd LC_BUILD_VERSION\n cmdsize 32\n platform 1\n minos 13.0\n sdk 27.3"
        verify_mac.check_minimum("sqlite3mc", "arm64", commands, "13.0")
        with self.assertRaisesRegex(ValueError, "requires macOS 13.0"):
            verify_mac.check_minimum("sqlite3mc", "x86_64", commands, "12.0")
        with self.assertRaisesRegex(ValueError, "no macOS deployment"):
            verify_mac.check_minimum("sqlite3mc", "arm64", "", "13.0")

    def test_distribution(self):
        self.check()
        self.check("3rd Party Mac Developer Application")

    def test_development_is_opt_in(self):
        self.check("Apple Development", True, **{"com.apple.security.get-task-allow": True})
        with self.assertRaisesRegex(ValueError, "distribution signature"):
            self.check("Apple Development")

    def test_debug_entitlements_are_rejected_even_with_distribution_identity(self):
        for key in ("com.apple.security.get-task-allow", "get-task-allow"):
            with self.subTest(key=key), self.assertRaisesRegex(ValueError, "debugger"):
                self.check(**{key: True})

    def test_permissions_and_identity(self):
        for key, value in {
            "com.apple.application-identifier": "wrong",
            "keychain-access-groups": ["wrong"],
            "com.apple.security.app-sandbox": False,
            "com.apple.security.files.bookmarks.app-scope": False,
            "com.apple.security.files.downloads.read-write": True,
            "com.apple.security.temporary-exception.files.absolute-path.read-write": ["/"],
            "com.apple.security.network.client": True,
            "com.apple.security.network.server": True,
        }.items():
            with self.subTest(key=key), self.assertRaises(ValueError):
                self.check(**{key: value})


class PreflightTest(unittest.TestCase):
    # Only run the preflight in an isolated repository with no remote.
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.repo = Path(temp.name)
        self.git("init", "-q", "-b", "main")
        self.git("-c", "user.name=Test", "-c", "user.email=test@example.invalid",
                 "commit", "-q", "--allow-empty", "-m", "fixture")
        self.git("update-ref", "refs/remotes/origin/main", "HEAD")

    def git(self, *args):
        subprocess.run(["git", *args], cwd=self.repo, check=True,
                       env={"PATH": "/usr/bin:/bin", "HOME": str(self.repo)})

    def preflight(self, *args, status=0):
        result = subprocess.run(
            ["/bin/sh", "-eu", "-c", '. "$0"; echo "$check"',
             str(TOOLS / "apple_release_preflight.sh"), *args],
            cwd=self.repo, capture_output=True, text=True,
            env={"PATH": "/usr/bin:/bin", "HOME": str(self.repo)})
        self.assertEqual(result.returncode, status, result.stderr)
        return result.stdout.strip()

    def test_typo_and_extra_arguments(self):
        for args in [("--chek",), ("",), ("--check", "extra"), ("--help",)]:
            with self.subTest(args=args):
                self.preflight(*args, status=2)

    def test_branch_and_commit(self):
        self.assertEqual(self.preflight(), "")
        self.assertEqual(self.preflight("--check"), "1")
        self.git("checkout", "-qb", "desktop")
        self.preflight(status=1)
        self.assertEqual(self.preflight("--check"), "1")
        self.git("checkout", "-q", "main")
        self.git("update-ref", "-d", "refs/remotes/origin/main")
        self.preflight(status=1)

    def test_dirty_tree(self):
        (self.repo / "uncommitted").touch()
        self.preflight(status=1)
        self.preflight("--check", status=1)

    def test_export_options_keep_build_number(self):
        for platform in ("ios", "mac"):
            script = (TOOLS / f"release_{platform}.sh").read_text()
            self.assertIn(". ./tool/apple_release_preflight.sh", script)
            xml = script.split("<<EOF\n", 1)[1].split("\nEOF", 1)[0]
            options = plistlib.loads(xml.encode())
            self.assertIs(options["manageAppVersionAndBuildNumber"], False)


if __name__ == "__main__":
    unittest.main()
