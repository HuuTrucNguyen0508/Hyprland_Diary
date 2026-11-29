#!/usr/bin/bash
# The deferred item 3. Run only when the Counterfoil build (trio-workspace) is idle. One password dialog.
# Restarts exactly the trio-workspace containers that were running.
set -euo pipefail
H=$(cd "$(dirname "$0")" && pwd)

if pgrep -f '[d]ocker(-| )compose|[d]ocker (build|pull|push)|[p]laywright test' > /dev/null; then
  echo "Docker or the e2e tests are busy. Nothing changed."
  exit 1
fi
running=$(docker ps --format '{{.Names}}')
if other=$(grep -vE '^(kainos-spending-db|echo-gateway-echo-gateway-1|trio-workspace-[a-z-]+-1)$' <<< "$running"); then
  echo "Unexpected containers, nothing changed: $other"
  exit 1
fi
mapfile -t trio < <(grep '^trio-workspace-' <<< "$running" || true)
restore() {
  ((${#trio[@]})) || return 0
  docker start "${trio[@]}" || echo "COULD NOT RESTART: ${trio[*]}"
}
trap restore EXIT
((${#trio[@]})) && docker stop -t 30 "${trio[@]}"
bash "$H/apply.sh" docker
