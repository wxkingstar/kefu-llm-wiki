#!/usr/bin/env bash
# 示例 hook: 商品查询
#
# 接口:
#   product_query.sh info <商品ID>      → 输出商品详情（key=value格式）
#   product_query.sh search <关键词>    → 输出搜索结果（TSV格式）

set -euo pipefail

ACTION="${1:-}"
shift || true

case "$ACTION" in
  info)
    PRODUCT_ID="${1:?用法: product_query.sh info <商品ID>}"

    # TODO: 替换为你的数据源查询
    echo "product_id=$PRODUCT_ID"
    echo "name=示例商品"
    echo "price=299.00"
    echo "stock=50"
    echo "category=图书"
    echo "status=在售"
    ;;

  search)
    KEYWORD="${1:?用法: product_query.sh search <关键词>}"

    # 输出 TSV 格式：商品ID\t名称\t价格\t库存
    echo -e "商品ID\t名称\t价格\t库存"
    echo -e "P001\t${KEYWORD}相关商品1\t99.00\t20"
    echo -e "P002\t${KEYWORD}相关商品2\t199.00\t5"
    ;;

  *)
    echo "未知操作: $ACTION" >&2
    exit 1
    ;;
esac
