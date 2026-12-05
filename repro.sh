#!/usr/bin/env bash
set -u
cd "$(dirname "$0")"

PORT="${PORT:-4173}"
BASE="http://localhost:$PORT"
LOG=next-dev.log
CSS=app/globals.css

rm -rf .next
cp "$CSS" "$CSS.orig"

if curl -s -o /dev/null "$BASE"; then echo "port $PORT is already in use"; exit 1; fi

setsid ./node_modules/.bin/next dev --port "$PORT" > "$LOG" 2>&1 &
DEV_PID=$!
trap 'kill -- -$DEV_PID 2>/dev/null; sleep 1; mv "$CSS.orig" "$CSS"' EXIT

until curl -s -o /dev/null "$BASE/api/a"; do sleep 0.5; done

threads() { local p; p=$(pgrep -s "$DEV_PID" -f "next-server" | head -1); ls "/proc/$p/task" 2>/dev/null | wc -l; }
req() { curl -s -o /dev/null -m "${2:-30}" -w "%{http_code} in %{time_total}s" "$BASE$1"; }

echo "1. GET /      -> $(req /)"
echo "2. GET /api/a -> $(req /api/a)"

printf '\n@utility probe {\n  color: red;\n}\n' >> "$CSS"
sleep 3
echo "3. edited $CSS while the server runs"
echo "4. GET /      -> $(req /)   (expected 200)"
echo "5. GET /api/a -> $(req /api/a)   (expected 200)"
echo "   next-server threads: $(threads)"
if [ "${WATCH:-0}" = 1 ]; then for i in 1 2 3 4 5 6; do sleep 30; echo "   +$((i*30))s threads: $(threads)   GET /api/a -> $(req /api/a 5)"; done; fi
echo
echo "--- tail of $LOG ---"
tail -n 12 "$LOG"
