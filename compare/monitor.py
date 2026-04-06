#!/usr/bin/env python3
"""
kefu-compare monitor — 持续监控 + 自动评分

用法:
  python3 monitor.py --since 60 --limit 10   # 单次：处理最近60分钟的会话
  python3 monitor.py --summary                # 查看汇总
  python3 monitor.py --reset                  # 重置已处理记录

数据来源通过 hooks/session_source.sh 获取。
"""

import json
import os
import re
import subprocess
import sys
from datetime import datetime

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
PROJECT_DIR = os.path.dirname(SCRIPT_DIR)
HOOKS_DIR = os.path.join(PROJECT_DIR, "hooks")
RESULTS_FILE = os.path.join(SCRIPT_DIR, "monitor_results.jsonl")
PROCESSED_FILE = os.path.join(SCRIPT_DIR, ".monitor_processed")


def get_sessions(since_minutes, limit):
    hook = os.path.join(HOOKS_DIR, "session_source.sh")
    if not os.path.isfile(hook):
        print("ERROR: hooks/session_source.sh 未实现")
        sys.exit(1)
    try:
        result = subprocess.run(
            [hook, "--since", str(since_minutes), "--limit", str(limit)],
            capture_output=True, text=True, timeout=30,
        )
        if result.returncode == 0 and result.stdout.strip():
            return json.loads(result.stdout)
    except Exception as e:
        print(f"获取会话失败: {e}")
    return []


def load_processed():
    if os.path.exists(PROCESSED_FILE):
        with open(PROCESSED_FILE) as f:
            return set(line.strip() for line in f if line.strip())
    return set()


def mark_processed(session_id):
    with open(PROCESSED_FILE, "a") as f:
        f.write(session_id + "\n")


def generate_ai_response(messages):
    user_text = "\n".join(m["content"] for m in messages if m["role"] == "user")
    system_prompt = os.path.join(PROJECT_DIR, "agent", "system-prompt.md")
    try:
        result = subprocess.run(
            ["claude", "-p", "--model", "sonnet",
             "--system-prompt", system_prompt,
             "--permission-mode", "bypassPermissions",
             "--tools", "Read,Bash,Glob",
             "--add-dir", os.path.join(PROJECT_DIR, "wiki"),
             "--add-dir", os.path.join(PROJECT_DIR, "cli")],
            input=user_text, capture_output=True, text=True, timeout=120,
        )
        if result.returncode == 0:
            return result.stdout.strip()
    except Exception:
        pass
    return ""


def score_response(human_resp, ai_resp, user_text):
    prompt = f"""对比人工客服和AI客服的回答，评分(1-10)。
用户: {user_text}
人工: {human_resp}
AI: {ai_resp}
输出JSON: {{"accuracy":N,"completeness":N,"professionalism":N,"tone":N,"winner":"ai/human/tie","summary":"..."}}"""

    try:
        result = subprocess.run(
            ["claude", "-p", "--model", "haiku"],
            input=prompt, capture_output=True, text=True, timeout=60,
        )
        if result.returncode == 0:
            match = re.search(r"\{[\s\S]*\}", result.stdout)
            if match:
                return json.loads(match.group())
    except Exception:
        pass
    return None


def run_monitor(since, limit):
    sessions = get_sessions(since, limit)
    processed = load_processed()

    new_sessions = [s for s in sessions if s["session_id"] not in processed]
    if not new_sessions:
        print("无新会话需要处理")
        return

    print(f"发现 {len(new_sessions)} 条新会话")

    for s in new_sessions:
        sid = s["session_id"]
        print(f"\n处理 {sid}...")

        messages = s["messages"]
        human_msgs = [m for m in messages if m["role"] == "agent"]
        human_resp = "\n".join(m["content"] for m in human_msgs)
        user_text = "\n".join(m["content"] for m in messages if m["role"] == "user")

        ai_resp = generate_ai_response(messages)
        score = score_response(human_resp, ai_resp, user_text)

        result = {
            "session_id": sid,
            "category": s.get("category", ""),
            "timestamp": datetime.now().isoformat(),
            "score": score,
        }

        with open(RESULTS_FILE, "a") as f:
            f.write(json.dumps(result, ensure_ascii=False) + "\n")

        mark_processed(sid)

        if score:
            avg = sum(score.get(d, 0) for d in ["accuracy", "completeness", "professionalism", "tone"]) / 4
            print(f"  均分: {avg:.1f} | 胜者: {score.get('winner', '?')}")
        else:
            print("  评分失败")


def show_summary():
    if not os.path.exists(RESULTS_FILE):
        print("无评测结果")
        return

    results = []
    with open(RESULTS_FILE) as f:
        for line in f:
            if line.strip():
                results.append(json.loads(line))

    if not results:
        print("无评测结果")
        return

    dims = ["accuracy", "completeness", "professionalism", "tone"]
    totals = {d: 0 for d in dims}
    wins = {"ai": 0, "human": 0, "tie": 0}
    count = 0

    for r in results:
        s = r.get("score")
        if not s:
            continue
        count += 1
        for d in dims:
            totals[d] += s.get(d, 0) if isinstance(s.get(d), (int, float)) else 0
        w = s.get("winner", "tie")
        wins[w] = wins.get(w, 0) + 1

    if count == 0:
        print("无有效评分")
        return

    print(f"=== 评测汇总 ({count} 条) ===")
    for d in dims:
        labels = {"accuracy": "准确性", "completeness": "完整性", "professionalism": "专业性", "tone": "语气"}
        print(f"  {labels[d]}: {totals[d]/count:.1f}")
    print(f"  AI胜: {wins.get('ai',0)} | 人工胜: {wins.get('human',0)} | 平局: {wins.get('tie',0)}")
    wr = wins.get("ai", 0) / max(wins.get("ai", 0) + wins.get("human", 0), 1) * 100
    print(f"  AI 胜率: {wr:.0f}%")


if __name__ == "__main__":
    import argparse
    parser = argparse.ArgumentParser()
    parser.add_argument("--since", type=int, default=60, help="最近N分钟")
    parser.add_argument("--limit", type=int, default=10, help="最多处理N条")
    parser.add_argument("--summary", action="store_true", help="查看汇总")
    parser.add_argument("--reset", action="store_true", help="重置已处理记录")
    args = parser.parse_args()

    if args.summary:
        show_summary()
    elif args.reset:
        for f in [PROCESSED_FILE, RESULTS_FILE]:
            if os.path.exists(f):
                os.remove(f)
        print("已重置")
    else:
        run_monitor(args.since, args.limit)
