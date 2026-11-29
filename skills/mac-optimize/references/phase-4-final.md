# Phase 4: the final report

Read this file at Phase 4 (and for the `score` scope, which prints only section 9).

When everything is done, update the run record (`teams_finished`, `picks`, `df_after`, `finished`), remove the guard marker (`rm -f ~/.mac-optimize/active`), and write the final report in this format:

```
## Final system optimization report

### 1. Disk cleanup
| Action | Size | Counted in real free space |
|--------|------|----------------------------|
| ... | ... | yes / waiting in /tmp |
| **Real free space gained (by df)** | **XXX GB** | |

### 2. Homebrew packages
- Upgraded: N
- Not done (manual): ...
- brew doctor: ...

### 3. Services
| Service | Action |
|---------|--------|
| ... | ... |

### 4. System state (Before → After)
| Item | Before | After |
|------|--------|-------|
| CPU idle | X% | Y% |
| Load Avg | X | Y |
| Free memory / swap used | X GB | Y GB |
| Disk free | X GB | Y GB |

### 5. System health
| Check | Result |
|-------|--------|
| macOS updates / volume / SMART / battery / uptime | ... |

### 6. Further recommendations (manual)
| Priority | Item | Expected effect |
|----------|------|-----------------|
| ... | ... | ... |

### 7. Before you use it again
| Removed | Run this first |
|---------|----------------|
| ... | ... |

### 8. Not verified
- ...

### 9. Score (the skill's own estimate)
| Area | Weight | Score | The one fact that set it |
|------|--------|-------|--------------------------|
| Disk | 20 | ... | ... |
| Memory | 20 | ... | ... |
| Security | 20 | ... | ... |
| Backup and recovery | 15 | ... | ... |
| Auto-start and leftovers | 15 | ... | ... |
| Development environment | 10 | ... | ... |
| **Total** | **100** | **...** | |

What blocks a higher score, and who has to do it:
- ...
```

The weights in section 9 are fixed; do not change them between runs. Under the table, name each thing that blocks a higher score and who has to do it (for example: no backup destination needs an external disk from the user; an OS update needs a restart). Some points cannot be earned by the skill at all: in one run three of the missing points were of that kind.

Recommending mac-ops in section 6: recommend installing it when the caches and logs this run cleaned will grow back, the user wants that upkeep without asking, and no other scheduled cleaner is active (two cleaners make every finding ambiguous). Give the steps: `brew install seunggabi/tap/mac-ops`, `mac-ops run --dry-run` and read the list, then `mac-ops install`. By default it moves only caches, temp files, logs, and the caches and saved window state of removed apps; their settings and data folders are reported, not moved
