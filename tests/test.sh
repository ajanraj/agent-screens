#!/usr/bin/env bash
# agent-screens: each session gets its own screen, which is destroyed when the session goes
# away, also after a failed start; and apps never inherit the way to the real desktop.
# systemd and the X server are fakes.

set -euo pipefail

ROOT_DIR="$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
[[ "$(uname)" == Linux ]] || { echo "agent-screens tests skipped: Linux only"; exit 0; }
# The same Python as in its shebang.
/usr/bin/python3 -B - "${ROOT_DIR}/bin/agent-screens" <<'PY'
import importlib.machinery, importlib.util, os, subprocess, sys, tempfile, threading, time, types

loader = importlib.machinery.SourceFileLoader("agent_screens", sys.argv[1])
app = importlib.util.module_from_spec(importlib.util.spec_from_loader("agent_screens", loader))
loader.exec_module(app)

# Apps get the screen's DISPLAY and bus, and lose the real desktop's.
calls = []
def fake_run(argv, **_):
    calls.append(argv)
    return types.SimpleNamespace(returncode=0, stdout="", stderr="")
real_run, app.subprocess.run = subprocess.run, fake_run
app.start_in_screen(3, "xterm", "--x=$HOME", cwd="/tmp", unit="u")
app.subprocess.run = real_run
argv, = calls
assert "--slice=agentscreen-3.slice" in argv and "--setenv=DISPLAY=:103" in argv
assert any(a.startswith("--setenv=DBUS_SESSION_BUS_ADDRESS=") and a.endswith("/3.bus") for a in argv)
dropped = next(a for a in argv if a.startswith("UnsetEnvironment=")).split("=", 1)[1].split()
assert {"WAYLAND_DISPLAY", "NIRI_SOCKET"} <= set(dropped)
assert argv[-3:] == ["--", "xterm", "--x=$HOME"]

# The VNC login that keeps a screen fast (challenge and answer for "password", from t3os).
assert app.des(b"password", b"0123456789abcdef", encrypt=True).hex() == "5645abeb5f1e6475e8feb11beb66ea19"

# A shell loop that keeps restarting an app stops with its screen; other sessions' loops do not.
loops = [subprocess.Popen(["bash", "-c", f"while :; do DISPLAY=:{100 + n} sleep 60; done"],
                          env={"PATH": os.environ["PATH"], "CLAUDE_CODE_SESSION_ID": key})
         for n, key in ((77, "test-mine"), (78, "test-theirs"))]
try:
    time.sleep(0.5)
    app.sweep(77, "test-mine")
    loops[0].wait(5)
    assert not app.on_display(77), "the app of the loop must stop too"
    assert loops[1].poll() is None and app.on_display(78), "another session must go on"
finally:
    app.sweep(78, "test-theirs")
    loops[1].wait(5)

# Screens follow the connections of their sessions.
started, stopped, fail = [], [], []
def fake_start(self, n):
    if fail: raise RuntimeError("no X server")
    started.append(n)
def fake_destroy(self, n):
    stopped.append(n)
    self.live.pop(n, None)
def eventually(check):
    deadline = time.monotonic() + 5
    while not check():
        assert time.monotonic() < deadline, (started, stopped, app.SCREENS.live)
        time.sleep(0.01)

app.Screens.start, app.Screens.destroy = fake_start, fake_destroy
app.shutil.which = lambda program: program
app.settings = lambda: {"browser": "firefox", "tailscale": False}
with tempfile.TemporaryDirectory() as tmp:
    app.SOCK, app.x_socket = f"{tmp}/ctl.sock", lambda n: f"{tmp}/X{n}"
    server = app.Server(app.SOCK, app.Session)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    a, b = app.Connection(), app.Connection()
    assert (a.request(op="create", label="a")["n"], b.request(op="create", label="b")["n"]) == (1, 2)
    assert b.request(op="list")["screens"] == {"1": "a", "2": "b"}
    a.close()
    eventually(lambda: stopped == [1] and app.SCREENS.live == {2: "b"})
    c = app.Connection()
    assert c.request(op="create", label="c")["n"] == 1, "a freed number is used again"

    fail.append(True)
    d = app.Connection()
    try: d.request(op="create", label="d")
    except RuntimeError as e: assert "no X server" in str(e)
    else: raise AssertionError("a failed start must reach the agent")
    assert stopped == [1, 3] and set(app.SCREENS.live) == {1, 2}, "a failed start frees its number"

    app.shutil.which = lambda program: None if program == "Xvnc" else program
    try: d.request(op="create", label="d")
    except RuntimeError as e: assert "Xvnc" in str(e)
    else: raise AssertionError("missing packages must be named")
    server.shutdown()
print("agent-screens tests passed")
PY
