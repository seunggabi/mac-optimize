# Phase 2: parallel agent teams

Read this file right before launching the teams. SKILL.md lists the phases; this file says how each team prompt is built.

Launch the teams of the scope (all five for full, `report`, `dry-run` and `score`) **at the same time** in the background, and set `teams_launched` in the run record as you launch them.

An agent sees only the prompt you write for it, so a team prompt is built from files, never from the one-line purposes below. Right before launching team N, read its file and build the prompt from, in this order:
1. a first line stating the scope from Invocation (full, a focus word, `report`, `dry-run`, or `score`); for Team 1 also the disk pressure from Phase 1 (`low` when the Data volume has at least 20% and at least 100GB free, both on purpose so that a small disk never counts as low; otherwise `high`) and, when mac-ops cleans on schedule (`mac-ops status` shows the `com.mac-ops.cleanup` agent loaded; being installed is not enough), its enabled modules from `mac-ops config` and the paths its Phase 1 preview listed; then the whole of `team-N-*.md` (table below), minus every task that changes the machine when the scope is `report`, `dry-run`, or `score`
2. the whole of `rules.md` (Core principles and Data-loss rules in full)
3. the security keyword list (end of SKILL.md)
4. the whole of `recipes.md`; for `report`, `dry-run`, and `score`, preceded by the line "These recipes are reference only: run none of them."
5. a hard limit for the final report

If a team file cannot be read, do not launch that team; say which file is missing.

Give every agent a hard limit for its final report (for example "under 600 words, tables only, at most 15 rows"). An analysis agent with no limit can exceed the output cap and fail with nothing returned.

| Team | File | Purpose |
|---|---|---|
| 1 cache-cleaner | `team-1-cache.md` | Caches, old logs, JetBrains leftovers; lists the user temp directory |
| 2 brew-updater | `team-2-brew.md` | Safe formula upgrade, autoremove, cleanup, doctor |
| 3 service-optimizer | `team-3-services.md` | Services, long-running processes, agent sessions, Docker memory, dead auto-start items, scheduled cleaners (report only) |
| 4 disk-analyzer | `team-4-disk.md` | Large folders, Docker disk use, unused apps, stale build output, broken virtualenvs (read-only) |
| 5 system-health | `team-5-health.md` | Updates, volumes, backup, firewall, secrets in startup files, uptime, battery (read-only) |
