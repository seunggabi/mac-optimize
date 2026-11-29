# mac-optimize

A Claude Code skill that checks and cleans up a macOS system with you: it diagnoses memory, CPU, disk, services and auto-start items, cleans what is safe to clean, asks you about everything else, and ends with a before/after report and a 100-point score.

Want unattended hourly cleanup instead of a one-time checkup? See [mac-ops](https://github.com/seunggabi/mac-ops).

## Install

```bash
npx -y skills add seunggabi/mac-optimize -g -a claude-code -y   # for your user, all projects
npx skills add seunggabi/mac-optimize                            # into the current project only
```

### Manual install

```bash
git clone https://github.com/seunggabi/mac-optimize.git
mkdir -p ~/.claude/skills
ln -s "$(pwd)/mac-optimize/skills/mac-optimize" ~/.claude/skills/mac-optimize
```

The link points at the whole `skills/mac-optimize` folder, so `references/` comes with it. When copying by hand, copy the folder, not `SKILL.md` alone.

### Layout

```
skills/mac-optimize/
|-- SKILL.md                    # always loaded (about 12 KB): invocation, short-form rules, phase list
|-- hooks/guard.py              # PreToolUse guard for the command-level bans (see Guard hook)
`-- references/                 # loaded only at the step that needs it
    |-- rules.md                # Core principles and Data-loss rules in full; pasted into every team prompt
    |-- phase-1-diagnose.md     # Phase 1 commands and summary tables
    |-- phase-2-teams.md        # how each team prompt is built
    |-- team-1-cache.md         # prompt body of each Phase 2 team
    |-- team-2-brew.md
    |-- team-3-services.md
    |-- team-4-disk.md
    |-- team-5-health.md
    |-- recipes.md              # shell patterns pasted into every team prompt
    |-- follow-up.md            # Phase 3: how to carry out each step and each pick
    |-- post-check.md           # Phase 3 step 8
    |-- phase-4-final.md        # Phase 4 report format and score weights
    `-- mac-ops.md              # only when mac-ops is installed
```

### Guard hook

`hooks/guard.py` blocks the commands the Data-loss rules forbid (recursive `rm` outside `/tmp`, Docker volume prunes, bare `brew upgrade`, `pkill -f`, `kill -9`, `security dump-keychain -d`, `softwareupdate --install`, Time Machine snapshot deletion, `mac-ops purge --all`, `mac-ops monitor kill`). It acts only during a run: the skill creates `~/.mac-optimize/active` in Phase 1 and removes it at the end, and a marker older than 12 hours is ignored, so the hook never gets in the way of other work. If a run stops before its end, the marker keeps the guard on for up to 12 hours in every session; delete `~/.mac-optimize/active` yourself to end it sooner. `SKILL.md` registers it in its frontmatter when the skill is invoked. Claude Code does not document whether a skill's hooks reach the agents the skill launches, so for the five Phase 2 teams add it to `~/.claude/settings.json` too (settings hooks apply to subagents):

```json
{
  "hooks": {
    "PreToolUse": [
      { "matcher": "Bash",
        "hooks": [{ "type": "command", "command": "g=~/.claude/skills/mac-optimize/hooks/guard.py; [ -f \"$g\" ] && command -v python3 >/dev/null || exit 0; exec python3 \"$g\"" }] }
    ]
  }
}
```

The wrapper lets everything through when the skill folder or `python3` is missing, so a removed skill never blocks Bash. It is a best-effort check of each simple command (loop and `if` bodies, `sh -c` strings, `find -delete`, `find -exec rm`, `xargs rm` included), not a sandbox: it does not look inside `eval` or scripts. `sh tests/test_guard.sh` checks it with sample commands and runs none of them.

`SKILL.md` keeps a short form of every rule that prevents data loss (Core principles and Data-loss rules), so every invocation sees them. The full text, with the reasons and the evidence from real runs, is `references/rules.md`: the skill reads it before the first step that changes the machine and pastes it into every team prompt. The other reference files repeat some of them at the step where they apply, and otherwise hold only the details of actions that cannot be reached without reading them (a team's tasks, the recipe for a pick).

## Command usage

Type `/mac-optimize`, or just describe the problem: phrases such as "mac is slow", "disk cleanup", "out of memory", "clear cache" or "system check" start it too, and so do the Korean ones in [SKILL.md](skills/mac-optimize/SKILL.md) (for example 맥 느려, 디스크 정리, 시스템 점검).

| Invocation | What it does | Example |
|---|---|---|
| `/mac-optimize` | Full workflow: diagnose, five parallel teams, your picks, final report | `/mac-optimize` |
| `/mac-optimize <focus>` | Diagnose, then only the matching team and its follow-up: `disk`, `memory`, `brew`, `services`, `security` / `health` | `/mac-optimize disk` |
| `/mac-optimize score` | Diagnose and run the five teams with every cleanup removed, then print only the score table and what blocks a higher score; changes nothing | `/mac-optimize score` |
| `/mac-optimize report` | Diagnose, run the five teams with every cleanup removed, and print the full report of what it would do; changes nothing (same: `dry-run`) | `/mac-optimize report` |
| `/mac-optimize help` | Print the usage summary and stop (same: `usage`, or the same request in Korean) | `/mac-optimize help` |
| `/mac-optimize <anything else>` | Read as a free-text request; a question gets an answer, not a cleanup | `/mac-optimize why is swap so high?` |

## What it does

| Phase | What happens |
|---|---|
| 1. Diagnose | CPU, memory, swap, disk, caches and auto-start items, as tables |
| 2. Five teams in parallel | cache-cleaner, brew-updater, service-optimizer, disk-analyzer (read-only), system-health (read-only) |
| 3. Your picks | One question with everything that needs your decision, then only what you picked |
| 4. Report | Before/after numbers, what to run before using removed things again, what was not verified, and the score |

## Usage examples

**Start a full check** when the Mac feels slow or the disk is nearly full:
```
/mac-optimize
```

**Answer the follow-up picks.** After the teams finish, it lists what it only reported (running services, Docker, idle coding-agent sessions, old build output, unused apps, duplicate runtimes, dead auto-start items, scheduled cleaners, plaintext secrets) in one question. Name what to act on and leave the rest:
```
Stop redis. Prune Docker images older than 30 days. Remove the node_modules of the two
archived projects. Leave the agent sessions and the apps alone.
```

**Look without changing anything**, for example on a work machine:
```
/mac-optimize report
```

**Find your records.** Every run keeps the list of moved paths and the rebuild recipes (Python version and package list of each removed virtualenv) in `~/.mac-optimize/rebuild/<YYYYMMDD>/`, outside `/tmp`, so they survive a reboot, with a `run-<HHMMSS>.json` per run (scope, teams, picks, free space before and after):
```bash
ls ~/.mac-optimize/rebuild/
```

**Run it again later.** The score weights are fixed, so the section 9 tables of two reports can be compared line by line. A second run on the same day does not repeat finished cleanups; it re-measures and looks only at what was not examined yet:
```
/mac-optimize score
```

## Sample report (example)

The last part of a final report. The numbers are invented; the structure is what the skill prints.

```
### 9. Score (the skill's own estimate)
| Area                     | Weight | Score | The one fact that set it                     |
|--------------------------|--------|-------|----------------------------------------------|
| Disk                     | 20     | 17    | 58 GB free after cleanup (df)                |
| Memory                   | 20     | 16    | Pressure normal, swap 1.2 GB                 |
| Security                 | 20     | 15    | Firewall off                                 |
| Backup and recovery      | 15     | 5     | No Time Machine destination                  |
| Auto-start and leftovers | 15     | 13    | 2 dead LaunchAgents left for the user        |
| Development environment  | 10     | 9     | All dev commands resolve                     |
| **Total**                | **100**| **75**|                                              |

What blocks a higher score, and who has to do it:
- No backup destination: needs an external disk from you
- Firewall: turn it on in System Settings (your decision)
```

## Safety rules

- Never uses `rm -rf`. It runs a cache manager's own command or moves the target to `/tmp$HOME/...`. The guard hook blocks the forbidden commands even if an agent misreads a rule.
- With plenty of free space it moves nothing: it runs the cache managers' own commands and asks you about the rest, because a move to `/tmp` frees nothing and a reboot deletes it.
- Never touches security software (VPN, antivirus, DLP, certificate tools).
- Does not run `sudo`, install macOS updates, upgrade casks, stop services, prune Docker, or end processes on its own. It lists them and acts only on what you pick. An admin action you picked runs through a macOS password dialog, after it shows you the script. A plaintext secret is reported with its value masked.
- Keeps the list of moved paths and the rebuild recipes in `~/.mac-optimize/rebuild/<date>/`, so they survive the reboot that empties `/tmp`.
- `/tmp` is on the same volume, so moving files there does not free space. It asks before emptying it.
- Free space is verified with `df`, because a `du` figure is not always reclaimable (APFS clones).

## Related

[mac-ops](https://github.com/seunggabi/mac-ops) is the companion tool for unattended upkeep: a zsh CLI that cleans caches, temp files, logs, and leftovers of removed apps every hour from launchd, into its own trash with a 72-hour restore. This skill does the interactive part: a one-off diagnosis, the decisions only you can make, and a before/after report. When mac-ops is installed, the skill reads its version and `mac-ops help` first (flags, defaults and modules come from mac-ops itself and its README, not from a copy in this skill), then `status`, `config`, `runs` and `list-trash`, and previews its next run with `mac-ops run --dry-run`; it reports any setting that moves settings or ends processes. Every mac-ops command that changes something (`run`, `purge`, `restore`, `install`, `uninstall`, `monitor setup` / `unsetup`) runs only when you pick it, `monitor kill` and `purge --all` only in your own terminal (the skill gives you the line), and `restore --run` only after comparing the trashed copy with the live one. When mac-ops is not installed, the report recommends it if the caches and logs it cleaned will grow back and no other scheduled cleaner is active.

```bash
brew install seunggabi/tap/mac-ops
```

## Star History

[![Star History Chart](https://api.star-history.com/svg?repos=seunggabi/mac-optimize&type=Date)](https://star-history.com/#seunggabi/mac-optimize&Date)

## License

MIT
