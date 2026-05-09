from datetime import datetime

import requests

from .config import FROM_EMAIL, RESEND_API_KEY


def send_email(to_email, subject, body):
    if not RESEND_API_KEY:
        print(f"[通知] RESEND_API_KEY 未設定のためスキップ")
        print(f"  件名: {subject}")
        return

    res = requests.post(
        "https://api.resend.com/emails",
        headers={
            "Authorization": f"Bearer {RESEND_API_KEY}",
            "Content-Type": "application/json",
        },
        json={
            "from": FROM_EMAIL,
            "to": [to_email],
            "subject": subject,
            "text": body,
        },
    )
    if res.status_code in (200, 201):
        print(f"[通知] メール送信成功 → {to_email}")
    else:
        print(f"[通知] メール送信失敗: {res.text}")


def request_approval(task, result, repo):
    email     = task.get("notify_email", "")
    task_name = task["name"]
    task_id   = task["id"]

    subject = f"[承認待ち] Step {task_id}: {task_name}"
    body = f"""
AIエージェント タスクランナーより

Step {task_id}「{task_name}」が完了しました。
内容を確認して承認してください。

リポジトリ: {repo}

── 実行結果 ──────────────────────────
{result[:1000]}
{'...(省略)' if len(result) > 1000 else ''}
─────────────────────────────────────

承認する場合:
  python runner.py approve {task_id} --repo {repo}

スキップする場合:
  python runner.py skip {task_id} --repo {repo}

実行日時: {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}
    """.strip()

    if email:
        send_email(email, subject, body)

    print(f"\n{'='*50}")
    print(f"[承認待ち] Step {task_id}: {task_name}")
    print(f"  承認   : python runner.py approve {task_id} --repo {repo}")
    print(f"  スキップ: python runner.py skip {task_id} --repo {repo}")
    print(f"{'='*50}\n")
