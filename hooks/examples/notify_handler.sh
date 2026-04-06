#!/usr/bin/env bash
# 示例 hook: 通知内部对接人
#
# 接口:
#   notify_handler.sh <handler_name> <message>
#
# 实现选项:
#   - 企业微信群机器人 Webhook
#   - Slack Webhook
#   - 飞书机器人
#   - 钉钉机器人
#   - Email
#   - 任何支持 Webhook 的系统

set -euo pipefail

HANDLER="${1:?用法: notify_handler.sh <handler> <message>}"
MESSAGE="${2:?缺少消息内容}"

# ================================================
# TODO: 替换为你的通知渠道
#
# 企业微信示例:
#   curl -s "$WECOM_WEBHOOK_URL" \
#     -H 'Content-Type: application/json' \
#     -d "{\"msgtype\":\"text\",\"text\":{\"content\":\"[$HANDLER] $MESSAGE\"}}"
#
# Slack 示例:
#   curl -s -X POST "$SLACK_WEBHOOK_URL" \
#     -H 'Content-Type: application/json' \
#     -d "{\"text\":\"[$HANDLER] $MESSAGE\"}"
#
# 飞书示例:
#   curl -s "$LARK_WEBHOOK_URL" \
#     -H 'Content-Type: application/json' \
#     -d "{\"msg_type\":\"text\",\"content\":{\"text\":\"[$HANDLER] $MESSAGE\"}}"
# ================================================

echo "[通知] 发送给 $HANDLER: $MESSAGE"
echo "(当前为模拟模式，请实现 hooks/notify_handler.sh)"
