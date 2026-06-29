#!/bin/bash
#
# Stop the background symserver started by start_llama_server.sh
#
set -u

PID_FILE="${PID_FILE:-/workdir/symserver.pid}"
HOST="${HOST:-127.0.0.1}"
PORT="${PORT:-8080}"

stop_pid() {
    local pid="$1"
    if ! kill -0 "$pid" 2>/dev/null; then
        return 1
    fi
    echo "Stopping symserver (PID $pid)..."
    kill "$pid" 2>/dev/null
    # Wait up to 10s for graceful exit, then force-kill.
    for ((i=0; i<10; i++)); do
        if ! kill -0 "$pid" 2>/dev/null; then
            echo "Stopped."
            return 0
        fi
        sleep 1
    done
    echo "Did not exit gracefully; sending SIGKILL."
    kill -9 "$pid" 2>/dev/null
    echo "Killed."
    return 0
}

# --- Primary path: use the PID file -------------------------------------
if [[ -f "$PID_FILE" ]]; then
    PID="$(cat "$PID_FILE")"
    if stop_pid "$PID"; then
        rm -f "$PID_FILE"
    else
        echo "PID $PID from $PID_FILE not running; cleaning up stale file."
        rm -f "$PID_FILE"
    fi
else
    echo "No PID file at $PID_FILE."
fi

# --- Safety net: catch any symserver still bound to the port ------------
# symserver spawns a child python process (llama_cpp.server); the PID file
# tracks the parent, so a child can survive. Sweep by port to be sure.
LEFTOVER="$(ss -lptn "sport = :$PORT" 2>/dev/null | grep -oP 'pid=\K[0-9]+' | sort -u)"
if [[ -n "$LEFTOVER" ]]; then
    echo "Found process(es) still on port $PORT: $LEFTOVER"
    for pid in $LEFTOVER; do
        stop_pid "$pid" || true
    done
fi

echo "Done."