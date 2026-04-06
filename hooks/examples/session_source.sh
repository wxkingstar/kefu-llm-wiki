#!/usr/bin/env bash
# 示例 hook: 客服会话数据源
#
# 用于评估层（compare/）获取历史客服会话。
#
# 接口:
#   session_source.sh --since <分钟数> --limit <条数>  → 输出 JSON 数组
#
# 输出格式 (JSON):
# [
#   {
#     "session_id": "12345",
#     "user_id": "U001",
#     "messages": [
#       {"role": "user", "content": "..."},
#       {"role": "agent", "content": "..."}
#     ],
#     "category": "退款咨询",
#     "start_time": "2026-04-01 10:00:00"
#   }
# ]

SINCE=60
LIMIT=10

while [[ $# -gt 0 ]]; do
  case $1 in
    --since) SINCE="$2"; shift 2 ;;
    --limit) LIMIT="$2"; shift 2 ;;
    *) shift ;;
  esac
done

# TODO: 替换为从你的客服系统获取真实会话数据
# 示例：从七鱼/Zendesk/Freshdesk/自建系统的数据库或 API 获取

cat << 'SAMPLE_JSON'
[
  {
    "session_id": "DEMO001",
    "user_id": "U001",
    "messages": [
      {"role": "user", "content": "我的订单什么时候发货？订单号 ORD20260401001"},
      {"role": "agent", "content": "您好，查询到您的订单目前在备货中，预计明天发出，发出后会短信通知您物流单号。"}
    ],
    "category": "物流查询",
    "start_time": "2026-04-01 10:30:00"
  },
  {
    "session_id": "DEMO002",
    "user_id": "U002",
    "messages": [
      {"role": "user", "content": "我想退款"},
      {"role": "agent", "content": "好的，请问是哪个订单呢？"},
      {"role": "user", "content": "最近那个"},
      {"role": "agent", "content": "查到您最近的订单是 ORD20260328001，商品为《示例图书》，金额159元。确认要申请退款吗？"}
    ],
    "category": "退款咨询",
    "start_time": "2026-04-01 11:00:00"
  }
]
SAMPLE_JSON
