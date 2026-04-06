#!/usr/bin/env bash
# 示例 hook: 客诉分类数据源
#
# 接口:
#   feedback_data.sh --days N --type categories   → 输出 TSV: 分类\t数量
#   feedback_data.sh --days N --type trends        → 输出 TSV: 分类\t上期\t本期\t变化百分比

DAYS=7
TYPE="categories"

while [[ $# -gt 0 ]]; do
  case $1 in
    --days) DAYS="$2"; shift 2 ;;
    --type) TYPE="$2"; shift 2 ;;
    *) shift ;;
  esac
done

case "$TYPE" in
  categories)
    # TODO: 替换为从你的数据库/API获取真实数据
    #
    # MySQL 示例:
    #   mysql -h $DB_HOST -u $DB_USER -p$DB_PASS $DB_NAME -N -e \
    #     "SELECT category, COUNT(*) FROM sessions
    #      WHERE created_at > DATE_SUB(NOW(), INTERVAL $DAYS DAY)
    #      GROUP BY category ORDER BY 2 DESC LIMIT 20"
    echo -e "退款咨询\t150"
    echo -e "物流查询\t120"
    echo -e "商品咨询\t80"
    echo -e "订单修改\t60"
    echo -e "投诉建议\t30"
    ;;

  trends)
    # 输出 TSV: 分类\t上期数量\t本期数量\t变化百分比
    echo -e "退款咨询\t130\t150\t15"
    echo -e "物流查询\t100\t120\t20"
    echo -e "商品咨询\t90\t80\t-11"
    ;;

  *)
    echo "未知类型: $TYPE" >&2
    exit 1
    ;;
esac
