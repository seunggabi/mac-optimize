# Companion tool: mac-ops

Read this file when `command -v mac-ops` succeeds or Team 3 finds `com.mac-ops.cleanup`. The mac-ops commands that never run without a pick are in the Data-loss rules of SKILL.md.

[mac-ops](https://github.com/seunggabi/mac-ops) does the unattended side of this job: a zsh CLI (installed with Homebrew) whose LaunchAgent cleans caches, temp files, logs, and leftovers of removed apps every hour, into its own trash with a time-limited restore. This skill is the interactive pass: diagnosis, decisions, and anything that needs the user.

This file uses only the commands that stay the same across mac-ops releases. Flags, defaults, module names and what each module moves are in the [mac-ops README](https://github.com/seunggabi/mac-ops#readme) and in `mac-ops help`; read them there, at run time, instead of relying on a copy here. When the installed help and this file seem to differ, the installed help describes the installed version.

## The commands this skill uses

| Command | Changes | Used for |
|---|---|---|
| `mac-ops version`, `mac-ops help` | nothing | which version is installed and which commands it has |
| `mac-ops status` | nothing | health of the last run and the agents, trash and disk |
| `mac-ops config` | nothing | every setting with its effective value and source |
| `mac-ops runs` | nothing | the recent runs, with how many settings and app-data items each moved |
| `mac-ops list-trash` | nothing | what its trash holds and when each item expires |
| `mac-ops run --dry-run` | nothing moved or signalled | what the next run would move |
| `mac-ops restore <path>`, `mac-ops restore --run <run-id>` | moves items back | only for what the user picks, `--dry-run` first |

If `mac-ops help` does not list `runs`, the installed version is older than this file assumes: report the version, read only its log (`~/.mac-ops/.logs`) and its trash listing, and recommend upgrading.

## Phase 1: what to read

- Run `mac-ops status` and `mac-ops config`. Report every line of `status` that is not routine: an `[ALERT]` first line (the last scheduled run failed or is overdue), a BROKEN or STALE agent line (it comes with the command that fixes it; running that command is the user's pick), and any count of items held back, ignored, refused, or timed out. Each is something the user may want to look at; quote it rather than interpreting it
- From `config`, report every setting that moves settings or data or ends processes: a data action set to `trash`, an action set to `term`, `prune` or another signal, and any module enabled that deletes permanently. Which modules do that is in the README's module table
- A failed last run: read its log in `~/.mac-ops/.logs` (also the rotated `<name>.1` files). Report the cause and its fix; do not change permissions, the ignore file, or the index yourself
- Parse sizes in both the "1.5GB" and "1.5 GB" forms

## Two cleaners: narrowing Team 1

Two cleaners working the same folders make every finding ambiguous. mac-ops cleans on schedule when `mac-ops status` shows the cleanup agent (`com.mac-ops.cleanup`) as loaded; `command -v mac-ops` alone does not mean anything is cleaned. Then read which modules are enabled from `mac-ops config` (the `Modules.<name>.Enabled` lines) and skip the Team 1 tasks that an enabled module covers:

| Enabled module | Team 1 task to skip |
|---|---|
| `log` | moving old log files in `~/Library/Logs` (the old-version folders in `~/Library/Logs/JetBrains` stay with Team 1) |
| `browser` | the caches of the browsers that module covers (the README names them); other browsers stay with Team 1 |
| `dev` | `pip cache purge` and `npm cache clean --force` |

The `cache` module keeps the caches of installed and running apps, so it replaces no Team 1 task. For a module not in this table, read what it covers in the README's module table before skipping anything. When the agent is not loaded, or `status` or `config` cannot be read, Team 1 runs in full. In the Phase 1 summary, report the overlap in one line: which modules are enabled and which Team 1 tasks they replace.

## Reading what it moved

- The cleaned-item count is not comparable across mac-ops versions: read `mac-ops runs` and the paths in `list-trash`, not the totals
- A cache or log of an installed or running app that mac-ops moved is a finding to report
- No command of this skill empties the mac-ops trash. Never delete `~/.mac-ops/.trash` by hand and never edit its index. Where `mac-ops help` lists `purge --all` (it deletes every item, expired or not, after a typed `yes` in a terminal), it is the user's to run in their own terminal, like `monitor kill`: give them the line, never run it from this skill, and never feed it input

## Previewing a run

`mac-ops run --dry-run` moves and signals nothing. When another run holds the lock it previews nothing (it says so, or prints an empty preview): that is not a failure of the preview. Read `Run lock:` in `mac-ops status`, wait until it says `none`, and preview again. Never remove the lock or end the holder.

## Trash expiry and the clone rule

Every real run and `purge` deletes what has expired. Versions differ in how long an item is kept and in when an expiry is postponed, and a version change can change the clock, so the delay you read today is not a promise. That is why SKILL.md says to clone a trashed copy that is waiting for a comparison into the record directory before mac-ops is upgraded, reinstalled, or started again: the clone is what keeps it.

## Undoing one of its runs

`mac-ops runs` lists each run. After "Compare before restoring", and only for what the user picks: `mac-ops restore --run <run-id> --dry-run`, then the same without `--dry-run`. A refused item (its original exists again) is working as intended: compare it in place; never move the live copy aside to let the restore through. Read help with `mac-ops help`, not `<command> -h`.

## Recommending, installing, removing

- **When to recommend installing it** (Phase 4, further recommendations): the caches and logs this run cleaned will grow back, the user wants that upkeep without asking, and no other scheduled cleaner is active (two cleaners make every finding ambiguous). Steps: `brew install seunggabi/tap/mac-ops`, `mac-ops run --dry-run` and read the list, then `mac-ops install`. By default it moves only caches, temp files, logs, and the caches and saved window state of removed apps; their settings and data folders are reported, not moved
- After a failed `install` or `monitor setup`, check `mac-ops status` for a BROKEN agent line
- **Removing it** is the user's pick: `mac-ops uninstall` removes the cleanup agent only; `mac-ops monitor unsetup` removes the monitor agent. `~/.mac-ops` (trash, logs, config) is kept. If either exits non-zero, report what it says was not removed
- **After upgrading it**: `mac-ops status` still shows the last run of the old version until the next hourly run. Read `mac-ops runs` after that run before calling the upgrade verified; a preview and a start check prove less than the first scheduled run does
- **Process killers**: a log line saying that a process check or the ignore rules were unavailable, and that nothing was signalled, is a refusal, not a malfunction to fix
- **`monitor kill` is the user's to run**: it asks which PIDs to end and refuses PIDs of the shell it runs from, its terminal, and a shell with no controlling terminal, which includes a coding-agent tool shell. Never run it from this skill: give the user the line `mac-ops monitor kill` to run in a Terminal window of their own, other than the target's terminal. In Claude Code `! mac-ops monitor kill` is the shortcut; if it says the shell has no controlling terminal, use a Terminal window. Never work around a refusal (no pty wrapper such as `script`, no other shell, no `kill` in its place)
- **The `mac-ops mcp` server**, where `mac-ops help` lists it, is read-only: its tools are the read-only commands above. Its dry-run tool holds the run lock while it runs, like `run --dry-run`
