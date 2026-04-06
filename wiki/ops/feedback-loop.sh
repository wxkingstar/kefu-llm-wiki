#!/usr/bin/env bash
# Feedback Loop — 从客诉数据和评测结果中发现知识缺口
# 用法: bash feedback-loop.sh [--days 7]
#
# 数据来源通过 hooks/feedback_data.sh 提供

set -euo pipefail

WIKI_DIR="$(cd "$(dirname "$0")/.." && pwd)"
PROJECT_DIR="$(cd "$WIKI_DIR/.." && pwd)"
GAPS_FILE="$WIKI_DIR/gaps.md"
HOOKS_DIR="$PROJECT_DIR/hooks"
TODAY=$(date '+%Y-%m-%d')
DAYS=7

while [[ $# -gt 0 ]]; do
  case $1 in
    --days) DAYS="$2"; shift 2 ;;
    *) shift ;;
  esac
done

echo "=========================================="
echo " Feedback Loop — $TODAY"
echo " 分析范围: 最近 ${DAYS} 天"
echo "=========================================="
echo ""

# ============================================================
# 1. 获取分类分布（通过 hook）
# ============================================================
echo "--- 1. 客诉分类分布 (最近 ${DAYS} 天) ---"

if [ -x "$HOOKS_DIR/feedback_data.sh" ]; then
  # hook 应输出 TSV 格式: 分类\t数量
  categories_data=$("$HOOKS_DIR/feedback_data.sh" --days "$DAYS" --type categories 2>/dev/null || echo "")
  if [ -n "$categories_data" ]; then
    echo "  分类 | 数量"
    echo "  -----|-----"
    echo "$categories_data" | while IFS=$'\t' read -r cat cnt; do
      printf "  %-20s | %s\n" "$cat" "$cnt"
    done
  else
    echo "  （hook 未返回数据）"
  fi
else
  echo "  （未配置 hooks/feedback_data.sh，跳过）"
  echo ""
  echo "  要启用此功能，请创建 hooks/feedback_data.sh 脚本，输出 TSV 格式："
  echo "    分类\\t数量"
  echo "  参数: --days N --type categories|trends"
fi
echo ""

# ============================================================
# 2. 对比 Wiki 覆盖度
# ============================================================
echo "--- 2. Wiki 覆盖度分析 ---"

if [ -x "$HOOKS_DIR/feedback_data.sh" ] && [ -n "${categories_data:-}" ]; then
  echo "  检查分类是否在 Wiki 中有对应知识..."

  echo "$categories_data" | while IFS=$'\t' read -r cat cnt; do
    [ -z "$cat" ] && continue
    # 在 Wiki 文件中搜索分类关键词
    wiki_match=$(find "$WIKI_DIR" -name "*.md" -not -path "*/raw/*" -not -path "*/ops/*" -exec grep -l "$cat" {} + 2>/dev/null | wc -l | tr -d ' ')
    if [ "${wiki_match:-0}" -eq 0 ] && [ "${cnt:-0}" -ge 5 ]; then
      echo -e "  \033[0;31m[未覆盖]\033[0m $cat (${cnt}条) — Wiki 中未找到对应知识"
    fi
  done
else
  echo "  （无分类数据，跳过覆盖度分析）"
fi
echo ""

# ============================================================
# 3. 趋势变化（通过 hook）
# ============================================================
echo "--- 3. 趋势变化分析 ---"

if [ -x "$HOOKS_DIR/feedback_data.sh" ]; then
  trends_data=$("$HOOKS_DIR/feedback_data.sh" --days "$DAYS" --type trends 2>/dev/null || echo "")
  if [ -n "$trends_data" ]; then
    echo "  分类 | 上期 | 本期 | 变化"
    echo "  -----|------|------|-----"
    echo "$trends_data" | while IFS=$'\t' read -r cat last_cnt this_cnt change; do
      if [ "${change:-0}" -gt 50 ]; then
        printf "  \033[0;31m%-12s | %4s | %4s | +%s%%\033[0m\n" "$cat" "$last_cnt" "$this_cnt" "$change"
      else
        printf "  %-12s | %4s | %4s | %s%%\n" "$cat" "$last_cnt" "$this_cnt" "$change"
      fi
    done
  else
    echo "  （hook 未返回趋势数据）"
  fi
else
  echo "  （未配置 hooks/feedback_data.sh，跳过）"
fi
echo ""

# ============================================================
# 4. 建议
# ============================================================
echo "=========================================="
echo " 建议操作"
echo "=========================================="
echo ""
echo "1. 检查上方 [未覆盖] 标记的分类，考虑新建 Wiki 页面"
echo "2. 趋势变化 > 50% 的分类，检查是否有新问题模式"
echo "3. 运行 'bash wiki/ops/lint.sh' 检查 Wiki 健康状态"
echo ""
echo "完成。"
