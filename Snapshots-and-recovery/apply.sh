#!/usr/bin/bash
# apply.sh [limine] [docker] [recovery], all three by default. Run as the desktop user once no game is running. Asks for the password once. Never reboots.
set -euo pipefail
H=$(cd "$(dirname "$0")" && pwd)

if pgrep -f '[E]ndfield\.exe|[G]enshinImpact\.exe|[C]lient-Win64-Shipping' > /dev/null \
  || hyprctl clients -j | jq -e 'any(.[]; (.class | startswith("steam_app_")) and .fullscreen != 0)' > /dev/null; then
  echo "A game is running. Nothing changed."
  exit 1
fi

(($#)) || set -- limine docker recovery
if [[ " $* " != *" docker "* ]]; then
  exec pkexec /usr/bin/bash "$H/root-steps.sh" "$@"
fi

expected='^(kainos-spending-db|echo-gateway-echo-gateway-1)$'
if other=$(docker ps --format '{{.Names}}' | grep -vE "$expected"); then
  echo "Other containers are in use, nothing changed: $other"
  exit 1
fi

# Not the backup service, which deletes the oldest dump beyond 14.
dump=${PRE_MOVE_DIR:-$HOME/.local/share/kainos-spending/pre-docker-move}
(umask 077; mkdir -p "$dump"; docker exec kainos-spending-db pg_dump -U postgres -Fc postgres > "$dump/spending-$(date -u +%Y%m%dT%H%M%SZ).dump")
echo "Kainos dump written to $dump"
before_volumes=$(docker volume ls -q | sort)
before_images=$(docker image ls -aq --no-trunc | sort)
before_containers=$(docker ps -a --format '{{.Names}}' | grep -v '^kainos-spending-db$' | sort)

restart_user_services() { systemctl --user start kainos-spending-db.service kainos-spending.service; }
systemctl --user stop kainos-spending.service kainos-spending-db.service
trap restart_user_services EXIT

pkexec /usr/bin/bash "$H/root-steps.sh" "$@"

restart_user_services
trap - EXIT
same() {
  if [[ $2 == "$3" ]]; then echo "$1 identical"; return 0; fi
  echo "MISMATCH in $1. The originals are kept, do not delete them."
  diff <(echo "$2") <(echo "$3") || true
  exit 1
}
same volumes "$before_volumes" "$(docker volume ls -q | sort)"
same images "$before_images" "$(docker image ls -aq --no-trunc | sort)"
same containers "$before_containers" "$(docker ps -a --format '{{.Names}}' | grep -v '^kainos-spending-db$' | sort)"
for _ in $(seq 1 30); do
  if docker exec kainos-spending-db pg_isready -q 2>/dev/null; then echo "Kainos Postgres is up"; exit 0; fi
  sleep 1
done
echo "Kainos Postgres did not come up"
exit 1
