#!/bin/bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Prefer the official signal-cli native build in ~/.bin over the Homebrew one.
# The Homebrew/linuxbrew signal-cli runs against linuxbrew's glibc 2.35, but its
# bundled libsignal_jni_amd64.so needs GLIBC_2.38, so it exits immediately with
# "Missing required native library dependency: libsignal-client". The official
# native binary resolves against the system glibc (2.39) and works.
export PATH="$HOME/.bin:$PATH"

# This checkout is uv-based, but the deployment still runs poetry. Rather than
# forcing one on the other, use whichever is installed. Override with e.g.
# RUNNER="uv run python" if both are present and you want the other one.
if [ -n "${RUNNER:-}" ]; then
    read -r -a RUN_CMD <<< "$RUNNER"
elif command -v uv >/dev/null 2>&1; then
    RUN_CMD=(uv run python)
elif command -v poetry >/dev/null 2>&1; then
    RUN_CMD=(poetry run python)
else
    RUN_CMD=(python3)
fi

CGROUP_NAME="signal_cli_cgroup"
CGROUP_PATH="/sys/fs/cgroup/$CGROUP_NAME"
PID_FILE="$SCRIPT_DIR/.signal-message-processor.pid"
PROCESS_PATTERN="signal_message_processor.py --config config.json"

cleanup() {
    if [ -f "$PID_FILE" ] && [ "$(cat "$PID_FILE" 2>/dev/null)" = "${PID:-}" ]; then
        rm -f "$PID_FILE"
    fi
}

add_to_cgroup() {
    if sh -c "printf '%s\\n' '$PID' > '$CGROUP_PATH/cgroup.procs'" 2>/dev/null; then
        return 0
    fi

    if command -v sudo >/dev/null 2>&1 && sudo -n true 2>/dev/null; then
        sudo -n sh -c "echo $PID > $CGROUP_PATH/cgroup.procs"
        return 0
    fi

    echo "Warning: unable to add PID $PID to cgroup '$CGROUP_NAME' non-interactively; continuing without cgroup."
    return 1
}

trap cleanup EXIT

if [ -f "$PID_FILE" ]; then
    EXISTING_PID="$(cat "$PID_FILE" 2>/dev/null || true)"
    if [ -n "$EXISTING_PID" ] && kill -0 "$EXISTING_PID" 2>/dev/null; then
        echo "Error: signal_message_processor is already running with PID $EXISTING_PID"
        exit 1
    fi

    echo "Removing stale PID file: $PID_FILE"
    rm -f "$PID_FILE"
fi

if [ ! -d "$CGROUP_PATH" ]; then
    echo "Error: Cgroup '$CGROUP_NAME' does not exist."
    echo "Please initialize it first by running 'initialize_cgroup.sh' as root."
    exit 1
fi

EXISTING_PIDS=$(pgrep -f "$PROCESS_PATTERN" || true)
if [ -n "$EXISTING_PIDS" ]; then
    echo "Error: signal_message_processor is already running with PID(s): $EXISTING_PIDS"
    echo "Stop the existing process before starting a new one."
    exit 1
fi

echo "Running signal-logger under cgroup '$CGROUP_NAME'..."

echo "Runner: ${RUN_CMD[*]}"
"${RUN_CMD[@]}" signal_message_processor.py --config config.json --log-level DEBUG &
PID=$!
printf '%s\n' "$PID" > "$PID_FILE"

echo "Process started with PID $PID. Adding it to the cgroup..."
add_to_cgroup || true

sleep 1
if ! kill -0 "$PID" 2>/dev/null; then
    echo "Error: signal_message_processor exited immediately."
    exit 1
fi

echo "signal_message_processor is running. PID file: $PID_FILE"

wait "$PID"
