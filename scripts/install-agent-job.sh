#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat >&2 <<'EOF'
Usage:
  install-agent-job.sh <job-name> <prompt-file> [agent] [on-calendar]

Examples:
  install-agent-job.sh vulnerability-watch examples/agent-jobs/vulnerability-watch.md codex
  install-agent-job.sh vulnerability-watch examples/agent-jobs/vulnerability-watch.md codex 'Mon..Fri 09:00'

Notes:
  - Run on the Lightsail host after bootstrap.
  - agent defaults to codex.
  - on-calendar is optional. When omitted, only the prompt is installed.
  - Existing prompt/service/timer files are not overwritten.
EOF
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  usage
  exit 0
fi

if [[ $EUID -ne 0 ]]; then
  echo "このスクリプトは root で実行してください (sudo)" >&2
  exit 1
fi

JOB_NAME="${1:?$(usage)}"
PROMPT_SOURCE="${2:?$(usage)}"
AGENT="${3:-codex}"
ON_CALENDAR="${4:-}"

BASE_DIR="/srv/agent-jobs"
PROMPT_DIR="$BASE_DIR/prompts"
PROMPT_TARGET="$PROMPT_DIR/$JOB_NAME.md"
SERVICE_FILE="/etc/systemd/system/agent-$JOB_NAME.service"
TIMER_FILE="/etc/systemd/system/agent-$JOB_NAME.timer"

case "$AGENT" in
  codex|claude) ;;
  *)
    echo "Unknown agent: $AGENT. Expected codex or claude." >&2
    exit 2
    ;;
esac

if [[ ! -f "$PROMPT_SOURCE" ]]; then
  echo "Prompt file not found: $PROMPT_SOURCE" >&2
  exit 1
fi

if [[ ! -x "$BASE_DIR/run-agent-job.sh" ]]; then
  echo "Runner not found or not executable: $BASE_DIR/run-agent-job.sh" >&2
  echo "Run bootstrap-lightsail-agent.sh first." >&2
  exit 1
fi

install -d -m 0755 -o agentbot -g agentbot "$PROMPT_DIR"

if [[ -e "$PROMPT_TARGET" ]]; then
  echo "Prompt already exists, keeping it: $PROMPT_TARGET"
else
  install -m 0644 -o agentbot -g agentbot "$PROMPT_SOURCE" "$PROMPT_TARGET"
  echo "Installed prompt: $PROMPT_TARGET"
fi

if [[ -z "$ON_CALENDAR" ]]; then
  echo "No schedule requested. Run manually with:"
  echo "  sudo -iu agentbot $BASE_DIR/run-agent-job.sh $AGENT $JOB_NAME"
  exit 0
fi

if [[ -e "$SERVICE_FILE" || -e "$TIMER_FILE" ]]; then
  echo "Service or timer already exists, refusing to overwrite:" >&2
  echo "  $SERVICE_FILE" >&2
  echo "  $TIMER_FILE" >&2
  exit 1
fi

cat > "$SERVICE_FILE" <<EOF
[Unit]
Description=Agent job: $JOB_NAME
After=network-online.target
Wants=network-online.target

[Service]
Type=oneshot
User=agentbot
WorkingDirectory=$BASE_DIR
ExecStart=$BASE_DIR/run-agent-job.sh $AGENT $JOB_NAME
EOF

cat > "$TIMER_FILE" <<EOF
[Unit]
Description=Run agent job: $JOB_NAME

[Timer]
OnCalendar=$ON_CALENDAR
Persistent=true

[Install]
WantedBy=timers.target
EOF

systemctl daemon-reload
systemctl enable "agent-$JOB_NAME.timer"

echo "Installed service: $SERVICE_FILE"
echo "Installed timer: $TIMER_FILE"
echo "タイマーを開始するには:"
echo "  sudo systemctl start agent-$JOB_NAME.timer"
