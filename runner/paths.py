import sys
from pathlib import Path


def resolve_paths(repo_path: str):
    repo = Path(repo_path).expanduser().resolve()
    if not repo.exists():
        print(f"[エラー] リポジトリが見つかりません: {repo}")
        sys.exit(1)
    return {
        "repo":       repo,
        "task_file":  repo / "tasks" / "task_list.yaml",
        "state_file": repo / "tasks" / ".runner_state.json",
        "mcp_file":   repo / ".mcp.json",
    }
