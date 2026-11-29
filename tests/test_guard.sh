#!/bin/sh
# Feeds hook JSON to guard.py and checks the exit status. Runs none of the commands it tests.
G="$(dirname "$0")/../skills/mac-optimize/hooks/guard.py"
fail=0
json(){ python3 -c 'import json,sys;print(json.dumps({"tool_name":"Bash","tool_input":{"command":sys.argv[1]}}))' "$1"; }
t(){ want=$1; json "$2" | MAC_OPTIMIZE_GUARD=always python3 "$G" 2>/dev/null; got=$?; [ "$got" = "$want" ] || { echo "FAIL want=$want got=$got: $2"; fail=1; }; }

# blocked
t 2 'rm -rf ~/Library/Caches/Foo'
t 2 'rm -r /Users/me/project/dist'
t 2 'cd /x && rm -Rf build'
t 2 'sudo rm -rf /Library/Foo'
t 2 'rm -rf -- "$t"'
t 2 'rm ~/.mac-ops/.trash/item'
t 2 'echo ok; rm -rf /opt/x'
t 2 'for p in a b; do rm -rf "$HOME/x/$p"; done'
t 2 'if [ -d ~/x ]; then rm -rf ~/x; fi'
t 2 'while read p; do rm -rf "$p"; done < list.txt'
t 2 '(rm -rf ~/x)'
t 2 '{ rm -rf ~/x; }'
t 2 "echo it's; rm -rf ~/x"
t 2 'zsh -c "rm -rf ~/x"'
t 2 'sh -c "cd /; rm -rf ~/y"'
t 2 'find ~/Library/Logs -mtime +30 -delete'
t 2 'find ~/x -name node_modules -exec rm -rf {} +'
t 2 'ls | xargs rm -rf'
t 2 'rm -rf /tmp$HOME'
t 2 'rm -rf "/tmp${HOME}/"'
t 2 'rm -rf /private/tmp/Users'
t 2 'rm -rf /tmp/Users/me'
t 2 'docker volume prune -f'
t 2 'docker system prune -a'
t 2 'docker image prune -a -f'
t 2 'docker builder prune -f'
t 2 'docker image prune -a --filter until=1h -f'
t 2 'docker image prune -a --volumes --filter until=720h'
t 2 'docker compose down -v'
t 2 'docker rm -v abc'
t 2 'docker rm -fv abc'
t 2 'docker compose -f a.yml down -v'
t 2 'docker-compose down -v'
t 2 'docker --context x compose down -v'
t 2 'docker -H tcp://h:2375 rm -v abc'
t 2 'docker container rm -v abc'
t 0 'docker container ls -a'
t 0 'docker ps -q'
t 0 'docker-compose down'
t 0 'docker compose -f a.yml up -d'
t 2 'brew upgrade'
t 2 'HOMEBREW_NO_AUTO_UPDATE=1 brew upgrade --formula'
t 2 'brew upgrade --cask foo'
t 2 'brew upgrade wget'
t 2 'pkill -f zoom'
t 2 'kill -9 123'
t 2 'kill -KILL 123'
t 2 'kill -s KILL 123'
t 2 'kill -s 9 123'
t 2 'killall -9 Docker'
t 2 'security dump-keychain -d'
t 2 'security delete-generic-password -s svc'
t 2 'softwareupdate -ia'
t 2 'softwareupdate --install --all'
t 2 'tmutil deletelocalsnapshots /'
t 2 'sudo -u root rm -rf /Library/Foo'
t 2 'sudo -n rm -rf /Library/Foo'
t 2 'sudo -S rm -rf /Library/Foo'
t 2 'time -p rm -rf ~/x'
t 2 'echo `rm -rf ~/x`'
t 2 'echo "$(rm -rf ~/x)"'
t 0 'echo "free: $(df -h / | tail -1)"'
t 2 'nice -n 5 rm -rf ~/x'
t 2 'env -u FOO rm -rf ~/x'
t 2 '/usr/bin/sudo rm -rf ~/x'
t 2 'bash -ec "rm -rf ~/x"'
t 2 'zsh -lc "rm -rf ~/x"'
t 2 'rm -rf /tmp/Users/me/../../../Users/me'
t 2 'rm -rf /tmp/Users/me/*'
t 2 'rm -rf "/tmp$(echo /Users/me)"'
t 2 'rm -rf ~/x -- /tmp/Users/me/y'
t 2 'find ~/x -ok rm -rf {} \;'
t 2 'xargs -n 1 rm -rf < list'
t 2 'xargs -I {} rm -rf {} < list'

# allowed
t 0 'rm -rf "/tmp/Users/me/Library/Caches/Foo"'
t 0 'rm -rf -- "/tmp$p"'
t 0 'rm -rf /private/tmp/Users/me/x'
t 0 'rm -f /var/folders/x/T/bo.txt'
t 0 'rm -f ~/.mac-optimize/active'
t 0 'for p in a b; do echo "$p"; done'
t 0 'while IFS= read -r p; do [ -n "$p" ] && rm -rf -- "/tmp$p"; done < "$D/approved.txt"'
t 0 'find ~/Library/Logs -mtime +30 -type f -print'
t 0 'docker image prune -a --filter "until=720h" -f'
t 0 'docker builder prune --filter "until=720h" -f'
t 0 'docker compose down'
t 0 'HOMEBREW_NO_AUTO_UPDATE=1 brew upgrade --formula wget jq'
t 0 'brew upgrade --formula --dry-run wget'
t 0 'kill -TERM 123'
t 0 'kill -TERM -12390'
t 0 'security dump-keychain | grep svce'
t 0 'security delete-generic-password -s svc -a me'
t 0 'softwareupdate -l'
t 0 'tmutil listlocalsnapshots /'
t 0 'grep -r "rm -rf" docs'
t 0 'echo "rm -rf /"'
t 0 'mv ~/Library/Caches/Foo "/tmp$HOME/Library/Caches/Foo"'

# outside a run (no marker, no override) everything passes
H=$(mktemp -d)
json 'rm -rf ~/x' | HOME="$H" python3 "$G" 2>/dev/null || { echo "FAIL: blocked without a marker"; fail=1; }
mkdir -p "$H/.mac-optimize" && touch "$H/.mac-optimize/active"
json 'rm -rf ~/x' | HOME="$H" python3 "$G" 2>/dev/null && { echo "FAIL: allowed with a fresh marker"; fail=1; }
touch -t 202001010000 "$H/.mac-optimize/active"
json 'rm -rf ~/x' | HOME="$H" python3 "$G" 2>/dev/null || { echo "FAIL: blocked with a stale marker"; fail=1; }
rm -f "$H/.mac-optimize/active"; rmdir "$H/.mac-optimize" "$H"

[ $fail = 0 ] && echo "all guard tests passed"
exit $fail
