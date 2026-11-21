"""Exercise launcher decisions against the documented CLI wire shapes."""

import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


ROOT = Path(sys.argv.pop(1)).resolve() if len(sys.argv) > 1 else Path(__file__).resolve().parents[1]
FAKE_REX = '''#!/usr/bin/env python3
import json, os, pathlib, sys
state_file = pathlib.Path(os.environ["REX_TEST_STATE"])
state = json.loads(state_file.read_text())
args = sys.argv[1:]
assert args[:3] == ["--autostart=false", "--server", os.environ["REX_SERVER"]], args
args = args[3:]
state["calls"].append(args)
result = None
if args == ["session", "ls", "--json"]:
    result = {"sessions": state["sessions"]}
elif args[:2] == ["session", "new"]:
    label = args[2]
    session = {"session_id": "s-" + label, "label": label}
    state["sessions"].append(session)
    result = dict(session, initial_windows=[{"window_id": "w-" + label, "block_ids": ["b-" + label]}])
elif args[:1] == ["split"]:
    assert args[args.index("--block") + 1] == "b-dotfiles", args
    assert args[args.index("--session") + 1] == "s-dotfiles", args
    assert "--focus=false" in args, args
    if state.get("fail_split"):
        state_file.write_text(json.dumps(state))
        sys.exit(4)
    result = {"block_id": "b-right"}
else:
    raise AssertionError(args)
state_file.write_text(json.dumps(state))
if result is not None:
    print(json.dumps(result))
'''


class RexWorkspaces(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="rex-workspace-test-")
        self.root = Path(self.temp.name).resolve()
        self.config = self.root / "config/dotfiles"
        self.config.mkdir(parents=True)
        self.manifest = self.config / "workspaces.json"
        self.workspaces = [{"name": "dotfiles", "cwd": str(self.root), "rightCwd": str(self.config)},
                           {"name": "notes", "cwd": str(self.root)}]
        self.manifest.write_text(json.dumps(self.workspaces))
        self.bin = self.root / "bin"
        self.bin.mkdir()
        (self.bin / "rex").write_text(FAKE_REX)
        (self.bin / "rex").chmod(0o755)
        self.state_file = self.root / "state.json"
        self.state = {"sessions": [], "clients": [], "calls": []}
        self.env = dict(os.environ, PATH=f"{self.bin}:{os.environ['PATH']}",
                        XDG_CONFIG_HOME=str(self.root / "config"), REX_SESSION="current",
                        REX_SERVER="unix:///tmp/rex-test.sock", REX_TEST_STATE=str(self.state_file))
        self.env.pop("REX_CLIENT", None)

    def tearDown(self):
        self.temp.cleanup()

    def launch(self):
        self.state_file.write_text(json.dumps(self.state))
        result = subprocess.run(["sh", str(ROOT / "scripts/rex-workspace")], env=self.env,
                                text=True, capture_output=True)
        self.state = json.loads(self.state_file.read_text())
        return result

    def test_apps_and_explicit_client_never_trigger_gui_calls(self):
        self.env["REX_CLIENT"] = "two"
        self.state["clients"] = [
            {"client_id": identifier, "info": {"kind": "app"},
             "principal": {"transport": "unix"}, "connection_state": "connected"}
            for identifier in ("one", "two")
        ]
        result = self.launch()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout, "Workspaces ready. Use Cmd-K in Rex and select dotfiles.\n")
        self.assertEqual(result.stderr, "")
        self.assertFalse(any(call[:2] == ["client", "ls"] or call[0] in ("--client", "do")
                             for call in self.state["calls"]))

    def test_bootstrap_and_idempotence(self):
        result = self.launch()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.state["sessions"], [
            {"session_id": "s-dotfiles", "label": "dotfiles"},
            {"session_id": "s-notes", "label": "notes"},
        ])
        self.assertEqual(self.state["calls"], [
            ["session", "ls", "--json"],
            ["session", "new", "dotfiles", "--cwd", str(self.root), "--window", "dotfiles", "--json"],
            ["split", "--session", "s-dotfiles", "--block", "b-dotfiles", "--split", "right",
             "--cwd", str(self.config), "--focus=false", "--json"],
            ["session", "new", "notes", "--cwd", str(self.root), "--window", "notes", "--json"],
        ])
        self.assertEqual(result.stdout, "Workspaces ready. Use Cmd-K in Rex and select dotfiles.\n")
        self.assertEqual(result.stderr, "")
        self.state["calls"] = []
        result = self.launch()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout, "Workspaces ready. Use Cmd-K in Rex and select dotfiles.\n")
        self.assertEqual(result.stderr, "")
        self.assertEqual(self.state["calls"], [["session", "ls", "--json"]])

    def test_existing_dotfiles_layout_is_preserved_while_creating_missing_session(self):
        existing = {"session_id": "existing-dotfiles", "label": "dotfiles"}
        self.state["sessions"] = [existing]
        result = self.launch()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.state["sessions"], [existing, {"session_id": "s-notes", "label": "notes"}])
        self.assertEqual(self.state["calls"], [
            ["session", "ls", "--json"],
            ["session", "new", "notes", "--cwd", str(self.root), "--window", "notes", "--json"],
        ])

    def test_duplicate_server_labels_prevent_mutation(self):
        self.state["sessions"] = [{"session_id": identifier, "label": "notes"} for identifier in ("one", "two")]
        self.assertNotEqual(self.launch().returncode, 0)
        self.assertEqual(self.state["calls"], [["session", "ls", "--json"]])

    def test_unrelated_duplicate_labels_do_not_block_bootstrap(self):
        self.state["sessions"] = [{"session_id": identifier, "label": "scratch"} for identifier in ("one", "two")]
        result = self.launch()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(len(self.state["sessions"]), 4)

    def test_directory_preflight_prevents_even_cli_calls(self):
        self.workspaces[-1]["cwd"] += "/missing"
        self.manifest.write_text(json.dumps(self.workspaces))
        self.assertNotEqual(self.launch().returncode, 0)
        self.assertEqual(self.state["calls"], [])

    def test_remote_terminal_is_rejected(self):
        self.env["REX_SERVER"] = "tcp://remote:1234"
        self.assertNotEqual(self.launch().returncode, 0)
        self.assertEqual(self.state["calls"], [])

    def test_partial_failure_reports_preserved_session(self):
        self.state["fail_split"] = True
        result = self.launch()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("partial", result.stderr.lower())
        self.assertEqual(self.state["sessions"], [{"session_id": "s-dotfiles", "label": "dotfiles"}])


if __name__ == "__main__":
    unittest.main()
