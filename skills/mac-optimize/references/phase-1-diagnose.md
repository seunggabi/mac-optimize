# Phase 1: diagnose system state (do this yourself)

Read this file at the start of Phase 1. SKILL.md lists the phases; this file says what Phase 1 runs and how to summarize it.

Get a quick picture of the system. Run these **in parallel**:

```bash
# CPU / memory summary
top -l 1 -n 0 | head -12

# Disk usage
df -h / /System/Volumes/Data

# Total RAM and VM stats
echo "Total RAM: $(( $(sysctl -n hw.memsize) / 1073741824 )) GB"
vm_stat | head -10
sysctl vm.swapusage
memory_pressure | tail -1
vm_stat | grep -E "Anonymous|File-backed|occupied by compressor"   # app memory / file cache / compressed

# Top memory processes (-m sorts by memory; -r would sort by CPU)
ps -eo pid,rss,comm -m | head -20

# Top CPU processes (ps %CPU is a lifetime average; use top for the current load)
top -l 2 -n 10 -o cpu -stats pid,cpu,mem,command | tail -11

# Cache directory sizes
du -sh ~/Library/Caches/*/ 2>/dev/null | sort -hr | head -15

# Login items
osascript -e 'tell application "System Events" to get the name of every login item'

# LaunchAgents
ls ~/Library/LaunchAgents/ 2>/dev/null
ls /Library/LaunchAgents/ 2>/dev/null
ls /Library/LaunchDaemons/ 2>/dev/null

# Running non-Apple services
launchctl list | grep -v "com.apple" | grep -v "^\-" | head -30
```

Summarize the diagnosis for the user as tables:
- CPU: idle %, load average
- Memory: total, app memory (anonymous pages), file cache (file-backed pages), compressor size, swap used, free percentage from `memory_pressure`. "Used" in `top` includes the file cache, which macOS gives back on demand: 24GB "used" on a 32GB machine was 7.8GB of cache with pressure normal. Call memory a problem only when the free percentage is low or swap is growing
- Disk: total, used, free, and the disk pressure. Pressure is **low** when the Data volume (`df -k /System/Volumes/Data`) has at least 100 GB free or at least 20% of its size free, and **high** otherwise. State it with the numbers in one line ("Disk pressure: low, 642 GB free (69%)"); Phase 2 passes it to Team 1
- Top 5 resource consumers
- Largest caches
- mac-ops, when installed: the health lines of `mac-ops status` and every setting that `references/mac-ops.md` says to report
