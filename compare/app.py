"""
kefu-compare — 客服 AI 影子对比系统

左侧：真实客服回答 | 右侧：AI 回答 | 底部：AI 对比结论

数据来源通过 hooks/session_source.sh 获取，不依赖特定客服平台。

运行:
  cd compare && pip install -r requirements.txt && python3 app.py
  打开 http://localhost:50800
"""

import json
import os
import subprocess

from flask import Flask, render_template, jsonify, request
from flask_cors import CORS

app = Flask(__name__)
CORS(app)

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
PROJECT_DIR = os.path.dirname(SCRIPT_DIR)
HOOKS_DIR = os.path.join(PROJECT_DIR, "hooks")
WIKI_DIR = os.path.join(PROJECT_DIR, "wiki")


# ============================================================
# 数据获取（通过 hook）
# ============================================================
def get_sessions(since_minutes=60, limit=20):
    """通过 hook 获取客服会话列表"""
    hook = os.path.join(HOOKS_DIR, "session_source.sh")
    if not os.path.isfile(hook):
        return []
    try:
        result = subprocess.run(
            [hook, "--since", str(since_minutes), "--limit", str(limit)],
            capture_output=True,
            text=True,
            timeout=30,
        )
        if result.returncode == 0 and result.stdout.strip():
            return json.loads(result.stdout)
    except Exception as e:
        app.logger.error(f"获取会话失败: {e}")
    return []


def generate_ai_response(messages):
    """调用 LLM 生成 AI 回答"""
    user_msgs = [m for m in messages if m["role"] == "user"]
    if not user_msgs:
        return "（无用户消息）"

    user_text = "\n".join(m["content"] for m in user_msgs)
    system_prompt_path = os.path.join(PROJECT_DIR, "agent", "system-prompt.md")

    try:
        result = subprocess.run(
            [
                "claude",
                "-p",
                "--model", "sonnet",
                "--system-prompt", system_prompt_path,
                "--tools", "Read,Bash,Glob",
                "--add-dir", WIKI_DIR,
                "--add-dir", os.path.join(PROJECT_DIR, "cli"),
                "--permission-mode", "bypassPermissions",
            ],
            input=user_text,
            capture_output=True,
            text=True,
            timeout=120,
        )
        if result.returncode == 0:
            return result.stdout.strip()
    except Exception as e:
        app.logger.error(f"AI 生成失败: {e}")

    return "（AI 生成失败）"


def score_comparison(human_response, ai_response, user_messages):
    """用 LLM 评分对比"""
    prompt = f"""对比以下人工客服回答和AI客服回答，从4个维度评分（1-10分）。

用户问题:
{user_messages}

人工回答:
{human_response}

AI回答:
{ai_response}

请输出 JSON:
{{
  "accuracy": {{"score": N, "comment": "..."}},
  "completeness": {{"score": N, "comment": "..."}},
  "professionalism": {{"score": N, "comment": "..."}},
  "tone": {{"score": N, "comment": "..."}},
  "winner": "ai 或 human 或 tie",
  "summary": "一句话总结"
}}"""

    try:
        result = subprocess.run(
            ["claude", "-p", "--model", "haiku"],
            input=prompt,
            capture_output=True,
            text=True,
            timeout=60,
        )
        if result.returncode == 0:
            import re
            match = re.search(r"\{[\s\S]*\}", result.stdout)
            if match:
                return json.loads(match.group())
    except Exception as e:
        app.logger.error(f"评分失败: {e}")

    return None


# ============================================================
# 路由
# ============================================================
@app.route("/")
def index():
    return render_template("index.html")


@app.route("/batch")
def batch_page():
    return render_template("batch.html")


@app.route("/api/sessions")
def api_sessions():
    since = request.args.get("since", 60, type=int)
    limit = request.args.get("limit", 20, type=int)
    sessions = get_sessions(since, limit)
    return jsonify(sessions)


@app.route("/api/compare", methods=["POST"])
def api_compare():
    data = request.json
    messages = data.get("messages", [])
    human_response = data.get("human_response", "")

    # 生成 AI 回答
    ai_response = generate_ai_response(messages)

    # 评分对比
    user_text = "\n".join(m["content"] for m in messages if m["role"] == "user")
    score = score_comparison(human_response, ai_response, user_text)

    return jsonify({
        "ai_response": ai_response,
        "score": score,
    })


@app.route("/api/batch-compare", methods=["POST"])
def api_batch_compare():
    data = request.json
    session_ids = data.get("session_ids", [])
    sessions = get_sessions(since_minutes=10080, limit=100)  # 7天

    results = []
    for session in sessions:
        if session["session_id"] not in session_ids:
            continue

        messages = session["messages"]
        human_msgs = [m for m in messages if m["role"] == "agent"]
        human_response = "\n".join(m["content"] for m in human_msgs)

        ai_response = generate_ai_response(messages)
        user_text = "\n".join(m["content"] for m in messages if m["role"] == "user")
        score = score_comparison(human_response, ai_response, user_text)

        results.append({
            "session_id": session["session_id"],
            "category": session.get("category", ""),
            "ai_response": ai_response,
            "human_response": human_response,
            "score": score,
        })

    return jsonify(results)


# ============================================================
# 启动
# ============================================================
if __name__ == "__main__":
    app.run(host="0.0.0.0", port=50800, debug=True)
