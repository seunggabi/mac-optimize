#!/usr/bin/env python3
"""PreToolUse guard for the mac-optimize skill.

Reads the hook JSON on stdin and blocks (exit 2, reason on stderr) Bash commands that the
skill's Data-loss rules forbid. It acts only while a run is in progress: the skill touches
~/.mac-optimize/active in Phase 1 and removes it in Phase 4, and a marker older than
MAX_MARKER_HOURS counts as a crashed run and is ignored. Outside a run it allows everything,
so registering it in settings.json does not get in the way of other work.

Best effort, not a sandbox: it checks each simple command, including loop and if bodies,
`sh -c` strings, and `find`/`xargs` deletions, but not `eval` or scripts. SKILL.md stays the
authority.
"""
import json
import os
import re
import shlex
import sys
import time

MARKER = os.path.expanduser("~/.mac-optimize/active")
MAX_MARKER_HOURS = 12
TMP_PREFIXES = ("/tmp/", "/private/tmp/")
TMP_VAR_PREFIXES = ("/tmp$", "/private/tmp$")  # "/tmp$p", "/tmp$HOME/..." as in recipes.md
TMP_ROOT_VARS = ("$HOME", "${HOME}", "$HOME/", "${HOME}/")
RESERVED = {"do", "then", "else", "elif", "if", "while", "until", "!", "{", "}", "done", "fi"}
WRAPPERS = {"sudo", "command", "exec", "nohup", "env", "time", "nice", "timeout", "caffeinate", "arch", "script"}
# Wrappers that take positional words before the command: timeout DURATION cmd, script FILE cmd
WRAPPER_POSITIONALS = {"timeout": 1, "script": 1}
SHELLS = {"sh", "bash", "zsh", "dash"}
MIN_DOCKER_UNTIL_HOURS = 720
DEPTH_LIMIT = 3
MAX_WORDS = 400  # per simple command; longer ones are blocked rather than judged slowly


def active():
    if os.environ.get("MAC_OPTIMIZE_GUARD") == "always":
        return True
    try:
        return time.time() - os.path.getmtime(MARKER) < MAX_MARKER_HOURS * 3600
    except OSError:
        return False


def simple_commands(command):
    lexer = shlex.shlex(command.replace("\n", " ; "), posix=True, punctuation_chars=";&|()")
    lexer.whitespace_split = True
    try:
        tokens = list(lexer)
    except ValueError:  # unbalanced quotes: split on separators by hand and judge the raw words
        for piece in re.split(r"[;&|()\n]+", command):
            if piece.split():
                yield piece.split()
        return
    current = []
    for token in tokens:
        if set(token) <= set(";&|()"):
            if current:
                yield current
            current = []
        else:
            current.append(token)
    if current:
        yield current


# Options that take a value, per wrapper; any other option is a plain flag (sudo -n, time -p)
WRAPPER_VALUE_OPTS = {
    "sudo": {"-u", "-g", "-C", "-h", "-p", "-U", "-D", "-r", "-t", "-T"},
    "nice": {"-n"},
    "env": {"-u", "-P"},
}


def strip_prefix(words):
    """Drop shell keywords, env assignments, and wrappers such as sudo with their options."""
    i = 0
    while i < len(words):
        w = words[i]
        if w == "for":  # `for NAME in ...`: the body is checked after `do`
            return []
        if w in RESERVED or re.match(r"^[A-Za-z_][A-Za-z0-9_]*=", w):
            i += 1
            continue
        name = w.rsplit("/", 1)[-1].lower()  # APFS is case-insensitive: SUDO runs sudo
        if name in WRAPPERS:
            takes_value = WRAPPER_VALUE_OPTS.get(name, set())
            i += 1
            while i < len(words) and words[i].startswith("-") and words[i] != "--":
                i += 2 if words[i] in takes_value else 1  # sudo -u root, nice -n 5, env -u NAME
            if i < len(words) and words[i] == "--":
                i += 1
            i += WRAPPER_POSITIONALS.get(name, 0)
            continue
        break
    return words[i:]


def short_flags(words):
    return {c for w in words if re.match(r"^-[A-Za-z]+$", w) for c in w[1:]}


def tmp_target_ok(t):
    if ".." in t.split("/") or re.search(r"[*?\[`]|\$\(", t):  # traversal, globs, command substitution
        return False
    if t.startswith(TMP_VAR_PREFIXES):
        rest = "$" + t.split("$", 1)[1]
        return rest not in TMP_ROOT_VARS  # never all of /tmp$HOME at once
    if t.startswith(TMP_PREFIXES):
        rest = t.split("/tmp/", 1)[1]
        return len([c for c in rest.split("/") if c and c != "."]) >= 3  # /tmp/Users/me/<item>
    return False


def check_rm(args):
    flags = short_flags(args)
    if "--" in args:
        cut = args.index("--")
        targets = [a for a in args[:cut] if not a.startswith("-")] + args[cut + 1:]
    else:
        targets = [a for a in args if not a.startswith("-")]
    if any(".mac-ops/.trash" in t for t in targets):
        return "never delete ~/.mac-ops/.trash by hand (mac-ops purges it)"
    if flags & {"r", "R"} or "--recursive" in args:
        bad = [t for t in targets if not tmp_target_ok(t)]
        if bad:
            return ("recursive rm outside the recorded /tmp paths: move the target to /tmp$PATH instead, "
                    "and empty /tmp one recorded path at a time (" + ", ".join(bad[:3]) + ")")
    return None


def docker_until_ok(joined):
    m = re.search(r"until=([0-9]+)h\b", joined)
    return bool(m) and int(m.group(1)) >= MIN_DOCKER_UNTIL_HOURS


def is_kill_signal(args):
    for i, a in enumerate(args):
        if a in ("-9", "-KILL", "-SIGKILL"):
            return True
        if a in ("-s", "-n") and i + 1 < len(args) and args[i + 1] in ("9", "KILL", "SIGKILL"):
            return True
    return False


def check(words, depth=0, scan_wrappers=True):
    raw = words
    words = strip_prefix(words)
    # Fail closed behind a wrapper: its options are not all known (timeout -s KILL 60, arch -arch
    # x86_64), so judge every later position as the start of a command, not only the one guessed.
    # One linear pass: the suffixes are judged without another wrapper scan, so the work stays
    # quadratic in the words of one simple command at most (main() caps that length)
    skipped = raw[:len(raw) - len(words)]
    wrapper_at = next((k for k, w in enumerate(skipped) if w.rsplit("/", 1)[-1].lower() in WRAPPERS), None)
    if scan_wrappers and wrapper_at is not None:
        for k in range(wrapper_at + 1, len(raw)):
            reason = check(raw[k:], depth + 1, scan_wrappers=False)
            if reason:
                return reason
    if not words:
        return None
    words = [words[0].lstrip("({")] + words[1:]
    prog = words[0].rsplit("/", 1)[-1].lower()  # APFS is case-insensitive: RM runs rm
    args = words[1:]
    if prog == "docker-compose":
        prog, args = "docker", ["compose"] + args
    flags = short_flags(args)
    joined = " ".join(args)

    c_flag = next((k for k, a in enumerate(args) if re.match(r"^-[A-Za-z]*c[A-Za-z]*$", a)), None)
    if prog in SHELLS and c_flag is not None and depth < DEPTH_LIMIT:  # -c, -ec, -lc, ...
        i = c_flag
        if i + 1 < len(args):
            for inner in simple_commands(args[i + 1]):
                reason = check(inner, depth + 1)
                if reason:
                    return reason
    if prog == "rm":
        return check_rm(args)
    if prog == "find":
        if "-delete" in args:
            return "find -delete removes in place: list the matches and move them to /tmp instead"
        exec_at = next((k for k, a in enumerate(args) if a in ("-exec", "-execdir", "-ok", "-okdir")), None)
        if exec_at is not None:
            i = exec_at
            rest = [a for a in args[i + 1:] if a not in (";", "+", "{}")]
            if rest and rest[0].rsplit("/", 1)[-1] == "rm" and (short_flags(rest) & {"r", "R"} or "--recursive" in rest):
                return "find -exec rm -r: targets are not visible to the guard; list them and move each to /tmp"
            reason = check(rest, depth + 1) if rest else None
            if reason:
                return reason
    if prog == "xargs":
        k = 0
        while k < len(args) and args[k].startswith("-"):
            k += 2 if args[k] in ("-n", "-I", "-J", "-L", "-P", "-s", "-E", "-R", "-S") else 1  # options with a value
        rest = args[k:]
        if rest and rest[0].rsplit("/", 1)[-1] == "rm" and (short_flags(rest) & {"r", "R"} or "--recursive" in rest):
            return "xargs rm -r: targets are not visible to the guard; move them to /tmp one by one"
    if prog == "docker":
        if re.search(r"\bvolume\s+(prune|rm)\b", joined) or "--volumes" in args:
            return "docker volumes may hold database data: no volume prune/rm and no --volumes"
        joined = " ".join(args)
        sub = [a for a in args if not a.startswith("-")]  # skips global options such as --context x
        compose_down = "compose" in sub and "down" in sub[sub.index("compose"):]
        container_rm = "rm" in sub and (sub.index("rm") == 0 or sub[sub.index("rm") - 1] in ("container",) or "container" not in sub)
        if (compose_down or container_rm) and "v" in short_flags(args):
            return "-v removes volumes, which may hold database data"
        if re.search(r"\bsystem\s+prune\b", joined):
            return "use docker image prune / builder prune with --filter until=720h, not system prune"
        if re.search(r"\b(image|builder)\s+prune\b", joined) and not docker_until_ok(joined):
            return "docker image/builder prune needs --filter \"until=720h\" (or longer, in hours)"
    if prog == "brew" and args[:1] == ["upgrade"]:
        names = [a for a in args[1:] if not a.startswith("-")]
        if "--formula" not in args or not names or "--cask" in args:
            return "brew upgrade only with --formula and an explicit list of names"
    if prog == "mac-ops":
        low = [a.lower() for a in args]
        sub = [a for a in low if not a.startswith("-")]
        if "monitor" in sub and "kill" in sub[sub.index("monitor") + 1:]:
            return "mac-ops monitor kill is the user's to run in their own terminal"
        if "purge" in sub and any(a.startswith("--a") or a == "-a" for a in low):  # fail closed on --all and abbreviations
            return "mac-ops purge --all deletes unexpired trash: the user's to run in their own terminal"
    if prog == "pkill" and "f" in flags:
        return "pkill -f matches command lines (your own shell too): match by executable and kill -TERM one PID"
    if prog in ("kill", "killall", "pkill") and is_kill_signal(args):
        return "use kill -TERM, never -KILL"
    if prog == "security":
        if args[:1] == ["dump-keychain"] and "d" in flags:
            return "security dump-keychain -d prints secrets"
        if args[:1] and args[0] in ("delete-generic-password", "delete-internet-password") and "-a" not in args:
            return "keychain delete needs -a <account> (otherwise the first match is deleted)"
    if prog == "softwareupdate" and ("--install" in args or "i" in flags):
        return "list updates only: never softwareupdate --install"
    if prog == "tmutil" and args[:1] and args[0] in ("delete", "deletelocalsnapshots", "thinlocalsnapshots"):
        return "never delete Time Machine snapshots"
    return None


def main():
    try:
        data = json.load(sys.stdin)
    except ValueError:
        return 0
    if data.get("tool_name") != "Bash" or not active():
        return 0
    command = (data.get("tool_input") or {}).get("command") or ""
    # Also judge what runs inside $(...) and backticks, e.g. echo `rm -rf ~/x`
    inner = re.findall(r"`([^`]*)`|\$\(([^()]*)\)", command)
    pieces = [command] + [a or b for a, b in inner]
    for words in (w for piece in pieces for w in simple_commands(piece)):
        if len(words) > MAX_WORDS:  # fail closed instead of risking the hook timeout
            print("mac-optimize guard blocked: a single command of more than %d words is not checked; split it" % MAX_WORDS, file=sys.stderr)
            return 2
        reason = check(words)
        if reason:
            print("mac-optimize guard blocked: " + reason, file=sys.stderr)
            return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
