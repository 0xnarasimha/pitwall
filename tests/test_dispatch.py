"""Exercise QuickShell's actual DesktopEntry/Action APIs in a private catalog."""
import json
import os
import shutil
from pathlib import Path
import subprocess
import tempfile
import unittest


class Dispatch(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = root = Path(tmp.name)
        self.state = root/"state/pitwall/usage.json"
        apps = root/"data/applications"
        apps.mkdir(parents=True)
        src = Path(__file__).resolve().parent
        shutil.copy(src/"dispatch.qml", root/"shell.qml")
        for folder in ("engine", "services"):
            shutil.copytree(src.parent/folder, root/folder)
        self.env = dict(HOME=str(root), LANG="C.UTF-8", PATH=os.environ["PATH"], QT_QPA_PLATFORM="offscreen",
                        QT_QUICK_BACKEND="software", XDG_RUNTIME_DIR=str(root),
                        XDG_STATE_HOME=str(root/"state"), XDG_DATA_HOME=str(root/"data"),
                        XDG_DATA_DIRS=str(root/"empty"))
        (apps/"pitwall-test.desktop").write_text(f"""[Desktop Entry]
Type=Application
Name=Pitwall Test
Exec=/usr/bin/touch {root}/entry
Actions=other;

[Desktop Action other]
Name=Other
Exec=/usr/bin/touch {root}/action
""")
        (apps/"invisible.desktop").write_text("[Desktop Entry]\nType=Application\n"
                                             "Name=Hidden\nNoDisplay=true\nExec=/usr/bin/false\n")

    def run_qs(self, mode):
        result = subprocess.run(["dbus-run-session", "--", "qs", "--no-color", "-p",
                                 str(self.root/"shell.qml")],
                                env=dict(self.env, PITWALL_TEST=mode), timeout=7,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        self.assertIn("CLOSED true", result.stdout, result.stdout)
        self.assertNotIn("WARN scene:", result.stdout)
        self.assertEqual(result.returncode, 0)
        return result.stdout

    def test_launch_and_action_across_restart(self):
        self.run_qs("normal")
        self.assertTrue((self.root/"entry").exists())
        self.assertFalse((self.root/"action").exists())
        self.assertIn("PIN true USES 1", self.run_qs("action"))
        self.assertTrue((self.root/"action").exists())
        self.assertEqual(json.loads(self.state.read_text())["apps"]["pitwall-test"]["uses"], 2)

    def test_preserves_broken_state_and_launches(self):
        self.state.parent.mkdir(parents=True)
        self.state.write_text("{broken")
        self.run_qs("normal")
        self.assertEqual(self.state.read_text(), "{broken")
        self.assertTrue((self.root/"entry").exists())

    def test_unwritable_state_does_not_block(self):
        self.env["XDG_STATE_HOME"] = "/proc"
        self.run_qs("normal")
        self.assertTrue((self.root/"entry").exists())
