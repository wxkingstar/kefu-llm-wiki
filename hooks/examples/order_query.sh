#!/usr/bin/env bash
# 示例 hook: 订单查询
#
# 实际使用时，将此文件复制到 hooks/order_query.sh 并修改为连接你的数据源。
# 可以用 bash + mysql/curl，也可以用 python/node 实现。
#
# 接口:
#   order_query.sh info <订单号>     → 输出订单详情（key=value格式）
#   order_query.sh list <用户ID>     → 输出订单列表（TSV格式）

set -euo pipefail

ACTION="${1:-}"
shift || true

case "$ACTION" in
  info)
    ORDER_SN="${1:?用法: order_query.sh info <订单号>}"

    # ================================================
    # TODO: 替换为你的数据源查询
    # 示例：从 MySQL 查询
    #   mysql -h $DB_HOST -u $DB_USER -p$DB_PASS $DB_NAME \
    #     -N -e "SELECT ... FROM orders WHERE order_sn='$ORDER_SN'"
    #
    # 示例：从 API 查询
    #   curl -s "https://api.example.com/orders/$ORDER_SN" | jq ...
    # ================================================

    # 以下是模拟数据，展示输出格式
    echo "order_sn=$ORDER_SN"
    echo "status=已发货"
    echo "created_at=2026-04-01 10:30:00"
    echo "total_amount=299.00"
    echo "user_id=10086"
    echo "items=示例商品A x1, 示例商品B x2"
    echo "shipping_method=标准配送"
    echo "tracking_number=SF1234567890"
    echo "estimated_delivery=2026-04-05"
    ;;

  list)
    USER_ID="${1:?用法: order_query.sh list <用户ID>}"

    # 输出 TSV 格式：订单号\t状态\t金额\t日期
    echo -e "订单号\t状态\t金额\t日期"
    echo -e "ORD20260401001\t已完成\t299.00\t2026-04-01"
    echo -e "ORD20260328001\t已完成\t159.00\t2026-03-28"
    echo -e "ORD20260320001\t已取消\t89.00\t2026-03-20"
    ;;

  *)
    echo "未知操作: $ACTION" >&2
    echo "可用: info, list" >&2
    exit 1
    ;;
esac
