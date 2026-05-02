#!/usr/bin/env bash
set -euo pipefail

# Keep inbox watchers alive in a persistent tmux-hosted shell.
# This script is designed to run forever.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$SCRIPT_DIR"

mkdir -p logs queue/inbox

ensure_inbox_file() {
    local agent="$1"
    if [ ! -f "queue/inbox/${agent}.yaml" ]; then
        printf 'messages: []\n' > "queue/inbox/${agent}.yaml"
    fi
}

pane_exists() {
    local pane="$1"
    tmux list-panes -a -F "#{session_name}:#{window_name}.#{pane_index}" 2>/dev/null | grep -qx "$pane"
}

start_watcher_if_missing() {
    local agent="$1"
    local pane="$2"
    local log_file="$3"
    local cli

    ensure_inbox_file "$agent"
    if ! pane_exists "$pane"; then
        return 0
    fi

    if pgrep -f "scripts/inbox_watcher.sh ${agent} " >/dev/null 2>&1; then
        return 0
    fi

    cli=$(tmux show-options -p -t "$pane" -v @agent_cli 2>/dev/null || echo "codex")
    nohup bash scripts/inbox_watcher.sh "$agent" "$pane" "$cli" >> "$log_file" 2>&1 &
}

while true; do
    start_watcher_if_missing "king" "king:main.0" "logs/inbox_watcher_king.log"
    start_watcher_if_missing "marshal" "agents:agents.0" "logs/inbox_watcher_marshal.log"
    start_watcher_if_missing "soldier1" "agents:agents.1" "logs/inbox_watcher_soldier1.log"
    start_watcher_if_missing "soldier2" "agents:agents.2" "logs/inbox_watcher_soldier2.log"
    start_watcher_if_missing "soldier3" "agents:agents.3" "logs/inbox_watcher_soldier3.log"
    start_watcher_if_missing "soldier4" "agents:agents.4" "logs/inbox_watcher_soldier4.log"
    start_watcher_if_missing "soldier5" "agents:agents.5" "logs/inbox_watcher_soldier5.log"
    start_watcher_if_missing "soldier6" "agents:agents.6" "logs/inbox_watcher_soldier6.log"
    start_watcher_if_missing "soldier7" "agents:agents.7" "logs/inbox_watcher_soldier7.log"
    start_watcher_if_missing "strategist" "agents:agents.8" "logs/inbox_watcher_strategist.log"
    sleep 5
done
