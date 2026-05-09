import sys
import json
import yaml


def load_state(paths):
    if paths["state_file"].exists():
        return json.loads(paths["state_file"].read_text())
    return {"completed": [], "current": None}


def save_state(state, paths):
    paths["state_file"].write_text(json.dumps(state, indent=2, ensure_ascii=False))


def load_tasks(paths):
    if not paths["task_file"].exists():
        print(f"[エラー] タスクファイルが見つかりません: {paths['task_file']}")
        sys.exit(1)
    return yaml.safe_load(paths["task_file"].read_text())["tasks"]
