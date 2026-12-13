#!/usr/bin/env bash
# Run a command under a deadline, and on a hang print where every thread is
# before killing it (#12755). Usage:
#   script/watchdog.sh MINUTES COMMAND [ARGUMENT...]
# Exits with the command's status, or 124 when MINUTES pass first. The dump is
# gdb's backtrace of every OS thread: a hung threaded RTS shows either one
# capability in a Haskell loop with the rest parked waiting on a GC sync, or
# every thread parked (an RTS deadlock). gdb comes from PATH, else from the
# flake's nixpkgs, and runs under sudo where Yama requires it. The command
# runs in the background, so it must not read stdin.
set -euo pipefail
[ "$#" -ge 2 ] || { echo "usage: $0 MINUTES COMMAND [ARGUMENT...]" >&2; exit 2; }
deadline=$(($(date +%s) + $1 * 60))
shift
"$@" &
pid=$!
while kill -0 "$pid" 2> /dev/null; do
  if [ "$(date +%s)" -ge "$deadline" ]; then
    echo "watchdog: $1 still running; every thread's backtrace follows" >&2
    gdb=$(command -v gdb || nix shell --inputs-from . nixpkgs#gdb --command sh -c 'command -v gdb' || true)
    # Yama lets only root attach to a process gdb did not start.
    sudo=()
    if [ "$(id -u)" != 0 ] && [ "$(cat /proc/sys/kernel/yama/ptrace_scope 2> /dev/null || echo 0)" != 0 ]; then sudo=(sudo -n); fi
    [ -z "$gdb" ] || "${sudo[@]}" "$gdb" -p "$pid" -batch -ex 'info threads' -ex 'thread apply all bt' >&2 || true
    grep -E '^(State|Threads|VmRSS)' "/proc/$pid/status" >&2 || true
    kill -9 "$pid"
    exit 124
  fi
  sleep 5
done
wait "$pid"
