#!/bin/zsh -f
# PreToolUse hook for the Bash tool: blocks the commands the mac-optimize
# Data-loss rules ban outright, so a prompt that was misread or truncated
# cannot run them. It is a backstop, not a sandbox: a command hidden in a
# script file, an osascript "do shell script" string or an encoding is not
# seen. The prose rules in SKILL.md and references/rules.md stay the rules.
#
# Input: the hook JSON on stdin (tool_name, tool_input.command).
# Output: exit 0 to allow; exit 2 with the reason on stderr to block.
# It never changes anything on disk.

emulate -L zsh
setopt extended_glob no_unset pipe_fail

block() {
  print -r -- "Blocked by the mac-optimize guard: $*. See the Data-loss rules in the mac-optimize skill (SKILL.md, references/rules.md); if the user picked this action, give them the command to run in their own terminal." >&2
  exit 2
}

input=$(cat)
tool=$(print -rn -- "$input" | /usr/bin/plutil -extract tool_name raw -o - - 2>/dev/null) || tool=""
[[ "$tool" == Bash ]] || exit 0
cmd=$(print -rn -- "$input" | /usr/bin/plutil -extract tool_input.command raw -o - - 2>/dev/null) ||
  block "the command could not be read from the hook input, so it was not checked"

home=${HOME:-}
record_root="$home/.mac-optimize/rebuild"

# The /tmp destinations recorded today and yesterday in moved.txt
# (references/recipes.md): "<original>\t<destination>", or, in older
# records, the original path alone (destination "/tmp<original>").
typeset -a allowed legacy
for day in $(date +%Y%m%d) $(date -v-1d +%Y%m%d); do
  f="$record_root/$day/moved.txt"
  [[ -r "$f" ]] || continue
  while IFS= read -r line || [[ -n "$line" ]]; do
    [[ -n "$line" ]] || continue
    if [[ "$line" == *$'\t'* ]]; then
      allowed+=("${line#*$'\t'}")
    else
      legacy+=("$line")
    fi
  done < "$f"
done

norm_tmp() {
  # /private/tmp and /tmp are the same directory; drop trailing slashes
  local p="$argv[1]"
  [[ "$p" == /private/tmp/* ]] && p="${p#/private}"
  while [[ "$p" == */ && "$p" != / ]]; do p="${p%/}"; done
  print -r -- "$p"
}

rm_target_ok() {
  local p="$argv[1]" a
  # expand only a leading ~ and $HOME; anything else unexpanded cannot be checked
  [[ "$p" == "~/"* ]] && p="$home/${p#\~/}"
  p="${p//\$\{HOME\}/$home}"
  p="${p//\$HOME/$home}"
  [[ "$p" == *[\$\`]* ]] && return 1
  [[ "$p" == *"/../"* || "$p" == *"/.." || "$p" == "../"* || "$p" == ".." ]] && return 1
  p=$(norm_tmp "$p")
  [[ "$p" == /tmp/?* ]] || return 1
  for a in $allowed; do
    [[ "$p" == "$(norm_tmp "$a")" ]] && return 0
  done
  for a in $legacy; do
    [[ "$p" == "/tmp$a" ]] && return 0
    [[ "$p" == "/tmp${a}_"[0-9](#c8)_[0-9](#c6) ]] && return 0
  done
  return 1
}

check_segment() {
  # raw: the words as written (quotes kept); w: the same words unquoted
  local -a raw w
  raw=("$@")
  w=("${(@Q)raw}")
  # drop leading variable assignments and command prefixes
  while (( $#w )); do
    case "$w[1]" in
      [A-Za-z_][A-Za-z0-9_]#=*) shift w; shift raw ;;
      sudo|command|builtin|exec|nohup|time|env|caffeinate|nice) shift w; shift raw
        # flags of sudo/env/nice (sudo -u x is not used by this skill)
        while (( $#w )) && [[ "$w[1]" == -* ]]; do shift w; shift raw; done ;;
      *) break ;;
    esac
  done
  (( $#w )) || return 0
  local name="${w[1]:t}" a
  local -a args rawargs
  args=("${(@)w[2,-1]}")
  rawargs=("${(@)raw[2,-1]}")

  case "$name" in
    bash|sh|zsh|dash|ksh)
      # an inline script: check its text as well
      local i
      for (( i = 1; i < $#args; i++ )); do
        if [[ "$args[i]" == -*c* && "$args[i]" != --* ]]; then
          check_command "$args[i+1]"
          break
        fi
      done ;;
    eval)
      check_command "${(j: :)args}" ;;
    xargs)
      for a in $args; do
        [[ "${a:t}" == rm ]] && block "rm run through xargs takes paths that cannot be checked"
      done ;;
    rm)
      local recursive=0 seen_dd=0 k
      local -a targets rawtargets
      for (( k = 1; k <= $#args; k++ )); do
        a="$args[k]"
        if (( ! seen_dd )) && [[ "$a" == -- ]]; then seen_dd=1; continue; fi
        if (( ! seen_dd )) && [[ "$a" == --* ]]; then
          [[ "$a" == --recursive ]] && recursive=1
          continue
        fi
        if (( ! seen_dd )) && [[ "$a" == -?* ]]; then
          [[ "$a" == *[rR]* ]] && recursive=1
          continue
        fi
        targets+=("$a")
        rawtargets+=("$rawargs[k]")
      done
      if (( recursive )); then
        (( $#targets )) || block "recursive rm without a path"
        for (( k = 1; k <= $#targets; k++ )); do
          a="$targets[k]"
          # an unquoted glob character is a pattern, not a recorded path
          [[ "$rawtargets[k]" != *[\'\"]* && "$rawtargets[k]" == *[\*\?\[]* ]] && block "recursive rm of a glob pattern ('$rawtargets[k]')"
          rm_target_ok "$a" || block "recursive rm of '$a', which is not a /tmp path recorded in today's moved.txt (only paths this run moved under /tmp may be emptied, one by one, after the user approves)"
        done
      fi ;;
    find)
      local exec_next=0
      for a in $args; do
        [[ "$a" == -delete ]] && block "find -delete removes files in place"
        [[ "$a" == -exec || "$a" == -execdir || "$a" == -ok || "$a" == -okdir ]] && { exec_next=1; continue; }
        if (( exec_next )); then
          [[ "${a:t}" == rm ]] && block "find -exec rm removes files in place"
          exec_next=0
        fi
      done ;;
    docker)
      local joined=" ${(j: :)args} "
      if [[ "$joined" == *" prune "* || "$joined" == *" prune" ]]; then
        [[ "$joined" == *" volume "* ]] && block "docker volume prune (volumes may hold database data)"
        [[ "$joined" == *" --volumes"* ]] && block "a docker prune with --volumes (volumes may hold database data)"
        if [[ "$joined" == *" image "* || "$joined" == *" builder "* || "$joined" == *" buildx "* ]]; then
          [[ "$joined" == *until=* ]] || block "a docker image or build-cache prune without --filter \"until=720h\" (without it, local builds that were never pushed are deleted too)"
        else
          block "a docker prune other than images or build cache with --filter \"until=720h\""
        fi
      fi ;;
    brew)
      if [[ "$args[1]" == upgrade ]]; then
        local formula=0 names=0
        for a in "${(@)args[2,-1]}"; do
          case "$a" in
            --formula|--formulae) formula=1 ;;
            --cask|--casks|--greedy|--greedy-*) block "brew upgrade of casks (only the explicit formula list Team 2 builds)" ;;
            -*) ;;
            *) names=1 ;;
          esac
        done
        (( formula && names )) || block "brew upgrade without --formula and an explicit list of formula names (bare brew upgrade also upgrades casks)"
      fi ;;
    pkill)
      for a in $args; do
        [[ "$a" == --full || ( "$a" == -[^-]* && "$a" == *f* ) ]] && block "pkill -f (it matches any command line containing the text, your own shell included)"
      done ;;
    kill|killall)
      for a in $args; do
        [[ "$a" == -9 || "$a" == -KILL || "$a" == -SIGKILL || "$a" == -kill ]] && block "a KILL signal (use kill -TERM)"
      done
      local i
      for (( i = 1; i < $#args; i++ )); do
        [[ "$args[i]" == -s && ( "$args[i+1]" == KILL || "$args[i+1]" == SIGKILL || "$args[i+1]" == 9 ) ]] && block "a KILL signal (use kill -TERM)"
      done ;;
    security)
      if [[ "$args[1]" == dump-keychain ]]; then
        for a in "${(@)args[2,-1]}"; do
          [[ "$a" == -[^-]#d* ]] && block "security dump-keychain -d (it prints secrets)"
        done
      fi ;;
    softwareupdate)
      for a in $args; do
        [[ "$a" == --install || "$a" == --install=* || ( "$a" == -[^-]* && "$a" == *i* ) ]] && block "softwareupdate --install (list only; the user installs updates)"
      done ;;
    tmutil)
      [[ "$args[1]" == delete* || "$args[1]" == thinlocalsnapshots ]] && block "deleting Time Machine snapshots"
      ;;
    mac-ops)
      local joined=" ${(j: :)args} "
      [[ "$joined" == *" purge "*"--all"* ]] && block "mac-ops purge --all (the user runs it in their own terminal)"
      [[ "$joined" == *" monitor kill "* || "$joined" == *" monitor kill" ]] && block "mac-ops monitor kill (the user runs it in their own terminal)"
      ;;
  esac
  return 0
}

check_command() {
  local text="$argv[1]" t inner
  local -a words seg
  words=(${(z)text})
  for t in $words; do
    # command substitutions inside a word: check their text too
    if [[ "$t" == *'$('*')'* ]]; then
      inner="${t#*\$\(}"; inner="${inner%\)*}"
      check_command "$inner"
    fi
    if [[ "$t" == *'`'*'`'* ]]; then
      inner="${t#*\`}"; inner="${inner%\`*}"
      check_command "$inner"
    fi
    case "$t" in
      ';'|'&&'|'||'|'|'|'|&'|'&'|'&!'|'&|'|'('|')'|'{'|'}'|$'\n')
        (( $#seg )) && check_segment "${(@)seg}"
        seg=() ;;
      *) seg+=("$t") ;;
    esac
  done
  (( $#seg )) && check_segment "${(@)seg}"
  return 0
}

check_command "$cmd"
exit 0
