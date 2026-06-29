#!/bin/bash

# --------------------------------------------------
# Configuration
# --------------------------------------------------
MODEL=/models/Llama-3.2-1B-Instruct-Q4_K_M.gguf
PROMPT="What is parallel computing?"
N_TOKENS=4096
THREADS=1
OUT_DIR=/workdir/benchmarks
SAMPLE_INTERVAL=1  # seconds between samples

# 12 threads
# [ Prompt: 272.3 t/s | Generation: 64.7 t/s ]
# 
# 8
# [ Prompt: 218.5 t/s | Generation: 49.0 t/s ]
#
# 6
# [ Prompt: 169.9 t/s | Generation: 42.1 t/s ]
#
# 4
# [ Prompt: 140.8 t/s | Generation: 33.1 t/s ]
#
# 2
# [ Prompt: 35.0 t/s | Generation: 17.9 t/s ]
#
# 1
# [ Prompt: 55.2 t/s | Generation: 9.7 t/s ]
#


mkdir -p $OUT_DIR

TIMESTAMP=$(date +%Y%m%d_%H%M%S)
LOG_FILE=$OUT_DIR/profile_${THREADS}t_${TIMESTAMP}.log
CPU_MEM_FILE=$OUT_DIR/cpu_mem_${THREADS}t_${TIMESTAMP}.csv

# --------------------------------------------------
# Background monitor: samples CPU and memory usage
# --------------------------------------------------
echo "timestamp_s,cpu_percent,mem_used_mb,mem_avail_mb" > $CPU_MEM_FILE

START_TIME=$(date +%s%N)  # nanoseconds

monitor() {
    while true; do
        NOW=$(date +%s%N)
        ELAPSED_NS=$((NOW - START_TIME))
        ELAPSED="${ELAPSED_NS:0:-9}.${ELAPSED_NS: -9:3}"
        CPU=$(top -bn1 | grep "Cpu(s)" | awk '{print $2}' | cut -d'%' -f1)
        MEM_USED=$(free -m | awk 'NR==2{print $3}')
        MEM_AVAIL=$(free -m | awk 'NR==2{print $7}')
        echo "$ELAPSED,$CPU,$MEM_USED,$MEM_AVAIL" >> $CPU_MEM_FILE
        sleep $SAMPLE_INTERVAL
    done
}

monitor &
MONITOR_PID=$!

# --------------------------------------------------
# Run inference
# --------------------------------------------------
echo "========================================" | tee $LOG_FILE
echo "Run: $(date)"                             | tee -a $LOG_FILE
echo "Model: $MODEL"                            | tee -a $LOG_FILE
echo "Threads: $THREADS"                        | tee -a $LOG_FILE
echo "Tokens: $N_TOKENS"                        | tee -a $LOG_FILE
echo "========================================" | tee -a $LOG_FILE

RUN_START=$(date +%s%N)

/opt/llama.cpp/build/bin/llama-cli \
    -m $MODEL \
    -p "$PROMPT" \
    -n $N_TOKENS \
    --threads $THREADS \
    --no-display-prompt 2>&1 | tee -a $LOG_FILE

RUN_END=$(date +%s%N)

# --------------------------------------------------
# Stop monitor and compute elapsed time
# --------------------------------------------------
kill $MONITOR_PID 2>/dev/null
wait $MONITOR_PID 2>/dev/null

ELAPSED_NS=$((RUN_END - RUN_START))
ELAPSED_S="${ELAPSED_NS:0:-9}.${ELAPSED_NS: -9:3}"

echo "========================================" | tee -a $LOG_FILE
echo "Wall clock time: ${ELAPSED_S}s"           | tee -a $LOG_FILE
echo "CPU/mem samples: $CPU_MEM_FILE"           | tee -a $LOG_FILE
echo "========================================" | tee -a $LOG_FILE

