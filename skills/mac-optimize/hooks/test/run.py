"""Run guard-bash.zsh against cases.txt with a fixture HOME.

Usage: python3 -I skills/mac-optimize/hooks/test/run.py
Nothing outside a new temporary directory is read or written: HOME points
at a fixture with its own ~/.mac-optimize/rebuild/<today>/moved.txt, and the
hook only reads. No command from cases.txt is executed; each one is only
passed to the hook as JSON.
"""
import json
import os
import subprocess
import sys
import tempfile
import time

here = os.path.dirname(os.path.abspath(__file__))
hook = os.path.join(os.path.dirname(here), "guard-bash.zsh")

fixture = tempfile.mkdtemp(prefix="mac-optimize-guard-")
home = os.path.join(fixture, "home")
rec = os.path.join(home, ".mac-optimize", "rebuild", time.strftime("%Y%m%d"))
os.makedirs(rec)
today_tmp = "/tmp" + home + "/Library/Caches/SomeApp_20261129_101500"
with open(os.path.join(rec, "moved.txt"), "w") as f:
    f.write(home + "/Library/Caches/SomeApp\t" + today_tmp + "\n")
    f.write(home + "/Library/Caches/With Space [1]\t/tmp" + home + "/Library/Caches/With Space [1]\n")
    f.write(home + "/Library/Logs/Old.log\t/private/tmp" + home + "/Library/Logs/Old.log\n")
    f.write(home + "/Library/Logs/Legacy\n")  # an older record: original path only

env = dict(os.environ, HOME=home)
fails = 0
total = 0
with open(os.path.join(here, "cases.txt")) as f:
    for raw in f:
        raw = raw.rstrip("\n")
        if not raw or raw.startswith("#"):
            continue
        expect, cmd = raw.split("\t", 1)
        cmd = cmd.replace("\\n", "\n").replace("TODAYTMP", today_tmp).replace("FIXTURE", home.lstrip("/"))
        payload = json.dumps({"session_id": "test", "hook_event_name": "PreToolUse",
                              "tool_name": "Bash", "tool_input": {"command": cmd}})
        p = subprocess.run([hook], input=payload, capture_output=True, text=True, env=env)
        got = "allow" if p.returncode == 0 else "block" if p.returncode == 2 else "error %d" % p.returncode
        total += 1
        if got != expect:
            fails += 1
            print("FAIL expect=%s got=%s: %r %s" % (expect, got, cmd, p.stderr.strip()[:200]))

# Other tools and unreadable input
for payload, expect in [
    (json.dumps({"tool_name": "Read", "tool_input": {"file_path": "/etc/hosts"}}), "allow"),
    (json.dumps({"tool_name": "Bash", "tool_input": {}}), "block"),
    ("not json", "allow"),
]:
    p = subprocess.run([hook], input=payload, capture_output=True, text=True, env=env)
    got = "allow" if p.returncode == 0 else "block" if p.returncode == 2 else "error %d" % p.returncode
    total += 1
    if got != expect:
        fails += 1
        print("FAIL expect=%s got=%s: %r" % (expect, got, payload))

print("%d cases, %d failed" % (total, fails))
sys.exit(1 if fails else 0)
