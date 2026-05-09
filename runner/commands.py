from datetime import datetime

from .agents import run_agent
from .notify import request_approval
from .state import load_state, load_tasks, save_state


def cmd_run(paths):
    tasks     = load_tasks(paths)
    state     = load_state(paths)
    completed = set(state["completed"])
    repo      = paths["repo"]

    print(f"\n[ランナー開始] {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}")
    print(f"リポジトリ: {repo}")
    print(f"完了済み  : {list(completed)}\n")

    for task in tasks:
        task_id = task["id"]

        if task_id in completed:
            print(f"[スキップ] Step {task_id}: {task['name']} (完了済み)")
            continue

        depends_on = task.get("depends_on")
        if depends_on and depends_on not in completed:
            print(f"[待機] Step {task_id}: 依存 Step {depends_on} が未完了")
            break

        print(f"\n[実行] Step {task_id}: {task['name']}")
        print(f"  エージェント : {task['agent']}")
        print(f"  プロンプト   : {task['prompt'][:80]}...")

        try:
            result = run_agent(task, repo)
            preview = result[:200]
            suffix = "..." if len(result) > 200 else ""
            print(f"[完了] Step {task_id}\n{preview}{suffix}")
        except Exception as e:
            print(f"[エラー] Step {task_id}: {e}")
            break

        if task.get("approval_required"):
            request_approval(task, result, repo)
            state["current"] = task_id
            save_state(state, paths)
            print("[停止] 承認待ちのため一時停止")
            break
        else:
            completed.add(task_id)
            state["completed"] = list(completed)
            save_state(state, paths)

    print(f"\n[ランナー終了] {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}")


def cmd_approve(task_id, paths):
    state = load_state(paths)
    completed = set(state["completed"])
    completed.add(task_id)
    state["completed"] = list(completed)
    state["current"] = None
    save_state(state, paths)
    print(f"[承認] Step {task_id} を承認しました")
    print(f"次のタスクを実行: python runner.py run --repo {paths['repo']}")


def cmd_skip(task_id, paths):
    cmd_approve(task_id, paths)
    print(f"[スキップ] Step {task_id}")


def cmd_status(paths):
    state = load_state(paths)
    tasks = load_tasks(paths)
    print(f"\nリポジトリ: {paths['repo']}")
    print(f"完了済み  : {state['completed']}")
    print(f"承認待ち  : {state['current']}")
    print()
    for task in tasks:
        tid = task["id"]
        if tid in state["completed"]:
            mark = "✓"
        elif tid == state["current"]:
            mark = "⏳"
        else:
            mark = "○"
        print(f"  {mark} Step {tid}: {task['name']} [{task['agent']}]")
    print()


def cmd_reset(paths):
    if paths["state_file"].exists():
        paths["state_file"].unlink()
    print(f"[リセット] {paths['repo']} の状態をリセットしました")
