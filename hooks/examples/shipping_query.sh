#!/usr/bin/env bash
# 示例 hook: 物流查询
#
# 接口:
#   shipping_query.sh track <订单号>   → 输出物流轨迹

set -euo pipefail

ACTION="${1:-}"
shift || true

case "$ACTION" in
  track)
    ORDER_SN="${1:?用法: shipping_query.sh track <订单号>}"

    # TODO: 替换为你的物流查询 API
    echo "order_sn=$ORDER_SN"
    echo "carrier=顺丰速运"
    echo "tracking_number=SF1234567890"
    echo "status=运输中"
    echo ""
    echo "轨迹:"
    echo "  2026-04-03 18:00 已发货，等待揽收"
    echo "  2026-04-03 20:30 快递员已揽收"
    echo "  2026-04-04 06:00 到达北京转运中心"
    echo "  2026-04-04 14:00 从北京发往上海"
    ;;

  *)
    echo "未知操作: $ACTION" >&2
    exit 1
    ;;
esac
