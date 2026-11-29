# Shell recipes for every team

Pasted into every team prompt, and read by the main agent before its own moves in Phase 3. Each pattern went wrong in a real run.

### Safe deletion
```bash
# Prefer the cache manager's command (brew cleanup belongs to Team 2 only)
pip cache purge
npm cache clean --force

# No manager: move to /tmp
mkdir -p "/tmp$HOME/Library/Caches"
mv ~/Library/Caches/SomeApp "/tmp$HOME/Library/Caches/SomeApp"

# Avoid collisions (add a timestamp when the target exists)
mv ~/some/path "/tmp$HOME/some/path_$(date +%Y%m%d_%H%M%S)"

# Record every move in moved.txt: one line per move, the destination without its /tmp prefix
# (the source path, plus the timestamp suffix when one was added). The emptying loop matches
# these lines exactly, so never write "src -> dst" or a note on the same line
dst="/tmp$HOME/some/path_20261129_143022"
printf '%s\n' "${dst#/tmp}" >> "$HOME/.mac-optimize/rebuild/$(date +%Y%m%d)/moved.txt"
```

### Emptying approved /tmp paths
```bash
# One path at a time, with the literal /tmp prefix the guard hook expects. approved.txt (in the
# run's record directory) holds the paths the user approved; each must also be in moved.txt,
# be non-empty, and be at least three levels deep, so an empty line never becomes "/tmp"
D="$HOME/.mac-optimize/rebuild/$(date +%Y%m%d)"
while IFS= read -r p; do
  [ -n "$p" ] && [ "$(printf '%s' "$p" | tr -cd / | wc -c)" -ge 3 ] && grep -qxF -- "$p" "$D/moved.txt" || { echo "skip: [$p]"; continue; }
  [ -e "/tmp$p" ] && rm -rf -- "/tmp$p" && echo "deleted: /tmp$p"
done < "$D/approved.txt"
```

### Run record (start of Phase 1, updated after Phase 2 and Phase 4)
```bash
SCOPE="full"   # the scope from Invocation: full, a focus word, report, dry-run, score
D="$HOME/.mac-optimize/rebuild/$(date +%Y%m%d)"; mkdir -p "$D"; RUN="$D/run-$(date +%H%M%S).json"
touch "$HOME/.mac-optimize/active"   # turns the guard hook on; Phase 4 removes it with rm -f
printf '{"started":"%s","scope":"%s","teams_launched":[],"teams_finished":[],"picks":[],"df_before":"%s","df_after":null,"finished":null}\n' \
  "$(date -u +%FT%TZ)" "$SCOPE" "$(df -h /System/Volumes/Data | awk 'NR==2{print $(4)}')" > "$RUN"
# Update a field later with plutil (it edits JSON in place), for example:
plutil -replace teams_finished -json '[1,4,5]' "$RUN"
plutil -replace df_after -string "$(df -h /System/Volumes/Data | awk 'NR==2{print $(4)}')" "$RUN"
plutil -replace finished -string "$(date -u +%FT%TZ)" "$RUN"   # Phase 4 only
```

### Looping over a list in zsh
```bash
# zsh does not word-split $VAR. Use an array for lists
T=(101 102 103); for p in $T; do kill -TERM $p; done   # correct
T="101 102 103"; for p in $T; do kill -TERM $p; done   # loops once and fails
```

### Checking whether something is running
```bash
# Inside a loop, ps | grep "$name" matches the grep itself, so everything looks "running".
# Build the running list once first, then compare against it
RUN=$(ps -eo command | grep -v grep | grep -o "_npx/[a-f0-9]\{8,\}" | sort -u)
case "$RUN" in *"$h"*) echo "skip $h";; esac
```

### Checking that something exists in zsh
```bash
# A glob with no match aborts the whole command, so `ls /Applications/Foo* /Applications/Bar.app`
# prints an error and checks nothing. Test each path on its own
for a in "zoom.us.app" "Charles.app"; do
  for d in /Applications "$HOME/Applications"; do [ -e "$d/$a" ] && echo "installed: $d/$a"; done
done
```
