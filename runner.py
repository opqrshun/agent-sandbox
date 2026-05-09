#!/usr/bin/env python3
"""
AIエージェント タスクランナー
使い方:
  python runner.py run --repo ~/project-a
  python runner.py approve 1 --repo ~/project-a
  python runner.py skip 2 --repo ~/project-a
  python runner.py status --repo ~/project-a
  python runner.py reset --repo ~/project-a
"""
from runner.cli import main

if __name__ == "__main__":
    main()
