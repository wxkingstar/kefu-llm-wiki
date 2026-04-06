#!/usr/bin/env python3
"""
kefu-todo — 任务管理 CLI

用法:
  python3 todo.py create --category "退款审批" --summary "..." [--user-id ID] [--priority N]
  python3 todo.py list [--status open|closed|all] [--user-id ID]
  python3 todo.py status <task_id>
  python3 todo.py resolve <task_id> --resolution "..."
"""

import argparse
import json
import os
import sys
from datetime import datetime

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
TASKS_FILE = os.path.join(SCRIPT_DIR, "tasks.json")
LOG_FILE = os.path.join(SCRIPT_DIR, "todo.log")

# ============================================================
# 存储（JSON 文件，可替换为数据库）
# ============================================================

def load_tasks():
    if os.path.exists(TASKS_FILE):
        with open(TASKS_FILE) as f:
            return json.load(f)
    return {"counter": 0, "tasks": []}


def save_tasks(data):
    with open(TASKS_FILE, "w") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)


def log_event(task_id, event, detail=""):
    ts = datetime.now().strftime("%Y-%m-%d %H:%M:%S")
    line = f"[{ts}] [{task_id}] {event} | {detail}\n"
    with open(LOG_FILE, "a") as f:
        f.write(line)


# ============================================================
# 命令
# ============================================================

def cmd_create(args):
    data = load_tasks()
    data["counter"] += 1
    task_id = f"T{datetime.now().strftime('%Y%m%d')}{data['counter']:04d}"

    task = {
        "task_id": task_id,
        "category": args.category,
        "summary": args.summary,
        "user_id": args.user_id or "",
        "order_sn": args.order_sn or "",
        "priority": args.priority,
        "status": "pending",
        "escalation_level": 0,
        "remind_count": 0,
        "created_at": datetime.now().isoformat(),
        "updated_at": datetime.now().isoformat(),
        "resolution": "",
    }

    data["tasks"].append(task)
    save_tasks(data)
    log_event(task_id, "CREATED", f"{args.category} | {args.summary}")

    print(f"task_id={task_id}")
    print(f"category={args.category}")
    print(f"summary={args.summary}")
    print(f"priority=P{args.priority}")
    print(f"status=pending")


def cmd_list(args):
    data = load_tasks()
    tasks = data["tasks"]

    if args.status == "open":
        tasks = [t for t in tasks if t["status"] not in ("closed", "resolved")]
    elif args.status == "closed":
        tasks = [t for t in tasks if t["status"] in ("closed", "resolved")]

    if args.user_id:
        tasks = [t for t in tasks if t["user_id"] == args.user_id]

    if not tasks:
        print("无任务")
        return

    print(f"{'任务ID':<16} {'分类':<12} {'状态':<10} {'优先级':<6} {'摘要'}")
    print("-" * 70)
    for t in tasks:
        print(f"{t['task_id']:<16} {t['category']:<12} {t['status']:<10} P{t['priority']:<5} {t['summary'][:30]}")


def cmd_status(args):
    data = load_tasks()
    task = next((t for t in data["tasks"] if t["task_id"] == args.task_id), None)

    if not task:
        print(f"任务不存在: {args.task_id}")
        sys.exit(1)

    for k, v in task.items():
        print(f"{k}={v}")


def cmd_resolve(args):
    data = load_tasks()
    task = next((t for t in data["tasks"] if t["task_id"] == args.task_id), None)

    if not task:
        print(f"任务不存在: {args.task_id}")
        sys.exit(1)

    task["status"] = "resolved"
    task["resolution"] = args.resolution
    task["updated_at"] = datetime.now().isoformat()
    save_tasks(data)
    log_event(args.task_id, "RESOLVED", args.resolution)

    print(f"任务 {args.task_id} 已完结: {args.resolution}")


# ============================================================
# 主入口
# ============================================================

def main():
    parser = argparse.ArgumentParser(description="kefu-todo 任务管理")
    sub = parser.add_subparsers(dest="command")

    # create
    p_create = sub.add_parser("create")
    p_create.add_argument("--category", required=True)
    p_create.add_argument("--summary", required=True)
    p_create.add_argument("--user-id", default="")
    p_create.add_argument("--order-sn", default="")
    p_create.add_argument("--priority", type=int, default=2)

    # list
    p_list = sub.add_parser("list")
    p_list.add_argument("--status", choices=["open", "closed", "all"], default="open")
    p_list.add_argument("--user-id", default="")

    # status
    p_status = sub.add_parser("status")
    p_status.add_argument("task_id")

    # resolve
    p_resolve = sub.add_parser("resolve")
    p_resolve.add_argument("task_id")
    p_resolve.add_argument("--resolution", required=True)

    args = parser.parse_args()

    if args.command == "create":
        cmd_create(args)
    elif args.command == "list":
        cmd_list(args)
    elif args.command == "status":
        cmd_status(args)
    elif args.command == "resolve":
        cmd_resolve(args)
    else:
        parser.print_help()


if __name__ == "__main__":
    main()
