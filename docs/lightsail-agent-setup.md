# Lightsail Agent Environment Setup

## 1. Lightsail を作成

```text
Region: Tokyo
Platform: Linux/Unix
Blueprint: OS Only
Image: Ubuntu 24.04 LTS
Plan: 4GB RAM 以上
Name: agent-lab-01
```

作成後に Static IP を attach する。

## 2. Launch script

Lightsail の `Launch script` に [scripts/bootstrap-lightsail-agent.sh](../scripts/bootstrap-lightsail-agent.sh) の内容を貼る。
貼り付け時は、先頭行が必ず `#!/bin/sh` になるようにする。

このスクリプトは次を入れる。

- system packages
- Node.js 22
- GitHub CLI
- `agentbot` user
- Codex CLI
- Claude Code
- `/srv/agent-jobs`
- 汎用ジョブランナー

タスク、prompt、systemd timer は Launch script では作らない。後からジョブ単位で追加する。

Launch script が途中で失敗した場合は、SSHで `ubuntu` に入り、修正版のscriptを置いて手動実行する。

```bash
ssh lightsail-admin
vi /tmp/bootstrap-lightsail-agent.sh
chmod +x /tmp/bootstrap-lightsail-agent.sh
sudo /tmp/bootstrap-lightsail-agent.sh
```

失敗理由は次で確認する。

```bash
sudo tail -n 200 /var/log/cloud-init-output.log
sudo cat /var/lib/cloud/instance/scripts/part-001
```

## 3. SSH 接続

ローカル Mac の `~/.ssh/config` に2つ追加する。

`lightsail-admin` はOS管理用、`lightsail-agent` は Codex Remote Connection / 通常作業用。

```sshconfig
Host lightsail-admin
  HostName <STATIC_IP_OR_TAILSCALE_IP>
  User ubuntu
  IdentityFile ~/.ssh/LightsailDefaultKey-ap-northeast-1.pem
  IdentitiesOnly yes

Host lightsail-agent
  HostName <STATIC_IP_OR_TAILSCALE_IP>
  User agentbot
  IdentityFile ~/.ssh/LightsailDefaultKey-ap-northeast-1.pem
  IdentitiesOnly yes
```

接続確認:

```bash
ssh lightsail-admin
ssh lightsail-agent
```

## 4. Bootstrap 確認

```bash
ssh lightsail-admin
sudo cat /root/agent-lab-bootstrap.done
sudo tail -n 100 /var/log/cloud-init-output.log
```

CLI確認:

```bash
sudo -iu agentbot node -v
sudo -iu agentbot npm -v
sudo -iu agentbot codex --version
sudo -iu agentbot claude --version
sudo -iu agentbot gh --version
```

## 5. 認証

```bash
sudo -iu agentbot
codex login --device-auth
claude auth login
gh auth login --git-protocol ssh
```

`codex login --device-auth` は、Lightsail のようなリモート/headless環境向け。表示されたURLとコードを手元のブラウザで開いて認証する。

`gh auth login --git-protocol ssh` では、GitHub CLI の対話フローに従う。

```text
What account do you want to log into? GitHub.com
What is your preferred protocol for Git operations? SSH
Generate a new SSH key or upload an existing one? 画面の案内に従う
How would you like to authenticate GitHub CLI? Login with a web browser
```

Lightsailはheadlessなので、表示されたURLとコードを手元のブラウザで開いて認証する。
SSH key の作成とGitHubへの登録は、基本的にこの `gh auth login` フローに任せる。

状態確認:

```bash
codex login status
claude auth status --text
gh auth status
```

## 6. GitHub SSH key 確認

`gh auth login --git-protocol ssh` の後、SSH key とGitHub接続を確認する。

```bash
sudo -iu agentbot
ls -la ~/.ssh
gh ssh-key list
gh config get git_protocol
ssh -T git@github.com
```

`gh config get git_protocol` は `ssh` になっていることを確認する。
`ssh -T git@github.com` の初回は fingerprint 確認が出るので、GitHubであることを確認して `yes`。
成功すると shell access はないが認証できた、という趣旨のメッセージが出る。

`gh auth login` でSSH keyを作らなかった、または別名の鍵を明示したい場合だけ手動で作る。

```bash
ssh-keygen -t ed25519 -C "agentbot@agent-lab-01" -f ~/.ssh/id_ed25519_github
gh ssh-key add ~/.ssh/id_ed25519_github.pub --title "agent-lab-01 agentbot"
```

その場合はSSH configも明示する。

```bash
cat > ~/.ssh/config <<'EOF'
Host github.com
  HostName github.com
  User git
  IdentityFile ~/.ssh/id_ed25519_github
  IdentitiesOnly yes
EOF

chmod 600 ~/.ssh/config
```

## 7. Codex App から Remote Connection

ローカル Mac 側で `~/.codex/config.toml` に必要なら追加する。

```toml
[features]
remote_connections = true
```

ローカル Mac で SSH alias が解決できることを確認する。

```bash
ssh lightsail-agent
which codex
codex --version
```

Codex App:

```text
Settings > Connections > SSH host を追加/有効化 > remote project folder を選択
```

remote project folder の例:

```text
/srv/agent-jobs/repos/agent-sandbox
```

## 8. サンプルジョブを追加

```bash
cd /srv/agent-jobs/repos/agent-sandbox
sudo ./scripts/install-agent-job.sh vulnerability-watch examples/agent-jobs/vulnerability-watch.md codex
```

手動実行:

```bash
sudo -iu agentbot
/srv/agent-jobs/run-agent-job.sh codex vulnerability-watch
/srv/agent-jobs/run-agent-job.sh claude vulnerability-watch
```

ログ:

```bash
ls -lh /srv/agent-jobs/logs
tail -n 100 /srv/agent-jobs/logs/vulnerability-watch-*.log
```

## 9. スケジュール付きジョブを追加

手動実行が成功してから timer を入れる。例:

```bash
cd /srv/agent-jobs/repos/agent-sandbox
sudo ./scripts/install-agent-job.sh vulnerability-watch examples/agent-jobs/vulnerability-watch.md codex 'Mon..Fri 09:00'
sudo systemctl enable --now agent-vulnerability-watch.timer
systemctl list-timers | grep agent
```

timer対象サービスを手動で走らせる:

```bash
sudo systemctl start agent-vulnerability-watch.service
journalctl -u agent-vulnerability-watch.service -n 100 --no-pager
```

## 10. 既存 runner.py を使う

このリポジトリを Lightsail に置く。

```bash
sudo -iu agentbot
mkdir -p /srv/agent-jobs/repos
cd /srv/agent-jobs/repos
git clone <YOUR_REPO_URL> agent-sandbox
cd agent-sandbox
python3 -m venv .venv
. .venv/bin/activate
pip install -r requirements.txt
python runner.py status --repo .
python runner.py run --repo .
```

`tasks/task_list.yaml` の `agent` は `claude_code` または `codex` を指定する。

## 11. Snapshot

次が終わったら snapshot を作る。

- `codex login status` 成功
- `claude auth status --text` 成功
- `gh auth status` 成功
- 手動ジョブ成功、またはジョブ追加前のベース状態確認

Snapshot name:

```text
agent-lab-base-ubuntu2404
```
