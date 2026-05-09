#!/usr/bin/env bash
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive

apt-get update
apt-get upgrade -y

apt-get install -y \
  git curl unzip jq ca-certificates gnupg lsb-release \
  build-essential ripgrep python3 python3-venv python3-pip

# Node.js 22
curl -fsSL https://deb.nodesource.com/setup_22.x | bash -
apt-get install -y nodejs

# GitHub CLI
install -d -m 0755 /usr/share/keyrings
curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg \
  | dd of=/usr/share/keyrings/githubcli-archive-keyring.gpg
chmod go+r /usr/share/keyrings/githubcli-archive-keyring.gpg

echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
  > /etc/apt/sources.list.d/github-cli.list

apt-get update
apt-get install -y gh

# Work user
if ! id agentbot >/dev/null 2>&1; then
  adduser --disabled-password --gecos "" agentbot
fi

# Let the same Lightsail SSH key log in as agentbot for Codex Remote Connections.
if [[ -f /home/ubuntu/.ssh/authorized_keys ]]; then
  install -d -m 0700 -o agentbot -g agentbot /home/agentbot/.ssh
  cp /home/ubuntu/.ssh/authorized_keys /home/agentbot/.ssh/authorized_keys
  chown agentbot:agentbot /home/agentbot/.ssh/authorized_keys
  chmod 0600 /home/agentbot/.ssh/authorized_keys
fi

# User-local npm global install. Claude Code docs warn against sudo npm global installs.
sudo -iu agentbot npm config set prefix /home/agentbot/.npm-global
if ! grep -q '.npm-global/bin' /home/agentbot/.profile; then
  echo 'export PATH="$HOME/.npm-global/bin:$PATH"' >> /home/agentbot/.profile
fi

sudo -iu agentbot env PATH="/home/agentbot/.npm-global/bin:$PATH" npm install -g @openai/codex @anthropic-ai/claude-code

# Job directories
install -d -m 0755 -o agentbot -g agentbot /srv/agent-jobs
install -d -m 0755 -o agentbot -g agentbot /srv/agent-jobs/prompts
install -d -m 0755 -o agentbot -g agentbot /srv/agent-jobs/logs
install -d -m 0755 -o agentbot -g agentbot /srv/agent-jobs/repos

# Generic agent job runner
if [[ ! -f /srv/agent-jobs/run-agent-job.sh ]]; then
  cat > /srv/agent-jobs/run-agent-job.sh <<'EOF'
#!/usr/bin/env bash
set -euo pipefail

AGENT="${1:?Usage: run-agent-job.sh <codex|claude> <job-name>}"
JOB_NAME="${2:?Usage: run-agent-job.sh <codex|claude> <job-name>}"
BASE_DIR="/srv/agent-jobs"
PROMPT_FILE="$BASE_DIR/prompts/$JOB_NAME.md"
LOG_DIR="$BASE_DIR/logs"
LOG_FILE="$LOG_DIR/$JOB_NAME-$AGENT-$(date +%Y%m%d-%H%M%S).log"

if [[ ! -f "$PROMPT_FILE" ]]; then
  echo "Prompt file not found: $PROMPT_FILE" >&2
  exit 1
fi

mkdir -p "$LOG_DIR"
cd "$BASE_DIR"

export PATH="/home/agentbot/.npm-global/bin:/usr/local/bin:/usr/bin:/bin:$PATH"

{
  echo "=== Agent job: $JOB_NAME ==="
  echo "Agent: $AGENT"
  echo "Started: $(date -Is)"
  echo

  case "$AGENT" in
    codex)
      codex exec --ask-for-approval never --sandbox read-only - < "$PROMPT_FILE"
      ;;
    claude)
      claude -p "Follow and execute the job instructions provided on stdin." < "$PROMPT_FILE"
      ;;
    *)
      echo "Unknown agent: $AGENT" >&2
      exit 2
      ;;
  esac

  echo
  echo "Finished: $(date -Is)"
} 2>&1 | tee "$LOG_FILE"
EOF

  chmod +x /srv/agent-jobs/run-agent-job.sh
  chown agentbot:agentbot /srv/agent-jobs/run-agent-job.sh
fi

# Log rotation for agent job logs
cat > /etc/logrotate.d/agent-jobs <<'EOF'
/srv/agent-jobs/logs/*.log {
  weekly
  rotate 8
  compress
  missingok
  notifempty
}
EOF

cat > /root/agent-lab-bootstrap.done <<EOF
Bootstrapped at $(date -Is)
node: $(node -v)
npm: $(npm -v)
gh: $(gh --version | head -n 1)
codex: $(sudo -iu agentbot env PATH="/home/agentbot/.npm-global/bin:$PATH" codex --version || true)
claude: $(sudo -iu agentbot env PATH="/home/agentbot/.npm-global/bin:$PATH" claude --version || true)
EOF
