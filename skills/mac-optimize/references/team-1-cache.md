# Team 1: cache-cleaner (caches and temp files)

This file is the body of Team 1's prompt. Core principles and Data-loss rules (`references/rules.md`) and the security keyword list from SKILL.md are pasted into the same prompt, and the prompt states the scope in its first line; where this file seems to allow more, they and the scope win.

Tasks:
- `pip cache purge`
- `npm cache clean --force`
- Move log files older than 30 days in `~/Library/Logs` to `/tmp/`
- Clean browser caches (Whale, Chrome, and so on) by moving them to `/tmp/`
- Clean the safe parts of JetBrains caches: `Toolbox/temp`, and in `Toolbox/download` only regular `*.dmg` files not modified (by the newer of mtime and ctime) within 7 days and not held open, because a recent one can be a download in progress. When mac-ops cleans on schedule with `cache-cleanup` enabled, leave `Toolbox/download` to it (mac-ops from 2.0.1 moves those DMGs itself, with the same age rule) and report it as "left to mac-ops". Never move `Toolbox/backup` or the cache folders of an older version next to the installed one (Data-loss rules): report their sizes for the Phase 3 question
- In `~/Library/Logs/JetBrains`, move log directories of versions lower than the installed one, and of products that are not installed, to `/tmp/` (read the installed version with `defaults read "<app>/Contents/Info.plist" CFBundleShortVersionString`)
- In the user temp directory (`getconf DARWIN_USER_TEMP_DIR`), list the largest top-level items with their size and modification time. Report only; do not move anything there (sockets, `TemporaryItems`, `com.apple.*`, and `*.code_sign_clone` entries can belong to live daemons or updaters)
- Measure size before and after each task

Disk pressure and mac-ops (from the prompt's first line):
- Disk pressure `low`: run only the manager commands (`pip cache purge`, `npm cache clean --force`) and move nothing. List every other candidate with its path, size, and why it is safe, for the Phase 3 question. Moving to `/tmp` frees nothing on the same volume and a reboot deletes the only copy, so with ample space a move only adds risk (4.9GB moved with 642GB free changed nothing in `df`)
- mac-ops cleaning on schedule (the prompt then lists its enabled modules; without that line Team 1 runs in full): skip every path in the mac-ops preview list from the prompt (mac-ops moves it within the hour into its own trash with a restore, and two cleaners on one path make findings ambiguous), skip `~/Library/Logs` when `log-cleanup` is enabled, skip browser caches when `browser-cleanup` is enabled, and skip `pip cache purge` and `npm cache clean --force` when `dev-cleanup` is enabled. Name each skipped area in the report as "left to mac-ops". Do not run `mac-ops run --dry-run` yourself (Team 3 previews at the same time and the run lock refuses a second one); if the prompt has no preview list, skip the areas of the enabled modules instead

Notes:
- Keep core IDE caches (indexes and the like)
- Do not run brew commands (they collide with Team 2's upgrade lock; Team 2 runs cleanup after the upgrade)
- Before calling something an "old version cache", check whether the app is installed (`/Applications`, `~/Applications`). The cache of an installed version is not old
