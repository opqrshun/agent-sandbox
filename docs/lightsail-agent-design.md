# Lightsail Agent Environment Design

## 目的

AWS Lightsail に、Codex と Claude Code の両方から使えるエージェント実行環境を作る。

この環境は次の2用途を分けて扱う。

- 手元の Codex App から SSH Remote Connection で Lightsail 上のプロジェクトを直接操作する
- Lightsail 上で `codex exec` / `claude -p` を使い、定期ジョブや承認付きタスクを実行する

## 前提

- Instance: AWS Lightsail, Tokyo, Ubuntu 24.04 LTS
- Size: 最初は 4GB RAM 以上
- User: `agentbot`
- SSH aliases: `lightsail-admin` for `ubuntu`, `lightsail-agent` for `agentbot`
- Work directory: `/srv/agent-jobs`
- Repository root: `/srv/agent-jobs/repos/<repo-name>`
- Job prompts: `/srv/agent-jobs/prompts`
- Logs: `/srv/agent-jobs/logs`

## 全体構成

```text
Local Mac
  ├─ Codex App
  │   └─ SSH Remote Connection
  ├─ Terminal
  │   └─ ssh lightsail-agent
  └─ ~/.ssh/config

AWS Lightsail
  ├─ Ubuntu 24.04 LTS
  ├─ agentbot user
  ├─ Node.js 22
  ├─ Codex CLI
  ├─ Claude Code
  ├─ GitHub CLI
  └─ /srv/agent-jobs
      ├─ prompts/
      ├─ logs/
      ├─ repos/
      └─ run-agent-job.sh
```

## 責務分離

初期構築とジョブ運用は分ける。

- `bootstrap-lightsail-agent.sh`: OS、ユーザー、CLI、作業ディレクトリ、汎用runnerだけを用意する
- `install-agent-job.sh`: prompt、systemd service、systemd timer をジョブ単位で追加する
- `examples/agent-jobs/`: 後から追加するジョブpromptの雛形を置く

bootstrap は既存の prompt、service、timer を作らない。再実行時に運用中のジョブ定義を壊さないことを優先する。

## 接続設計

### 推奨

SSH は Tailscale などのプライベートネットワーク経由にする。

Codex の公式 Remote Connections は SSH ホスト上のファイルシステムとシェルに対してスレッドを実行できる。ただし alpha 扱いなので、`~/.codex/config.toml` に feature flag が必要な場合がある。

Codex App から使う SSH alias は `agentbot` で入る。Codex Remote Connections はリモートユーザーのログインシェル上で `codex` を起動するため、`agentbot` の `PATH` に Codex CLI が見える必要がある。

```toml
[features]
remote_connections = true
```

### 避ける

- Codex app-server の認証なし WebSocket listener を public network に出す
- Lightsail の SSH を `0.0.0.0/0` に開けたまま常用する
- `--dangerously-bypass-approvals-and-sandbox` を通常運用で使う

## 実行モード

### 1. Codex Remote Workbench

手元の Codex App から Lightsail のフォルダを直接開くモード。

向いている作業:

- リポジトリを読みながら対話的に設計、実装、レビューする
- ローカルにコードや認証情報を置きたくない
- Lightsail 上のビルド環境をそのまま使いたい

### 2. CLI Job Runner

Lightsail 上で `run-agent-job.sh <agent> <job-name>` を実行するモード。

向いている作業:

- 毎朝の脆弱性チェック
- リリースノート調査
- GitHub Issue / PR の棚卸し
- `runner.py` による Claude -> 承認 -> Codex -> Claude review のような連続タスク

ジョブ追加は `install-agent-job.sh` で行う。スケジュールが不要なジョブは prompt だけを入れ、必要になった時点で systemd timer を追加する。

## セキュリティ方針

- OS ユーザーは `agentbot` に分離する
- root でエージェントCLIを常用しない
- API key は `/srv/agent-jobs/.env` ではなく、必要なら `systemd` の `EnvironmentFile` か `agentbot` の shell profile に限定する
- SSH key は個人ごとに分ける
- Lightsail firewall は SSH のみ、できれば Tailscale IP または自宅/会社IPに限定する
- 初期構築と認証後に snapshot を作る

## 認証設計

Codex:

- リモート/headlessログイン: `codex login --device-auth`
- GUI環境での対話ログイン: `codex login`
- API key 利用: `printenv OPENAI_API_KEY | codex login --with-api-key`
- 状態確認: `codex login status`

Claude Code:

- 対話ログイン: `claude auth login`
- Console/API key: `ANTHROPIC_API_KEY`
- CI/スクリプト向けOAuth token: `CLAUDE_CODE_OAUTH_TOKEN`
- 状態確認: `claude auth status --text`

## 参考公式ドキュメント

- OpenAI Codex Remote Connections: https://developers.openai.com/codex/remote-connections
- OpenAI Codex CLI Reference: https://developers.openai.com/codex/cli/reference
- Anthropic Claude Code setup: https://docs.anthropic.com/en/docs/claude-code/getting-started
- Claude Code CLI Reference: https://code.claude.com/docs/en/cli-reference
- Claude Code Authentication: https://code.claude.com/docs/en/authentication
