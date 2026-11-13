"""Native tmux smoke tests; every session lives on a disposable private socket."""

import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


ROOT = Path(sys.argv.pop(1)).resolve() if len(sys.argv) > 1 else Path(__file__).resolve().parents[1]


class TmuxWorkspaces(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="workspace-test-")
        self.root = Path(self.temp.name).resolve()
        self.socket = self.root.name
        self.env = dict(os.environ, HOME=str(self.root), XDG_CONFIG_HOME=str(self.root / "config"),
                        TMUX_WORKSPACE_SOCKET=self.socket, TMUX_WORKSPACE_NO_ATTACH="1")
        self.manifest = self.root / "config/dotfiles/workspaces.json"
        self.manifest.parent.mkdir(parents=True)
        self.workspaces = [
            {"name": "dotfiles", "cwd": str(self.root / "dot files"), "rightCwd": str(self.root / "wrapper")},
            {"name": "notes", "cwd": str(self.root / "notes")},
        ]
        for workspace in self.workspaces:
            Path(workspace["cwd"]).mkdir()
            if "rightCwd" in workspace:
                Path(workspace["rightCwd"]).mkdir()
        self.write_manifest()

    def tearDown(self):
        self.tmux("kill-server", check=False)
        self.temp.cleanup()

    def write_manifest(self):
        self.manifest.write_text(json.dumps(self.workspaces))

    def tmux(self, *args, check=True):
        return subprocess.run(["tmux", "-L", self.socket, *args], text=True, capture_output=True, check=check)

    def launch(self):
        return subprocess.run(["sh", str(ROOT / "scripts/tmux-workspace")], env=self.env,
                              text=True, capture_output=True)

    def test_manifest_layout_and_existing_sessions_are_preserved(self):
        result = self.launch()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.tmux("list-sessions", "-F", "#{session_name}").stdout.splitlines(), ["dotfiles", "notes"])
        panes = self.tmux("list-panes", "-t", "dotfiles:", "-F", "#{pane_id}\t#{pane_current_path}\t#{pane_active}").stdout
        rows = [row.split("\t") for row in panes.splitlines()]
        self.assertEqual([row[1] for row in rows], [self.workspaces[0]["cwd"], self.workspaces[0]["rightCwd"]])
        self.assertEqual(rows[0][2], "1")
        self.tmux("split-window", "-v", "-t", rows[0][0], "-c", self.workspaces[1]["cwd"])
        layout = self.tmux("list-panes", "-a", "-F", "#{pane_id}:#{pane_current_path}:#{pane_active}").stdout
        result = self.launch()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.tmux("list-panes", "-a", "-F", "#{pane_id}:#{pane_current_path}:#{pane_active}").stdout, layout)

    def test_missing_directory_prevents_all_creation(self):
        self.workspaces[1]["cwd"] += "/missing"
        self.write_manifest()
        self.assertNotEqual(self.launch().returncode, 0)
        self.assertNotEqual(self.tmux("list-sessions", check=False).returncode, 0)

    def test_duplicate_names_prevent_all_creation(self):
        self.workspaces[1]["name"] = "dotfiles"
        self.write_manifest()
        self.assertNotEqual(self.launch().returncode, 0)
        self.assertNotEqual(self.tmux("list-sessions", check=False).returncode, 0)


if __name__ == "__main__":
    unittest.main()
