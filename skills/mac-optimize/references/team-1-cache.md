# Team 1: cache-cleaner (caches and temp files)

This file is the body of Team 1's prompt. Core principles and Data-loss rules (`references/rules.md`) and the security keyword list from SKILL.md are pasted into the same prompt, and the prompt states the scope in its first line; where this file seems to allow more, they and the scope win.

When the prompt names mac-ops modules that are enabled, skip the tasks it says they replace and report them as "left to mac-ops" (`references/mac-ops.md`, "Two cleaners"). Everything else below still runs.

Tasks:
- `pip cache purge`
- `npm cache clean --force`
- Move log files older than 30 days in `~/Library/Logs` to `/tmp/`
- Clean browser caches (Whale, Chrome, and so on) by moving them to `/tmp/`
- Clean the safe parts of JetBrains Toolbox caches (download, temp). Never move `~/Library/Caches/JetBrains/Toolbox/backup` or the cache directory of an older IDE version (`~/Library/Caches/JetBrains/<Product><older version>`), whenever the update happened: they are the rollback. Report each with its size, the builds or version it holds (`ls`), and the installed version of that IDE, for the Phase 3 question
- In `~/Library/Logs/JetBrains`, move log directories of versions lower than the installed one, and of products that are not installed, to `/tmp/` (read the installed version with `defaults read "<app>/Contents/Info.plist" CFBundleShortVersionString`)
- In the user temp directory (`getconf DARWIN_USER_TEMP_DIR`), list the largest top-level items with their size and modification time. Report only; do not move anything there (sockets, `TemporaryItems`, `com.apple.*`, and `*.code_sign_clone` entries can belong to live daemons or updaters)
- Measure size before and after each task

Notes:
- Keep core IDE caches (indexes and the like)
- Do not run brew commands (they collide with Team 2's upgrade lock; Team 2 runs cleanup after the upgrade)
- Before calling something an "old version cache", check whether the app is installed (`/Applications`, `~/Applications`). The cache of an installed version is not old
