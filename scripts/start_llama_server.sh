#!/bin/bash
#
# Start SymbolicAI's symserver (llama-cpp-python backend) in the background,
# wait until it's ready, and report status.
#
set -u

#MODEL_PATH="${MODEL_PATH:-/workdir/models/Llama-3.2-1B-Instruct-Q4_K_M.gguf}"
#MODEL_PATH=/workdir/models/Qwen2.5-3B-Instruct-Q4_K_M.gguf 
MODEL_PATH=/workdir/models/Qwen2.5-7B-Instruct-Q4_K_M.gguf
HOST="${HOST:-127.0.0.1}"
PORT="${PORT:-8080}"
CTX="${CTX:-2048}"
THREADS="${THREADS:-$(nproc)}"

LOG_FILE="${LOG_FILE:-/workdir/symserver.log}"
PID_FILE="${PID_FILE:-/workdir/symserver.pid}"
WAIT_TIMEOUT="${WAIT_TIMEOUT:-180}"

if ! command -v symserver >/dev/null 2>&1; then
    echo "ERROR: symserver not found on PATH." >&2
    exit 1
fi
if [[ ! -f "$MODEL_PATH" ]]; then
    echo "ERROR: model file not found: $MODEL_PATH" >&2
    echo "Hint: ls /workdir/models/*.gguf" >&2
    exit 1
fi

if [[ -f "$PID_FILE" ]] && kill -0 "$(cat "$PID_FILE")" 2>/dev/null; then
    echo "symserver already running (PID $(cat "$PID_FILE")). Stop it first." >&2
    exit 1
fi

echo "Starting symserver..."
echo "  model:   $MODEL_PATH"
echo "  address: http://${HOST}:${PORT}"
echo "  ctx:     $CTX   threads: $THREADS"
echo "  log:     $LOG_FILE"

nohup symserver \
    --host "$HOST" --port "$PORT" \
    --model "$MODEL_PATH" \
    --n_ctx "$CTX" \
    --n_threads "$THREADS" \
    > "$LOG_FILE" 2>&1 &

SERVER_PID=$!
echo "$SERVER_PID" > "$PID_FILE"
echo "Launched with PID $SERVER_PID."

echo -n "Waiting for server to become ready"
for ((i=0; i<WAIT_TIMEOUT; i++)); do
    if ! kill -0 "$SERVER_PID" 2>/dev/null; then
        echo ""
        echo "ERROR: server process exited during startup. Last log lines:" >&2
        tail -n 25 "$LOG_FILE" >&2
        rm -f "$PID_FILE"
        exit 1
    fi
    if curl -sf "http://${HOST}:${PORT}/v1/models" >/dev/null 2>&1; then
        echo ""
        echo "Server is ready at http://${HOST}:${PORT}"
        exit 0
    fi
    echo -n "."
    sleep 1
done

echo ""
echo "ERROR: server did not become ready within ${WAIT_TIMEOUT}s. Last log lines:" >&2
tail -n 25 "$LOG_FILE" >&2
exit 1
