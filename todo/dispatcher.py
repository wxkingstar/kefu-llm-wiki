#!/usr/bin/env python3
"""
kefu-todo dispatcher — 任务调度守护进程

功能:
  - 轮询任务列表，检查超时
  - 自动催促对接人（通过 hooks/notify_handler.sh）
  - 自动升级（超时升级到更高级别）
  - 完成后通知用户（通过 hooks/notify_customer.sh）

运行:
  python3 dispatcher.py              # 前台运行
  python3 dispatcher.py --once       # 只跑一次 tick
  python3 dispatcher.py --tick-interval 60  # 自定义间隔

架构:
  通知通道全部通过 hooks/ 实现，不依赖任何特定的通讯系统。
"""

import json
import logging
import os
import subprocess
import time
import signal
from datetime import datetime

import yaml

# ============================================================
# 配置
# ============================================================
SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
PROJECT_DIR = os.path.dirname(SCRIPT_DIR)
HOOKS_DIR = os.path.join(PROJECT_DIR, "hooks")
TASKS_FILE = os.path.join(SCRIPT_DIR, "tasks.json")

with open(os.path.join(SCRIPT_DIR, "config.yaml")) as f:
    CONFIG = yaml.safe_load(f)

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(message)s",
    handlers=[
        logging.StreamHandler(),
        logging.FileHandler(os.path.join(SCRIPT_DIR, "dispatcher.log")),
    ],
)
log = logging.getLogger("dispatcher")

# 优雅退出
running = True
def handle_signal(_sig, _frame):
    global running
    log.info("收到退出信号，准备停止...")
    running = False

signal.signal(signal.SIGINT, handle_signal)
signal.signal(signal.SIGTERM, handle_signal)


# ============================================================
# 通知 Hooks
# ============================================================
def notify_handler(handler, message):
    """通过 hook 通知内部对接人"""
    hook = os.path.join(HOOKS_DIR, "notify_handler.sh")
    if not os.path.isfile(hook):
        log.warning("notify_handler.sh 未实现，跳过通知")
        return
    try:
        subprocess.run([hook, handler, message], check=True, timeout=30)
    except Exception as e:
        log.error(f"通知对接人失败: {e}")


def notify_customer(user_id, message):
    """通过 hook 通知用户"""
    hook = os.path.join(HOOKS_DIR, "notify_customer.sh")
    if not os.path.isfile(hook):
        log.warning("notify_customer.sh 未实现，跳过通知")
        return
    try:
        subprocess.run([hook, str(user_id), message], check=True, timeout=30)
    except Exception as e:
        log.error(f"通知用户失败: {e}")


# ============================================================
# 任务存储
# ============================================================
def load_tasks():
    if os.path.exists(TASKS_FILE):
        with open(TASKS_FILE) as f:
            return json.load(f)
    return {"counter": 0, "tasks": []}


def save_tasks(data):
    with open(TASKS_FILE, "w") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)


# ============================================================
# 调度逻辑
# ============================================================
def get_sla_minutes(category, priority):
    """根据分类和优先级计算 SLA 时限"""
    base = CONFIG.get("sla", {}).get(category, 240)  # 默认4小时
    factor = CONFIG.get("priority_factor", {}).get(priority, 1.0)
    return base * factor


def tick():
    """一次调度循环"""
    data = load_tasks()
    now = datetime.now()
    esc_config = CONFIG.get("escalation", {})
    remind_interval = esc_config.get("remind_interval", 30)
    max_remind = esc_config.get("max_remind", 3)
    max_escalation = esc_config.get("max_escalation", 3)
    templates = CONFIG.get("templates", {})

    changed = False

    for task in data["tasks"]:
        if task["status"] in ("resolved", "closed"):
            continue

        created = datetime.fromisoformat(task["created_at"])
        updated = datetime.fromisoformat(task["updated_at"])
        elapsed = (now - created).total_seconds() / 60  # 分钟
        since_update = (now - updated).total_seconds() / 60

        sla = get_sla_minutes(task["category"], task["priority"])

        # 1. 分配新任务
        if task["status"] == "pending":
            task["status"] = "assigned"
            task["updated_at"] = now.isoformat()
            msg = templates.get("new_task", "新任务: {summary}").format(**task)
            notify_handler(task.get("handler", "default"), msg)
            log.info(f"[{task['task_id']}] 已分配: {task['summary']}")
            changed = True
            continue

        # 2. 检查是否需要催促
        if since_update >= remind_interval and task["remind_count"] < max_remind:
            task["remind_count"] += 1
            task["updated_at"] = now.isoformat()
            msg = templates.get("remind", "催促: {summary}").format(
                elapsed=int(elapsed), **task
            )
            notify_handler(task.get("handler", "default"), msg)
            log.info(f"[{task['task_id']}] 催促 #{task['remind_count']}")
            changed = True

        # 3. 检查是否需要升级
        if (
            task["remind_count"] >= max_remind
            and task["escalation_level"] < max_escalation
            and since_update >= remind_interval
        ):
            task["escalation_level"] += 1
            task["remind_count"] = 0
            task["updated_at"] = now.isoformat()
            msg = templates.get("escalate", "升级: {summary}").format(
                level=task["escalation_level"], **task
            )
            notify_handler(task.get("handler", "default"), msg)
            log.info(
                f"[{task['task_id']}] 升级到级别 {task['escalation_level']}"
            )
            changed = True

        # 4. SLA 超时告警
        if elapsed > sla and task.get("sla_warned") != True:
            task["sla_warned"] = True
            log.warning(
                f"[{task['task_id']}] SLA 超时: {task['category']} "
                f"(已 {int(elapsed)}min, SLA {int(sla)}min)"
            )
            changed = True

    if changed:
        save_tasks(data)


# ============================================================
# 主循环
# ============================================================
def main():
    import argparse

    parser = argparse.ArgumentParser()
    parser.add_argument("--once", action="store_true", help="只跑一次")
    parser.add_argument(
        "--tick-interval",
        type=int,
        default=CONFIG.get("tick_interval", 120),
        help="轮询间隔（秒）",
    )
    args = parser.parse_args()

    log.info(f"Dispatcher 启动 (间隔: {args.tick_interval}s)")

    if args.once:
        tick()
        return

    while running:
        try:
            tick()
        except Exception as e:
            log.error(f"Tick 异常: {e}")
        time.sleep(args.tick_interval)

    log.info("Dispatcher 已停止")


if __name__ == "__main__":
    main()
