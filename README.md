# agent-sandbox

AIエージェント連携と Lightsail 上の実行環境を検証するためのサンドボックス。

## Lightsail agent environment

- 設計: [docs/lightsail-agent-design.md](docs/lightsail-agent-design.md)
- 構築手順: [docs/lightsail-agent-setup.md](docs/lightsail-agent-setup.md)
- Launch script: [scripts/bootstrap-lightsail-agent.sh](scripts/bootstrap-lightsail-agent.sh)
- ジョブ追加script: [scripts/install-agent-job.sh](scripts/install-agent-job.sh)
- サンプルジョブ: [examples/agent-jobs/vulnerability-watch.md](examples/agent-jobs/vulnerability-watch.md)

既存の [runner.py](runner.py) は `tasks/task_list.yaml` の `agent` に応じて `claude_code` と `codex` を切り替える。
