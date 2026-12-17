"""Orchard's pinentry: PIN and passphrase prompts shown by the shell.

gpg-agent (OpenPGP card / YubiKey PINs, key passphrases) and yubikey-agent
(PIV PINs) start a pinentry program for every prompt and talk the Assuan
pinentry protocol to it on stdin/stdout. This one passes each prompt to the
running Orchard shell over a Unix socket in $XDG_RUNTIME_DIR, and the shell
shows it as a centred dialog. With no shell listening (a TTY login, another
desktop, the shell not started yet) it hands the whole conversation to the
fallback pinentry before reading a line, so prompts never just fail.

Protocol with the shell: one connection per prompt, one JSON line each way.
  pinentry -> shell
    {"kind": "pin" | "confirm" | "message", "title": "...", "desc": "...",
     "prompt": "...", "error": "...", "ok": "...", "cancel": "...",
     "notok": "...", "repeat": "...", "repeaterror": "..."}
  shell -> pinentry
    {"ok": true, "value": "123456"}   (value only for "pin")
    {"ok": false}                     (Cancel, Escape)
    {"ok": false, "notok": true}      (the "notok" button of a confirm)
A closed connection is a cancel: the shell drops a prompt whose pinentry
went away (gpg-agent's timeout, the client gave up).

PINs only ever go to stdout, to the agent: never to stderr or a log.
"""

import json
import os
import socket
import sys

SOCKET_NAME = "orchard-pinentry.sock"
# Replaced at build time (lib/pinentry.nix).
FALLBACK = "@fallback@"

# gpg-error codes with GPG_ERR_SOURCE_PINENTRY (5 << 24).
ERR_CANCELED = 83886179  # GPG_ERR_CANCELED
ERR_NOT_CONFIRMED = 83886194  # GPG_ERR_NOT_CONFIRMED
ERR_TIMEOUT = 83886142  # GPG_ERR_TIMEOUT
ERR_UNKNOWN_CMD = 83886355  # GPG_ERR_ASS_UNKNOWN_CMD
ERR_NO_SHELL = 83886140  # GPG_ERR_NOT_SUPPORTED

# SETxxx commands that only store a string for the next prompt.
SETTERS = {
    "SETTITLE": "title",
    "SETDESC": "desc",
    "SETPROMPT": "prompt",
    "SETERROR": "error",
    "SETOK": "ok",
    "SETCANCEL": "cancel",
    "SETNOTOK": "notok",
    "SETREPEAT": "repeat",
    "SETREPEATERROR": "repeaterror",
    "SETKEYINFO": "keyinfo",
}


def log(text):
    print("orchard-pinentry: " + text, file=sys.stderr, flush=True)


def socket_path(env):
    runtime = env.get("XDG_RUNTIME_DIR", "")
    return os.path.join(runtime, SOCKET_NAME) if runtime else ""


def unescape(text):
    """Assuan percent-escapes (%0A, %25, ...) -> text."""
    out = bytearray()
    raw = text.encode("utf-8")
    i = 0
    while i < len(raw):
        c = raw[i]
        if c == 0x25 and i + 2 < len(raw):
            try:
                out.append(int(raw[i + 1:i + 3].decode("ascii"), 16))
                i += 3
                continue
            except ValueError:
                pass
        out.append(c)
        i += 1
    return out.decode("utf-8", "replace")


def escape(text):
    """Text -> an Assuan data line's escaped form (%, CR, LF)."""
    return (text.replace("%", "%25").replace("\r", "%0D")
            .replace("\n", "%0A"))


def shell_listening(path):
    """Whether the Orchard shell accepts connections on `path`."""
    if not path:
        return False
    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    try:
        s.settimeout(1)
        s.connect(path)
        return True
    except OSError:
        return False
    finally:
        s.close()


def ask_shell(path, request, timeout):
    """Send one prompt; the shell's answer as a dict, {"ok": False} if the
    connection closes first, or None on `timeout` seconds (0: none)."""
    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    try:
        s.settimeout(5)
        s.connect(path)
        s.sendall((json.dumps(request) + "\n").encode("utf-8"))
        s.settimeout(timeout if timeout > 0 else None)
        buf = b""
        while b"\n" not in buf:
            try:
                chunk = s.recv(4096)
            except socket.timeout:
                return None
            if not chunk:
                return {"ok": False}
            buf += chunk
            if len(buf) > 65536:
                return {"ok": False}
    except OSError as e:
        log("shell unreachable: " + e.__class__.__name__)
        return {"ok": False, "unreachable": True}
    finally:
        s.close()
    try:
        answer = json.loads(buf.split(b"\n", 1)[0].decode("utf-8"))
    except ValueError:
        return {"ok": False}
    return answer if isinstance(answer, dict) else {"ok": False}


class Pinentry:
    def __init__(self, path, out):
        self.path = path
        self.out = out
        self.state = {}
        self.timeout = 0
        self.ask = ask_shell

    def send(self, line):
        self.out.write(line + "\n")
        self.out.flush()

    def request(self, kind):
        req = {"kind": kind}
        for key in SETTERS.values():
            if key != "keyinfo":
                req[key] = self.state.get(key, "")
        return req

    def prompt(self, kind):
        """Run one prompt; returns the reply lines."""
        answer = self.ask(self.path, self.request(kind), self.timeout)
        # An error is shown once, with the prompt that follows it.
        self.state.pop("error", None)
        if answer is None:
            return ["ERR %d Timeout <Pinentry>" % ERR_TIMEOUT]
        if answer.get("unreachable"):
            return ["ERR %d Orchard shell not running <Pinentry>"
                    % ERR_NO_SHELL]
        if answer.get("ok") is not True:
            if kind == "confirm" and answer.get("notok") is True:
                return ["ERR %d Not confirmed <Pinentry>" % ERR_NOT_CONFIRMED]
            return ["ERR %d Operation cancelled <Pinentry>" % ERR_CANCELED]
        if kind != "pin":
            return ["OK"]
        value = answer.get("value", "")
        lines = []
        if isinstance(value, str) and value:
            if self.state.get("repeat"):
                lines.append("S PIN_REPEATED")
            lines.append("D " + escape(value))
        lines.append("OK")
        return lines

    def handle(self, line):
        """One command line -> the reply lines; None ends the session."""
        cmd, _, arg = line.strip().partition(" ")
        cmd = cmd.upper()
        if cmd == "":
            return []
        if cmd == "BYE":
            return None
        if cmd in SETTERS:
            self.state[SETTERS[cmd]] = unescape(arg)
            return ["OK"]
        if cmd == "SETTIMEOUT":
            self.timeout = int(arg) if arg.strip().isdigit() else 0
            return ["OK"]
        if cmd in ("RESET", "CLEARPASSPHRASE"):
            if cmd == "RESET":
                self.state = {}
                self.timeout = 0
            return ["OK"]
        if cmd == "GETINFO":
            info = {"flavor": "orchard", "version": "1.0",
                    "pid": str(os.getpid())}.get(arg.strip())
            return (["D " + info] if info else []) + ["OK"]
        if cmd == "GETPIN":
            return self.prompt("pin")
        if cmd == "CONFIRM":
            one = "--one-button" in arg
            return self.prompt("message" if one else "confirm")
        if cmd == "MESSAGE":
            return self.prompt("message")
        if cmd in ("OPTION", "NOP") or cmd.startswith("SET"):
            # Display/tty options, quality bar, genpin, ...: not ours.
            return ["OK"]
        return ["ERR %d Unknown IPC command <Pinentry>" % ERR_UNKNOWN_CMD]

    def run(self, lines):
        self.send("OK Pleased to meet you, process %d" % os.getpid())
        for line in lines:
            reply = self.handle(line)
            if reply is None:
                self.send("OK closing connection")
                return
            for r in reply:
                self.send(r)


def self_test():
    assert unescape("a%0Ab%25c") == "a\nb%c"
    assert unescape("100%") == "100%"
    assert unescape("%zz%4") == "%zz%4"
    assert unescape("caf%C3%A9") == "café"
    assert escape("a%b\nc\r") == "a%25b%0Ac%0D"
    assert socket_path({"XDG_RUNTIME_DIR": "/run/user/1"}) \
        == "/run/user/1/" + SOCKET_NAME
    assert socket_path({}) == ""
    assert not shell_listening("")

    class Out:
        def __init__(self):
            self.text = ""

        def write(self, s):
            self.text += s

        def flush(self):
            pass

    asked = []

    def fake(answer):
        def ask(path, req, timeout):
            asked.append((req, timeout))
            return answer
        return ask

    p = Pinentry("/x", Out())
    assert p.handle("SETDESC Please unlock the card%0A%0ANumber: 1") == ["OK"]
    assert p.handle("SETPROMPT PIN") == ["OK"]
    assert p.handle("SETERROR Bad PIN") == ["OK"]
    assert p.handle("SETTIMEOUT 30") == ["OK"]
    assert p.handle("OPTION ttyname=/dev/pts/1") == ["OK"]
    assert p.handle("SETQUALITYBAR") == ["OK"]
    assert p.handle("GETINFO flavor") == ["D orchard", "OK"]
    assert p.handle("GETINFO nothing") == ["OK"]
    assert p.handle("FROB").__getitem__(0).startswith("ERR ")
    assert p.handle("") == []
    p.ask = fake({"ok": True, "value": "12%34\n"})
    assert p.handle("GETPIN") == ["D 12%2534%0A", "OK"]
    req, timeout = asked[-1]
    assert req["kind"] == "pin" and timeout == 30
    assert req["desc"] == "Please unlock the card\n\nNumber: 1"
    assert req["error"] == "Bad PIN" and "keyinfo" not in req
    # The error goes with one prompt only.
    p.handle("GETPIN")
    assert asked[-1][0]["error"] == ""
    p.ask = fake({"ok": True, "value": ""})
    assert p.handle("GETPIN") == ["OK"]
    p.handle("SETREPEAT Repeat:")
    p.ask = fake({"ok": True, "value": "x"})
    assert p.handle("GETPIN") == ["S PIN_REPEATED", "D x", "OK"]
    p.ask = fake({"ok": False})
    assert p.handle("GETPIN")[0].startswith("ERR %d " % ERR_CANCELED)
    p.ask = fake(None)
    assert p.handle("GETPIN")[0].startswith("ERR %d " % ERR_TIMEOUT)
    p.ask = fake({"ok": False, "unreachable": True})
    assert p.handle("GETPIN")[0].startswith("ERR %d " % ERR_NO_SHELL)
    p.ask = fake({"ok": False, "notok": True})
    assert p.handle("CONFIRM")[0].startswith("ERR %d " % ERR_NOT_CONFIRMED)
    assert p.handle("GETPIN")[0].startswith("ERR %d " % ERR_CANCELED)
    p.ask = fake({"ok": True, "value": "leak"})
    assert p.handle("CONFIRM") == ["OK"]
    assert asked[-1][0]["kind"] == "confirm"
    p.handle("CONFIRM --one-button")
    assert asked[-1][0]["kind"] == "message"
    p.handle("MESSAGE")
    assert asked[-1][0]["kind"] == "message"
    assert p.handle("RESET") == ["OK"] and p.state == {} and p.timeout == 0
    assert p.handle("BYE") is None

    out = Out()
    p = Pinentry("/x", out)
    p.ask = fake({"ok": True, "value": "1"})
    p.run(["SETPROMPT PIN\n", "GETPIN\n", "BYE\n", "GETPIN\n"])
    lines = out.text.splitlines()
    assert lines[0].startswith("OK Pleased to meet you")
    assert lines[1:] == ["OK", "D 1", "OK", "OK closing connection"], lines
    print("self-test passed")


def main():
    path = socket_path(os.environ)
    if not shell_listening(path):
        if FALLBACK.startswith("/"):
            os.execv(FALLBACK, [FALLBACK] + sys.argv[1:])
        log("no Orchard shell and no fallback pinentry")
    # A broken pipe (the agent went away) just ends the prompt.
    try:
        Pinentry(path, sys.stdout).run(sys.stdin)
    except BrokenPipeError:
        pass


if __name__ == "__main__":
    if sys.argv[1:] == ["--self-test"]:
        self_test()
    else:
        main()
