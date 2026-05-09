import sys
import argparse

from .commands import cmd_approve, cmd_reset, cmd_run, cmd_skip, cmd_status
from .paths import resolve_paths


def main():
    parser = argparse.ArgumentParser(description="AIエージェント タスクランナー")
    parser.add_argument("command", choices=["run", "approve", "skip", "status", "reset"])
    parser.add_argument("task_id", nargs="?", help="approve/skip 時のタスクID")
    parser.add_argument("--repo", required=True, help="対象リポジトリのパス")
    args = parser.parse_args()

    paths = resolve_paths(args.repo)

    if args.command == "run":
        cmd_run(paths)
    elif args.command == "approve":
        if not args.task_id:
            print("[エラー] approve にはタスクIDが必要です")
            sys.exit(1)
        cmd_approve(args.task_id, paths)
    elif args.command == "skip":
        if not args.task_id:
            print("[エラー] skip にはタスクIDが必要です")
            sys.exit(1)
        cmd_skip(args.task_id, paths)
    elif args.command == "status":
        cmd_status(paths)
    elif args.command == "reset":
        cmd_reset(paths)
