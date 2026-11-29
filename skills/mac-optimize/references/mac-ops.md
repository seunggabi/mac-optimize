# Companion tool: mac-ops

Read this file when `command -v mac-ops` succeeds or Team 3 finds `com.mac-ops.cleanup`. The mac-ops commands that never run without a pick are in the Data-loss rules of SKILL.md.

[mac-ops](https://github.com/seunggabi/mac-ops) does the unattended side of this job: a zsh CLI (installed with Homebrew) whose LaunchAgent cleans caches, temp files, logs, and leftovers of removed apps every hour, into its own trash with a 72-hour restore. This skill is the interactive pass: diagnosis, decisions, and anything that needs the user.

Behaviour differs by version, so read `mac-ops version` first and apply only the lines for that version or older.

## Phase 1: what to read

- `runs`, `restore --run`, and the health lines of `status` exist from 1.5.0. Run `mac-ops status` (read-only; an `[ALERT]` first line means the last scheduled run failed or is overdue, and a BROKEN or STALE agent line comes with the command that fixes it) and `mac-ops config` (every setting with its source)
- Run `mac-ops run --dry-run` here, in Phase 1, and keep the list of paths it would move for Team 1's prompt (Team 1 does not run its own preview, which would contend with Team 3's for the run lock). In the Phase 1 summary, name the areas both mac-ops and Team 1 would clean
- Report every setting that moves settings or ends processes: `DataAction` set to `trash`, an `Action` set to `term` or `prune`, or the `brew` module enabled
- `status` from 1.5.2 has a `Version:` line (the version of the last real run or purge). When it differs from `mac-ops version`, the next real purge is the first of a new version: see "Trash expiry" below
- `status` and `list-trash` from 1.5.2 count items whose restore was refused because the original exists again. Report the count: each is a second copy the user may still want to compare
- `status` from 1.5.3 prints `Ignored: N index record(s)` only when N is above zero: index records mac-ops quarantines (their trash path is not inside the trash), never purged or restored by `--run`. Report the line; do not edit the index
- From 1.5.3 `status` and `list-trash` print sizes as "1.5 GB" (before: "1.5GB"). Parse both forms
- From 1.5.4 `status` prints `Timed out: <modules>` when the last run stopped file modules at `ParallelTimeoutSeconds` (manifest `timed_out_modules`, `[]` when none). Each got SIGTERM, then SIGKILL after a 5 s grace (`MAC_OPS_PARALLEL_KILL_GRACE_SECONDS`, environment only). Report the line: those modules did not finish that run
- From 1.5.4 (`mac-ops help` lists `mcp`) the `mac-ops mcp` server is read-only, for a client without a shell. Its tools are `status`, `config`, `runs` (`count`, 1 to 1000), `list-trash` and `run-dry-run`, the same commands as above. `run-dry-run` holds the run lock while it runs, so a scheduled run starting then is skipped
- From 1.5.4 a WARN `Module <name> failed (exit status N)` names a module that returned non-zero; the run's exit status is unchanged, so it is not a failed run. Report the module
- A failed last run: read the log. From 1.5.3 an ignore file (`~/.mac-ops/ignore`) that exists but cannot be read, or a directory or dangling symlink in its place, stops the run before any module with an ERROR naming the file (before: a shell redirection error). Report the fix; do not change permissions yourself
- The launchd logs are in `~/.mac-ops/.logs` (`launchd-stdout.log`, `launchd-stderr.log`, `monitor-*.log`). From 1.5.3 each is renamed to `<name>.1` above 5 MB, so read `<name>.1` too when looking back

## Reading what it moved

- The cleaned-item count is items moved to its trash, one per path whatever it holds. From 1.5.3 cache and dev count the same way (before, cache counted every file inside a moved directory and dev one per tool). Do not compare counts across that upgrade
- From 1.5.3 browser caches move only when nothing inside was modified or read for `Modules.browser-cleanup.MaxAgeDays` days (default 30; before: no age limit while the browser was not running)
- From 1.5.3 an installed app also protects caches of the same vendor prefix (`com.example.*`) and its sub-identifiers, and the log module keeps the logs of running apps. A cache of an installed or running app that mac-ops moved after that version is a finding to report
- `purge` deletes only expired items, on every version. No mac-ops command empties the whole trash; never delete `~/.mac-ops/.trash` by hand

## Previewing a run

`mac-ops run --dry-run` moves and signals nothing. When another run holds the lock it previews nothing: from 1.5.2 it prints "Nothing was previewed: run PID <pid> holds the run lock" on stderr and exits 1; 1.5.0 and 1.5.1 exit 0 with an empty preview. That is not a failure of the preview: read `Run lock:` in `mac-ops status`, wait until it says `none`, and preview again. Never remove the lock or end the holder.

## Trash expiry and the clone rule

- Every real run and `purge` deletes what has expired (72 hours after the move)
- From 1.5.2 the first real purge pass of a different version (upgrade, downgrade, or the first after upgrading from 1.5.1 or earlier, which the notice calls "an unknown earlier version") keeps the items due in that pass 24 more hours, once per item, and warns and notifies once. When that cannot be saved, only items due less than 24 hours ago are kept, for that pass
- From 1.5.3 a purge pass more than 48 hours after the previous one, with more than half the trash due, keeps the due items 24 more hours, once per item. It is off on the first pass after upgrading (no recorded pass time) and whenever the gap or the share is below that
- Why SKILL.md still says clone before upgrade, reinstall, or restart: both delays apply once per item, last 24 hours, and need the purging version to be 1.5.2 or later. A same-version reinstall or restart, an item already postponed, and a change to a version below 1.5.2 purge on the old schedule, and the 24 hours can pass before anyone compares. The notice says what expires; the clone is what keeps it

## Undoing one of its runs

`mac-ops runs` lists each run with how many settings and app-data items it moved. After "Compare before restoring", and only for what the user picks: `mac-ops restore --run <run-id> --dry-run`, then the same without `--dry-run`. A refused item (original exists again) is working as intended: from 1.5.2 it stays in the trash a full retention period from the refusal and the log says until when and where. Compare it in place. Before 1.5.3 `restore -h` takes `-h` as a path; read help with `mac-ops help`.

## Recommending, installing, removing

- **When to recommend installing it** (Phase 4, further recommendations): the caches and logs this run cleaned will grow back, the user wants that upkeep without asking, and no other scheduled cleaner is active (two cleaners make every finding ambiguous). Steps: `brew install seunggabi/tap/mac-ops`, `mac-ops run --dry-run` and read the list, then `mac-ops install`. By default it moves only caches, temp files, logs, and the caches and saved window state of removed apps; their settings and data folders are reported, not moved
- From 1.5.3 a failed `install` or `monitor setup` puts the previous agent back (or removes the new plist on a first install). On older versions check `mac-ops status` for a BROKEN agent line after a failure
- **Removing it** is the user's pick: `mac-ops uninstall` removes the cleanup agent only; `mac-ops monitor unsetup` removes the monitor agent. From 1.5.2 `uninstall.sh` in a source checkout does both and exits 1 naming what was not removed. From 1.5.3 `uninstall` and `monitor unsetup` exit 1 and keep the plist when the agent is still loaded. `~/.mac-ops` (trash, logs, config) is always kept
- **After upgrading it**: `mac-ops status` still shows the last run of the old version until the next hourly run. Read `mac-ops runs` after that run before calling the upgrade verified; a preview and a start check prove less than the first scheduled run does
- **Process killers**: from 1.5.2 zombie and orphan signal nothing when the protected-process or ignore check is unavailable ("protected process check unavailable" / "user ignore check unavailable"; from 1.5.3 also "user ignore rules not loaded"), and `monitor kill` skips security software and the shell it runs from and its parents. Such a log line is a refusal, not a malfunction to fix
- **`monitor kill` is the user's to run**: it asks which PIDs to end, and from 1.5.4 it refuses every PID in the caller's process group or on the caller's terminal, and every PID when the shell has no controlling terminal, which includes a coding-agent tool shell. Never run it from this skill: give the user the line `mac-ops monitor kill` to run in a Terminal window of their own, other than the target's terminal. In Claude Code `! mac-ops monitor kill` is the shortcut; if it says the shell has no controlling terminal, use a Terminal window. Never work around a refusal (no pty wrapper such as `script`, no other shell, no `kill` in its place)
