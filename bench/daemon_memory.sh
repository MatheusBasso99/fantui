#!/bin/sh
# Memory benchmark for `fangui daemon` (no root needed).
#
#   bench/daemon_memory.sh [-b BINARY] [-m real|demo] [-l idle|poll] [-d SECONDS] [-e "VAR=value ..."]
#
#   -m real  reads the Mac's real SMC sensors, never writes (--read-only)
#   -m demo  simulated fan and sensors (--demo)
#   -l poll  a client asks for the status every second, like an open editor
#   -e       environment for the daemon, e.g. "GC_FREE_SPACE_DIVISOR=8"
#
# Prints one line per sample: seconds, physical footprint (what Activity
# Monitor shows), RSS, and CPU time used so far.
set -eu

binary=bin/fangui mode=real load=idle duration=60 env=""
while getopts "b:m:l:d:e:" opt; do
  case $opt in
    b) binary=$OPTARG ;; m) mode=$OPTARG ;; l) load=$OPTARG ;;
    d) duration=$OPTARG ;; e) env=$OPTARG ;; *) exit 2 ;;
  esac
done

work=$(mktemp -d "${TMPDIR:-/tmp}/fangui-bench.XXXXXX")
socket=$work/fangui.sock
case $mode in real) flag=--read-only ;; demo) flag=--demo ;; *) echo "bad mode" >&2; exit 2 ;; esac

# shellcheck disable=SC2086
env $env "$binary" daemon $flag --socket "$socket" --state "$work/state.json" 2>"$work/daemon.log" &
daemon=$!
poller=""
cleanup() {
  [ -n "$poller" ] && kill "$poller" 2>/dev/null || true
  kill -TERM "$daemon" 2>/dev/null || true
  wait "$daemon" 2>/dev/null || true
  rm -rf "$work"
}
trap cleanup EXIT INT TERM

i=0
until [ -S "$socket" ] || [ $i -ge 50 ]; do sleep 0.1; i=$((i + 1)); done

if [ "$load" = poll ]; then
  (while :; do printf '{"command":"status"}\n' | nc -U "$socket" >/dev/null 2>&1; sleep 1; done) &
  poller=$!
fi

footprint_kb() {
  footprint "$1" 2>/dev/null | awk '/Footprint:/ {
    for (i = 1; i <= NF; i++) if ($i == "Footprint:") { v = $(i + 1); u = $(i + 2) }
    if (u == "MB") v *= 1024; else if (u == "GB") v *= 1048576; else if (u == "B") v /= 1024
    printf "%d", v; exit }'
}

echo "seconds footprint_kb rss_kb cpu_time"
start=$(date +%s)
for t in 2 5 10 20 30 45 60 90 120 180 300; do
  [ "$t" -le "$duration" ] || break
  now=$(($(date +%s) - start))
  [ "$t" -gt "$now" ] && sleep $((t - now))
  echo "$t $(footprint_kb $daemon) $(ps -o rss= -p $daemon | tr -d ' ') $(ps -o time= -p $daemon | tr -d ' ')"
done
