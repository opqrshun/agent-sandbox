import subprocess


def run_claude_code(prompt, task_id, repo):
    print(f"[Claude Code] タスク {task_id} 実行中...")
    result = subprocess.run(
        ["claude", "--print", prompt],
        capture_output=True, text=True, timeout=300, cwd=str(repo),
    )
    if result.returncode != 0:
        raise RuntimeError(f"Claude Code エラー:\n{result.stderr}")
    return result.stdout.strip()


def run_codex(prompt, task_id, repo):
    print(f"[Codex] タスク {task_id} 実行中...")
    result = subprocess.run(
        ["codex", "exec", "--ask-for-approval", "never", "--sandbox", "workspace-write", prompt],
        capture_output=True, text=True, timeout=300, cwd=str(repo),
    )
    if result.returncode != 0:
        raise RuntimeError(f"Codex エラー:\n{result.stderr}")
    return result.stdout.strip()


def run_agent(task, repo):
    agent   = task.get("agent", "claude_code")
    prompt  = task["prompt"]
    task_id = task["id"]

    if agent == "claude_code":
        return run_claude_code(prompt, task_id, repo)
    elif agent == "codex":
        return run_codex(prompt, task_id, repo)
    else:
        raise ValueError(f"未知のエージェント: {agent}（将来の拡張スロット）")
